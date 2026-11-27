import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/iso/iso_math.dart';
import '../../core/models/house.dart';
import '../theme/colors.dart';
import 'iso_draw.dart';
import 'sprites.dart';

/// วาดทะเล เกาะ (ไทล์สูงต่างกัน) และองค์ประกอบรอบบ้าน
class IslandArt {
  IslandArt(this.draw);
  final IsoDraw draw;
  IsoMath get iso => draw.iso;

  static const _outline = DPColors.ink;

  /// ทะเลพื้นหลังคืนพายุ + คลื่นพิกเซล (time = วินาที)
  void paintSea(Canvas canvas, Rect area, double time, {double rough = 0}) {
    canvas.drawRect(area, IsoDraw.fill(DPColors.seaDeep));
    // แถบคลื่น
    final rows = (area.height / 10).ceil();
    for (var i = 0; i < rows; i++) {
      final y = area.top + i * 10.0;
      final shift = (time * (8 + rough * 20) + i * 13) % 48;
      for (var x = area.left - 48 + shift; x < area.right; x += 48) {
        final w = 10 + (i % 3) * 4.0;
        canvas.drawRect(Rect.fromLTWH(x.floorToDouble(), y, w, 2),
            IsoDraw.fill(i.isEven ? DPColors.sea : DPColors.seaLight));
      }
    }
  }

  Color _topColor(int h, int x, int y, {bool cleared = false}) {
    if (cleared) return const Color(0xFF8A6A44);
    if (h <= 0) return const Color(0xFFD9C38E); // หาดทราย
    if (h >= 3) return DPColors.rock; // ยอดหิน
    return h == 1 ? DPColors.grass : DPColors.grassLight;
  }

