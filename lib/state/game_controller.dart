import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/engine/advisor.dart';
import '../core/engine/scoring.dart';
import '../core/engine/simulation.dart';
import '../core/iso/iso_math.dart';
import '../core/models/game_data.dart';
import '../core/models/house.dart';
import '../core/models/level.dart';
import '../core/models/part_slot.dart';

/// โหลด JSON ทั้งหมดจาก assets/data
Future<GameData> loadGameData() async {
  Future<String> read(String f) => rootBundle.loadString('assets/data/$f');
  return GameData.fromJsonStrings(
    materials: await read('materials.json'),
    disasters: await read('disasters.json'),
    levels: await read('levels.json'),
    tips: await read('tips.json'),
  );
}

/// ข้อมูลเกม (override ได้ในเทสต์)
final gameDataProvider = FutureProvider<GameData>((ref) => loadGameData());

/// เครื่องมือบนกริดในแท็บ "ผังเกาะ"
enum BuildTool {
  house('ย้ายบ้าน'),
  seawall('กำแพงกันคลื่น'),
  drain('รางระบายน้ำ'),
  windbreak('ต้นไม้'),
  firebreak('แนวกันไฟ'),
  erase('ลบ');

  const BuildTool(this.th);
  final String th;

  ElementType? get element => switch (this) {
        BuildTool.seawall => ElementType.seawall,
        BuildTool.drain => ElementType.drain,
        BuildTool.windbreak => ElementType.windbreak,
        BuildTool.firebreak => ElementType.firebreak,
        _ => null,
      };
}

/// ผลการทดสอบล่าสุด (ส่งให้หน้า Simulation/Result)
class TestRun {
  const TestRun({
    required this.design,
    required this.steps,
    required this.result,
    required this.score,
    required this.advice,
    required this.card,
  });
  final Design design;
  final List<HazardStep> steps;
  final SimResult result;
  final ScoreResult score;
  final List<Advice> advice;
  final KnowledgeCard card;
}

/// สถานะหน้า Build
class BuildSession {
  const BuildSession({
    required this.level,
    required this.design,
    this.history = const [],
    this.category = PartSlot.foundation,
    this.layoutTab = false,
    this.tool = BuildTool.house,
    this.rotation = 0,
    this.lastRun,
    this.previousScore,
  });

  final Level level;
  final Design design;

  /// สำหรับ Undo
  final List<Design> history;
  final PartSlot category;

  /// true = แท็บ "ผังเกาะ" (วางบ้าน/องค์ประกอบ)
  final bool layoutTab;
  final BuildTool tool;
  final int rotation;
  final TestRun? lastRun;

  /// คะแนนครั้งก่อนในด่านนี้ (ไว้แสดง "ก่อนหน้า → ครั้งนี้")
  final int? previousScore;

  IsoMath get iso => const IsoMath().rotated(rotation);

  BuildSession copyWith({
    Design? design,
    List<Design>? history,
    PartSlot? category,
    bool? layoutTab,
    BuildTool? tool,
    int? rotation,
    TestRun? lastRun,
    int? previousScore,
    Level? level,
  }) =>
      BuildSession(
        level: level ?? this.level,
        design: design ?? this.design,
        history: history ?? this.history,
        category: category ?? this.category,
        layoutTab: layoutTab ?? this.layoutTab,
        tool: tool ?? this.tool,
        rotation: rotation ?? this.rotation,
        lastRun: lastRun ?? this.lastRun,
        previousScore: previousScore ?? this.previousScore,
      );
}

/// ผลของการแก้แบบ (ให้ UI สั่น/แจ้งเตือน)
enum EditResult { ok, overBudget, blocked, locked }

class GameController extends Notifier<BuildSession?> {
  @override
  BuildSession? build() => null;

  GameData get _data => ref.read(gameDataProvider).requireValue;

  void start(Level level, {Design? from}) {
    state = BuildSession(level: level, design: from ?? level.initialDesign());
  }

  int get spent => state == null ? 0 : _data.designCost(state!.design);

  int? get remaining {
    final s = state;
    if (s == null || s.level.budget == null) return null;
    return s.level.budget! - spent;
  }

  bool _affordable(Design d) {
    final b = state!.level.budget;
    return b == null || _data.designCost(d) <= b;
  }

  EditResult _apply(Design next) {
    final s = state!;
    if (!_affordable(next)) return EditResult.overBudget;
    final hist = [...s.history, s.design];
    if (hist.length > 60) hist.removeAt(0);
    state = s.copyWith(design: next, history: hist);
    return EditResult.ok;
  }

