// BeeShell — jonli ekran, masofadan boshqarish (sichqoncha/klaviatura), loglar.

import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import 'teacher_core.dart';

class TeacherLivePage extends StatefulWidget {
  final TeacherController controller;
  final PcLive pc;
  const TeacherLivePage({super.key, required this.controller, required this.pc});
  @override
  State<TeacherLivePage> createState() => _TeacherLivePageState();
}

class _TeacherLivePageState extends State<TeacherLivePage> {
  bool _control = false;
  double _aspect = 16 / 9;
  final _focus = FocusNode();

  TeacherController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.liveFrame.addListener(_onFrame);
  }

  void _onFrame() async {
    final b = c.liveFrame.value;
    if (b == null) return;
    try {
      final codec = await ui.instantiateImageCodec(b);
      final f = await codec.getNextFrame();
      final a = f.image.width / f.image.height;
      if ((a - _aspect).abs() > 0.001 && mounted) setState(() => _aspect = a);
    } catch (_) {}
  }

  @override
  void dispose() {
    c.liveFrame.removeListener(_onFrame);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.pc.info.name.isEmpty ? widget.pc.info.host : widget.pc.info.name} — экран'),
        actions: [
          Row(children: [
            const Text('Управление', style: TextStyle(fontSize: 13)),
            Switch(
              value: _control,
              onChanged: (v) {
                setState(() => _control = v);
                if (v) _focus.requestFocus();
              },
            ),
          ]),
          const SizedBox(width: 8),
          IconButton(onPressed: () => c.lock(true, only: widget.pc), icon: const Text('🔒')),
          IconButton(onPressed: () => c.lock(false, only: widget.pc), icon: const Text('🔓')),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(children: [
        Expanded(child: _screen()),
        _sidePanel(),
      ]),
    );
  }

  Widget _screen() {
    return Container(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: _aspect,
          child: KeyboardListener(
            focusNode: _focus,
            onKeyEvent: _onKey,
            child: LayoutBuilder(builder: (context, box) {
              return Listener(
                onPointerHover: _control ? (e) => _move(e.localPosition, box.biggest) : null,
                onPointerMove: _control ? (e) => _move(e.localPosition, box.biggest) : null,
                onPointerDown: _control ? (e) => _btn(e, box.biggest, true) : null,
                onPointerUp: _control ? (e) => _btn(e, box.biggest, false) : null,
                onPointerSignal: _control ? _wheel : null,
                child: MouseRegion(
                  cursor: _control ? SystemMouseCursors.precise : SystemMouseCursors.basic,
                  child: ValueListenableBuilder<dynamic>(
                    valueListenable: c.liveFrame,
                    builder: (context, val, _) => val == null
                        ? const Center(child: Text('Загрузка экрана…', style: TextStyle(color: Colors.white54)))
                        : Image.memory(val, gaplessPlayback: true, fit: BoxFit.fill, width: double.infinity, height: double.infinity),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  void _move(Offset p, Size s) {
    if (s.width <= 0 || s.height <= 0) return;
    c.sendInput({'k': 'move', 'x': (p.dx / s.width).clamp(0, 1), 'y': (p.dy / s.height).clamp(0, 1)});
  }

  void _btn(PointerEvent e, Size s, bool down) {
    if (s.width <= 0 || s.height <= 0) return;
    String b = 'left';
    final btn = e.buttons;
    if (down) {
      if (btn & kSecondaryMouseButton != 0) b = 'right';
      else if (btn & kMiddleMouseButton != 0) b = 'middle';
    }
    c.sendInput({
      'k': down ? 'down' : 'up',
      'b': b,
      'x': (e.localPosition.dx / s.width).clamp(0, 1),
      'y': (e.localPosition.dy / s.height).clamp(0, 1),
    });
  }

  void _wheel(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      c.sendInput({'k': 'wheel', 'd': -e.scrollDelta.dy.round()});
    }
  }

  void _onKey(KeyEvent e) {
    if (!_control) return;
    final down = e is KeyDownEvent || e is KeyRepeatEvent;
    if (e is KeyUpEvent || down) {
      final ch = e.character;
      final vk = _vk(e.logicalKey);
      if (vk != 0) {
        c.sendInput({'k': 'key', 'vk': vk, 'down': down});
      } else if (down && ch != null && ch.isNotEmpty && ch.codeUnitAt(0) >= 32) {
        c.sendInput({'k': 'text', 's': ch});
      }
    }
  }

  int _vk(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.backspace) return 0x08;
    if (k == LogicalKeyboardKey.tab) return 0x09;
    if (k == LogicalKeyboardKey.enter) return 0x0D;
    if (k == LogicalKeyboardKey.escape) return 0x1B;
    if (k == LogicalKeyboardKey.delete) return 0x2E;
    if (k == LogicalKeyboardKey.arrowLeft) return 0x25;
    if (k == LogicalKeyboardKey.arrowUp) return 0x26;
    if (k == LogicalKeyboardKey.arrowRight) return 0x27;
    if (k == LogicalKeyboardKey.arrowDown) return 0x28;
    if (k == LogicalKeyboardKey.home) return 0x24;
    if (k == LogicalKeyboardKey.end) return 0x23;
    if (k == LogicalKeyboardKey.pageUp) return 0x21;
    if (k == LogicalKeyboardKey.pageDown) return 0x22;
    if (k == LogicalKeyboardKey.controlLeft || k == LogicalKeyboardKey.controlRight) return 0x11;
    if (k == LogicalKeyboardKey.shiftLeft || k == LogicalKeyboardKey.shiftRight) return 0x10;
    if (k == LogicalKeyboardKey.altLeft || k == LogicalKeyboardKey.altRight) return 0x12;
    if (k == LogicalKeyboardKey.metaLeft || k == LogicalKeyboardKey.metaRight) return 0x5B;
    return 0;
  }

  Widget _sidePanel() => Container(
        width: 300,
        color: const Color(0xFF17181B),
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('⚡ Журнал · loglar', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Expanded(
            child: AnimatedBuilder(
              animation: c,
              builder: (_, __) => ListView(
                children: widget.pc.logs
                    .map((l) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(l, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                        ))
                    .toList(),
              ),
            ),
          ),
          const Divider(),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _sendCmd,
                icon: const Icon(Icons.terminal, size: 18),
                label: const Text('Команда'),
              ),
            ),
          ]),
        ]),
      );

  Future<void> _sendCmd() async {
    final ctl = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Команда на этом ПК'),
        content: TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(hintText: 'ipconfig')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, ctl.text), child: const Text('OK')),
        ],
      ),
    );
    if (t != null && t.isNotEmpty) c.runCommand(t, false, only: widget.pc);
  }
}
