import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/game_controller.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../../services/audio_manager.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'characters.dart';
import 'tutorial_steps.dart';
import 'tutorial_target.dart';

/// กล่องบทพูดเนื้อเรื่อง: พิมพ์ทีละตัวอักษร, ชี้ปุ่มที่ต้องกด, รอผู้เล่นทำตาม
class DialogueOverlay extends ConsumerStatefulWidget {
  const DialogueOverlay({super.key, required this.lines, required this.onDone});
  final List<DialogueLine> lines;
  final VoidCallback onDone;

  /// ปิดตัวพิมพ์ทีละตัวในเทสต์
  static bool instantText = false;

  @override
  ConsumerState<DialogueOverlay> createState() => _DialogueOverlayState();
}

class _DialogueOverlayState extends ConsumerState<DialogueOverlay> {
  int _i = 0;
  int _shown = 0;
  Timer? _timer;
  late final TutorialFocus _focus = ref.read(tutorialFocusProvider.notifier);
  bool _done = false;

  DialogueLine get _line => widget.lines[_i];

  @override
  void initState() {
    super.initState();
    AudioManager.instance.sfx(Sfx.panelOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startLine());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLine() {
    if (!mounted) return;
    _timer?.cancel();
    _focus.set(_line.focus);
    final len = _line.text.characters.length;
    if (DialogueOverlay.instantText) {
      setState(() => _shown = len);
      _checkWait();
      return;
    }
    setState(() => _shown = 0);
    _timer = Timer.periodic(const Duration(milliseconds: 28), (t) {
      if (!mounted) return t.cancel();
      setState(() => _shown = (_shown + 1).clamp(0, len));
      // เสียงพิมพ์ทุก 3 ตัว (ไม่ถี่เกินจนรำคาญ)
      if (_shown % 3 == 1) AudioManager.instance.sfx(Sfx.type);
      if (_shown >= len) {
        t.cancel();
        _checkWait();
      }
    });
  }

  bool get _typing => _shown < _line.text.characters.length;

  void _checkWait() {
    final s = ref.read(gameControllerProvider);
    if (_line.waits && s != null && _line.until!(s)) _next();
  }

  void _next() {
    if (_done) return;
    if (_i + 1 >= widget.lines.length) {
      _finish(keepFocus: true);
      return;
    }
    setState(() => _i++);
    _startLine();
  }

  void _finish({bool keepFocus = false}) {
    if (_done) return;
    _done = true;
    _timer?.cancel();
    // จบบทแล้วยังชี้ปุ่ม TEST ต่อ ให้รู้ว่าต้องกดอะไรต่อ
    _focus.set(keepFocus && widget.lines.last.focus == 'test' ? 'test' : null);
    widget.onDone();
  }

  void _tap() {
    if (_typing) {
      _timer?.cancel();
      setState(() => _shown = _line.text.characters.length);
      _checkWait();
      return;
    }
    if (!_line.waits) {
      AudioManager.instance.sfx(Sfx.click);
      _next();
    }
  }

  @override
  Widget build(BuildContext context) {
    // รอผู้เล่นทำตามคำสั่ง แล้วไปประโยคถัดไปเอง
    ref.listen(gameControllerProvider, (_, s) {
      if (s != null && _line.waits && !_typing && _line.until!(s)) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted && _line.waits && _line.until!(s)) _next();
        });
      }
    });
    final line = _line;
    final text = line.text.characters.take(_shown).toString();
    final waiting = line.waits && !_typing;
    final wide = MediaQuery.sizeOf(context).width >= 600;

    final box = GestureDetector(
      onTap: _tap,
      child: PixelPanel(
        tone: PanelTone.raised,
        borderColor: DPColors.ink,
        padding: const EdgeInsets.all(Space.x1 + 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Portrait(
              speaker: line.speaker,
              mood: line.mood,
              size: wide ? 72 : 56,
              talking: _typing),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Text('${line.speaker.name} · ${line.speaker.role}',
                      style: AppFonts.thai(
                          size: 13,
                          weight: FontWeight.w700,
                          color: line.speaker == Speaker.engineer
                              ? DPColors.gold
                              : DPColors.teal)),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'ข้ามบทพูด',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        AudioManager.instance.sfx(Sfx.back);
                        _finish();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.x1, vertical: Space.x1),
                        child: Text('ข้าม ▸▸', style: AppText.small()),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(text,
                    style: AppFonts.thai(size: wide ? 16 : 15, height: 1.45)),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: waiting
                      ? Text('👉 ${line.hint ?? 'ลองทำตามดูสิ'}',
                          style: AppFonts.thai(size: 12, color: DPColors.gold))
                      : _typing
                          ? const SizedBox(height: 16)
                          : Text('แตะเพื่อไปต่อ ▼',
                              style: AppText.small()),
                ),
              ],
            ),
          ),
        ]),
      ),
    );

    return Positioned.fill(
      child: Stack(children: [
        // ประโยคที่ไม่ต้องทำตาม: แตะตรงไหนก็ได้เพื่อไปต่อ และกันกดปุ่มอื่น
        if (!line.waits)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tap,
              child: ColoredBox(color: DPColors.ink.withValues(alpha: .25)),
            ),
          ),
        // จอกว้าง: วางกล่องเหนือฉากด้านล่าง ไม่บังแผงวัสดุด้านขวา
        Align(
          alignment: wide ? Alignment.bottomCenter : Alignment.topCenter,
          child: Padding(
            padding: wide
                ? EdgeInsets.fromLTRB(
                    10, 0, (MediaQuery.sizeOf(context).width >= 1100 ? 400 : 340) + 10, 14)
                : const EdgeInsets.fromLTRB(10, 62, 10, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: box,
            ),
          ),
        ),
      ]),
    );
  }
}
