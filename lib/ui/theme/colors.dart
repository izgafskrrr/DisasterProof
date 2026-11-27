import 'package:material_ui/material_ui.dart';

/// พาเลตต์หลักตาม GDD หัวข้อ 5 (+ สีเสริมที่ไล่จากพาเลตต์)
abstract final class DPColors {
  // ── พาเลตต์ GDD ──
  static const bg = Color(0xFF0F1B2A); // พื้นหลังคืนพายุ
  static const sea = Color(0xFF1E4E6E); // น้ำทะเล
  static const grass = Color(0xFF4F8A3C); // เขียวหญ้า
  static const gold = Color(0xFFF5B85A); // ส้มทองเน้น
  static const cream = Color(0xFFF3EFE4); // ครีมกระดาษ
  static const teal = Color(0xFF7FD1C1); // เขียวอมฟ้า

  // ── สีเสริม ──
  static const ink = Color(0xFF070E17); // ขอบเข้ม
  static const panel = Color(0xFF162638);
  static const panelHi = Color(0xFF22394F);
  static const panelLo = Color(0xFF0B1520);
  static const seaDeep = Color(0xFF12344C);
  static const seaLight = Color(0xFF2F6E92);
  static const foam = Color(0xFFB9E3EE);
  static const rock = Color(0xFF5B5F6B);
  static const rockDark = Color(0xFF3C3F49);
  static const dirt = Color(0xFF7A5A3A);
  static const grassDark = Color(0xFF3A6A2C);
  static const grassLight = Color(0xFF6FAE4E);
  static const goldDark = Color(0xFFC98A2E);
  /// ข้อความรอง (contrast ≥ 4.5:1 บน panel/panelHi)
  static const muted = Color(0xFF9FB2C4);
  static const textMuted = muted;

  /// สีแดงสำหรับตัวอักษร (danger เข้มเกินบนพื้นมืด)
  static const dangerText = Color(0xFFFF8A75);

  /// ปุ่มรอง: กรมท่า + ขอบครีม
  static const navy = Color(0xFF1D3350);
  static const navyHi = Color(0xFF28456A);
  static const disabled = Color(0xFF4A5563);
  static const dangerDeep = Color(0xFFB8362A);
  static const disabledText = Color(0xFFAEB8C2);
  static const ok = Color(0xFF6CC24A);
  static const warn = Color(0xFFF2C94C);
  static const danger = Color(0xFFE0533D);
  static const fire = Color(0xFFFF7A2F);
  static const lightning = Color(0xFFFFF6C8);
}
