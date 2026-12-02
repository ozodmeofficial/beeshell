// BeeShell — ekranni olish (Win32 GDI, FFI orqali). .NET yoki WebView kerak emas.
// Ekran kichraytirilgan holda olinadi (StretchBlt), so'ng JPEG qilinadi.

import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;
import 'package:win32/win32.dart';

class ScreenGrabber {
  static const _srccopy = 0x00CC0020;
  static const _halftone = 4;
  static const _dibRgb = 0;
  static const _biRgb = 0;

  /// Asosiy ekranni [targetWidth] kenglikda olib, JPEG baytlarini qaytaradi.
  /// Xato bo'lsa null.
  static Uint8List? captureJpeg({int targetWidth = 1280, int quality = 70}) {
    final screenDC = GetDC(NULL);
    if (screenDC == NULL) return null;
    int memDC = NULL, bmp = NULL, oldBmp = NULL;
    Pointer<Uint8>? buf;
    Pointer<BITMAPINFO>? bmi;
    try {
      final w = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_CXSCREEN);
      final h = GetSystemMetrics(SYSTEM_METRICS_INDEX.SM_CYSCREEN);
      if (w <= 0 || h <= 0) return null;
      int tw = targetWidth < w ? targetWidth : w;
      if (tw <= 0) tw = w;
      int th = (h * tw / w).round();
      if (th <= 0) th = h;

      memDC = CreateCompatibleDC(screenDC);
      bmp = CreateCompatibleBitmap(screenDC, tw, th);
      oldBmp = SelectObject(memDC, bmp);
      SetStretchBltMode(memDC, _halftone);
      StretchBlt(memDC, 0, 0, tw, th, screenDC, 0, 0, w, h, _srccopy);

      final size = tw * th * 4;
      buf = calloc<Uint8>(size);
      bmi = calloc<BITMAPINFO>();
      bmi.ref.bmiHeader
        ..biSize = sizeOf<BITMAPINFOHEADER>()
        ..biWidth = tw
        ..biHeight = -th // top-down
        ..biPlanes = 1
        ..biBitCount = 32
        ..biCompression = _biRgb;

      final ok = GetDIBits(memDC, bmp, 0, th, buf.cast(), bmi, _dibRgb);
      if (ok == 0) return null;

      final bytes = buf.asTypedList(size);
      final image = img.Image.fromBytes(
        width: tw,
        height: th,
        bytes: bytes.buffer,
        numChannels: 4,
        order: img.ChannelOrder.bgra,
      );
      return Uint8List.fromList(img.encodeJpg(image, quality: quality));
    } catch (_) {
      return null;
    } finally {
      if (oldBmp != NULL && memDC != NULL) SelectObject(memDC, oldBmp);
      if (bmp != NULL) DeleteObject(bmp);
      if (memDC != NULL) DeleteDC(memDC);
      ReleaseDC(NULL, screenDC);
      if (buf != null) calloc.free(buf);
      if (bmi != null) calloc.free(bmi);
    }
  }
}
