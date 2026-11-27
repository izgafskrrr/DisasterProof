import '../models/game_data.dart';
import '../models/house.dart';
import '../models/part_slot.dart';
import 'simulation.dart';

/// เลือกคำแนะนำ 2–3 ข้อจากส่วนที่เสียหายหนักสุด + การ์ดความรู้ 1 ใบ (GDD 3.5)
class Advisor {
  Advisor(this.data);
  final GameData data;

  List<Advice> advise(Design design, SimResult r, {int max = 3}) {
    final out = <Advice>[];
    final used = <String>{};
    final hazards = r.steps.map((s) => s.hazard).toSet();
    final hp = r.finalHp;

    bool better(Advice a) {
      // คำแนะนำที่เสนอวัสดุซึ่งใช้อยู่แล้ว (หรือแย่กว่า) ไม่ต้องแนะนำ
      final s = a.suggest;
      if (s == null) return true;
      final sug = data.materials[s];
      if (sug == null) return false;
      if (sug.part == PartSlot.extra) return !design.house.extras.contains(s);
      final cur = design.house.parts[sug.part];
      if (cur == null) return true;
      if (cur == s) return false;
      final h = a.hazard;
      if (h == null) return true;
      return sug.resist(h) > data.material(cur).resist(h);
    }

    void add(Advice a) {
      if (out.length < max && used.add(a.id)) out.add(a);
    }

    // 1) เงื่อนไขพิเศษที่เกิดจริงในการจำลอง (สำคัญที่สุด)
    const priority = [
      'collapsedFlood',
      'collapsedQuake',
      'windowBroken',
      'heavyRoofUnreinforced',
      'woodFire',
      'lightningHit',
      'treesNearFire',
      'lowGround',
      'twoFloorQuake',
      'hillWind',
      'noFirebreak',
    ];
    for (final cond in priority) {
      if (!r.flags.contains(cond)) continue;
      for (final a in data.advice) {
        if (a.condition == cond && better(a)) add(a);
      }
      if (out.length >= 2) break;
    }

    // 2) ส่วนที่ HP ต่ำสุด
    final parts = PartSlot.structural.toList()
      ..sort((a, b) => (hp[a] ?? 0).compareTo(hp[b] ?? 0));
    for (final p in parts) {
      if (out.length >= max) break;
      if ((hp[p] ?? 0) >= 85 && out.isNotEmpty) break;
      final cand = data.advice
          .where((a) =>
              a.condition == null &&
              a.part == p &&
              a.hazard != null &&
              hazards.contains(a.hazard) &&
              better(a))
          .toList();
      if (cand.isNotEmpty) add(cand.first);
    }

    // อย่างน้อย 2 ข้อ: เติมคำแนะนำตามภัยในด่าน
    if (out.length < 2) {
      for (final a in data.advice) {
        if (a.condition == null &&
            a.hazard != null &&
            hazards.contains(a.hazard) &&
            better(a)) {
          add(a);
        }
        if (out.length >= 2) break;
      }
    }
    return out;
  }

  /// การ์ดความรู้ 1 ใบ: ตรงกับภัยในด่าน หมุนเวียนตามจำนวนครั้งที่เล่น
  KnowledgeCard card(SimResult r, int attempt) {
    final hazards = r.steps.map((s) => s.hazard).toSet();
    final pool = data.cards
        .where((c) => c.hazard == null || hazards.contains(c.hazard))
        .toList();
    final list = pool.isEmpty ? data.cards : pool;
    return list[attempt.abs() % list.length];
  }
}
