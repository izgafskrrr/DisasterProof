import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/models/part_slot.dart';
import '../theme/colors.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'house_painter.dart';
import 'iso_draw.dart';
import 'scene_painter.dart';

/// อนุภาคในพิกัดโลก (เศษบ้าน ควัน ขี้เถ้า ตัวเลขความเสียหาย)
class Particle {
  Particle({
    required this.pos,
    required this.vel,
    required this.life,
    required this.color,
    this.size = 3,
    this.gravity = 0,
    this.text,
  }) : maxLife = life;

  Offset pos;
  Offset vel;
  double life;
  double maxLife;
  Color color;
  double size;
  double gravity;
  String? text;

  /// ใช้วัตถุเดิมซ้ำ (pool) แทนการสร้างใหม่ทุกครั้ง
  void reset(Offset pos, Offset vel, double life, Color color,
      {double size = 3, double gravity = 0, String? text}) {
    this.pos = pos;
    this.vel = vel;
    this.life = life;
    maxLife = life;
    this.color = color;
    this.size = size;
    this.gravity = gravity;
    this.text = text;
  }

  double get alpha => (life / maxLife).clamp(0.0, 1.0);

  void step(double dt) {
    vel = vel + Offset(0, gravity * dt);
    pos = pos + vel * dt;
    life -= dt;
  }
}

/// เอฟเฟกต์ภัยพิบัติแบบพิกเซล (GDD หัวข้อ 5)
class DisasterFx implements SceneFx {
  DisasterFx();

  Hazard hazard = Hazard.storm;

  /// ความแรงปัจจุบัน 0..1 และระดับ 1..3
  double intensity = 0;
  int severity = 1;
  double time = 0;

  /// ฟ้าแลบ (1 → 0)
  double flash = 0;
  Offset? boltTarget;
  final List<Particle> particles = [];
  final List<Particle> _pool = [];
  final _rng = math.Random(7);

  /// จำกัดจำนวนอนุภาคพร้อมกัน (กันเฟรมตก)
  static const maxParticles = 300;

  /// แรงกระแทก (จอสั่นชั่วครู่ตอนโดนหนัก / บ้านพัง) 0..1
  double kick = 0;

  /// แฟลชขาว 1 เฟรมตอนฟ้าแลบ
  bool _white = false;

  void _spawn(Offset pos, Offset vel, double life, Color color,
      {double size = 3, double gravity = 0, String? text}) {
    if (particles.length >= maxParticles) return;
    final p = _pool.isNotEmpty
        ? (_pool.removeLast()
          ..reset(pos, vel, life, color, size: size, gravity: gravity, text: text))
        : Particle(
            pos: pos, vel: vel, life: life, color: color, size: size, gravity: gravity, text: text);
    particles.add(p);
  }

  void bump(double amount) => kick = math.min(1, kick + amount);

  @override
  Offset get shake {
    if (Motion.reduced) return Offset.zero;
    final quake = hazard == Hazard.quake ? intensity * (2 + severity * 2.5) : 0.0;
    final amp = quake + kick * 8;
    if (amp <= 0) return Offset.zero;
    return Offset(
      (math.sin(time * 53) * amp).roundToDouble(),
      (math.cos(time * 41) * amp * .5).roundToDouble(),
    );
  }

  void update(double dt) {
    time += dt;
    flash = math.max(0, flash - dt * 3.5);
    kick = math.max(0, kick - dt * 2.5);
    for (final p in particles) {
      p.step(dt);
    }
    for (var i = particles.length - 1; i >= 0; i--) {
      if (particles[i].life <= 0) _pool.add(particles.removeAt(i));
    }
    // ควัน/ขี้เถ้าตอนไฟไหม้
    if (hazard == Hazard.fire && intensity > .2 && _rng.nextDouble() < intensity * .6) {
      final a = _rng.nextDouble() * math.pi * 2;
      _spawn(Offset(math.cos(a) * 200, 80 + math.sin(a) * 90),
          Offset(10 + _rng.nextDouble() * 15, -20 - _rng.nextDouble() * 20), 2.5, const Color(0xFF6A6460),
          size: 6);
    }
  }

