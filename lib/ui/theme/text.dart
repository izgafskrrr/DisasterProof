import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'colors.dart';

/// ฟอนต์ตาม GDD หัวข้อ 5:
/// หัวข้อ = ฟอนต์พิกเซล (Press Start 2P), ไทย = Kanit, ตัวเลข = JetBrains Mono
///
/// Press Start 2P ไม่มีอักษรไทย จึงตั้ง Kanit เป็น fallback ให้หัวข้อภาษาไทย
abstract final class AppFonts {
  /// ปิดในเทสต์ (เทสต์ไม่มีเน็ตโหลดฟอนต์)
  static bool useGoogleFonts = true;

  static TextStyle _base(TextStyle Function(TextStyle) google, String family,
      TextStyle style) {
    if (!useGoogleFonts) return style.copyWith(fontFamily: family);
    return google(style);
  }

  static List<String> get _thaiFallback =>
      useGoogleFonts ? [GoogleFonts.kanit().fontFamily!] : const ['Kanit'];

  /// หัวข้อพิกเซล (ภาษาอังกฤษ/ตัวเลข) — ข้อความไทยตกไปใช้ Kanit
  static TextStyle pixel({
    double size = 14,
    Color color = DPColors.cream,
    double height = 1.3,
  }) =>
      _base(
        (s) => GoogleFonts.pressStart2p(textStyle: s),
        'PressStart2P',
        TextStyle(fontSize: size, color: color, height: height),
      ).copyWith(fontFamilyFallback: _thaiFallback);

  /// ข้อความไทย
  static TextStyle thai({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color color = DPColors.cream,
    double height = 1.4,
  }) =>
      _base(
        (s) => GoogleFonts.kanit(textStyle: s),
        'Kanit',
        TextStyle(
            fontSize: size, fontWeight: weight, color: color, height: height),
      );

  /// ตัวเลข
  static TextStyle mono({
    double size = 14,
    FontWeight weight = FontWeight.w700,
    Color color = DPColors.cream,
  }) =>
      _base(
        (s) => GoogleFonts.jetBrainsMono(textStyle: s),
        'JetBrainsMono',
        TextStyle(fontSize: size, fontWeight: weight, color: color),
      );
}
