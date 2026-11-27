import 'package:material_ui/material_ui.dart';

import 'screens/start_screen.dart';
import 'theme/colors.dart';
import 'theme/text.dart';

class DisasterProofApp extends StatelessWidget {
  const DisasterProofApp({super.key});

  @override
  Widget build(BuildContext context) {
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
