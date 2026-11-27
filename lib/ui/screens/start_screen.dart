import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/game_controller.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import 'build_screen.dart';

/// หน้า Start (ชั่วคราว — ช่วง 2: PLAY เข้า Build ด่าน 1)
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void soon() => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กำลังสร้าง…')));
    Future<void> play() async {
      final data = await ref.read(gameDataProvider.future);
      ref.read(gameControllerProvider.notifier).start(data.storyLevels.first);
      if (!context.mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const BuildScreen()));
    }

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Logo(),
                  const SizedBox(height: 36),
                  PixelButton(label: 'PLAY', pixelFont: true, onPressed: play),
                  const SizedBox(height: 12),
                  PixelButton(
                      label: 'วัสดุ', color: DPColors.teal, onPressed: soon),
                  const SizedBox(height: 12),
                  PixelButton(
                      label: 'บ้านของฉัน',
                      color: DPColors.cream,
                      onPressed: soon),
                  const SizedBox(height: 12),
                  PixelButton(
                      label: 'ร้านค้า',
                      color: DPColors.grassLight,
                      onPressed: soon),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// โลโก้ DISASTER (ครีม) PROOF (ส้มทอง)
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) {
    final shadow = [
      const Shadow(color: DPColors.ink, offset: Offset(3, 3)),
      const Shadow(color: DPColors.ink, offset: Offset(-1, -1)),
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(children: [
        Text('DISASTER',
            style: AppFonts.pixel(size: size, color: DPColors.cream)
                .copyWith(shadows: shadow)),
        const SizedBox(height: 8),
        Text('PROOF',
            style: AppFonts.pixel(size: size * 1.35, color: DPColors.gold)
                .copyWith(shadows: shadow)),
      ]),
    );
  }
}
