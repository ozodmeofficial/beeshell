// BeeShell — o'quvchi ilovasi UI: tray ikonka (doim ko'rinadi), lock ekrani,
// ustoz translyatsiyasi va xabar oynalari. Oddiy holatda oyna yashirin.

import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../main.dart';
import 'student_core.dart';
import 'student_settings.dart';

class StudentApp extends StatefulWidget {
  final StudentController controller;
  const StudentApp({super.key, required this.controller});

  @override
  State<StudentApp> createState() => _StudentAppState();
}

class _StudentAppState extends State<StudentApp> with TrayListener {
  StudentMode _lastMode = StudentMode.idle;

  @override
  void initState() {
    super.initState();
    trayManager.addListener(this);
    widget.controller.addListener(_onState);
    _initTray();
    widget.controller.start();
  }

  Future<void> _initTray() async {
    try {
      await trayManager.setIcon('data/flutter_assets/assets/tray.ico');
      await trayManager.setToolTip('BeeShell — ${widget.controller.config.pcName}');
      await _refreshMenu();
    } catch (_) {}
  }

  Future<void> _refreshMenu() async {
    final c = widget.controller;
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(label: 'BeeShell · ${c.config.pcName}', disabled: true),
      MenuItem(
          label: c.hasKey
              ? (c.connected ? 'Статус: подключён' : 'Статус: ожидание')
              : 'Ключ не импортирован',
          disabled: true),
      MenuItem.separator(),
      MenuItem(key: 'settings', label: 'Настройки (пароль)'),
      MenuItem(key: 'exit', label: 'Выход (пароль)'),
    ]));
  }

  void _onState() {
    _refreshMenu();
    final mode = widget.controller.mode;
    if (mode != _lastMode) {
      _lastMode = mode;
      _applyWindow(mode);
    }
    if (mounted) setState(() {});
  }

  Future<void> _applyWindow(StudentMode mode) async {
    try {
      if (mode == StudentMode.idle) {
        await windowManager.setAlwaysOnTop(false);
        await windowManager.setFullScreen(false);
        await windowManager.hide();
      } else if (mode == StudentMode.lock || mode == StudentMode.bcastFull) {
        await windowManager.setSkipTaskbar(true);
        await windowManager.show();
        await windowManager.setFullScreen(true);
        await windowManager.setAlwaysOnTop(true);
        await windowManager.focus();
      } else {
        // bcastWindow — oddiy oyna, o'quvchi ishlayveradi
        await windowManager.setFullScreen(false);
        await windowManager.setAlwaysOnTop(true);
        await windowManager.setSkipTaskbar(false);
        await windowManager.setSize(const Size(900, 560));
        await windowManager.show();
      }
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() => trayManager.popUpContextMenu();
  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem item) async {
    if (item.key == 'settings') {
      _openSettings();
    } else if (item.key == 'exit') {
      _tryExit();
    }
  }

  Future<void> _openSettings() async {
    await windowManager.setSkipTaskbar(false);
    await windowManager.setFullScreen(false);
    await windowManager.setSize(const Size(520, 560));
    await windowManager.center();
    await windowManager.show();
    await windowManager.focus();
    if (mounted) {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => StudentSettingsPage(controller: widget.controller),
      ));
    }
  }

  Future<void> _tryExit() async {
    await windowManager.setSkipTaskbar(false);
    await windowManager.setSize(const Size(420, 240));
    await windowManager.center();
    await windowManager.show();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _PasswordDialog(
        title: 'Выход из BeeShell',
        expected: widget.controller.config.password,
      ),
    );
    if (ok == true) {
      await trayManager.destroy();
      await windowManager.destroy();
    } else {
      await windowManager.hide();
    }
  }

  @override
  void dispose() {
    trayManager.removeListener(this);
    widget.controller.removeListener(_onState);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: beeTheme(),
      navigatorKey: _navKey,
      home: _StudentOverlay(controller: widget.controller),
    );
  }

  static final _navKey = GlobalKey<NavigatorState>();
}

class _StudentOverlay extends StatelessWidget {
  final StudentController controller;
  const _StudentOverlay({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final mode = controller.mode;
        Widget body;
        if (mode == StudentMode.lock) {
          body = _lockView();
        } else if (mode == StudentMode.bcastFull || mode == StudentMode.bcastWindow) {
          body = _bcastView();
        } else {
          body = const SizedBox.shrink();
        }
        return Scaffold(
          backgroundColor: mode == StudentMode.idle ? Colors.transparent : const Color(0xFF0E0F11),
          body: Stack(
            children: [
              body,
              if (controller.messageText.isNotEmpty) _messageCard(context),
            ],
          ),
        );
      },
    );
  }

  Widget _lockView() => const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('🔒', style: TextStyle(fontSize: 72)),
            SizedBox(height: 16),
            Text('Компьютер заблокирован преподавателем',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
            SizedBox(height: 8),
            Text('Kompyuter ustoz tomonidan bloklangan',
                style: TextStyle(fontSize: 15, color: Colors.white54)),
          ],
        ),
      );

  Widget _bcastView() {
    final img = controller.bcastImage;
    return Center(
      child: img == null
          ? const Text('📺 Экран преподавателя…', style: TextStyle(color: Colors.white54))
          : Image.memory(img, gaplessPlayback: true, fit: BoxFit.contain),
    );
  }

  Widget _messageCard(BuildContext context) => Positioned.fill(
        child: Container(
          color: Colors.black54,
          alignment: Alignment.center,
          child: Container(
            width: 440,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2024),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: honey),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('💬 Сообщение от преподавателя',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Text(controller.messageText, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: controller.dismissMessage,
                child: const Text('Понятно · tushundim'),
              ),
            ]),
          ),
        ),
      );
}

class _PasswordDialog extends StatefulWidget {
  final String title;
  final String expected;
  const _PasswordDialog({required this.title, required this.expected});
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _c = TextEditingController();
  String? _err;
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        obscureText: true,
        autofocus: true,
        decoration: InputDecoration(labelText: 'Пароль · parol', errorText: _err),
        onSubmitted: (_) => _check(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
        FilledButton(onPressed: _check, child: const Text('OK')),
      ],
    );
  }

  void _check() {
    if (widget.expected.isEmpty || _c.text == widget.expected) {
      Navigator.pop(context, true);
    } else {
      setState(() => _err = 'Неверный пароль');
    }
  }
}
