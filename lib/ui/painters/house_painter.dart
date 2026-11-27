import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/models/house.dart';
import '../../core/models/material.dart';
import '../../core/models/part_slot.dart';
import '../theme/colors.dart';
import 'iso_draw.dart';
import 'sprites.dart';

/// สถานะภาพของแต่ละส่วน (ปกติ / เสียหาย / พัง)
enum PartState { normal, damaged, broken }

PartState partState(double hp) => hp >= 50
    ? PartState.normal
    : hp > 0
        ? PartState.damaged
        : PartState.broken;

/// ข้อมูลที่ใช้วาดบ้าน
class HouseView {
  const HouseView({
    required this.house,
    required this.mats,
    required this.baseHeight,
    required this.topHeight,
    this.hp = const {},
    this.collapsed = false,
    this.extras = const [],
    this.highlight,
    this.highlightOn = false,
    this.skin = 'default',
    this.wind = 0,
    this.burning = 0,
    this.wet = 0,
    this.lift = const {},
    this.hurt = const {},
  });

  final House house;

  /// วัสดุของแต่ละส่วน (null = ยังไม่เลือก)
  final Map<PartSlot, BuildMaterial> mats;
  final int baseHeight;
  final int topHeight;
  final Map<PartSlot, double> hp;
  final bool collapsed;
  final List<BuildMaterial> extras;
  final PartSlot? highlight;
  final bool highlightOn;
  final String skin;

  /// 0..1 แรงลม (หลังคาสั่น), ไฟลุก, น้ำเปียก
  final double wind;
  final double burning;
  final double wet;

  /// ยกชิ้นส่วนขึ้น (หน่วยความสูง) ตอนวางชิ้นใหม่ — ตกลงมาเข้าที่
  final Map<PartSlot, double> lift;

  /// 0..1 ชิ้นส่วนที่เพิ่งโดนความเสียหาย (กะพริบแดง)
  final Map<PartSlot, double> hurt;

  PartState state(PartSlot p) => partState(hp[p] ?? 100);

  double get raise => mats[PartSlot.foundation]?.raise ?? 0;

  /// ระดับพื้นบ้าน
  double get floorZ {
    final f = mats[PartSlot.foundation];
    if (f == null) return topHeight + 0.15;
    if (f.raise >= 1) return baseHeight + f.raise;
    return topHeight + 0.25 + f.raise;
  }

  static const wallH = 2.2;
  static const roofH = 1.6;
  double get wallTop => floorZ + wallH * house.floors;
}

/// สีหลักของวัสดุ
Color materialColor(String id) => switch (id) {
      'f_earth' => const Color(0xFFB08A5A),
      'f_wood_stilt' => const Color(0xFF8B5A2B),
      'f_concrete_stilt' => const Color(0xFFA7ADB5),
      'f_raft_isolator' => const Color(0xFF8E959E),
      'w_wood' => const Color(0xFFA9713F),
      'w_brick' => const Color(0xFFB8573A),
      'w_rc' => const Color(0xFFB9BEC4),
      'r_zinc' => const Color(0xFF9AA3AA),
      'r_tile' => const Color(0xFFC1502E),
      'r_metal_clip' => const Color(0xFF3E7C8C),
      'd_wood' => const Color(0xFF7A4A24),
      'd_steel' => const Color(0xFF5E6F82),
      'd_flood' => const Color(0xFF2F3B48),
      'g_plain' => DPColors.gold,
      'g_laminated' => const Color(0xFFF7C977),
      'g_shutter' => const Color(0xFF6D7884),
      _ => DPColors.muted,
    };

/// สีขอบตกแต่งตามสกิน
Color skinTrim(String skin) => switch (skin) {
      'pastel' => const Color(0xFFF2B5C8),
      'night' => const Color(0xFF7FD1C1),
      'thai' => const Color(0xFFF5B85A),
      'mono' => const Color(0xFFF3EFE4),
      _ => const Color(0xFF2A1E16),
    };

