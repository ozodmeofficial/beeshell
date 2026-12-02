// BeeShell — masofadan boshqarish: sichqoncha va klaviatura (Win32 SendInput).
// Lock paytida kiritishni to'sish uchun BlockInput.

import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

class RemoteInput {
  static const _mouseMove = 0x0001;
  static const _mouseAbsolute = 0x8000;
  static const _mouseVirtualDesk = 0x4000;
  static const _mouseLeftDown = 0x0002, _mouseLeftUp = 0x0004;
  static const _mouseRightDown = 0x0008, _mouseRightUp = 0x0010;
  static const _mouseMidDown = 0x0020, _mouseMidUp = 0x0040;
  static const _mouseWheel = 0x0800;
  static const _keyUp = 0x0002, _unicode = 0x0004;

  /// x,y — 0..1 normal koordinata (virtual ekran bo'yicha).
  static void move(double x, double y) => _mouse(x, y, _mouseMove);

  static void button(double x, double y, String btn, bool down) {
    int f = _mouseMove;
    switch (btn) {
      case 'right':
        f |= down ? _mouseRightDown : _mouseRightUp;
        break;
      case 'middle':
        f |= down ? _mouseMidDown : _mouseMidUp;
        break;
      default:
        f |= down ? _mouseLeftDown : _mouseLeftUp;
    }
    _mouse(x, y, f);
  }

  static void wheel(int delta) {
    final p = calloc<INPUT>();
    try {
      p.ref.type = INPUT_TYPE.INPUT_MOUSE;
      p.ref.mi.dwFlags = _mouseWheel;
      p.ref.mi.mouseData = delta;
      SendInput(1, p, sizeOf<INPUT>());
    } finally {
      calloc.free(p);
    }
  }

  static void _mouse(double x, double y, int flags) {
    final p = calloc<INPUT>();
    try {
      // virtual ekran chegaralari
      final vx = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_XVIRTUALSCREEN);
      final vy = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_YVIRTUALSCREEN);
      final vw = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_CXVIRTUALSCREEN);
      final vh = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_CYVIRTUALSCREEN);
      // 0..1 -> absolute 0..65535
      final px = vx + (x * vw);
      final py = vy + (y * vh);
      final ax = (px * 65535 / (vw == 0 ? 1 : vw)).round();
      final ay = (py * 65535 / (vh == 0 ? 1 : vh)).round();
      p.ref.type = INPUT_TYPE.INPUT_MOUSE;
      p.ref.mi.dx = ax;
      p.ref.mi.dy = ay;
      p.ref.mi.dwFlags = flags | _mouseAbsolute | _mouseVirtualDesk;
      SendInput(1, p, sizeOf<INPUT>());
    } finally {
      calloc.free(p);
    }
  }

  /// Virtual-key kodi bilan tugma bosish/qo'yib yuborish.
  static void key(int vk, bool down) {
    final p = calloc<INPUT>();
    try {
      p.ref.type = INPUT_TYPE.INPUT_KEYBOARD;
      p.ref.ki.wVk = vk;
      p.ref.ki.dwFlags = down ? 0 : _keyUp;
      SendInput(1, p, sizeOf<INPUT>());
    } finally {
      calloc.free(p);
    }
  }

  /// Unicode belgi (klaviatura tilidan qat'i nazar) — matn yuborish uchun.
  static void typeChar(int codeUnit) {
    final p = calloc<INPUT>(2);
    try {
      p[0].type = INPUT_TYPE.INPUT_KEYBOARD;
      p[0].ki.wScan = codeUnit;
      p[0].ki.dwFlags = _unicode;
      p[1].type = INPUT_TYPE.INPUT_KEYBOARD;
      p[1].ki.wScan = codeUnit;
      p[1].ki.dwFlags = _unicode | _keyUp;
      SendInput(2, p, sizeOf<INPUT>());
    } finally {
      calloc.free(p);
    }
  }

  /// Lock paytida foydalanuvchi kiritishini to'sadi (Ctrl+Alt+Del bundan mustasno).
  static void blockInput(bool block) {
    try {
      BlockInput(block ? TRUE : FALSE);
    } catch (_) {}
  }
}
