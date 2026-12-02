// BeeShell — sozlamalarni diskka saqlash (JSON).
// Ustoz: kalit, xonalar, kompyuterlar ro'yxati.
// O'quvchi: kalit, kompyuter nomi, himoya paroli, ID.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:path_provider/path_provider.dart';

import 'keys.dart';
import 'models.dart';

String _randId() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

class AppConfig {
  late File _file;
  Map<String, dynamic> _data = {};

  // Umumiy
  BeeKey? key;
  String get keyB64 => _data['key'] ?? '';

  // O'quvchi
  String pcId = '';
  String pcName = '';
  String password = ''; // himoya paroli (o'chirish/sozlama uchun)
  String serverHintIp = ''; // ixtiyoriy zaxira (broadcast o'tmasa)

  // Ustoz
  List<Room> rooms = [];
  List<PcInfo> pcs = [];

  static Future<Directory> _dir() async {
    // ProgramData/BeeShell (barcha foydalanuvchilar uchun) — Windows'da
    final pd = Platform.environment['ProgramData'];
    Directory d;
    if (pd != null && pd.isNotEmpty) {
      d = Directory('$pd\\BeeShell');
    } else {
      final s = await getApplicationSupportDirectory();
      d = Directory('${s.path}/BeeShell');
    }
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<void> load(String role) async {
    final d = await _dir();
    _file = File('${d.path}${Platform.pathSeparator}$role.json');
    if (await _file.exists()) {
      try {
        _data = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      } catch (_) {
        _data = {};
      }
    }
    pcId = _data['pcId'] ?? '';
    if (pcId.isEmpty) {
      pcId = _randId();
      _data['pcId'] = pcId;
    }
    pcName = _data['pcName'] ?? '';
    password = _data['password'] ?? '';
    serverHintIp = _data['serverHintIp'] ?? '';
    final kb = (_data['key'] ?? '').toString();
    if (kb.isNotEmpty) {
      try {
        key = BeeKey(base64.decode(kb));
      } catch (_) {
        key = null;
      }
    }
    // O'rnatuvchi .beekey faylni ProgramData'ga qo'ygan bo'lsa — import qilamiz.
    if (key == null) {
      try {
        final imp = File('${d.path}${Platform.pathSeparator}imported.beekey');
        if (await imp.exists()) {
          final k = BeeKey.import(await imp.readAsString());
          setKey(k);
          await imp.delete();
        }
      } catch (_) {}
    }
    rooms = ((_data['rooms'] as List?) ?? [])
        .map((e) => Room.fromJson(e as Map<String, dynamic>))
        .toList();
    pcs = ((_data['pcs'] as List?) ?? [])
        .map((e) => PcInfo.fromJson(e as Map<String, dynamic>))
        .toList();
    await save();
  }

  void setKey(BeeKey? k) {
    key = k;
    if (k == null) {
      _data.remove('key');
    } else {
      _data['key'] = base64.encode(k.bytes);
    }
  }

  Future<void> save() async {
    _data['pcId'] = pcId;
    _data['pcName'] = pcName;
    _data['password'] = password;
    _data['serverHintIp'] = serverHintIp;
    _data['rooms'] = rooms.map((e) => e.toJson()).toList();
    _data['pcs'] = pcs.map((e) => e.toJson()).toList();
    try {
      await _file.writeAsString(const JsonEncoder.withIndent('  ').convert(_data));
    } catch (_) {}
  }
}