Color? skinWallTint(String skin) => switch (skin) {
      'pastel' => const Color(0xFFE9D8C8),
      'night' => const Color(0xFF3C4F66),
      'mono' => const Color(0xFFDADADA),
      _ => null,
    };

/// วาดบ้าน Isometric ตามวัสดุ/สถานะ
class HouseArt {
  HouseArt(this.draw);
  final IsoDraw draw;

  static const _ink = DPColors.ink;

  void paint(Canvas canvas, HouseView v, double time) {
    final h = v.house;
    final (a, c, b, e) = draw.rrect(
        h.x.toDouble(), h.y.toDouble(), (h.x + h.w).toDouble(), (h.y + h.h).toDouble());
    if (v.collapsed) {
      _rubble(canvas, v, a, c, b, e);
      return;
    }
    _glow = .82 + math.sin(time * 2.3) * .08 + math.sin(time * 7.1) * .05;
    _lifted(canvas, v, time, const [PartSlot.foundation],
        () => _foundation(canvas, v, a, c, b, e));
    _lifted(canvas, v, time, const [PartSlot.wall, PartSlot.door, PartSlot.window],
        () => _walls(canvas, v, a, c, b, e, time));
    _lifted(canvas, v, time, const [PartSlot.roof], () => _roof(canvas, v, a, c, b, e, time));
    _lifted(canvas, v, time, const [PartSlot.extra],
        () => _extras(canvas, v, a, c, b, e, time));
  }

  /// ความสว่างไฟหน้าต่าง (กะพริบเบา ๆ เหมือนตะเกียง)
  double _glow = 1;

  /// วาดกลุ่มชิ้นส่วนโดยยกขึ้นตาม lift และย้อมแดงกะพริบตาม hurt
  void _lifted(
      Canvas canvas, HouseView v, double time, List<PartSlot> parts, VoidCallback paint) {
    var z = 0.0, hurt = 0.0;
    for (final p in parts) {
      z = math.max(z, v.lift[p] ?? 0);
      hurt = math.max(hurt, v.hurt[p] ?? 0);
    }
    final blink = hurt > 0 && (time * 12).floor().isEven;
    if (z == 0 && !blink) {
      paint();
      return;
    }
    canvas.save();
    if (z != 0) canvas.translate(0, -z * draw.iso.heightStep);
    if (blink) {
      canvas.saveLayer(
          null,
          Paint()
            ..colorFilter = ColorFilter.mode(
                DPColors.danger.withValues(alpha: .35 + .4 * hurt.clamp(0.0, 1.0)),
                BlendMode.srcATop));
    }
    paint();
    if (blink) canvas.restore();
    canvas.restore();
  }