  /// ถ้าเลือกวัสดุนี้แล้วจะเกินงบไหม (ไว้ทำการ์ดเทา)
  bool wouldExceed(PartSlot slot, String id) {
    final s = state!;
    final h = slot == PartSlot.extra
        ? (s.design.house.extras.contains(id)
            ? s.design.house
            : s.design.house.toggleExtra(id))
        : s.design.house.withPart(slot, id);
    return !_affordable(s.design.copyWith(house: h));
  }

  EditResult selectMaterial(PartSlot slot, String id) {
    final s = state!;
    if (slot == PartSlot.extra) {
      return _apply(s.design.copyWith(house: s.design.house.toggleExtra(id)));
    }
    if (s.design.house.parts[slot] == id) return EditResult.ok;
    return _apply(s.design.copyWith(house: s.design.house.withPart(slot, id)));
  }

  EditResult resize(int w, int h) {
    final s = state!;
    w = w.clamp(House.minSize, House.maxSize);
    h = h.clamp(House.minSize, House.maxSize);
    var house = s.design.house.copyWith(w: w, h: h);
    // เลื่อนเข้าในกริดถ้าล้น
    house = house.copyWith(
      x: house.x.clamp(0, Design.gridSize - w),
      y: house.y.clamp(0, Design.gridSize - h),
    );
    if (!s.design.canPlaceHouse(house)) return EditResult.blocked;
    return _apply(s.design.copyWith(house: house));
  }

  EditResult setFloors(int floors) {
    final s = state!;
    return _apply(s.design
        .copyWith(house: s.design.house.copyWith(floors: floors.clamp(1, 2))));
  }

  /// แตะไทล์ตามเครื่องมือปัจจุบัน
  EditResult tapTile(GridPos p) {
    final s = state!;
    final d = s.design;
    switch (s.tool) {
      case BuildTool.house:
        final h = d.house;
        final house = h.copyWith(
          x: (p.x - h.w ~/ 2 + (h.w.isEven ? 1 : 0)).clamp(0, Design.gridSize - h.w),
          y: (p.y - h.h ~/ 2 + (h.h.isEven ? 1 : 0)).clamp(0, Design.gridSize - h.h),
        );
        if (!d.canPlaceHouse(house)) return EditResult.blocked;
        if (house.x == h.x && house.y == h.y) return EditResult.ok;
        return _apply(d.copyWith(house: house));
      case BuildTool.erase:
        final e = d.elementAt(p.x, p.y);
        if (e == null) return EditResult.blocked;
        return _apply(
            d.copyWith(elements: d.elements.where((x) => x != e).toList()));
      default:
        final type = s.tool.element!;
        if (d.house.covers(p.x, p.y)) return EditResult.blocked;
        final existing = d.elementAt(p.x, p.y);
        final rest = d.elements.where((x) => x != existing).toList();
        if (existing != null && existing.type == type) {
          // แตะซ้ำ = เอาออก
          return _apply(d.copyWith(elements: rest));
        }
        return _apply(d.copyWith(
            elements: [...rest, PlacedElement(type, p.x, p.y)]));
    }
  }

  bool undo() {
    final s = state!;
    if (s.history.isEmpty) return false;
    final hist = [...s.history];
    final prev = hist.removeLast();
    state = s.copyWith(design: prev, history: hist);
    return true;
  }

  void setCategory(PartSlot c) =>
      state = state!.copyWith(category: c, layoutTab: false);

  void openLayout() => state = state!.copyWith(layoutTab: true);

  void setTool(BuildTool t) => state = state!.copyWith(tool: t, layoutTab: true);

  void rotate([int by = 1]) =>
      state = state!.copyWith(rotation: (state!.rotation + by) % 4);

  /// เปลี่ยนภัย (Sandbox เลือกเองได้)
  void setHazards(List<HazardStep> steps) =>
      state = state!.copyWith(level: state!.level.withHazards(steps));

  /// รันการจำลองครั้งเดียว + คะแนน + คำแนะนำ
  TestRun runTest({required int attempt, int? previousBest}) {
    final s = state!;
    final sim = Simulation(_data);
    final r = sim.run(s.design, s.level.hazards, s.level.seed);
    final score =
        Scoring.score(_data, s.level, r, _data.designCost(s.design));
    final advisor = Advisor(_data);
    final run = TestRun(
      design: s.design,
      steps: s.level.hazards,
      result: r,
      score: score,
      advice: advisor.advise(s.design, r),
      card: advisor.card(r, attempt + s.level.seed),
    );
    state = BuildSession(
      level: s.level,
      design: s.design,
      history: s.history,
      category: s.category,
      layoutTab: s.layoutTab,
      tool: s.tool,
      rotation: s.rotation,
      lastRun: run,
      previousScore: s.lastRun?.score.total ?? previousBest,
    );
    return run;
  }
}

final gameControllerProvider =
    NotifierProvider<GameController, BuildSession?>(GameController.new);
