import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/iso/iso_math.dart';

/// ตัวช่วยวาด Isometric แบบพิกเซล (ไม่ลบรอยหยัก)
class IsoDraw {
  IsoDraw(this.iso);
  final IsoMath iso;

  /// พิกัดกริดจริง → จอ
  Offset p(double x, double y, double z) {
    final s = iso.toScreen(x, y, z);
    return Offset(s.x, s.y);
  }

  /// พิกัดหลังหมุนแล้ว → จอ
  Offset r(double rx, double ry, double z) => Offset(
        (rx - ry) * iso.tileW / 2,
        (rx + ry) * iso.tileH / 2 - z * iso.heightStep,
      );

  /// สี่เหลี่ยมบนกริดจริง → กรอบในพิกัดหลังหมุน (rx0, ry0, rx1, ry1)
  (double, double, double, double) rrect(
      double x0, double y0, double x1, double y1) {
    final a = iso.rotate(x0, y0);
    final b = iso.rotate(x1, y1);
    return (
      math.min(a.$1, b.$1),
      math.min(a.$2, b.$2),
      math.max(a.$1, b.$1),
      math.max(a.$2, b.$2),
    );
  }

  static Paint fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = false;

  static Paint stroke(Color c, [double w = 1]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..isAntiAlias = false;

  static Path poly(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    return path..close();
  }

  static void polygon(Canvas c, List<Offset> pts, Color color,
      {Color? outline, double outlineW = 1}) {
    final path = poly(pts);
    c.drawPath(path, fill(color));
    if (outline != null) c.drawPath(path, stroke(outline, outlineW));
  }

  static void line(Canvas c, Offset a, Offset b, Color color, [double w = 1]) =>
      c.drawLine(a, b, stroke(color, w));

  static Color shade(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }
}

/// หน้าแนวตั้ง 1 ด้านของกล่อง (ในพิกัดหลังหมุน)
class IsoFace {
  IsoFace(this.d, this.rx, this.ry, this.drx, this.dry, this.length);
  final IsoDraw d;
  final double rx;
  final double ry;
  final double drx;
  final double dry;
  final double length;

  /// จุดบนหน้า: u = ระยะตามแนวหน้า (ช่อง), z = ความสูงสัมบูรณ์
  Offset at(double u, double z) => d.r(rx + drx * u, ry + dry * u, z);

  List<Offset> rect(double u0, double u1, double z0, double z1) =>
      [at(u0, z1), at(u1, z1), at(u1, z0), at(u0, z0)];
}

/// กล่องในพิกัดหลังหมุน: rx∈[a,b], ry∈[c,e], z∈[z0,z1]
class IsoBox {
  IsoBox(this.d, this.a, this.c, this.b, this.e, this.z0, this.z1);
  final IsoDraw d;
  final double a, c, b, e, z0, z1;

  List<Offset> get top => [
        d.r(a, c, z1),
        d.r(b, c, z1),
        d.r(b, e, z1),
        d.r(a, e, z1),
      ];

  /// หน้าด้านขวาบนจอ (rx = b)
  IsoFace get right => IsoFace(d, b, c, 0, 1, e - c);

  /// หน้าด้านซ้ายบนจอ (ry = e)
  IsoFace get left => IsoFace(d, a, e, 1, 0, b - a);

  List<Offset> get rightPoly => right.rect(0, right.length, z0, z1);
  List<Offset> get leftPoly => left.rect(0, left.length, z0, z1);

  void paint(Canvas canvas, Color color,
      {Color outline = const Color(0xFF070E17), bool drawTop = true}) {
    IsoDraw.polygon(canvas, leftPoly, IsoDraw.shade(color, -0.04),
        outline: outline);
    IsoDraw.polygon(canvas, rightPoly, IsoDraw.shade(color, -0.14),
        outline: outline);
    if (drawTop) {
      IsoDraw.polygon(canvas, top, IsoDraw.shade(color, 0.08),
          outline: outline);
    }
  }
}

/// สุ่มแบบคงที่จากพิกัด (ลายหญ้า ฯลฯ)
double hash2(int x, int y, [int salt = 0]) {
  var h = x * 374761393 + y * 668265263 + salt * 2147483647;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xFFFF) / 0xFFFF;
}