  // ── ฐานราก ──
  void _foundation(Canvas canvas, HouseView v, double a, double c, double b,
      double e) {
    final f = v.mats[PartSlot.foundation];
    final floor = v.floorZ;
    final st = v.state(PartSlot.foundation);
    final hl = v.highlight == PartSlot.foundation && v.highlightOn;
    if (f == null) {
      final box = IsoBox(draw, a, c, b, e, v.baseHeight.toDouble(), floor);
      canvas.drawPath(IsoDraw.poly(box.top), IsoDraw.stroke(DPColors.cream, 1));
      return;
    }
    final col = materialColor(f.id);
    final sprite = SpriteRegistry.instance['parts/${f.id}_${st.name}'];
    if (sprite != null) {
      final box = IsoBox(draw, a, c, b, e, v.baseHeight.toDouble(), floor);
      _drawSpriteOver(canvas, sprite, [...box.leftPoly, ...box.rightPoly, ...box.top]);
      return;
    }
    if (f.raise >= 1) {
      // เสาเข็ม (ใต้ถุน)
      final posts = <(double, double)>[];
      for (var i = 0.0; i <= (b - a) + 1e-6; i += 1) {
        for (var j = 0.0; j <= (e - c) + 1e-6; j += 1) {
          final onEdge = i == 0 || j == 0 || (i - (b - a)).abs() < 1e-6 || (j - (e - c)).abs() < 1e-6;
          if (onEdge) posts.add((a + i, c + j));
        }
      }
      posts.sort((p, q) => (p.$1 + p.$2).compareTo(q.$1 + q.$2));
      final w = f.id == 'f_wood_stilt' ? .12 : .16;
      for (final (px, py) in posts) {
        final x0 = (px - w).clamp(a, b - 2 * w), y0 = (py - w).clamp(c, e - 2 * w);
        final pc = st == PartState.broken ? IsoDraw.shade(col, -.25) : col;
        IsoBox(draw, x0, y0, x0 + 2 * w, y0 + 2 * w,
                v.baseHeight.toDouble() - .2, floor - .2)
            .paint(canvas, pc, drawTop: false);
      }
      // พื้นบ้าน
      final slab = IsoBox(draw, a, c, b, e, floor - .25, floor);
      slab.paint(canvas, IsoDraw.shade(col, f.id == 'f_wood_stilt' ? .05 : 0));
      if (hl) _outlineBox(canvas, IsoBox(draw, a, c, b, e, v.baseHeight.toDouble(), floor));
    } else {
      final box = IsoBox(draw, a, c, b, e, v.baseHeight.toDouble() - .1, floor);
      box.paint(canvas, col);
      if (f.id == 'f_raft_isolator') {
        // ลูกยางแยกแรงสั่น
        for (var k = 0; k < 3; k++) {
          final u = (k + .5) / 3;
          final l = box.left, r = box.right;
          final pz = v.topHeight + .05;
          IsoDraw.polygon(
              canvas, l.rect(u * l.length - .12, u * l.length + .12, pz, pz + .15),
              _ink);
          IsoDraw.polygon(
              canvas, r.rect(u * r.length - .12, u * r.length + .12, pz, pz + .15),
              _ink);
        }
      } else {
        // ลายดินบดอัด
        for (var k = 1; k < 3; k++) {
          final z = box.z0 + (box.z1 - box.z0) * k / 3;
          IsoDraw.line(canvas, box.left.at(0, z), box.left.at(box.left.length, z),
              IsoDraw.shade(col, -.15));
        }
      }
      if (st != PartState.normal) _cracks(canvas, box.left, box.z0, box.z1, 2, 11);
      if (hl) _outlineBox(canvas, box);
    }
  }

