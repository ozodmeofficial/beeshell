// BeeShell — shifrlangan TCP kanal va UDP e'lon (discovery).
//
// Kadr formati (TCP): [4 bayt uzunlik][shifrlangan blok].
// Shifrlangan blok ochilganda: UTF-8 JSON xabar. Katta binarlar (jpg, fayl)
// base64 bo'lib JSON ichida yuboriladi — soddalik uchun MVP'da yetarli.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'keys.dart';

const int kTcpPort = 51100; // o'quvchi shu portda tinglaydi
const int kUdpPort = 51101; // e'lonlar shu portga
const int kMagic = 0x42454553; // "BEES"

typedef MsgHandler = void Function(BeeConn conn, Map<String, dynamic> msg);

/// Bitta shifrlangan TCP ulanish (ustoz<->o'quvchi).
class BeeConn {
  final Socket socket;
  final Crypter crypter;
  final _buf = BytesBuilder();
  int _need = -1;
  bool _closed = false;
  void Function(Map<String, dynamic>)? onMessage;
  void Function()? onClose;
  Object? tag; // yuqori qatlam ixtiyoriy ma'lumot saqlashi uchun

  BeeConn(this.socket, this.crypter) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    socket.listen(_onData, onError: (_) => close(), onDone: close);
  }

  String get remoteAddress => socket.remoteAddress.address;

  bool _draining = false;
  bool _moreData = false;

  void _onData(Uint8List data) {
    _buf.add(data);
    _drain();
  }

  Future<void> _drain() async {
    if (_draining) {
      _moreData = true;
      return;
    }
    _draining = true;
    try {
      do {
        _moreData = false;
        await _drainOnce();
      } while (_moreData && !_closed);
    } finally {
      _draining = false;
    }
  }

  Future<void> _drainOnce() async {
    while (true) {
      final bytes = _buf.toBytes();
      if (_need < 0) {
        if (bytes.length < 4) return;
        _need = ByteData.sublistView(bytes, 0, 4).getUint32(0, Endian.big);
        if (_need <= 0 || _need > 64 * 1024 * 1024) {
          close();
          return;
        }
        _buf.clear();
        _buf.add(bytes.sublist(4));
        continue;
      }
      if (bytes.length < _need) return;
      final frame = bytes.sublist(0, _need);
      final rest = bytes.sublist(_need);
      _buf.clear();
      _buf.add(rest);
      _need = -1;
      try {
        final clear = await crypter.decrypt(frame);
        final msg = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
        onMessage?.call(msg);
      } catch (_) {
        // noto'g'ri kalit yoki buzilgan kadr — ulanishni yopamiz
        close();
        return;
      }
    }
  }

  bool _sending = false;
  final List<Map<String, dynamic>> _queue = [];

  /// Xabar yuboradi (navbat bilan, tartibni saqlab).
  void send(Map<String, dynamic> msg) {
    if (_closed) return;
    _queue.add(msg);
    _pump();
  }

  Future<void> _pump() async {
    if (_sending) return;
    _sending = true;
    try {
      while (_queue.isNotEmpty && !_closed) {
        final msg = _queue.removeAt(0);
        final clear = utf8.encode(jsonEncode(msg));
        final enc = await crypter.encrypt(clear);
        final header = ByteData(4)..setUint32(0, enc.length, Endian.big);
        socket.add(header.buffer.asUint8List());
        socket.add(enc);
      }
    } catch (_) {
      close();
    } finally {
      _sending = false;
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      socket.destroy();
    } catch (_) {}
    onClose?.call();
  }
}

/// Discovery: o'quvchi o'zini e'lon qiladi, ustoz eshitadi. Kod/IP kiritilmaydi.
class Discovery {
  RawDatagramSocket? _sock;

  /// O'quvchi: har 2 soniyada e'lon yuboradi.
  Future<void> startAnnounce(Map<String, dynamic> payload) async {
    _sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _sock!.broadcastEnabled = true;
    final data = utf8.encode(jsonEncode({'magic': 'BeeShell', ...payload}));
    Timer.periodic(const Duration(seconds: 2), (_) {
      try {
        _sock!.send(data, InternetAddress('255.255.255.255'), kUdpPort);
      } catch (_) {}
    });
  }

  /// Ustoz: e'lonlarni tinglaydi.
  Future<void> startListen(void Function(String ip, Map<String, dynamic>) onHeard) async {
    _sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kUdpPort,
        reuseAddress: true, reusePort: false);
    _sock!.broadcastEnabled = true;
    _sock!.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final dg = _sock!.receive();
      if (dg == null) return;
      try {
        final j = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
        if (j['magic'] == 'BeeShell') onHeard(dg.address.address, j);
      } catch (_) {}
    });
  }

  void stop() => _sock?.close();
}

/// Wake-on-LAN sehrli paketi.
Future<void> sendWol(String mac) async {
  final clean = mac.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
  if (clean.length != 12) return;
  final m = <int>[];
  for (int i = 0; i < 12; i += 2) {
    m.add(int.parse(clean.substring(i, i + 2), radix: 16));
  }
  final packet = <int>[];
  for (int i = 0; i < 6; i++) packet.add(0xFF);
  for (int i = 0; i < 16; i++) packet.addAll(m);
  final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  s.broadcastEnabled = true;
  s.send(packet, InternetAddress('255.255.255.255'), 9);
  s.send(packet, InternetAddress('255.255.255.255'), 7);
  s.close();
}
