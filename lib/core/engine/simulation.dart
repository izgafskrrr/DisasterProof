import 'dart:math' as math;

import '../models/game_data.dart';
import '../models/house.dart';
import '../models/level.dart';
import '../models/part_slot.dart';
import 'damage_rules.dart';

enum SimEventType {
  damaged, // HP ต่ำกว่า 50 ครั้งแรก
  destroyed, // HP เหลือ 0
  windowBroken,
  roofTorn,
  wallCrack,
  lightning,
  lightningBlocked,
  waterIn,
  fireReached,
  collapse,
  hazardStart,
}

class SimEvent {
  const SimEvent(this.type, {this.part, this.hazard});
  final SimEventType type;
  final PartSlot? part;
  final Hazard? hazard;

  @override
  String toString() => '${type.name}${part != null ? '(${part!.name})' : ''}';
}

/// 1 เฟรมของการจำลอง (ทุก 0.5 วินาที) — UI เล่นซ้ำเป็นแอนิเมชัน
class SimFrame {
  const SimFrame({
    required this.t,
    required this.hp,
    required this.integrity,
    required this.collapsed,
    required this.hazard,
    required this.severity,
    required this.u,
    required this.intensity,
    required this.waterLevel,
    required this.fireFront,
    required this.damage,
    required this.events,
  });

  /// เวลา (วินาที) 0..30
  final double t;
  final Map<PartSlot, double> hp;
  final double integrity;
  final bool collapsed;
  final Hazard hazard;
  final Severity severity;

  /// ความคืบหน้าในช่วงภัยปัจจุบัน 0..1
  final double u;

  /// ความแรงสัมพัทธ์ 0..1 (สำหรับแอนิเมชัน)
  final double intensity;
  final double waterLevel;
  final double fireFront;

  /// ความเสียหายใน tick นี้ของแต่ละส่วน
  final Map<PartSlot, double> damage;
  final List<SimEvent> events;
}

class SimResult {
  SimResult({
    required this.frames,
    required this.steps,
    required this.flags,
  });

  final List<SimFrame> frames;
  final List<HazardStep> steps;

  /// เงื่อนไขที่เกิดระหว่างจำลอง (ใช้กับ advisor) เช่น windowBroken
  final Set<String> flags;

  SimFrame get last => frames.last;
  Map<PartSlot, double> get finalHp => last.hp;
  double get integrity => last.integrity;
  bool get collapsed => last.collapsed;
}

/// เอนจินจำลอง (GDD 3.4): 30 วินาที, tick ละ 0.5 วินาที, seed คงที่
class Simulation {
  Simulation(this.data);
  final GameData data;

  static const duration = 30.0;
  static const tick = 0.5;
  static int get tickCount => (duration / tick).round();

  /// น้ำหนัก House Integrity
  static const integrityWeights = {
    PartSlot.foundation: .30,
    PartSlot.wall: .25,
    PartSlot.roof: .25,
    PartSlot.door: .10,
    PartSlot.window: .10,
  };

  static double integrityOf(Map<PartSlot, double> hp) {
    if ((hp[PartSlot.foundation] ?? 0) <= 0) return 0;
    var s = 0.0;
    integrityWeights.forEach((p, w) => s += w * (hp[p] ?? 0));
    return s;
  }