  /// คลื่นกระทบรอบเกาะ
  void paintShore(Canvas canvas, double time) {
    final n = iso.gridSize.toDouble();
    final a = time * 2;
    final pts = [
      draw.p(-0.15, -0.15, -0.3),
      draw.p(n + 0.15, -0.15, -0.3),
      draw.p(n + 0.15, n + 0.15, -0.3),
      draw.p(-0.15, n + 0.15, -0.3),
    ];
    IsoDraw.polygon(canvas, pts, DPColors.seaLight.withValues(alpha: .55));
    // วงคลื่นซัดเข้าออกรอบเกาะ (ขยายแล้วจาง เป็นจังหวะ)
    final c = Offset.lerp(pts[0], pts[2], .5)!;
    for (var r = 0; r < 2; r++) {
      final k = ((time * .35) + r * .5) % 1;
      final grow = 1 + .04 + k * .06;
      final ring = [for (final p in pts) c + (p - c) * grow];
      final paint = IsoDraw.stroke(DPColors.foam.withValues(alpha: (1 - k) * .45), 2);
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(ring[i], ring[(i + 1) % 4], paint);
      }
    }
    // ฟองคลื่นวิ่งเลียบชายฝั่ง
    final foam = IsoDraw.stroke(DPColors.foam, 2);
    for (var i = 0; i < 4; i++) {
      final p0 = pts[i], p1 = pts[(i + 1) % 4];
      for (var k = 0; k < 6; k++) {
        final t = ((k / 6) + time * .03 + (math.sin(a + k) * .02)) % 1;
        final q = Offset.lerp(p0, p1, t)!;
        final len = 4 + (math.sin(a * 1.3 + k * 2) + 1) * 3;
        canvas.drawLine(q, q + Offset(len.roundToDouble(), 0), foam);
      }
    }
  }

  /// เมฆพิกเซลลอยผ่านช้า ๆ (พิกัดจอ) — ลมแรงเมฆเร็วและเข้มขึ้น
  void paintClouds(Canvas canvas, Size size, double time, {double wind = 0}) {
    const blocks = [
      [0, 1, 1, 1, 0, 0],
      [1, 1, 1, 1, 1, 0],
      [1, 1, 1, 1, 1, 1],
    ];
    final px = (size.width / 160).clamp(4.0, 8.0).floorToDouble();
    final color = Color.lerp(const Color(0xFF5C7590), const Color(0xFF3A4C60), wind)!
        .withValues(alpha: .55);
    final p = IsoDraw.fill(color);
    final span = size.width + 40 * px;
    for (var i = 0; i < 4; i++) {
      final speed = 6 + i * 3 + wind * 30;
      final x = ((i * 0.29 * span + time * speed) % span) - 20 * px;
      final y = size.height * (.04 + i * .07);
      final s = i.isEven ? 2.0 : 3.0;
      for (var r = 0; r < blocks.length; r++) {
        for (var c = 0; c < blocks[r].length; c++) {
          if (blocks[r][c] == 0) continue;
          canvas.drawRect(
              Rect.fromLTWH((x + c * px * s).floorToDouble(), (y + r * px * s).floorToDouble(),
                  px * s, px * s),
              p);
        }
      }
    }
  }

  /// ไทล์ 1 ช่อง (หน้าบน + ด้านข้างลงถึงระดับทะเล)
  void paintTile(Canvas canvas, int x, int y, int h,
      {bool cleared = false,
      bool flooded = false,
      bool burnt = false,
      bool highlight = false,
      bool hover = false,
      bool grid = true}) {
    final z = h.toDouble();
    final (a, c, b, e) = draw.rrect(x.toDouble(), y.toDouble(), x + 1.0, y + 1.0);
    final box = IsoBox(draw, a, c, b, e, -0.6, z);
    final side = h <= 0 ? const Color(0xFFB59A62) : DPColors.dirt;
    // ด้านข้าง
    IsoDraw.polygon(canvas, box.leftPoly, IsoDraw.shade(side, -0.02),
        outline: _outline);
    IsoDraw.polygon(canvas, box.rightPoly, IsoDraw.shade(side, -0.12),
        outline: _outline);
    // ชั้นหิน
    for (var k = 0; k < h; k++) {
      final zz = k + 0.0;
      IsoDraw.line(canvas, box.left.at(0, zz), box.left.at(1, zz),
          IsoDraw.shade(side, -0.2));
      IsoDraw.line(canvas, box.right.at(0, zz), box.right.at(1, zz),
          IsoDraw.shade(side, -0.25));
    }
    // หน้าบน (sprite ได้ถ้ามี)
    final top = box.top;
    final sprite = SpriteRegistry.instance['tiles/h$h'];
    var color = _topColor(h, x, y, cleared: cleared);
    if (burnt) color = const Color(0xFF3A2E2A);
    if (sprite != null && !cleared && !burnt) {
      final r = Rect.fromLTRB(top[3].dx, top[0].dy, top[1].dx, top[2].dy);
      SpriteRegistry.drawFit(canvas, sprite, r);
    } else {
      IsoDraw.polygon(canvas, top, color);
      // จุดหญ้า/หิน
      final cx = (top[0].dx + top[2].dx) / 2, cy = (top[1].dy + top[3].dy) / 2;
      for (var k = 0; k < 5; k++) {
        final rx = (hash2(x, y, k) - .5) * 36;
        final ry = (hash2(x, y, k + 9) - .5) * 14;
        if (rx.abs() / 32 + ry.abs() / 16 > .8) continue;
        canvas.drawRect(
            Rect.fromLTWH((cx + rx).floorToDouble(), (cy + ry).floorToDouble(),
                2, 2),
            IsoDraw.fill(IsoDraw.shade(color, k.isEven ? .07 : -.07)));
      }
      if (cleared) {
        for (var k = 1; k < 4; k++) {
          IsoDraw.line(canvas, Offset.lerp(top[3], top[0], k / 4)!,
              Offset.lerp(top[2], top[1], k / 4)!, const Color(0xFF6E5233));
        }
      }
    }
    if (grid) {
      canvas.drawPath(IsoDraw.poly(top),
          IsoDraw.stroke(IsoDraw.shade(color, -0.12)));
    }
    if (flooded) {
      IsoDraw.polygon(canvas, top, DPColors.seaLight.withValues(alpha: .6));
    }
    if (highlight || hover) {
      canvas.drawPath(IsoDraw.poly(top),
          IsoDraw.stroke(hover ? DPColors.gold : DPColors.teal, 2));
    }
  }

  /// องค์ประกอบรอบบ้าน
  void paintElement(Canvas canvas, PlacedElement el, int h, double time,
      {double wind = 0, bool burning = false, bool burnt = false}) {
    final z = h.toDouble();
    switch (el.type) {
      case ElementType.seawall:
        final (a, c, b, e) = draw.rrect(
            el.x + .08, el.y + .08, el.x + .92, el.y + .92);
        IsoBox(draw, a, c, b, e, z, z + .8)
            .paint(canvas, const Color(0xFF8C93A0));
        // ก้อนหิน
        final box = IsoBox(draw, a, c, b, e, z, z + .8);
        for (var k = 1; k < 3; k++) {
          IsoDraw.line(canvas, box.left.at(0, z + k * .27),
              box.left.at(box.left.length, z + k * .27), DPColors.rockDark);
          IsoDraw.line(canvas, box.right.at(0, z + k * .27),
              box.right.at(box.right.length, z + k * .27), DPColors.rockDark);
        }
      case ElementType.drain:
        final (a, c, b, e) = draw.rrect(
            el.x + .2, el.y + .2, el.x + .8, el.y + .8);
        final top = IsoBox(draw, a, c, b, e, z, z + .02).top;
        IsoDraw.polygon(canvas, top, const Color(0xFF1B2B3A),
            outline: DPColors.rock);
        for (var k = 1; k < 4; k++) {
          IsoDraw.line(canvas, Offset.lerp(top[0], top[1], k / 4)!,
              Offset.lerp(top[3], top[2], k / 4)!, DPColors.rock);
        }
      case ElementType.firebreak:
        // วาดเป็นพื้นเคลียร์แล้วในไทล์ (paintTile cleared) + หลักไม้
        final base = draw.p(el.x + .5, el.y + .5, z);
        canvas.drawRect(Rect.fromLTWH(base.dx - 1, base.dy - 10, 2, 10),
            IsoDraw.fill(const Color(0xFF6B4A2B)));
        canvas.drawRect(Rect.fromLTWH(base.dx - 1, base.dy - 12, 6, 4),
            IsoDraw.fill(DPColors.danger));
      case ElementType.windbreak:
        paintTree(canvas, el.x + .5, el.y + .5, z, time,
            wind: wind, burning: burning, burnt: burnt);
    }
  }

  void paintTree(Canvas canvas, double x, double y, double z, double time,
      {double wind = 0, bool burning = false, bool burnt = false}) {
    final base = draw.p(x, y, z);
    final sway = (math.sin(time * (2 + wind * 6)) * wind * 6).roundToDouble();
    // ลำต้น
    canvas.drawRect(Rect.fromLTWH(base.dx - 2, base.dy - 16, 4, 16),
        IsoDraw.fill(burnt ? const Color(0xFF2A2220) : const Color(0xFF5B3A22)));
    if (burnt) {
      canvas.drawRect(Rect.fromLTWH(base.dx - 6 + sway / 2, base.dy - 20, 3, 6),
          IsoDraw.fill(const Color(0xFF2A2220)));
      return;
    }
    // พุ่มใบเป็นชั้นพิกเซล
    final cx = base.dx + sway;
    final cols = [DPColors.grassDark, DPColors.grass, DPColors.grassLight];
    final layers = [
      (Rect.fromLTWH(cx - 12, base.dy - 26, 24, 10), 0),
      (Rect.fromLTWH(cx - 10, base.dy - 34, 20, 10), 1),
      (Rect.fromLTWH(cx - 6, base.dy - 40, 12, 7), 2),
    ];
    for (final (r, i) in layers) {
      canvas.drawRect(r.inflate(1), IsoDraw.fill(DPColors.ink));
      canvas.drawRect(r, IsoDraw.fill(burning ? DPColors.fire : cols[i]));
    }
  }
}
