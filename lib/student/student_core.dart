// BeeShell — o'quvchi yadrosi: lokal tarmoqda e'lon qiladi, ustoz ulanadi,
// ekranni uzatadi, buyruqlarni bajaradi. Hech qanday cheklov yo'q — faqat nazorat.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../core/keys.dart';
import '../core/models.dart';
import '../core/transport.dart';
import '../native/screen.dart';
import '../native/input.dart';

enum StudentMode { idle, lock, bcastWindow, bcastFull }

/// O'quvchi holati — UI (overlay/tray) shuni kuzatadi.
class StudentController extends ChangeNotifier {
  final AppConfig config;
  StudentController(this.config);

  StudentMode mode = StudentMode.idle;
  Uint8List? bcastImage; // ustoz ekrani kadri
  String messageText = '';
  bool connected = false;

  Crypter? _crypter;
  ServerSocket? _server;
  final Discovery _disc = Discovery();
  final List<BeeConn> _conns = [];
  final Set<BeeConn> _liveConns = {};
  Timer? _capTimer;
  final Map<String, IOSink> _incomingFiles = {};

  bool get hasKey => config.key != null;

  Future<void> start() async {
    if (config.key == null) {
      notifyListeners();
      return;
    }
    _crypter = Crypter(config.key!);
    await _startServer();
    await _announce();
    _capTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  Future<void> restartKey() async {
    // kalit o'zgarsa qayta ishga tushirish
    for (final c in [..._conns]) c.close();
    _conns.clear();
    _liveConns.clear();
    _server?.close();
    _disc.stop();
    connected = false;
    await start();
    notifyListeners();
  }

  Future<void> _startServer() async {
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, kTcpPort, shared: true);
      _server!.listen((sock) {
        final conn = BeeConn(sock, _crypter!);
        conn.onMessage = (m) => _onMsg(conn, m);
        conn.onClose = () => _onClose(conn);
        _conns.add(conn);
        connected = true;
        // ustozga o'zimizni tanishtiramiz
        _sendHello(conn);
        notifyListeners();
      });
    } catch (_) {}
  }

  Future<void> _announce() async {
    final fp = await config.key!.fingerprint();
    await _disc.startAnnounce({
      'id': config.pcId,
      'name': config.pcName,
      'host': Platform.localHostname,
      'mac': await _firstMac(),
      'keyFp': fp,
      'port': kTcpPort,
    });
  }

  void _onClose(BeeConn conn) {
    _conns.remove(conn);
    _liveConns.remove(conn);
    connected = _conns.isNotEmpty;
    if (_conns.isEmpty && mode != StudentMode.idle) {
      _setMode(StudentMode.idle);
    }
    notifyListeners();
  }

  int _capBusy = 0;
  void _tick() {
    // thumbnail hamma ulanishga, kadr esa live rejimdagilarga
    if (_conns.isEmpty) return;
    if (_capBusy > 0) return;
    final wantFrame = _liveConns.isNotEmpty;
    _capBusy++;
    Future(() {
      try {
        if (wantFrame) {
          final jpg = ScreenGrabber.captureJpeg(targetWidth: 1280, quality: 65);
          if (jpg != null) {
            final b64 = base64.encode(jpg);
            for (final c in _liveConns) {
              c.send({'t': MsgType.frame, 'jpg': b64});
            }
          }
        }
        // thumbnail har ~3 soniyada
        _thumbCounter++;
        if (_thumbCounter >= 6) {
          _thumbCounter = 0;
          final t = ScreenGrabber.captureJpeg(targetWidth: 360, quality: 50);
          if (t != null) {
            final b64 = base64.encode(t);
            for (final c in _conns) {
              c.send({'t': MsgType.thumb, 'jpg': b64});
            }
          }
        }
      } finally {
        _capBusy--;
      }
    });
  }

  int _thumbCounter = 0;

  Future<void> _sendHello(BeeConn conn) async {
    conn.send({
      't': MsgType.hello,
      'id': config.pcId,
      'name': config.pcName,
      'host': Platform.localHostname,
      'mac': await _firstMac(),
    });
  }

  void _onMsg(BeeConn conn, Map<String, dynamic> m) {
    switch (m['t']) {
      case MsgType.ping:
        conn.send({'t': MsgType.pong});
        break;
      case MsgType.live:
        if (m['on'] == true) {
          _liveConns.add(conn);
        } else {
          _liveConns.remove(conn);
        }
        break;
      case MsgType.lock:
        _setMode(m['on'] == true ? StudentMode.lock : StudentMode.idle);
        break;
      case MsgType.message:
        messageText = m['text'] ?? '';
        notifyListeners();
        break;
      case MsgType.bcastStart:
        _setMode(m['mode'] == 'full' ? StudentMode.bcastFull : StudentMode.bcastWindow);
        break;
      case MsgType.bcastFrame:
        try {
          bcastImage = base64.decode(m['jpg'] ?? '');
          notifyListeners();
        } catch (_) {}
        break;
      case MsgType.bcastStop:
        bcastImage = null;
        _setMode(StudentMode.idle);
        break;
      case MsgType.input:
        _handleInput(m);
        break;
      case MsgType.openUrl:
        _run('cmd', '/c start "" "${m['url']}"', false);
        break;
      case MsgType.run:
        _handleRun(conn, m);
        break;
      case MsgType.power:
        _handlePower(m['action'] ?? '');
        break;
      case MsgType.rename:
        config.pcName = m['name'] ?? config.pcName;
        config.save();
        break;
      case MsgType.fileStart:
        _fileStart(m);
        break;
      case MsgType.fileChunk:
        _fileChunk(m);
        break;
      case MsgType.fileEnd:
        _fileEnd(m);
        break;
    }
  }

  void _setMode(StudentMode m) {
    if (mode == m) return;
    mode = m;
    // lock yoki to'liq translyatsiyada kiritishni to'samiz
    final block = m == StudentMode.lock || m == StudentMode.bcastFull;
    RemoteInput.blockInput(block);
    notifyListeners();
  }

  void _handleInput(Map<String, dynamic> m) {
    try {
      switch (m['k']) {
        case 'move':
          RemoteInput.move((m['x'] as num).toDouble(), (m['y'] as num).toDouble());
          break;
        case 'down':
          RemoteInput.button((m['x'] as num).toDouble(), (m['y'] as num).toDouble(), m['b'] ?? 'left', true);
          break;
        case 'up':
          RemoteInput.button((m['x'] as num).toDouble(), (m['y'] as num).toDouble(), m['b'] ?? 'left', false);
          break;
        case 'wheel':
          RemoteInput.wheel((m['d'] as num).toInt());
          break;
        case 'key':
          RemoteInput.key((m['vk'] as num).toInt(), m['down'] == true);
          break;
        case 'text':
          for (final cu in (m['s'] as String).runes) {
            RemoteInput.typeChar(cu);
          }
          break;
      }
    } catch (_) {}
  }

  Future<void> _handleRun(BeeConn conn, Map<String, dynamic> m) async {
    final out = await _run('cmd', '/c ${m['cmd']}', m['system'] == true, capture: true);
    conn.send({'t': MsgType.cmdResult, 'out': out});
  }

  Future<String> _run(String exe, String args, bool system, {bool capture = false}) async {
    try {
      if (capture) {
        final r = await Process.run(exe, args.split(' '), runInShell: true);
        return '${r.stdout}${r.stderr}';
      } else {
        await Process.start(exe, args.split(' '), runInShell: true, mode: ProcessStartMode.detached);
        return '';
      }
    } catch (e) {
      return 'xato: $e';
    }
  }

  void _handlePower(String action) {
    switch (action) {
      case 'reboot':
        Process.start('shutdown', ['/r', '/t', '3', '/f'], mode: ProcessStartMode.detached);
        break;
      case 'shutdown':
        Process.start('shutdown', ['/s', '/t', '3', '/f'], mode: ProcessStartMode.detached);
        break;
      case 'logoff':
        Process.start('shutdown', ['/l'], mode: ProcessStartMode.detached);
        break;
    }
  }

  // ---- fayl qabul qilish (ish stolidagi BeeShell papkasiga) ----
  Future<Directory> _fileDir() async {
    final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '.';
    final d = Directory('$home\\Desktop\\BeeShell');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> _fileStart(Map<String, dynamic> m) async {
    final d = await _fileDir();
    final safe = (m['name'] as String).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final f = File('${d.path}\\$safe');
    _incomingFiles[m['id']] = f.openWrite();
  }

  void _fileChunk(Map<String, dynamic> m) {
    final sink = _incomingFiles[m['id']];
    if (sink != null) sink.add(base64.decode(m['data']));
  }

  Future<void> _fileEnd(Map<String, dynamic> m) async {
    final sink = _incomingFiles.remove(m['id']);
    await sink?.close();
    messageText = 'Преподаватель отправил файл (Рабочий стол → BeeShell)';
    notifyListeners();
  }

  String _macCache = '';
  Future<String> _firstMac() async {
    if (_macCache.isNotEmpty) return _macCache;
    try {
      final r = await Process.run('getmac', ['/nh', '/fo', 'csv'], runInShell: true);
      final line = (r.stdout as String).split('\n').firstWhere(
            (l) => l.contains('-') && l.contains(','),
            orElse: () => '',
          );
      final m = RegExp(r'([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}').firstMatch(line);
      if (m != null) _macCache = m.group(0)!.replaceAll('-', ':');
    } catch (_) {}
    return _macCache;
  }

  void dismissMessage() {
    messageText = '';
    notifyListeners();
  }

  @override
  void dispose() {
    _capTimer?.cancel();
    _disc.stop();
    super.dispose();
  }
}
