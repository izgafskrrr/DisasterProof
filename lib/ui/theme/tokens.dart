import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'text.dart';

/// ระยะห่างยึดกริด 8px — ใช้ค่าเหล่านี้แทนตัวเลขลอย ๆ
abstract final class Space {
  static const half = 4.0;
  static const x1 = 8.0;
  static const x2 = 16.0;
  static const x3 = 24.0;
  static const x4 = 32.0;
  static const x6 = 48.0;

  /// ขนาดแตะขั้นต่ำ (Apple HIG / Material)
  static const tap = 48.0;

  /// เงาแข็งของกรอบพิกเซล
  static const shadow = 4.0;

  static const all1 = EdgeInsets.all(x1);
  static const all2 = EdgeInsets.all(x2);
  static const page = EdgeInsets.symmetric(horizontal: x2, vertical: x1);
}

/// ตัวอักษร 4 ระดับ (ไทย = Kanit) + ตัวเลข/พิกเซล
abstract final class AppText {
  /// หัวข้อใหญ่ เช่น คะแนน ชื่อหน้า Start
  static TextStyle display({Color color = DPColors.gold}) =>
      AppFonts.thai(size: 28, weight: FontWeight.w700, color: color, height: 1.35);

  /// หัวข้อหน้า/แผง
  static TextStyle title({Color color = DPColors.cream}) =>
      AppFonts.thai(size: 20, weight: FontWeight.w700, color: color, height: 1.4);

  /// เนื้อหา
  static TextStyle body({Color color = DPColors.cream, FontWeight weight = FontWeight.w400}) =>
      AppFonts.thai(size: 16, weight: weight, color: color, height: 1.5);

  /// ตัวเล็ก (ป้าย คำอธิบาย) — ไม่ต่ำกว่า 13 ให้อ่านได้บนมือถือ
  static TextStyle small({Color color = DPColors.textMuted, FontWeight weight = FontWeight.w400}) =>
      AppFonts.thai(size: 13, weight: weight, color: color, height: 1.5);

  /// ตัวเลข
  static TextStyle number({double size = 16, Color color = DPColors.cream}) =>
      AppFonts.mono(size: size, color: color);

  /// หัวข้อพิกเซลภาษาอังกฤษ (PLAY, TEST, START)
  static TextStyle pixel({double size = 14, Color color = DPColors.cream}) =>
      AppFonts.pixel(size: size, color: color);
}

/// เวลาและ curve ของแอนิเมชันทั้งเกม
abstract final class Motion {
  /// ผู้เล่นเลือก "ลดการเคลื่อนไหว" (ปิดจอสั่น แฟลช อนุภาคเยอะ)
  static bool reduced = false;

  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 300);
  static const slow = Duration(milliseconds: 500);
  static const page = Duration(milliseconds: 300);
  static const stagger = Duration(milliseconds: 60);

  static const enter = Curves.easeOutBack;
  static const exit = Curves.easeIn;
  static const move = Curves.easeOutCubic;
}
