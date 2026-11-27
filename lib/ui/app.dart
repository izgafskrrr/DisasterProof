import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/audio_manager.dart';
import '../state/progress_store.dart';
import 'screens/boot_screen.dart';
import 'theme/colors.dart';
import 'theme/tokens.dart';

class DisasterProofApp extends ConsumerWidget {
  const DisasterProofApp({super.key});

  /// ส่งค่าตั้งค่าจาก progress ไปที่ระบบเสียง/แอนิเมชัน
  static void applySettings(Progress p) {
    final a = AudioManager.instance;
    a.muted = !p.sound;
    a.musicVolume = p.musicVolume;
    a.sfxVolume = p.sfxVolume;
    Motion.reduced = p.reduceMotion;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(progressProvider, (prev, p) {
      if (prev == null ||
          prev.sound != p.sound ||
          prev.musicVolume != p.musicVolume ||
          prev.sfxVolume != p.sfxVolume ||
          prev.reduceMotion != p.reduceMotion) {
        applySettings(p);
      }
    });
    return MaterialApp(
      title: 'DisasterProof',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: DPColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: DPColors.gold,
          secondary: DPColors.teal,
          surface: DPColors.panel,
        ),
        textTheme: TextTheme(
          bodyMedium: AppText.body(),
          bodyLarge: AppText.body(),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: DPColors.panelHi,
          contentTextStyle: AppText.body(),
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(
              side: BorderSide(color: DPColors.cream, width: 2)),
        ),
        // tooltip แบบพิกเซล: แตะค้าง (มือถือ) / ชี้ค้าง (คอม)
        tooltipTheme: TooltipThemeData(
          waitDuration: const Duration(milliseconds: 400),
          padding: const EdgeInsets.symmetric(horizontal: Space.x1 + 2, vertical: Space.half + 2),
          textStyle: AppText.small(color: DPColors.ink, weight: FontWeight.w600),
          decoration: BoxDecoration(
            color: DPColors.cream,
            border: Border.all(color: DPColors.ink, width: 2),
            boxShadow: const [BoxShadow(color: DPColors.ink, offset: Offset(3, 3))],
          ),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: DPColors.gold,
          inactiveTrackColor: DPColors.panelLo,
          thumbColor: DPColors.cream,
          trackHeight: 8,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 10),
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: DPColors.panel,
          shape: RoundedRectangleBorder(side: BorderSide(color: DPColors.cream, width: 2)),
        ),
      ),
      home: const BootScreen(),
    );
  }
}