  // ── ผนัง ประตู หน้าต่าง ──
  void _walls(Canvas canvas, HouseView v, double a, double c, double b,
      double e, double time) {
    final w = v.mats[PartSlot.wall];
    final floor = v.floorZ;
    final top = v.wallTop;
    final st = v.state(PartSlot.wall);
    if (w == null) {
      // โครงร่างผนังที่ยังไม่เลือกวัสดุ
      final box = IsoBox(draw, a, c, b, e, floor, top);
      for (final poly in [box.leftPoly, box.rightPoly]) {
        canvas.drawPath(IsoDraw.poly(poly), IsoDraw.stroke(DPColors.cream.withValues(alpha: .5)));
      }
      _openings(canvas, v, box, floor);
      return;
    }
    var col = skinWallTint(v.skin) ?? materialColor(w.id);
    if (v.burning > 0) col = Color.lerp(col, const Color(0xFF3A2A22), v.burning * .6)!;
    final wallTop = st == PartState.broken ? floor + 0.9 : top;
    final box = IsoBox(draw, a, c, b, e, floor, wallTop);
    final sprite = SpriteRegistry.instance['parts/${w.id}_${st.name}'];
    if (sprite != null) {
      _drawSpriteOver(canvas, sprite, [...box.leftPoly, ...box.rightPoly]);
    } else {
      IsoDraw.polygon(canvas, box.leftPoly, IsoDraw.shade(col, -.02), outline: _ink);
      IsoDraw.polygon(canvas, box.rightPoly, IsoDraw.shade(col, -.14), outline: _ink);
      _wallTexture(canvas, w.id, box.left, floor, wallTop, col);
      _wallTexture(canvas, w.id, box.right, floor, wallTop, IsoDraw.shade(col, -.12));
      // ขอบตกแต่ง (สกิน)
      final trim = skinTrim(v.skin);
      for (var f = 1; f < v.house.floors; f++) {
        final z = floor + HouseView.wallH * f;
        if (z < wallTop) {
          IsoDraw.line(canvas, box.left.at(0, z), box.left.at(box.left.length, z), trim, 2);
          IsoDraw.line(canvas, box.right.at(0, z), box.right.at(box.right.length, z), trim, 2);
        }
      }
      IsoDraw.line(canvas, box.left.at(0, floor), box.left.at(box.left.length, floor), trim, 2);
      IsoDraw.line(canvas, box.right.at(0, floor), box.right.at(box.right.length, floor), trim, 2);
    }
    if (st == PartState.damaged) {
      _cracks(canvas, box.left, floor, wallTop, 3, 3);
      _cracks(canvas, box.right, floor, wallTop, 2, 7);
    }
    if (st == PartState.broken) {
      // ขอบผนังแตกเป็นฟันเลื่อย
      final teeth = <Offset>[];
      for (var k = 0; k <= 8; k++) {
        final u = box.left.length * k / 8;
        teeth.add(box.left.at(u, wallTop + (k.isEven ? .35 : 0)));
      }
      teeth.add(box.left.at(box.left.length, wallTop));
      teeth.add(box.left.at(0, wallTop));
      IsoDraw.polygon(canvas, teeth, IsoDraw.shade(col, -.02), outline: _ink);
    } else {
      _openings(canvas, v, box, floor);
    }
    if (v.wet > 0) {
      final wz = floor + v.wet * (wallTop - floor);
      IsoDraw.polygon(canvas, box.left.rect(0, box.left.length, floor, wz),
          const Color(0x553E6B8A));
      IsoDraw.polygon(canvas, box.right.rect(0, box.right.length, floor, wz),
          const Color(0x553E6B8A));
    }
    if (v.highlight == PartSlot.wall && v.highlightOn) _outlineBox(canvas, box, top: false);
  }

  void _wallTexture(Canvas canvas, String id, IsoFace f, double z0, double z1, Color col) {
    final dark = IsoDraw.shade(col, -.12);
    switch (id) {
      case 'w_wood':
        for (var z = z0 + .3; z < z1; z += .3) {
          IsoDraw.line(canvas, f.at(0, z), f.at(f.length, z), dark);
        }
      case 'w_brick':
        var row = 0;
        for (var z = z0 + .25; z < z1; z += .25) {
          IsoDraw.line(canvas, f.at(0, z), f.at(f.length, z), IsoDraw.shade(col, .1));
          final off = row.isEven ? 0.0 : .25;
          for (var u = off; u < f.length; u += .5) {
            IsoDraw.line(canvas, f.at(u, z - .25), f.at(u, z), dark);
          }
          row++;
        }
      case 'w_rc':
        for (var u = 1.0; u < f.length; u += 1) {
          IsoDraw.line(canvas, f.at(u, z0), f.at(u, z1), dark);
        }
        IsoDraw.line(canvas, f.at(0, (z0 + z1) / 2), f.at(f.length, (z0 + z1) / 2), dark);
    }
  }

