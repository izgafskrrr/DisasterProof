import 'dart:math' as math;

import '../models/disaster.dart';
import '../models/game_data.dart';
import '../models/house.dart';
import '../models/material.dart';
import '../models/part_slot.dart';

/// ค่าที่คำนวณครั้งเดียวต่อแบบบ้าน แล้วใช้ทุก tick
class BuildContextData {
  BuildContextData(this.data, this.design)
      : mats = {
          for (final e in design.house.parts.entries) e.key: data.material(e.value)
        },
        effects = {
          for (final id in design.house.extras) data.material(id).effect
        };

  final GameData data;
  final Design design;
  final Map<PartSlot, BuildMaterial> mats;
  final Set<ExtraEffect> effects;

  House get house => design.house;
  bool get hasRod => effects.contains(ExtraEffect.lightningRod);
  bool get hasSprinkler => effects.contains(ExtraEffect.sprinkler);
  bool get hasSolar => effects.contains(ExtraEffect.solar);
  bool get hasPump => effects.contains(ExtraEffect.pump);

  BuildMaterial? mat(PartSlot p) => mats[p];

  /// ความสูงยกพื้นจากฐานราก (ใต้ถุน)
  double get raise => mats[PartSlot.foundation]?.raise ?? 0;

  /// น้ำหนักรวม (ใช้กับแผ่นดินไหว) — บ้านสองชั้นผนังหนักขึ้น
  double get totalWeight {
    var w = 0.0;
    mats.forEach((slot, m) {
      w += slot == PartSlot.wall && house.floors == 2 ? m.weight * 1.6 : m.weight;
    });
    for (final id in house.extras) {
      w += data.material(id).weight;
    }
    return w;
  }

  int countElements(ElementType t, int maxDist, {bool edgeOnly = false}) {
    var n = 0;
    for (final e in design.elements) {
      if (e.type != t) continue;
      if (edgeOnly) {
        if (design.isEdge(e.x, e.y)) n++;
      } else if (design.distanceToHouse(e.x, e.y) <= maxDist) {
        n++;
      }
    }
    return n;
  }

  /// กฎ GDD 3.2: หลังคาหนักบนผนังอิฐไม่เสริมเหล็ก
  bool get heavyRoofUnreinforced {
    final roof = mats[PartSlot.roof], wall = mats[PartSlot.wall];
    if (roof == null || wall == null) return false;
    return roof.isHeavy && !wall.reinforced && wall.weight >= 3.5;
  }

  /// กฎ GDD 3.2: บ้านไม้ติดไฟลามเร็ว
  bool get woodHouse => mats[PartSlot.wall]?.id == 'w_wood';
}

/// กฎความเสียหาย (exposure + modifier) ของแต่ละภัย — GDD 3.2–3.4
abstract final class DamageRules {
  // ── น้ำท่วม ──

  /// ลดระดับน้ำจากกำแพงกันคลื่น (ขอบเกาะ) รางระบายน้ำ และปั๊ม
  static double waterReduction(BuildContextData c) {
    final walls = c.countElements(ElementType.seawall, 0, edgeOnly: true);
    final drains = c.countElements(ElementType.drain, 2);
    var r = math.min(0.6, walls * 0.2) + math.min(0.45, drains * 0.15);
    if (c.hasPump) r += c.hasSolar ? 0.5 : 0.35;
    return r;
  }

  /// ระดับน้ำ (หน่วยความสูงพื้นดิน) ที่เวลา u
  static double waterLevel(
      DisasterDef d, Severity s, double u, BuildContextData c) {
    final peak = d.param('waterPeak', s, 1);
    return math.max(0, peak * d.shape(u) - waterReduction(c));
  }

  static double floodExposure(PartSlot p, double level, BuildContextData c) {
    final base = c.design.baseHeight.toDouble();
    final floor = base + c.raise;
    double v;
    switch (p) {
      case PartSlot.foundation:
        v = ((level - base) / 0.5).clamp(0.0, 1.0);
      case PartSlot.wall:
      case PartSlot.door:
        v = ((level - floor) / 1.0).clamp(0.0, 1.0);
        if (c.house.floors == 2) v *= 0.7; // ชั้นบนยังแห้ง
      case PartSlot.window:
        v = ((level - floor - 0.4) / 1.0).clamp(0.0, 1.0);
      case PartSlot.roof:
      case PartSlot.extra:
        v = 0;
    }
    return v;
  }

  // ── พายุ ──

  static double stormExposure(
      DisasterDef d, Severity s, PartSlot p, BuildContextData c) {
    final base = d.exposure[p] ?? 0;
    final hill = 1 + d.param('hillWind', s, 0.12) * c.design.topHeight;
    final trees = c.countElements(ElementType.windbreak, 2);
    final shelter = 1 - math.min(0.3, trees * 0.1);
    final tall = c.house.floors == 2 &&
            (p == PartSlot.roof || p == PartSlot.wall || p == PartSlot.window)
        ? 1.15
        : 1.0;
    return base * hill * shelter * tall;
  }

  /// หน้าต่างแตกแล้วลมเข้าบ้าน หลังคาเสียหายเพิ่ม 50%
  static double stormModifier(PartSlot p, {required bool windowBreached}) =>
      p == PartSlot.roof && windowBreached ? 1.5 : 1.0;

  // ── แผ่นดินไหว ──

  static double quakeModifier(PartSlot p, BuildContextData c) {
    var m = 0.75 + c.totalWeight / 40;
    if (c.house.floors == 2) m *= 1.2;
    if (c.heavyRoofUnreinforced &&
        (p == PartSlot.roof || p == PartSlot.wall)) {
      m *= 1.6;
    }
    return m;
  }

  // ── ไฟ ──

  /// ระยะที่ไฟลามเข้ามาจากขอบเกาะ (ช่อง) ที่เวลา u
  static double fireFront(DisasterDef d, Severity s, double u) =>
      d.param('reach', s, 4) * math.min(1, u / 0.6);

  static double fireApproach(
          DisasterDef d, Severity s, double u, BuildContextData c) =>
      (fireFront(d, s, u) - c.design.distanceToEdge + 0.5).clamp(0.0, 1.0);

  static double fireExposure(DisasterDef d, Severity s, PartSlot p, double u,
      BuildContextData c) {
    final breaks = c.countElements(ElementType.firebreak, 2);
    final fuel = c.countElements(ElementType.windbreak, 1);
    return (d.exposure[p] ?? 0) *
        fireApproach(d, s, u, c) *
        (1 - math.min(0.6, breaks * 0.15)) *
        (1 + fuel * 0.1);
  }

  static double fireModifier(BuildContextData c) {
    var m = 1.0;
    if (c.woodHouse) m *= 1.3;
    if (c.hasSprinkler) m *= c.hasSolar ? 0.45 : 0.55;
    return m;
  }

  /// สูตร GDD 3.4
  static double damage({
    required double intensity,
    required double exposure,
    required int resistance,
    required double modifier,
  }) =>
      intensity * exposure * (1 - resistance / 100) * modifier;
}
