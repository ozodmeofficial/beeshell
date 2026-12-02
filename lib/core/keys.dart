// BeeShell — ulanish kaliti va AES-GCM shifrlash.
//
// Kalit — bu 32 baytlik tasodifiy maxfiy kalit. U .beekey faylga saqlanadi va
// import qilinadi. Ustoz va o'quvchi bir xil kalitga ega bo'lsa, bir-birini
// taniydi va ularning aloqasi shu kalit bilan shifrlanadi. Lokal tarmoqda,
// internetsiz ishlaydi.

import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class BeeKey {
  final Uint8List bytes; // 32 bayt

  BeeKey(this.bytes) {
    if (bytes.length != 32) {
      throw ArgumentError('Kalit 32 bayt bo\'lishi kerak');
    }
  }

  /// Yangi tasodifiy kalit yaratadi (faqat ustoz uchun).
  static Future<BeeKey> generate() async {
    final algo = AesGcm.with256bits();
    final sk = await algo.newSecretKey();
    final b = await sk.extractBytes();
    return BeeKey(Uint8List.fromList(b));
  }

  /// Kalitning "barmoq izi" — qaysi kompyuter qaysi kalitdaligini solishtirish uchun.
  /// To'liq kalitni oshkor qilmaydi.
  Future<String> fingerprint() async {
    final h = await Sha256().hash(bytes);
    return base64Url.encode(h.bytes.sublist(0, 8));
  }

  /// .beekey fayl matni (JSON). Ichida kalit va kichik meta.
  String export({String label = ''}) {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'BeeShell',
      'type': 'key',
      'v': 1,
      'label': label,
      'key': base64.encode(bytes),
    });
  }

  /// .beekey fayl matnidan kalitni o'qiydi.
  static BeeKey import(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['app'] != 'BeeShell' || j['type'] != 'key') {
      throw const FormatException('Bu BeeShell kaliti emas');
    }
    final b = base64.decode(j['key'] as String);
    return BeeKey(Uint8List.fromList(b));
  }
}

/// AES-GCM bilan baytlarni shifrlash/ochish. Har bir xabar o'z nonce'siga ega.
class Crypter {
  final SecretKey _sk;
  final AesGcm _algo = AesGcm.with256bits();

  Crypter(BeeKey key) : _sk = SecretKey(key.bytes);

  /// [nonce(12)] [mac(16)] [ciphertext] ko'rinishida qaytaradi.
  Future<Uint8List> encrypt(List<int> plain) async {
    final box = await _algo.encrypt(plain, secretKey: _sk);
    final out = BytesBuilder();
    out.add(box.nonce); // 12
    out.add(box.mac.bytes); // 16
    out.add(box.cipherText);
    return out.toBytes();
  }

  /// Yuqoridagi formatni ochadi. Noto'g'ri kalit bo'lsa xato tashlaydi (= autentifikatsiya).
  Future<Uint8List> decrypt(Uint8List data) async {
    if (data.length < 28) throw const FormatException('qisqa');
    final nonce = data.sublist(0, 12);
    final mac = Mac(data.sublist(12, 28));
    final ct = data.sublist(28);
    final box = SecretBox(ct, nonce: nonce, mac: mac);
    final clear = await _algo.decrypt(box, secretKey: _sk);
    return Uint8List.fromList(clear);
  }
}