  void _openings(Canvas canvas, HouseView v, IsoBox box, double floor) {
    final door = v.mats[PartSlot.door];
    final win = v.mats[PartSlot.window];
    final l = box.left, r = box.right;
    // ประตูกลางหน้าซ้าย
    final du = l.length / 2;
    final dPoly = l.rect(du - .28, du + .28, floor, floor + 1.45);
    final dst = v.state(PartSlot.door);
    if (door == null) {
      canvas.drawPath(IsoDraw.poly(dPoly), IsoDraw.stroke(DPColors.cream.withValues(alpha: .6)));
    } else if (dst == PartState.broken) {
      IsoDraw.polygon(canvas, dPoly, const Color(0xFF05080C), outline: _ink);
    } else {
      final col = materialColor(door.id);
      IsoDraw.polygon(canvas, dPoly, col, outline: _ink);
      if (door.id == 'd_flood') {
        canvas.drawPath(IsoDraw.poly(l.rect(du - .24, du + .24, floor + .05, floor + 1.4)),
            IsoDraw.stroke(DPColors.warn, 2));
      } else if (door.id == 'd_steel') {
        for (final z in [floor + .3, floor + 1.15]) {
          canvas.drawRect(Rect.fromCenter(center: l.at(du - .18, z), width: 2, height: 2),
              IsoDraw.fill(DPColors.cream));
        }
      } else {
        IsoDraw.line(canvas, l.at(du, floor), l.at(du, floor + 1.45), IsoDraw.shade(col, -.15));
      }
      canvas.drawRect(Rect.fromCenter(center: l.at(du + .17, floor + .7), width: 2, height: 2),
          IsoDraw.fill(DPColors.gold));
      if (dst == PartState.damaged) _cracks(canvas, l, floor, floor + 1.45, 1, 5, u0: du - .25, u1: du + .25);
    }
    if (v.highlight == PartSlot.door && v.highlightOn) {
      canvas.drawPath(IsoDraw.poly(dPoly), IsoDraw.stroke(DPColors.gold, 3));
    }
    // หน้าต่าง
    final wst = v.state(PartSlot.window);
    final rects = <List<Offset>>[];
    for (var f = 0; f < v.house.floors; f++) {
      final z0 = floor + HouseView.wallH * f + .85, z1 = z0 + .75;
      for (var k = 0; k < r.length.round(); k++) {
        final u = k + .5;
        rects.add(r.rect(u - .25, u + .25, z0, z1));
      }
      if (l.length >= 2) {
        rects.add(l.rect(.35, .75, z0, z1));
        rects.add(l.rect(l.length - .75, l.length - .35, z0, z1));
      }
      if (f == 1) rects.add(l.rect(du - .25, du + .25, z0, z1));
    }
    for (final poly in rects) {
      if (win == null) {
        canvas.drawPath(IsoDraw.poly(poly), IsoDraw.stroke(DPColors.cream.withValues(alpha: .6)));
        continue;
      }
      _window(canvas, win.id, poly, wst);
      if (v.highlight == PartSlot.window && v.highlightOn) {
        canvas.drawPath(IsoDraw.poly(poly), IsoDraw.stroke(DPColors.gold, 3));
      }
    }
  }

