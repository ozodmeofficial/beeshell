// BeeShell — o'quvchi sozlamalari (parol bilan himoyalangan).
// Nom o'zgartirish, kalit import/o'chirish, parolni o'zgartirish.

import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/keys.dart';
import 'student_core.dart';

class StudentSettingsPage extends StatefulWidget {
  final StudentController controller;
  const StudentSettingsPage({super.key, required this.controller});

  @override
  State<StudentSettingsPage> createState() => _StudentSettingsPageState();
}

class _StudentSettingsPageState extends State<StudentSettingsPage> {
  late final TextEditingController _name =
      TextEditingController(text: widget.controller.config.pcName);
  late final TextEditingController _ip =
      TextEditingController(text: widget.controller.config.serverHintIp);
  String _status = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки · sozlamalar'), actions: [
        IconButton(onPressed: _close, icon: const Icon(Icons.close)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _label('Имя компьютера · kompyuter nomi'),
        TextField(controller: _name, decoration: const InputDecoration(hintText: '1-PC')),
        const SizedBox(height: 16),
        _label('Ключ · kalit'),
        Text(
          c.hasKey ? '✅ Ключ импортирован' : '⛔ Ключ не импортирован',
          style: TextStyle(color: c.hasKey ? Colors.green : Colors.redAccent),
        ),
        const SizedBox(height: 8),
        Row(children: [
          FilledButton.icon(
            onPressed: _importKey,
            icon: const Icon(Icons.file_open),
            label: const Text('Импорт .beekey'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: c.hasKey ? _deleteKey : null,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Удалить ключ'),
          ),
        ]),
        const SizedBox(height: 16),
        _label('Пароль защиты · himoya paroli'),
        const Text('Нужен для выхода, удаления и этих настроек.',
            style: TextStyle(fontSize: 12, color: Colors.white54)),
        const SizedBox(height: 6),
        OutlinedButton(onPressed: _changePassword, child: const Text('Сменить пароль')),
        const SizedBox(height: 16),
        _label('Резервный IP сервера (необязательно)'),
        const Text('Только если компьютер не находится автоматически.',
            style: TextStyle(fontSize: 12, color: Colors.white54)),
        TextField(controller: _ip, decoration: const InputDecoration(hintText: '192.168.1.50')),
        const SizedBox(height: 20),
        FilledButton(onPressed: _save, child: const Text('Сохранить · saqlash')),
        const SizedBox(height: 10),
        if (_status.isNotEmpty)
          Text(_status, style: const TextStyle(color: Colors.greenAccent)),
      ]),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      );

  Future<void> _importKey() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['beekey', 'json', 'txt'],
    );
    if (res == null || res.files.single.path == null) return;
    try {
      final text = await File(res.files.single.path!).readAsString();
      final key = BeeKey.import(text);
      widget.controller.config.setKey(key);
      await widget.controller.config.save();
      await widget.controller.restartKey();
      setState(() => _status = 'Ключ импортирован');
    } catch (e) {
      setState(() => _status = 'Ошибка ключа: $e');
    }
  }

  Future<void> _deleteKey() async {
    widget.controller.config.setKey(null);
    await widget.controller.config.save();
    await widget.controller.restartKey();
    setState(() => _status = 'Ключ удалён');
  }

  Future<void> _changePassword() async {
    final cfg = widget.controller.config;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _NewPasswordDialog(),
    );
    if (result != null) {
      cfg.password = result;
      await cfg.save();
      setState(() => _status = 'Пароль изменён');
    }
  }

  Future<void> _save() async {
    final cfg = widget.controller.config;
    final renamed = cfg.pcName != _name.text.trim();
    cfg.pcName = _name.text.trim();
    cfg.serverHintIp = _ip.text.trim();
    await cfg.save();
    if (renamed) await widget.controller.restartKey();
    setState(() => _status = 'Сохранено');
  }

  Future<void> _close() async {
    if (mounted) Navigator.of(context).maybePop();
    await windowManager.hide();
  }
}

class _NewPasswordDialog extends StatefulWidget {
  const _NewPasswordDialog();
  @override
  State<_NewPasswordDialog> createState() => _NewPasswordDialogState();
}

class _NewPasswordDialogState extends State<_NewPasswordDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _err;
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Новый пароль'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _a, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль')),
        TextField(controller: _b, obscureText: true, decoration: InputDecoration(labelText: 'Повторите', errorText: _err)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
        FilledButton(
          onPressed: () {
            if (_a.text != _b.text) {
              setState(() => _err = 'Не совпадает');
            } else {
              Navigator.pop(context, _a.text);
            }
          },
          child: const Text('OK'),
        ),
      ],
    );
  }
}
