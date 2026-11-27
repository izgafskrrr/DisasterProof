import 'dart:convert';

import 'disaster.dart';
import 'house.dart';
import 'level.dart';
import 'material.dart';
import 'part_slot.dart';

/// คำแนะนำจากวิศวกร (tips.json → advice)
class Advice {
  const Advice({
    required this.id,
    required this.text,
    this.part,
    this.hazard,
    this.condition,
    this.suggest,
  });

  final String id;
  final String text;

  /// ส่วนที่คำแนะนำนี้พูดถึง (ใช้ไฮไลต์บนบ้าน)
  final PartSlot? part;
  final Hazard? hazard;

  /// เงื่อนไขพิเศษจากการจำลอง เช่น windowBroken, heavyRoofUnreinforced
  final String? condition;

  /// วัสดุที่แนะนำ
  final String? suggest;

  factory Advice.fromJson(Map<String, dynamic> j) => Advice(
        id: j['id'] as String,
        text: j['text'] as String,
        part: j['part'] == null ? null : PartSlot.parse(j['part'] as String),
        hazard:
            j['hazard'] == null ? null : Hazard.parse(j['hazard'] as String),
        condition: j['condition'] as String?,
        suggest: j['suggest'] as String?,
      );
}

/// การ์ดความรู้สั้น (tips.json → cards)
class KnowledgeCard {
  const KnowledgeCard({
    required this.id,
    required this.title,
    required this.text,
    this.hazard,
  });

  final String id;
  final String title;
  final String text;
  final Hazard? hazard;

  factory KnowledgeCard.fromJson(Map<String, dynamic> j) => KnowledgeCard(
        id: j['id'] as String,
        title: j['title'] as String,
        text: j['text'] as String,
        hazard:
            j['hazard'] == null ? null : Hazard.parse(j['hazard'] as String),
      );
}

/// ข้อมูลเกมทั้งหมดจาก JSON (Dart ล้วน — ตัวโหลดไฟล์อยู่ฝั่ง state)
class GameData {
  GameData({
    required List<BuildMaterial> materials,
    required List<DisasterDef> disasters,
    required this.levels,
    required this.advice,
    required this.cards,
  })  : materials = {for (final m in materials) m.id: m},
        disasters = {for (final d in disasters) d.hazard: d};

  final Map<String, BuildMaterial> materials;
  final Map<Hazard, DisasterDef> disasters;
  final List<Level> levels;
  final List<Advice> advice;
  final List<KnowledgeCard> cards;

  BuildMaterial material(String id) =>
      materials[id] ?? (throw ArgumentError('unknown material $id'));

  List<BuildMaterial> materialsFor(PartSlot p) =>
      materials.values.where((m) => m.part == p).toList()
        ..sort((a, b) => a.cost.compareTo(b.cost));

  DisasterDef disaster(Hazard h) => disasters[h]!;

  List<Level> get storyLevels =>
      levels.where((l) => l.mode == LevelMode.story).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  List<Level> get challengeLevels =>
      levels.where((l) => l.mode == LevelMode.challenge).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  Level? levelById(String id) {
    for (final l in levels) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// ด่าน Sandbox: งบไม่จำกัด เกาะเนินกลาง
  Level sandbox(List<HazardStep> hazards) => Level(
        id: 'sandbox',
        number: 0,
        mode: LevelMode.sandbox,
        nameTh: 'Sandbox',
        desc: 'สร้างอิสระ งบไม่จำกัด',
        budget: null,
        hazards: hazards,
        seed: 2026,
        heights: Level.parseHeights(const [
          '00011000',
          '01122100',
          '01223210',
          '12233221',
          '12233221',
          '01222110',
          '00111100',
          '00010000',
        ]),
      );

  // ── ค่าใช้จ่าย ──

  /// ตัวคูณราคาตามพื้นที่บ้าน: 2×2 = 1.0, 3×3 ≈ 1.31, 4×4 = 1.75
  static double areaFactor(House h) => 0.75 + h.area / 16;

  /// ราคาวัสดุ 1 ส่วนตามขนาดบ้าน/จำนวนชั้น
  int partCost(House h, BuildMaterial m) {
    var f = 1.0;
    switch (m.part) {
      case PartSlot.foundation:
      case PartSlot.roof:
        f = areaFactor(h);
      case PartSlot.wall:
        f = areaFactor(h) * (h.floors == 2 ? 1.6 : 1);
      case PartSlot.window:
        f = h.floors == 2 ? 1.6 : 1;
      case PartSlot.door:
      case PartSlot.extra:
        f = 1;
    }
    return (m.cost * f).round();
  }

  /// ราคารวมของแบบบ้าน (ไม่นับองค์ประกอบที่มีอยู่เดิมในด่าน)
  int designCost(Design d) {
    var total = 0;
    d.house.parts.forEach((slot, id) {
      total += partCost(d.house, material(id));
    });
    for (final id in d.house.extras) {
      total += partCost(d.house, material(id));
    }
    for (final e in d.elements) {
      if (!e.preset) total += e.type.cost;
    }
    return total;
  }

  factory GameData.fromJsonStrings({
    required String materials,
    required String disasters,
    required String levels,
    required String tips,
  }) {
    final t = jsonDecode(tips) as Map<String, dynamic>;
    return GameData(
      materials: (jsonDecode(materials) as List)
          .map((e) => BuildMaterial.fromJson(e as Map<String, dynamic>))
          .toList(),
      disasters: (jsonDecode(disasters) as List)
          .map((e) => DisasterDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      levels: (jsonDecode(levels) as List)
          .map((e) => Level.fromJson(e as Map<String, dynamic>))
          .toList(),
      advice: (t['advice'] as List)
          .map((e) => Advice.fromJson(e as Map<String, dynamic>))
          .toList(),
      cards: (t['cards'] as List)
          .map((e) => KnowledgeCard.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