  void _window(Canvas canvas, String id, List<Offset> poly, PartState st) {
    if (st == PartState.broken) {
      IsoDraw.polygon(canvas, poly, const Color(0xFF05080C), outline: _ink);
      // เศษกระจก
      IsoDraw.polygon(canvas, [poly[0], Offset.lerp(poly[0], poly[1], .5)!, Offset.lerp(poly[0], poly[3], .4)!],
          DPColors.foam);
      return;
    }
    final base = id == 'g_laminated' ? const Color(0xFFF7C977) : DPColors.gold;
    final glow = Color.lerp(DPColors.goldDark, base, _glow)!;
    IsoDraw.polygon(canvas, poly, glow, outline: _ink);
    // กรอบกากบาท
    final midTop = Offset.lerp(poly[0], poly[1], .5)!, midBot = Offset.lerp(poly[3], poly[2], .5)!;
    final midL = Offset.lerp(poly[0], poly[3], .5)!, midR = Offset.lerp(poly[1], poly[2], .5)!;
    final frame = id == 'g_plain' ? const Color(0xFF7A5230) : const Color(0xFF3A4A5A);
    IsoDraw.line(canvas, midTop, midBot, frame, id == 'g_laminated' ? 2 : 1);
    IsoDraw.line(canvas, midL, midR, frame, id == 'g_laminated' ? 2 : 1);
    if (id == 'g_shutter') {
      // บานเกล็ดเปิดครึ่งบน
      for (var k = 0; k < 4; k++) {
        final t0 = k / 8;
        IsoDraw.polygon(canvas, [
          Offset.lerp(poly[0], poly[3], t0)!,
          Offset.lerp(poly[1], poly[2], t0)!,
          Offset.lerp(poly[1], poly[2], t0 + .09)!,
          Offset.lerp(poly[0], poly[3], t0 + .09)!,
        ], const Color(0xFF6D7884));
      }
    }
    if (st == PartState.damaged) {
      IsoDraw.line(canvas, poly[0], Offset.lerp(poly[2], poly[3], .5)!, DPColors.ink);
      IsoDraw.line(canvas, Offset.lerp(poly[0], poly[1], .7)!, Offset.lerp(poly[0], poly[3], .6)!, DPColors.ink);
    }
  }

