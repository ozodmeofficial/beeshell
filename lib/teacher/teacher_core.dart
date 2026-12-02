// BeeShell — ustoz yadrosi: lokal tarmoqda o'quvchilarni topadi, kalit mos
// kelsa ulanadi, xonalar va kompyuterlarni boshqaradi, ekranlarni oladi.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../core/keys.dart';
import '../core/models.dart';
import '../core/transport.dart';
import '../native/screen.dart';

/// Bitta o'quvchi kompyuterining jonli holati (ustoz tomonida).
class PcLive {
  final PcInfo info;
  bool online = false;
  bool selected = false;
  bool locked = false;
  Uint8List? thumb;
  double bwDown = 0;
  BeeConn? conn;
  final List<String> logs = [];
  PcLive(this.info);
}

class TeacherController extends ChangeNotifier {
  final AppConfig config;
  TeacherController(this.config);

  final Discovery _disc = Discovery();
  final Map<String, PcLive> pcs = {}; // id -> live
  final Set<String> _connecting = {};
  String? _myFp;
  String currentRoomId = '';

  // Jonli ekran (bitta oyna) uchun
  final ValueNotifier<Uint8List?> liveFrame = ValueNotifier(null);
  String? _liveId;

  // Translyatsiya
  Timer? _bcastTimer;
  final Set<String> _bcastTargets = {};


  List<Room> get rooms => config.rooms;
  bool get hasKey => config.key != null;

  Future<void> start() async {
    if (config.rooms.isEmpty) {
      config.rooms.add(Room(id: _rid(), name: 'Класс 1'));
      await config.save();
    }
    currentRoomId = config.rooms.first.id;
    // saqlangan kompyuterlarni ko'rsatamiz (oflayn)
    for (final p in config.pcs) {
      pcs[p.id] = PcLive(p);
    }
    if (config.key != null) {
      _myFp = await config.key!.fingerprint();
      await _disc.startListen(_onHeard);
    }
    notifyListeners();
  }

  Future<void> restartKey() async {
    for (final p in pcs.values) {
      p.conn?.close();
    }
    _disc.stop();
    _myFp = config.key == null ? null : await config.key!.fingerprint();
    if (config.key != null) await _disc.startListen(_onHeard);
    notifyListeners();
  }

