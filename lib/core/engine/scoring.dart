import 'dart:math' as math;

import '../models/game_data.dart';
import '../models/level.dart';
import '../models/part_slot.dart';
import 'simulation.dart';

/// ผลคะแนน (GDD 3.5)
class ScoreResult {
  const ScoreResult({
    required this.total,
    required this.structure,
    required this.hazard,
    required this.budget,
    required this.spent,
  });

  final int total;

  /// คะแนนย่อย 0..100
  final int structure;
  final int hazard;
  final int budget;
  final int spent;

  int get stars => Scoring.starsFor(total);
}

abstract final class Scoring {
  static const wStructure = 0.4;
  static const wHazard = 0.4;
  static const wBudget = 0.2;

  static int starsFor(int score) {
    if (score >= 90) return 3;
    if (score >= 70) return 2;
    if (score >= 50) return 1;
    return 0;
  }

  /// ด้านภัย: ค่าเฉลี่ยถ่วงน้ำหนัก HP ของส่วนที่ภัยนั้นโจมตี (เฉลี่ยทุกภัยในด่าน)
  static double hazardScore(GameData data, SimResult r) {
    final hp = r.finalHp;
    final hazards = r.steps.map((s) => s.hazard).toSet();
    var total = 0.0;
    for (final h in hazards) {
      final exp = data.disaster(h).exposure;
      var sw = 0.0, s = 0.0;
      for (final p in PartSlot.structural) {
        final w = exp[p] ?? 0;
        sw += w;
        s += w * (hp[p] ?? 0);
      }
      total += sw == 0 ? 0 : s / sw;
    }
    return total / hazards.length;
  }

  /// ความคุ้มค่างบ: เหลือ ≥40% = 100, ใช้หมดพอดี = 40, เกินงบ = 0
  static double budgetScore(int? budget, int spent) {
    if (budget == null) return 100;
    if (spent > budget) return 0;
    final remaining = (budget - spent) / budget;
    return math.min(100, 40 + 60 * remaining / 0.4);
  }

  static ScoreResult score(GameData data, Level level, SimResult r, int spent) {
    final s = r.integrity;
    final h = hazardScore(data, r);
    final b = budgetScore(level.budget, spent);
    final total = wStructure * s + wHazard * h + wBudget * b;
    return ScoreResult(
      total: total.round().clamp(0, 100),
      structure: s.round(),
      hazard: h.round(),
      budget: b.round(),
      spent: spent,
    );
  }
}