  // ── หลังคา ──
  void _roof(Canvas canvas, HouseView v, double a, double c, double b, double e, double time) {
    final roof = v.mats[PartSlot.roof];
    if (roof == null) return;
    final st = v.state(PartSlot.roof);
    if (v.state(PartSlot.wall) == PartState.broken) {
      // ผนังพัง หลังคาหล่นลงมา
      if (st == PartState.broken) return;
    }
    final z = v.state(PartSlot.wall) == PartState.broken ? v.floorZ + 0.9 : v.wallTop;
    const o = .18;
    final ea = a - o, eb = b + o, ec = c - o, ee = e + o;
    final lenX = eb - ea, lenY = ee - ec;
    final apex = z + HouseView.roofH;
    // แรงลมทำให้หลังคาสั่น
    final lift = st == PartState.normal ? 0.0 : (math.sin(time * 18) * v.wind * .08);
    final col = materialColor(roof.id);
    if (st == PartState.broken) {
      // เหลือแต่โครง
      final beam = const Color(0xFF5B3A22);
      final cx = (ea + eb) / 2, cy = (ec + ee) / 2;
      for (final p in [(ea, ec), (eb, ec), (eb, ee), (ea, ee)]) {
        IsoDraw.line(canvas, draw.r(p.$1, p.$2, z), draw.r(cx, cy, apex - .4), beam, 2);
      }
      return;
    }
    List<Offset> q(List<(double, double, double)> pts) =>
        [for (final p in pts) draw.r(p.$1, p.$2, p.$3 + lift)];
    final List<List<Offset>> back, front;
    List<(List<Offset>, List<Offset>)> stripes = [];
    if (lenX >= lenY) {
      final r0 = ea + lenY / 2, r1 = eb - lenY / 2, cy = (ec + ee) / 2;
      back = [
        q([(ea, ec, z), (eb, ec, z), (r1, cy, apex), (r0, cy, apex)]),
        q([(ea, ec, z), (ea, ee, z), (r0, cy, apex)]),
      ];
      front = [
        q([(ea, ee, z), (eb, ee, z), (r1, cy, apex), (r0, cy, apex)]),
        q([(eb, ec, z), (eb, ee, z), (r1, cy, apex)]),
      ];
      // ลายตามแนวลาดของหน้าหน้า
      for (var k = 1; k < 10; k++) {
        final t = k / 10;
        final ex = ea + lenX * t;
        final rx = (r0 + (r1 - r0) * t);
        stripes.add((q([(ex, ee, z)]), q([(rx, cy, apex)])));
      }
    } else {
      final r0 = ec + lenX / 2, r1 = ee - lenX / 2, cx = (ea + eb) / 2;
      back = [
        q([(ea, ec, z), (ea, ee, z), (cx, r1, apex), (cx, r0, apex)]),
        q([(ea, ec, z), (eb, ec, z), (cx, r0, apex)]),
      ];
      front = [
        q([(eb, ec, z), (eb, ee, z), (cx, r1, apex), (cx, r0, apex)]),
        q([(ea, ee, z), (eb, ee, z), (cx, r1, apex)]),
      ];
      for (var k = 1; k < 10; k++) {
        final t = k / 10;
        final ey = ec + lenY * t;
        final ry = (r0 + (r1 - r0) * t);
        stripes.add((q([(eb, ey, z)]), q([(cx, ry, apex)])));
      }
    }
    final sprite = SpriteRegistry.instance['parts/${roof.id}_${st.name}'];
    if (sprite != null) {
      _drawSpriteOver(canvas, sprite, [...front[0], ...front[1], ...back[0]]);
    } else {
      for (final f in back) {
        IsoDraw.polygon(canvas, f, IsoDraw.shade(col, -.2), outline: _ink);
      }
      IsoDraw.polygon(canvas, front[0], IsoDraw.shade(col, 0), outline: _ink);
      IsoDraw.polygon(canvas, front[1], IsoDraw.shade(col, -.12), outline: _ink);
      final line = switch (roof.id) {
        'r_tile' => IsoDraw.shade(col, -.15),
        'r_metal_clip' => IsoDraw.shade(col, .12),
        _ => IsoDraw.shade(col, .1),
      };
      if (roof.id == 'r_tile') {
        // แถวกระเบื้องขนานชายคา
        final f0 = front[0];
        for (var k = 1; k < 5; k++) {
          final t = k / 5;
          IsoDraw.line(canvas, Offset.lerp(f0[0], f0[3], t)!, Offset.lerp(f0[1], f0[2], t)!, line);
        }
      } else {
        for (final (p0, p1) in stripes) {
          IsoDraw.line(canvas, p0.first, Offset.lerp(p0.first, p1.first, .92)!, line);
        }
      }
      if (roof.id == 'r_metal_clip') {
        // คลิปยึดพายุ
        final f0 = front[0];
        for (var k = 1; k < 5; k++) {
          final p = Offset.lerp(f0[0], f0[1], k / 5)!;
          canvas.drawRect(Rect.fromCenter(center: p + const Offset(0, -2), width: 3, height: 3),
              IsoDraw.fill(DPColors.cream));
        }
      }
    }
    if (st == PartState.damaged) {
      // กระเบื้องหาย/รู
      final f0 = front[0];
      for (var k = 0; k < 4; k++) {
        final p = Offset.lerp(Offset.lerp(f0[0], f0[1], .2 + k * .18)!, f0[2], .35 + (k % 2) * .2)!;
        canvas.drawRect(Rect.fromCenter(center: p, width: 7, height: 4), IsoDraw.fill(const Color(0xFF05080C)));
      }
    }
    if (v.highlight == PartSlot.roof && v.highlightOn) {
      for (final f in front) {
        canvas.drawPath(IsoDraw.poly(f), IsoDraw.stroke(DPColors.gold, 3));
      }
    }
  }

