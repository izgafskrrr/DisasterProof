import 'house.dart';
import 'part_slot.dart';

enum LevelMode { story, challenge, sandbox }

/// ภัย 1 ช่วงในด่าน
class HazardStep {
  const HazardStep(this.hazard, this.severity);
  final Hazard hazard;
  final Severity severity;

  factory HazardStep.fromJson(Map<String, dynamic> j) => HazardStep(
      Hazard.parse(j['type'] as String),
      Severity.fromLevel(j['severity'] as int));

  Map<String, dynamic> toJson() =>
      {'type': hazard.name, 'severity': severity.level};
}

/// ด่าน (levels.json)
class Level {
  const Level({
    required this.id,
    required this.number,
    required this.mode,
    required this.nameTh,
    required this.desc,
    required this.budget,
    required this.hazards,
    required this.seed,
    required this.heights,
    this.startX = 3,
    this.startY = 3,
    this.presetElements = const [],
    this.unlocks = const [],
    this.lesson = '',
  });

  final String id;
  final int number;
  final LevelMode mode;
  final String nameTh;
  final String desc;

  /// งบต่อด่าน (null = ไม่จำกัด สำหรับ Sandbox)
  final int? budget;
  final List<HazardStep> hazards;
  final int seed;
  final List<List<int>> heights;
  final int startX;
  final int startY;
  final List<PlacedElement> presetElements;

  /// วัสดุที่ปลดให้ฟรีเมื่อเริ่มด่านนี้
  final List<String> unlocks;
  final String lesson;

  bool get unlimited => budget == null;

  Design initialDesign() => Design(
        heights: heights,
        house: House(x: startX, y: startY),
        elements: presetElements,
      );

  Level withHazards(List<HazardStep> hs) => Level(
        id: id,
        number: number,
        mode: mode,
        nameTh: nameTh,
        desc: desc,
        budget: budget,
        hazards: hs,
        seed: seed,
        heights: heights,
        startX: startX,
        startY: startY,
        presetElements: presetElements,
        unlocks: unlocks,
        lesson: lesson,
      );

  static List<List<int>> parseHeights(List rows) => rows
      .map((r) => (r as String).split('').map(int.parse).toList())
      .toList();

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        id: j['id'] as String,
        number: j['number'] as int? ?? 0,
        mode: LevelMode.values.firstWhere((m) => m.name == j['mode']),
        nameTh: j['nameTh'] as String,
        desc: j['desc'] as String? ?? '',
        budget: j['budget'] as int?,
        hazards: (j['hazards'] as List)
            .map((e) => HazardStep.fromJson(e as Map<String, dynamic>))
            .toList(),
        seed: j['seed'] as int,
        heights: parseHeights(j['heights'] as List),
        startX: j['startX'] as int? ?? 3,
        startY: j['startY'] as int? ?? 3,
        presetElements: (j['elements'] as List? ?? [])
            .map((e) => PlacedElement.fromJson(
                {...(e as Map<String, dynamic>), 'preset': true}))
            .toList(),
        unlocks: (j['unlocks'] as List? ?? []).cast<String>(),
        lesson: j['lesson'] as String? ?? '',
      );
}
