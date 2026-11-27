import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../../state/game_controller.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/tokens.dart';
import '../widgets/pixel_route.dart';
import 'start_screen.dart';

/// หน้าโหลดพิกเซล (preload ข้อมูล ฟอนต์ เสียง) → เว็บ: "แตะเพื่อเริ่ม" → Start
class BootScreen extends ConsumerStatefulWidget {
  const BootScreen({super.key});

  @override
  ConsumerState<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends ConsumerState<BootScreen>
    with SingleTickerProviderStateMixin {
  double _progress = 0;
  bool _loaded = false;
  late final AnimationController _blink = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final started = DateTime.now();
    void step(double p) {
      if (mounted) setState(() => _progress = p);
    }

    await ref.read(gameDataProvider.future);
    step(.2);
    try {
      await GoogleFonts.pendingFonts([
        GoogleFonts.kanit(),
        GoogleFonts.pressStart2p(),
        GoogleFonts.jetBrainsMono(),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {}
    step(.4);
    await AudioManager.instance.preload(onProgress: (p) => step(.4 + p * .6));
    step(1);
    // ให้แถบโหลดเห็นทันตา ไม่กะพริบหาย
    final left = const Duration(milliseconds: 700) - DateTime.now().difference(started);
    if (left > Duration.zero) await Future<void>.delayed(left);
    if (!mounted) return;
    if (kIsWeb && !AudioManager.instance.unlocked) {
      setState(() => _loaded = true);
    } else {
      _go();
    }
  }

  void _go() {
    final a = AudioManager.instance;
    a.unlock();
    a.music(Music.menu);
    UiFeedback.tap();
    replacePixel(context, const StartScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DPColors.bg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _loaded ? _go : null,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: Space.all2,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Logo(size: 26),
                const SizedBox(height: Space.x4),
                if (!_loaded) ...[
                  SizedBox(
                    width: 220,
                    child: PixelBar(value: _progress, segments: 14, color: DPColors.gold),
                  ),
                  const SizedBox(height: Space.x1),
                  Text('กำลังโหลด… ${(_progress * 100).round()}%', style: AppText.small()),
                ] else
                  FadeTransition(
                    opacity: Tween(begin: .35, end: 1.0).animate(_blink),
                    child: Semantics(
                      button: true,
                      label: 'แตะเพื่อเริ่ม',
                      child: Text('▶ แตะเพื่อเริ่ม',
                          style: AppText.title(color: DPColors.gold)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
