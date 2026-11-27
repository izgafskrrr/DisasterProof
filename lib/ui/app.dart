import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/sound_service.dart';
import '../state/progress_store.dart';

import 'screens/start_screen.dart';
import 'theme/colors.dart';
import 'theme/text.dart';

class DisasterProofApp extends ConsumerWidget {
  const DisasterProofApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ปุ่มปิดเสียงบันทึกใน progress แล้วส่งต่อให้ระบบเสียง
    ref.listen(progressProvider.select((p) => p.sound),
        (_, v) => SoundService.instance.enabled = v);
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
          bodyMedium: AppFonts.thai(),
          bodyLarge: AppFonts.thai(size: 17),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: DPColors.panelHi,
          contentTextStyle: AppFonts.thai(),
        ),
      ),
      home: const StartScreen(),
    );
  }
}
