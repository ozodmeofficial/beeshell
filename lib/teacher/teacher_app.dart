// BeeShell — ustoz paneli: xonalar, kompyuterlar grid'i, boshqaruv tugmalari.

import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/keys.dart';
import '../core/models.dart';
import '../main.dart';
import 'teacher_core.dart';
import 'teacher_live.dart';

class TeacherApp extends StatelessWidget {
  final TeacherController controller;
  const TeacherApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: beeTheme(),
      home: TeacherHome(controller: controller),
    );
  }
}

class TeacherHome extends StatefulWidget {
  final TeacherController controller;
  const TeacherHome({super.key, required this.controller});
  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  TeacherController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.start();
    c.addListener(_u);
  }

  void _u() => setState(() {});

  @override
  void dispose() {
    c.removeListener(_u);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!c.hasKey) return _noKey();
    return Scaffold(
      body: Column(children: [
        _header(),
        _toolbar(),
        const Divider(height: 1),
        Expanded(child: _grid()),
      ]),
    );
  }

  // ---- kalit yo'q ekrani ----
  Widget _noKey() => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('⬢', style: TextStyle(fontSize: 56, color: honey)),
              const SizedBox(height: 12),
              const Text('BeeShell — преподаватель',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              const Text(
                'Создайте ключ подключения или импортируйте существующий. '
                'Один ключ связывает ваши компьютеры в локальной сети.\n\n'
                'Ulanish kalitini yarating yoki import qiling.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                FilledButton.icon(
                    onPressed: _generateKey,
                    icon: const Icon(Icons.vpn_key),
                    label: const Text('Создать ключ')),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                    onPressed: _importKey,
                    icon: const Icon(Icons.file_open),
                    label: const Text('Импорт .beekey')),
              ]),
            ]),
          ),
        ),
      );

  // ---- header ----
  Widget _header() => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        color: const Color(0xFF17181B),
        child: Row(children: [
          const Text('⬢ ', style: TextStyle(fontSize: 22, color: honey)),
          const Text('BeeShell', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(width: 16),
          _roomDropdown(),
          const SizedBox(width: 8),
          IconButton(
              tooltip: 'Новый класс',
              onPressed: _addRoom,
              icon: const Icon(Icons.add)),
          const Spacer(),
          _keyMenu(),
          const SizedBox(width: 12),
          _onlineBadge(),
        ]),
      );

  Widget _roomDropdown() => DropdownButton<String>(
        value: c.currentRoomId,
        underline: const SizedBox.shrink(),
        items: c.rooms
            .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name)))
            .toList(),
        onChanged: (v) {
          if (v != null) setState(() => c.currentRoomId = v);
        },
      );

  Widget _onlineBadge() {
    final online = c.roomPcs.where((p) => p.online).length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: const Color(0xFF14251A), borderRadius: BorderRadius.circular(8)),
      child: Text('🟢 $online / ${c.roomPcs.length} в сети',
          style: const TextStyle(color: Color(0xFF4ADE80), fontSize: 13)),
    );
  }

  Widget _keyMenu() => PopupMenuButton<String>(
        tooltip: 'Ключ',
        child: Row(mainAxisSize: MainAxisSize.min, children: const [
          Icon(Icons.vpn_key, size: 18, color: honey),
          SizedBox(width: 4),
          Text('Ключ'),
          Icon(Icons.arrow_drop_down),
        ]),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'export', child: Text('Экспорт .beekey (для учеников)')),
          PopupMenuItem(value: 'import', child: Text('Импорт другого ключа')),
          PopupMenuItem(value: 'new', child: Text('Создать новый ключ')),
          PopupMenuItem(value: 'delete', child: Text('Удалить ключ')),
        ],
        onSelected: (v) {
          if (v == 'export') _exportKey();
          if (v == 'import') _importKey();
          if (v == 'new') _generateKey();
          if (v == 'delete') _deleteKey();
        },
      );

  // ---- toolbar ----
  Widget _toolbar() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: const Color(0xFF141518),
        child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(c.selectedCount > 0 ? 'Выбрано: ${c.selectedCount}' : 'Все · hammasi',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
          IconButton(tooltip: 'Выбрать все', onPressed: () => c.selectAll(true), icon: const Icon(Icons.select_all, size: 20)),
          IconButton(tooltip: 'Снять выбор', onPressed: () => c.selectAll(false), icon: const Icon(Icons.deselect, size: 20)),
          const _Sep(),
          _tb('🔒 Заблокировать', () => c.lock(true)),
          _tb('🔓 Разблокировать', () => c.lock(false)),
          _tb('💬 Сообщение', _messageDialog),
          const _Sep(),
          _tb('📺 Показ (окно)', () => c.startBroadcast(BroadcastMode.window)),
          _tb('📺 Показ + блок', () => c.startBroadcast(BroadcastMode.full)),
          if (c.broadcasting) _tb('⏹ Стоп показ', c.stopBroadcast, danger: true),
          const _Sep(),
          _tb('📁 Файл', _sendFile),
          _tb('⌨ Команда', _commandDialog),
          _tb('🌐 Сайт', _urlDialog),
          const _Sep(),
          PopupMenuButton<String>(
            child: _chip('⚡ Питание'),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'wake', child: Text('Включить (Wake-on-LAN)')),
              PopupMenuItem(value: 'reboot', child: Text('Перезагрузить')),
              PopupMenuItem(value: 'shutdown', child: Text('Выключить')),
              PopupMenuItem(value: 'logoff', child: Text('Выйти из сеанса')),
            ],
            onSelected: (v) {
              if (v == 'wake') c.wake();
              else c.power(v);
            },
          ),
          PopupMenuButton<String>(
            child: _chip('⋯'),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Переименовать класс')),
              PopupMenuItem(value: 'delete', child: Text('Удалить класс')),
            ],
            onSelected: (v) {
              if (v == 'rename') _renameRoom();
              if (v == 'delete') c.deleteRoom();
            },
          ),
        ]),
      );

  Widget _tb(String label, VoidCallback onTap, {bool danger = false}) => Material(
        color: danger ? const Color(0xFF3A1E1E) : const Color(0xFF1E2024),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Text(label, style: const TextStyle(fontSize: 13)),
          ),
        ),
      );

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
            color: const Color(0xFF1E2024), borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: const TextStyle(fontSize: 13)),
      );

  // ---- grid ----
  Widget _grid() {
    final pcs = c.roomPcs;
    final unassigned = c.unassignedPcs;
    return Column(children: [
      if (unassigned.isNotEmpty) _unassignedStrip(unassigned),
      Expanded(
        child: pcs.isEmpty
            ? _empty()
            : GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  childAspectRatio: 0.82,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: pcs.length,
                itemBuilder: (_, i) => _card(pcs[i]),
              ),
      ),
    ]);
  }

  Widget _empty() => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('⬢', style: TextStyle(fontSize: 48, color: honey)),
            const SizedBox(height: 10),
            const Text('В этом классе пока нет компьютеров',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              'Экспортируйте ключ (меню «Ключ»), импортируйте его на компьютерах учеников. '
              'Они появятся сверху — добавьте их в класс.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54),
            ),
          ]),
        ),
      );

  Widget _unassignedStrip(List<PcLive> list) => Container(
        width: double.infinity,
        color: const Color(0xFF1A1C20),
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('🆕 Новые компьютеры — добавьте в класс:',
              style: TextStyle(fontSize: 13, color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in list)
              ActionChip(
                avatar: Icon(Icons.computer, size: 16, color: p.online ? Colors.green : Colors.grey),
                label: Text('${p.info.name.isEmpty ? p.info.host : p.info.name}  ＋'),
                onPressed: () => c.assignToRoom(p.info.id, c.currentRoomId),
              ),
          ]),
        ]),
      );

  Widget _card(PcLive p) => GestureDetector(
        onDoubleTap: p.online ? () => _openLive(p) : null,
        onSecondaryTapUp: (d) => _pcMenu(p, d.globalPosition),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E2024),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.selected ? honey : const Color(0xFF2C2F36), width: 2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                  child: p.thumb != null
                      ? Image.memory(p.thumb!, fit: BoxFit.cover, gaplessPlayback: true)
                      : Container(color: const Color(0xFF0E0F11), child: const Icon(Icons.desktop_windows, color: Colors.white12, size: 40)),
                ),
                if (p.locked)
                  Container(color: const Color(0xAAE5484D), child: const Center(child: Text('🔒', style: TextStyle(fontSize: 28)))),
                Positioned(
                  top: 4, left: 4,
                  child: Checkbox(
                    value: p.selected,
                    onChanged: (_) => c.toggleSelect(p.info.id),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Row(children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.online ? const Color(0xFF2EA043) : Colors.grey)),
                const SizedBox(width: 6),
                Expanded(child: Text(p.info.name.isEmpty ? p.info.host : p.info.name,
                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          ]),
        ),
      );

  // ---- amallar ----
  Future<void> _openLive(PcLive p) async {
    c.openLive(p.info.id);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TeacherLivePage(controller: c, pc: p),
    ));
    c.closeLive();
  }

  void _pcMenu(PcLive p, Offset pos) async {
    final sel = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        if (p.online) const PopupMenuItem(value: 'live', child: Text('🖥 Экран и управление')),
        const PopupMenuItem(value: 'lock', child: Text('🔒 Заблокировать')),
        const PopupMenuItem(value: 'unlock', child: Text('🔓 Разблокировать')),
        const PopupMenuItem(value: 'msg', child: Text('💬 Сообщение')),
        const PopupMenuItem(value: 'file', child: Text('📁 Отправить файл')),
        const PopupMenuItem(value: 'wake', child: Text('⚡ Включить')),
        const PopupMenuItem(value: 'rename', child: Text('✏ Переименовать')),
        const PopupMenuItem(value: 'remove', child: Text('🗑 Убрать')),
      ],
    );
    switch (sel) {
      case 'live':
        if (p.online) _openLive(p);
        break;
      case 'lock':
        c.lock(true, only: p);
        break;
      case 'unlock':
        c.lock(false, only: p);
        break;
      case 'msg':
        final t = await _ask('Сообщение', 'Текст:');
        if (t != null && t.isNotEmpty) c.message(t, only: p);
        break;
      case 'file':
        _sendFile(only: p);
        break;
      case 'wake':
        c.wake(only: p);
        break;
      case 'rename':
        final n = await _ask('Переименовать', 'Новое имя:', p.info.name);
        if (n != null && n.isNotEmpty) c.rename(p.info.id, n);
        break;
      case 'remove':
        c.removePc(p.info.id);
        break;
    }
  }

  Future<void> _messageDialog() async {
    final t = await _ask('Сообщение всем выбранным', 'Текст:');
    if (t != null && t.isNotEmpty) c.message(t);
  }

  Future<void> _commandDialog() async {
    final t = await _ask('Команда (cmd)', 'Например: ipconfig');
    if (t != null && t.isNotEmpty) c.runCommand(t, false);
  }

  Future<void> _urlDialog() async {
    final t = await _ask('Открыть сайт', 'https://...');
    if (t != null && t.isNotEmpty) c.openUrl(t);
  }

  Future<void> _sendFile({PcLive? only}) async {
    final res = await FilePicker.platform.pickFiles();
    if (res?.files.single.path != null) {
      await c.sendFile(res!.files.single.path!, only: only);
    }
  }

  Future<void> _addRoom() async {
    final n = await _ask('Новый класс', 'Название:', 'Класс ${c.rooms.length + 1}');
    if (n != null && n.isNotEmpty) c.addRoom(n);
  }

  Future<void> _renameRoom() async {
    final n = await _ask('Класс', 'Новое название:', c.currentRoom.name);
    if (n != null && n.isNotEmpty) c.renameRoom(n);
  }

  // ---- kalit ----
  Future<void> _generateKey() async {
    final key = await BeeKey.generate();
    c.config.setKey(key);
    await c.config.save();
    await c.restartKey();
    setState(() {});
  }

  Future<void> _importKey() async {
    final res = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['beekey', 'json', 'txt']);
    if (res?.files.single.path == null) return;
    try {
      final text = await File(res!.files.single.path!).readAsString();
      c.config.setKey(BeeKey.import(text));
      await c.config.save();
      await c.restartKey();
      setState(() {});
    } catch (e) {
      _toast('Ошибка ключа: $e');
    }
  }

  Future<void> _exportKey() async {
    if (c.config.key == null) return;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Сохранить ключ',
      fileName: 'beeshell.beekey',
    );
    if (path == null) return;
    var p = path;
    if (!p.toLowerCase().endsWith('.beekey')) p = '$p.beekey';
    await File(p).writeAsString(c.config.key!.export(label: 'BeeShell'));
    _toast('Ключ сохранён: $p');
  }

  Future<void> _deleteKey() async {
    c.config.setKey(null);
    await c.config.save();
    await c.restartKey();
    setState(() {});
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<String?> _ask(String title, String hint, [String initial = '']) {
    final ctl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, ctl.text), child: const Text('OK')),
        ],
      ),
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 22, color: const Color(0xFF2C2F36), margin: const EdgeInsets.symmetric(horizontal: 4));
}