  String _rid() {
    final r = Random.secure();
    return List.generate(8, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  void _onHeard(String ip, Map<String, dynamic> j) {
    if (_myFp == null || j['keyFp'] != _myFp) return; // kalit mos emas
    final id = j['id'] as String?;
    if (id == null) return;
    final live = pcs[id];
    if (live != null && live.online) {
      live.info.address = ip;
      return;
    }
    if (_connecting.contains(id)) return;
    _connect(ip, (j['port'] as num?)?.toInt() ?? kTcpPort, id, j);
  }

  Future<void> _connect(String ip, int port, String id, Map<String, dynamic> ann) async {
    _connecting.add(id);
    try {
      final sock = await Socket.connect(ip, port, timeout: const Duration(seconds: 4));
      final conn = BeeConn(sock, Crypter(config.key!));
      conn.tag = id;
      conn.onMessage = (m) => _onMsg(conn, m);
      conn.onClose = () => _onClose(id, conn);

      var live = pcs[id];
      if (live == null) {
        final info = PcInfo(id: id, name: ann['name'] ?? '', host: ann['host'] ?? '', address: ip, port: port);
        live = PcLive(info);
        pcs[id] = live;
      }
      live.info.address = ip;
      live.info.port = port;
      if ((ann['name'] ?? '').toString().isNotEmpty && live.info.name.isEmpty) {
        live.info.name = ann['name'];
      }
      live.conn = conn;
      live.online = true;
      _log(live, 'подключён · ulandi');
      notifyListeners();
    } catch (_) {
      // keyinroq qayta e'londa urinamiz
    } finally {
      _connecting.remove(id);
    }
  }

  void _onClose(String id, BeeConn conn) {
    final live = pcs[id];
    if (live != null && live.conn == conn) {
      live.online = false;
      live.conn = null;
      _bcastTargets.remove(id);
      if (_liveId == id) _liveId = null;
      _log(live, 'отключён · uzildi');
      notifyListeners();
    }
  }

  void _onMsg(BeeConn conn, Map<String, dynamic> m) {
    final id = conn.tag as String?;
    if (id == null) return;
    final live = pcs[id];
    if (live == null) return;
    switch (m['t']) {
      case MsgType.hello:
        live.info.host = m['host'] ?? live.info.host;
        if ((m['mac'] ?? '').toString().isNotEmpty) live.info.mac = m['mac'];
        if ((m['name'] ?? '').toString().isNotEmpty && live.info.name.isEmpty) {
          live.info.name = m['name'];
        }
        _persist();
        notifyListeners();
        break;
      case MsgType.thumb:
        try {
          live.thumb = base64.decode(m['jpg'] ?? '');
          notifyListeners();
        } catch (_) {}
        break;
      case MsgType.frame:
        if (_liveId == id) {
          try {
            liveFrame.value = base64.decode(m['jpg'] ?? '');
          } catch (_) {}
        }
        break;
      case MsgType.cmdResult:
        _log(live, 'cmd: ${(m['out'] ?? '').toString().trim()}');
        notifyListeners();
        break;
    }
  }

  void _log(PcLive live, String text) {
    final ts = DateTime.now();
    final hh = ts.hour.toString().padLeft(2, '0');
    final mm = ts.minute.toString().padLeft(2, '0');
    live.logs.insert(0, '$hh:$mm  $text');
    if (live.logs.length > 200) live.logs.removeLast();
  }

  Future<void> _persist() async {
    config.pcs = pcs.values.map((e) => e.info).toList();
    await config.save();
  }

  // ---------------- Xonalar ----------------
  Room get currentRoom =>
      config.rooms.firstWhere((r) => r.id == currentRoomId, orElse: () => config.rooms.first);

  List<PcLive> get roomPcs =>
      pcs.values.where((p) => p.info.roomId == currentRoomId).toList()
        ..sort((a, b) => a.info.name.compareTo(b.info.name));

  List<PcLive> get unassignedPcs =>
      pcs.values.where((p) => p.info.roomId.isEmpty).toList();

  Future<void> addRoom(String name) async {
    final r = Room(id: _rid(), name: name);
    config.rooms.add(r);
    currentRoomId = r.id;
    await config.save();
    notifyListeners();
  }

  Future<void> renameRoom(String name) async {
    currentRoom.name = name;
    await config.save();
    notifyListeners();
  }

  Future<void> deleteRoom() async {
    if (config.rooms.length <= 1) return;
    final id = currentRoomId;
    config.rooms.removeWhere((r) => r.id == id);
    for (final p in pcs.values) {
      if (p.info.roomId == id) p.info.roomId = '';
    }
    currentRoomId = config.rooms.first.id;
    await _persist();
    await config.save();
    notifyListeners();
  }

  Future<void> assignToRoom(String pcId, String roomId) async {
    pcs[pcId]?.info.roomId = roomId;
    await _persist();
    notifyListeners();
  }

  Future<void> removePc(String pcId) async {
    pcs[pcId]?.conn?.close();
    pcs.remove(pcId);
    await _persist();
    notifyListeners();
  }

  Future<void> rename(String pcId, String name) async {
    final live = pcs[pcId];
    if (live == null) return;
    live.info.name = name;
    live.conn?.send({'t': MsgType.rename, 'name': name});
    await _persist();
    notifyListeners();
  }

  // ---------------- Tanlash ----------------
  void toggleSelect(String pcId) {
    final p = pcs[pcId];
    if (p != null) {
      p.selected = !p.selected;
      notifyListeners();
    }
  }

  void selectAll(bool on) {
    for (final p in roomPcs) p.selected = on;
    notifyListeners();
  }

  int get selectedCount => roomPcs.where((p) => p.selected).length;

  /// Buyruq kimga: tanlanganlar bo'lsa ularga, bo'lmasa butun xonaga.
  List<PcLive> _targets() {
    final sel = roomPcs.where((p) => p.selected && p.online).toList();
    if (sel.isNotEmpty) return sel;
    return roomPcs.where((p) => p.online).toList();
  }

  void _sendTargets(Map<String, dynamic> msg, {List<PcLive>? to}) {
    for (final p in (to ?? _targets())) {
      p.conn?.send(msg);
    }
  }

  // ---------------- Buyruqlar ----------------
  void lock(bool on, {PcLive? only}) {
    final to = only != null ? [only] : _targets();
    for (final p in to) {
      p.locked = on;
      p.conn?.send({'t': MsgType.lock, 'on': on});
      _log(p, on ? '🔒 заблокирован' : '🔓 разблокирован');
    }
    notifyListeners();
  }

  void message(String text, {PcLive? only}) =>
      _sendTargets({'t': MsgType.message, 'text': text}, to: only != null ? [only] : null);

  void power(String action) => _sendTargets({'t': MsgType.power, 'action': action});

  void openUrl(String url) => _sendTargets({'t': MsgType.openUrl, 'url': url});

  void runCommand(String cmd, bool system, {PcLive? only}) =>
      _sendTargets({'t': MsgType.run, 'cmd': cmd, 'system': system}, to: only != null ? [only] : null);

  void logoffAll() => _sendTargets({'t': MsgType.power, 'action': 'logoff'});

  Future<void> wake({PcLive? only}) async {
    final list = only != null ? [only] : roomPcs.where((p) => !p.online).toList();
    for (final p in list) {
      if (p.info.mac.isNotEmpty) await sendWol(p.info.mac);
      _log(p, 'Wake-on-LAN');
    }
  }

  // ---------------- Jonli ekran + boshqarish ----------------
  void openLive(String pcId) {
    _liveId = pcId;
    liveFrame.value = pcs[pcId]?.thumb;
    pcs[pcId]?.conn?.send({'t': MsgType.live, 'on': true});
  }

  void closeLive() {
    final id = _liveId;
    _liveId = null;
    liveFrame.value = null;
    pcs[id]?.conn?.send({'t': MsgType.live, 'on': false});
  }

  void sendInput(Map<String, dynamic> input) {
    final id = _liveId;
    if (id == null) return;
    input['t'] = MsgType.input;
    pcs[id]?.conn?.send(input);
  }

  // ---------------- Translyatsiya (ustoz ekrani -> o'quvchilar) ----------------
  void startBroadcast(BroadcastMode mode) {

    final to = _targets();
    _bcastTargets
      ..clear()
      ..addAll(to.map((p) => p.info.id));
    for (final p in to) {
      p.conn?.send({'t': MsgType.bcastStart, 'mode': mode == BroadcastMode.full ? 'full' : 'window'});
    }
    _bcastTimer?.cancel();
    _bcastTimer = Timer.periodic(const Duration(milliseconds: 200), (_) => _bcastTick());
    notifyListeners();
  }

  bool _bcastBusy = false;
  bool get broadcasting => _bcastTimer != null;

  void _bcastTick() {
    if (_bcastBusy || _bcastTargets.isEmpty) return;
    _bcastBusy = true;
    Future(() {
      try {
        final jpg = ScreenGrabber.captureJpeg(targetWidth: 1366, quality: 60);
        if (jpg != null) {
          final b64 = base64.encode(jpg);
          for (final id in _bcastTargets) {
            pcs[id]?.conn?.send({'t': MsgType.bcastFrame, 'jpg': b64});
          }
        }
      } finally {
        _bcastBusy = false;
      }
    });
  }

  void stopBroadcast() {
    _bcastTimer?.cancel();
    _bcastTimer = null;
    for (final id in _bcastTargets) {
      pcs[id]?.conn?.send({'t': MsgType.bcastStop});
    }
    _bcastTargets.clear();
    notifyListeners();
  }

  // ---------------- Fayl yuborish ----------------
  Future<void> sendFile(String path, {PcLive? only}) async {
    final f = File(path);
    if (!await f.exists()) return;
    final name = path.split(Platform.pathSeparator).last;
    final bytes = await f.readAsBytes();
    final id = _rid();
    final to = only != null ? [only] : _targets();
    for (final p in to) {
      p.conn?.send({'t': MsgType.fileStart, 'id': id, 'name': name, 'size': bytes.length});
    }
    const chunk = 48 * 1024;
    for (int i = 0; i < bytes.length; i += chunk) {
      final end = (i + chunk < bytes.length) ? i + chunk : bytes.length;
      final b64 = base64.encode(bytes.sublist(i, end));
      for (final p in to) {
        p.conn?.send({'t': MsgType.fileChunk, 'id': id, 'data': b64});
      }
    }
    for (final p in to) {
      p.conn?.send({'t': MsgType.fileEnd, 'id': id});
      _log(p, 'файл отправлен: $name');
    }
    notifyListeners();
  }
}