  SimResult run(Design design, List<HazardStep> steps, int seed) {
    assert(design.house.complete, 'บ้านต้องเลือกวัสดุครบ 5 ส่วน');
    assert(steps.isNotEmpty);
    final c = BuildContextData(data, design);
    final rng = math.Random(seed);
    final hp = {for (final p in PartSlot.structural) p: 100.0};
    final flags = <String>{};
    final frames = <SimFrame>[];
    final n = steps.length;
    final ticksPer = tickCount ~/ n;
    // ภัยหลายชนิด: แต่ละช่วงสั้นลง จึงคูณความแรงเพิ่ม (n^0.6)
    final comboScale = math.pow(n, 0.6).toDouble();
    var collapsed = false;
    var windowBreached = false;
    final damagedOnce = <PartSlot>{};

    frames.add(SimFrame(
      t: 0,
      hp: Map.of(hp),
      integrity: integrityOf(hp),
      collapsed: false,
      hazard: steps.first.hazard,
      severity: steps.first.severity,
      u: 0,
      intensity: 0,
      waterLevel: 0,
      fireFront: 0,
      damage: const {},
      events: [SimEvent(SimEventType.hazardStart, hazard: steps.first.hazard)],
    ));

    for (var i = 1; i <= tickCount; i++) {
      final si = math.min(n - 1, (i - 1) ~/ ticksPer);
      final step = steps[si];
      final def = data.disaster(step.hazard);
      final local = (i - 1) - si * ticksPer;
      final len = si == n - 1 ? tickCount - si * ticksPer : ticksPer;
      final u = (local + 1) / len;
      final sev = step.severity;
      final intensity = def.intensity(u, sev) * comboScale;
      final events = <SimEvent>[];
      if (local == 0 && si > 0) {
        events.add(SimEvent(SimEventType.hazardStart, hazard: step.hazard));
        windowBreached = false;
      }
      final dmg = <PartSlot, double>{};
      var water = 0.0;
      var front = 0.0;

      if (!collapsed) {
        // ค่าสุ่มคงที่ต่อ tick (สุ่มก่อนเสมอ ลำดับเลขสุ่มจึงไม่ขึ้นกับผลข้างล่าง)
        final jitter = 0.9 + 0.2 * rng.nextDouble();
        final pulse = 0.6 + 0.8 * rng.nextDouble();
        final strike = rng.nextDouble();

        if (step.hazard == Hazard.flood) {
          water = DamageRules.waterLevel(def, sev, u, c);
        }
        if (step.hazard == Hazard.fire) {
          front = DamageRules.fireFront(def, sev, u);
        }

        for (final p in PartSlot.structural) {
          final m = c.mat(p)!;
          final double exposure;
          var modifier = 1.0;
          switch (step.hazard) {
            case Hazard.storm:
              exposure = DamageRules.stormExposure(def, sev, p, c);
              modifier =
                  DamageRules.stormModifier(p, windowBreached: windowBreached);
            case Hazard.flood:
              exposure = DamageRules.floodExposure(p, water, c);
            case Hazard.quake:
              exposure = def.exposure[p] ?? 0;
              modifier = DamageRules.quakeModifier(p, c) * pulse;
            case Hazard.fire:
              exposure = DamageRules.fireExposure(def, sev, p, u, c);
              modifier = DamageRules.fireModifier(c);
          }
          final d = DamageRules.damage(
                intensity: intensity,
                exposure: exposure,
                resistance: m.resist(step.hazard),
                modifier: modifier,
              ) *
              jitter;
          if (d > 0) dmg[p] = d;
        }

        // ฟ้าผ่าสุ่ม
        if (step.hazard == Hazard.storm &&
            strike < def.param('lightningChance', sev) * def.shape(u)) {
          if (c.hasRod) {
            events.add(const SimEvent(SimEventType.lightningBlocked,
                part: PartSlot.roof));
          } else {
            final roof = c.mat(PartSlot.roof)!;
            dmg[PartSlot.roof] = (dmg[PartSlot.roof] ?? 0) +
                def.param('lightningDamage', sev, 12) * (1 - roof.fire / 200);
            events.add(
                const SimEvent(SimEventType.lightning, part: PartSlot.roof));
            flags.add('lightningHit');
          }
        }

        if (step.hazard == Hazard.flood &&
            water > c.design.baseHeight + c.raise &&
            !flags.contains('waterIn')) {
          flags.add('waterIn');
          events.add(const SimEvent(SimEventType.waterIn));
        }
        if (step.hazard == Hazard.fire &&
            DamageRules.fireApproach(def, sev, u, c) > 0 &&
            !flags.contains('fireReached$si')) {
          flags.add('fireReached$si');
          events.add(const SimEvent(SimEventType.fireReached));
        }

        // ลด HP + เหตุการณ์
        dmg.forEach((p, d) {
          final before = hp[p]!;
          final after = math.max(0.0, before - d);
          hp[p] = after;
          if (before >= 50 && after < 50 && damagedOnce.add(p)) {
            events.add(SimEvent(
                p == PartSlot.wall && step.hazard == Hazard.quake
                    ? SimEventType.wallCrack
                    : SimEventType.damaged,
                part: p));
          }
          if (before > 0 && after <= 0) {
            events.add(SimEvent(SimEventType.destroyed, part: p));
            if (p == PartSlot.window) {
              events.add(const SimEvent(SimEventType.windowBroken,
                  part: PartSlot.window));
              if (step.hazard == Hazard.storm) {
                windowBreached = true;
                flags.add('windowBroken');
              }
            }
            if (p == PartSlot.roof) {
              events.add(
                  const SimEvent(SimEventType.roofTorn, part: PartSlot.roof));
            }
          }
        });

        if (hp[PartSlot.foundation]! <= 0) {
          collapsed = true;
          flags.add('collapsed');
          flags.add('collapsed${_cap(step.hazard.name)}');
          for (final p in PartSlot.structural) {
            hp[p] = 0;
          }
          events.add(const SimEvent(SimEventType.collapse));
        }
      }

      frames.add(SimFrame(
        t: i * tick,
        hp: Map.of(hp),
        integrity: integrityOf(hp),
        collapsed: collapsed,
        hazard: step.hazard,
        severity: sev,
        u: u,
        intensity: def.shape(u),
        waterLevel: water,
        fireFront: front,
        damage: dmg,
        events: events,
      ));
    }

    // เงื่อนไขจากแบบบ้าน (สำหรับคำแนะนำ)
    final hazards = steps.map((s) => s.hazard).toSet();
    if (hazards.contains(Hazard.quake) && c.heavyRoofUnreinforced) {
      flags.add('heavyRoofUnreinforced');
    }
    if (hazards.contains(Hazard.quake) && design.house.floors == 2) {
      flags.add('twoFloorQuake');
    }
    if (hazards.contains(Hazard.fire)) {
      if (c.woodHouse) flags.add('woodFire');
      if (c.countElements(ElementType.windbreak, 1) > 0) {
        flags.add('treesNearFire');
      }
      if (c.countElements(ElementType.firebreak, 2) == 0) {
        flags.add('noFirebreak');
      }
    }
    if (hazards.contains(Hazard.flood) &&
        design.baseHeight + c.raise < 1.5) {
      flags.add('lowGround');
    }
    if (hazards.contains(Hazard.storm) &&
        design.topHeight >= 2 &&
        c.countElements(ElementType.windbreak, 2) == 0) {
      flags.add('hillWind');
    }

    return SimResult(frames: frames, steps: steps, flags: flags);
  }

  static String _cap(String s) => s[0].toUpperCase() + s.substring(1);
}