  void lightning(Offset worldTarget) {
    flash = 1;
    _white = !Motion.reduced;
    boltTarget = worldTarget;
  }

  /// ฝุ่นพิกเซลตอนวางชิ้นส่วนลงพื้น
  void dust(Offset at, {int n = 10, Color color = const Color(0xFFD9C7A3)}) {
    for (var i = 0; i < n; i++) {
      final dir = i.isEven ? 1 : -1;
      _spawn(
        at + Offset((_rng.nextDouble() - .5) * 24, 0),
        Offset(dir * (30 + _rng.nextDouble() * 50), -10 - _rng.nextDouble() * 30),
        .45 + _rng.nextDouble() * .25,
        color,
        size: 3 + _rng.nextDouble() * 2,
        gravity: 90,
      );
    }
  }

  void debris(Offset at, Color color, {int n = 12}) {
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (_rng.nextDouble() - .5) * 2.4;
      final s = 60 + _rng.nextDouble() * 90;
      _spawn(at, Offset(math.cos(a) * s + (hazard == Hazard.storm ? 60 : 0), math.sin(a) * s), 1.4, color, size: 3 + _rng.nextDouble() * 3, gravity: 180);
    }
  }

  void damageNumber(Offset at, int value) {
    _spawn(at + Offset((_rng.nextDouble() - .5) * 20, 0), const Offset(0, -34), 1.1, DPColors.dangerText, text: '-$value');
  }

  @override
  void paintWorld(Canvas canvas, IsoDraw draw, SceneModel model) {
    // ไฟลามบนไทล์ตรงแนวไฟ
    final front = model.fireFront;
    if (front != null && front > 0) {
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          if (model.isFirebreak(x, y)) continue;
          final d = model.distToEdge(x, y) + .5;
          if (d > front || d < front - 1.2) continue;
          final h = model.heights[y][x].toDouble();
          final c = draw.p(x + .5, y + .5, h);
          _flame(canvas, c, 1 + intensity, x * 7 + y);
        }
      }
      final hv = model.house;
      if (hv != null && hv.burning > .05) {
        final hh = hv.house;
        for (var k = 0; k < 3; k++) {
          final c = draw.p(hh.x + .5 + k * (hh.w - 1) / 2, hh.y + hh.h - .1, hv.floorZ + .2);
          _flame(canvas, c, 1.2 * hv.burning + .5, 40 + k);
        }
      }
    }
    // สายฟ้า
    final bolt = boltTarget;
    if (flash > .4 && bolt != null) {
      final pts = <Offset>[bolt + const Offset(-30, -260)];
      var cur = pts.first;
      final rng = math.Random((time * 10).floor());
      while (cur.dy < bolt.dy) {
        cur = Offset(cur.dx + (rng.nextDouble() - .3) * 22, cur.dy + 26);
        pts.add(cur.dy > bolt.dy ? bolt : cur);
      }
      for (var i = 0; i < pts.length - 1; i++) {
        IsoDraw.line(canvas, pts[i], pts[i + 1], DPColors.lightning, 3);
      }
    }
    // อนุภาค
    for (final p in particles) {
      if (p.text != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: p.text,
            style: AppFonts.mono(size: 13, color: p.color.withValues(alpha: p.alpha))
                .copyWith(shadows: [const Shadow(color: DPColors.ink, offset: Offset(1, 1))]),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p.pos - Offset(tp.width / 2, tp.height / 2));
        continue;
      }
      canvas.drawRect(
        Rect.fromCenter(center: p.pos, width: p.size, height: p.size),
        IsoDraw.fill(p.color.withValues(alpha: p.alpha * (p.gravity == 0 ? .5 : 1))),
      );
    }
  }

  void _flame(Canvas canvas, Offset base, double scale, int seed) {
    final flick = math.sin(time * 12 + seed) * 2;
    final cols = [DPColors.danger, DPColors.fire, DPColors.gold];
    for (var i = 0; i < 3; i++) {
      final w = (12 - i * 3.5) * scale;
      final h = (18 - i * 4) * scale + flick;
      final path = Path()
        ..moveTo(base.dx - w / 2, base.dy)
        ..lineTo(base.dx + w / 2, base.dy)
        ..lineTo(base.dx + flick / 2, base.dy - h)
        ..close();
      canvas.drawPath(path, IsoDraw.fill(cols[i]));
    }
  }

  @override
  void paintScreen(Canvas canvas, Size size) {
    // ฝนเฉียง
    if (hazard == Hazard.storm || hazard == Hazard.flood) {
      final n = ((hazard == Hazard.storm ? 140 : 60) * (.3 + intensity)).round();
      final slant = hazard == Hazard.storm ? 10 + intensity * 14 : 4;
      final paint = IsoDraw.stroke(const Color(0xCCB9E3EE), 2);
      for (var i = 0; i < n; i++) {
        final x = (_hash(i, 1) * (size.width + 200) + time * 240 * (.5 + intensity)) %
                (size.width + 200) -
            100;
        final y = (_hash(i, 2) * size.height + time * 700) % (size.height + 40) - 20;
        canvas.drawLine(Offset(x, y), Offset(x - slant, y + 14), paint);
      }
    }
    // ท้องฟ้ามืดลงตามความแรง
    final dark = switch (hazard) {
      Hazard.storm => .25 * intensity,
      Hazard.flood => .15 * intensity,
      Hazard.fire => 0.0,
      Hazard.quake => .05 * intensity,
    };
    if (dark > 0) {
      canvas.drawRect(Offset.zero & size, IsoDraw.fill(DPColors.ink.withValues(alpha: dark)));
    }
    if (hazard == Hazard.fire && intensity > 0) {
      canvas.drawRect(Offset.zero & size,
          IsoDraw.fill(DPColors.fire.withValues(alpha: .10 * intensity)));
      // ขี้เถ้าปลิว
      for (var i = 0; i < 40 * intensity; i++) {
        final x = (_hash(i, 5) * size.width + time * 30) % size.width;
        final y = (_hash(i, 6) * size.height - time * 25) % size.height;
        canvas.drawRect(Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), 2, 2),
            IsoDraw.fill(i.isEven ? DPColors.gold : const Color(0xFF9A8F85)));
      }
    }
    // ฟ้าแลบ: จอกะพริบ
    if (Motion.reduced) return;
    if (_white) {
      // 1 เฟรมขาวเต็มจอ แล้วค่อยจางเป็นสีฟ้าแลบ
      _white = false;
      canvas.drawRect(Offset.zero & size, IsoDraw.fill(const Color(0xE6FFFFFF)));
    } else if (flash > 0) {
      canvas.drawRect(Offset.zero & size,
          IsoDraw.fill(DPColors.lightning.withValues(alpha: flash * .45)));
    }
  }

  static double _hash(int i, int salt) {
    final v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }
}

/// ตำแหน่งโลกโดยประมาณของแต่ละส่วนบ้าน (ไว้วางตัวเลขเด้ง/เศษปลิว/สายฟ้า)
Offset partAnchor(IsoDraw draw, HouseView v, PartSlot p) {
  final h = v.house;
  final cx = h.x + h.w / 2, cy = h.y + h.h / 2;
  return switch (p) {
    PartSlot.roof => draw.p(cx, cy, v.wallTop + HouseView.roofH * .6),
    PartSlot.wall => draw.p(cx, h.y + h.h.toDouble(), (v.floorZ + v.wallTop) / 2),
    PartSlot.window => draw.p(h.x + h.w.toDouble(), cy, v.floorZ + 1.2),
    PartSlot.door => draw.p(cx, h.y + h.h.toDouble(), v.floorZ + .7),
    _ => draw.p(cx, h.y + h.h.toDouble(), v.baseHeight + .3),
  };
}
