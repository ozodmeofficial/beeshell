// BeeShell — kirish nuqtasi. Rol (ustoz/o'quvchi) argument yoki role.txt orqali.
// Bitta exe, ikki rejim. Ustoz: oddiy oyna. O'quvchi: tray + overlaylar.

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'core/config.dart';
import 'student/student_core.dart';
import 'student/student_app.dart';
import 'teacher/teacher_core.dart';
import 'teacher/teacher_app.dart';

Future<String> _resolveRole(List<String> args) async {
  if (args.contains('--student')) return 'student';
  if (args.contains('--teacher')) return 'teacher';
  try {
    final pd = Platform.environment['ProgramData'];
    if (pd != null) {
      final f = File('$pd\\BeeShell\\role.txt');
      if (await f.exists()) {
        final r = (await f.readAsString()).trim().toLowerCase();
        if (r == 'student' || r == 'teacher') return r;
      }
    }
  } catch (_) {}
  return 'teacher';
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final role = await _resolveRole(args);
  final config = AppConfig();
  await config.load(role);

  if (role == 'student') {
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(skipTaskbar: true, titleBarStyle: TitleBarStyle.hidden),
      () async {
        await windowManager.hide();
      },
    );
    final controller = StudentController(config);
    runApp(StudentApp(controller: controller));
  } else {
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1280, 820),
        minimumSize: Size(960, 600),
        center: true,
        title: 'BeeShell — преподаватель',
        titleBarStyle: TitleBarStyle.normal,
      ),
      () async {
        await windowManager.show();
        await windowManager.focus();
      },
    );
    final controller = TeacherController(config);
    runApp(TeacherApp(controller: controller));
  }
}

const honey = Color(0xFFF2B705);

ThemeData beeTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: honey,
      brightness: Brightness.dark,
      primary: honey,
    ),
    scaffoldBackgroundColor: const Color(0xFF121316),
  );
}