  // ── อุปกรณ์เสริม ──
  void _extras(Canvas canvas, HouseView v, double a, double c, double b, double e, double time) {
    if (v.extras.isEmpty) return;
    final top = (v.state(PartSlot.wall) == PartState.broken ? v.floorZ + 0.9 : v.wallTop) +
        HouseView.roofH;
    final cx = (a + b) / 2, cy = (c + e) / 2;
    for (final m in v.extras) {
      switch (m.effect) {
        case ExtraEffect.lightningRod:
          final p0 = draw.r(cx, cy, top - .1), p1 = draw.r(cx, cy, top + 1.3);
          IsoDraw.line(canvas, p0, p1, const Color(0xFFB0B8C0), 2);
          canvas.drawRect(Rect.fromCenter(center: p1, width: 4, height: 4), IsoDraw.fill(DPColors.gold));
        case ExtraEffect.solar:
          final z = v.wallTop + .5;
          final panel = [
            draw.r(b - .1, c + .4, z + .6),
            draw.r(b - .1, e - .4, z + .6),
            draw.r(b + .1, e - .4, z),
            draw.r(b + .1, c + .4, z),
          ];
          IsoDraw.polygon(canvas, panel, const Color(0xFF1B3B78), outline: _ink);
          IsoDraw.line(canvas, Offset.lerp(panel[0], panel[3], .5)!, Offset.lerp(panel[1], panel[2], .5)!,
              const Color(0xFF6E9BE0));
        case ExtraEffect.sprinkler:
          for (final p in [(a, e), (b, e), (b, c)]) {
            final pt = draw.r(p.$1, p.$2, v.wallTop + .1);
            canvas.drawRect(Rect.fromCenter(center: pt, width: 4, height: 4), IsoDraw.fill(DPColors.teal));
          }
        case ExtraEffect.pump:
          final px = b + .25;
          IsoBox(draw, px, e - .7, px + .45, e - .25, v.baseHeight.toDouble(), v.baseHeight + .55)
              .paint(canvas, const Color(0xFF3E7C8C));
        case ExtraEffect.none:
          break;
      }
    }
  }

  void _rubble(Canvas canvas, HouseView v, double a, double c, double b, double e) {
    final z = v.baseHeight.toDouble();
    final cols = [
      for (final p in [PartSlot.wall, PartSlot.roof, PartSlot.foundation, PartSlot.door])
        v.mats[p] == null ? DPColors.muted : materialColor(v.mats[p]!.id),
    ];
    var k = 0;
    for (var i = a; i < b - .1; i += .5) {
      for (var j = c; j < e - .1; j += .5) {
        final hgt = .2 + hash2(i.round() * 7 + k, j.round() * 3, 5) * .7;
        IsoBox(draw, i + .05, j + .05, i + .45, j + .45, z, z + hgt)
            .paint(canvas, cols[k % cols.length]);
        k++;
      }
    }
  }

  void _cracks(Canvas canvas, IsoFace f, double z0, double z1, int n, int seed,
      {double? u0, double? u1}) {
    final from = u0 ?? 0, to = u1 ?? f.length;
    for (var k = 0; k < n; k++) {
      var u = from + (to - from) * hash2(seed, k, 1);
      var z = z1 - (z1 - z0) * .1;
      final pts = <Offset>[f.at(u, z)];
      for (var s = 0; s < 4; s++) {
        u += (hash2(seed, k, s + 3) - .5) * .4;
        z -= (z1 - z0) * .15;
        pts.add(f.at(u.clamp(from, to), z));
      }
      for (var s = 0; s < pts.length - 1; s++) {
        IsoDraw.line(canvas, pts[s], pts[s + 1], _ink, 2);
      }
    }
  }

  void _outlineBox(Canvas canvas, IsoBox box, {bool top = true}) {
    final s = IsoDraw.stroke(DPColors.gold, 3);
    canvas.drawPath(IsoDraw.poly(box.leftPoly), s);
    canvas.drawPath(IsoDraw.poly(box.rightPoly), s);
    if (top) canvas.drawPath(IsoDraw.poly(box.top), s);
  }

  void _drawSpriteOver(Canvas canvas, dynamic img, List<Offset> pts) {
    var minX = pts.first.dx, maxX = minX, minY = pts.first.dy, maxY = minY;
    for (final p in pts) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    SpriteRegistry.drawFit(canvas, img, Rect.fromLTRB(minX, minY, maxX, maxY));
  }
}
