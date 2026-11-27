import 'package:disaster_proof/core/engine/advisor.dart';
import 'package:disaster_proof/core/engine/damage_rules.dart';
import 'package:disaster_proof/core/engine/scoring.dart';
import 'package:disaster_proof/core/engine/simulation.dart';
import 'package:disaster_proof/core/models/house.dart';
import 'package:disaster_proof/core/models/level.dart';
import 'package:disaster_proof/core/models/part_slot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final data = loadData();
  final sim = Simulation(data);
  // เกาะเตี้ยของด่าน 10 (บ้านตั้งบนพื้นสูง 1) + น้ำท่วมรุนแรง
  final floodLevel = data
      .levelById('s10')!
      .withHazards(const [HazardStep(Hazard.flood, Severity.severe)]);

  ScoreResult play(Level level, House h, {int? seed}) {
    final d = designOn(level, h);
    final r = sim.run(d, level.hazards, seed ?? level.seed);
    return Scoring.score(data, level, r, data.designCost(d));
  }

  group('เทสต์ขั้นต่ำตาม GDD', () {
    test('บ้านไม้พื้นติดดินโดนน้ำท่วมรุนแรงได้ต่ำกว่า 40', () {
      final s = play(
          floodLevel, house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'));
      expect(s.total, lessThan(40));
    });

    test('บ้านยกใต้ถุนเสาคอนกรีตได้มากกว่า 70', () {
      final s = play(
          floodLevel,
          house('f_concrete_stilt', 'w_brick', 'r_metal_clip', 'd_steel',
              'g_laminated'));
      expect(s.total, greaterThan(70));
    });

    test('หลังคากระเบื้องบนผนังอิฐเสียหายตอนแผ่นดินไหวมากกว่าหลังคาเมทัลชีท', () {
      final level = data.levelById('s4')!;
      for (final sev in Severity.values) {
        final steps = [HazardStep(Hazard.quake, sev)];
        final tile = sim.run(
            designOn(level,
                house('f_earth', 'w_brick', 'r_tile', 'd_steel', 'g_plain')),
            steps,
            level.seed);
        final metal = sim.run(
            designOn(level,
                house('f_earth', 'w_brick', 'r_zinc', 'd_steel', 'g_plain')),
            steps,
            level.seed);
        double roofDamage(SimResult r) => r.frames
            .fold<double>(0, (s, f) => s + (f.damage[PartSlot.roof] ?? 0));
        expect(roofDamage(tile), greaterThan(roofDamage(metal)),
            reason: sev.name);
        expect(tile.finalHp[PartSlot.roof]!,
            lessThanOrEqualTo(metal.finalHp[PartSlot.roof]!));
        expect(tile.flags, contains('heavyRoofUnreinforced'));
        expect(metal.flags, isNot(contains('heavyRoofUnreinforced')));
      }
    });

    test('seed เดิมได้ผลเดิม', () {
      final level = data.levelById('s12')!;
      final d = designOn(
          level, house('f_wood_stilt', 'w_brick', 'r_tile', 'd_wood', 'g_plain'));
      final a = sim.run(d, level.hazards, 42);
      final b = sim.run(d, level.hazards, 42);
      expect(a.frames.length, b.frames.length);
      for (var i = 0; i < a.frames.length; i++) {
        expect(a.frames[i].hp, b.frames[i].hp);
        expect(a.frames[i].events.map((e) => e.toString()),
            b.frames[i].events.map((e) => e.toString()));
      }
      expect(a.flags, b.flags);
    });
  });

  group('เอนจินจำลอง', () {
    test('30 วินาที tick ละ 0.5 = 60 tick + เฟรมเริ่มต้น', () {
      final level = data.levelById('s1')!;
      final r = sim.run(
          designOn(level,
              house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain')),
          level.hazards,
          1);
      expect(r.frames.length, 61);
      expect(r.frames.first.t, 0);
      expect(r.frames.last.t, 30);
      expect(r.frames.first.integrity, closeTo(100, 1e-9));
    });

    test('ฐานรากเหลือ 0 = บ้านพังทันที (Integrity 0)', () {
      final r = sim.run(
          designOn(floodLevel,
              house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain')),
          floodLevel.hazards,
          5);
      expect(r.collapsed, isTrue);
      expect(r.integrity, 0);
      expect(r.flags, contains('collapsedFlood'));
      expect(r.frames.expand((f) => f.events).map((e) => e.type),
          contains(SimEventType.collapse));
    });

    test('สายล่อฟ้ากันความเสียหายจากฟ้าผ่า', () {
      final level = data
          .levelById('s9')!
          .withHazards(const [HazardStep(Hazard.storm, Severity.severe)]);
      final base = house('f_concrete_stilt', 'w_brick', 'r_tile', 'd_steel',
          'g_laminated');
      final noRod = sim.run(designOn(level, base), level.hazards, 77);
      final rod = sim.run(
          designOn(level, base.copyWith(extras: {'x_rod'})), level.hazards, 77);
      final hits = noRod.frames
          .expand((f) => f.events)
          .where((e) => e.type == SimEventType.lightning)
          .length;
      expect(hits, greaterThan(0));
      expect(
          rod.frames
              .expand((f) => f.events)
              .where((e) => e.type == SimEventType.lightning),
          isEmpty);
      expect(rod.finalHp[PartSlot.roof]!,
          greaterThan(noRod.finalHp[PartSlot.roof]!));
    });

    test('หน้าต่างแตกในพายุ ทำให้หลังคาเสียหายเพิ่ม', () {
      final level = data
          .levelById('s3')!
          .withHazards(const [HazardStep(Hazard.storm, Severity.medium)]);
      final weak = sim.run(
          designOn(level,
              house('f_earth', 'w_brick', 'r_tile', 'd_steel', 'g_plain')),
          level.hazards,
          9);
      final strong = sim.run(
          designOn(level,
              house('f_earth', 'w_brick', 'r_tile', 'd_steel', 'g_shutter')),
          level.hazards,
          9);
      expect(weak.flags, contains('windowBroken'));
      expect(strong.flags, isNot(contains('windowBroken')));
      double roofDamage(SimResult r) => r.frames
          .fold<double>(0, (s, f) => s + (f.damage[PartSlot.roof] ?? 0));
      // ความเสียหายหลังคาหลังหน้าต่างแตกเพิ่มขึ้นชัดเจน
      expect(roofDamage(weak), greaterThan(roofDamage(strong)));
      expect(
          DamageRules.stormModifier(PartSlot.roof, windowBreached: true), 1.5);
      expect(
          DamageRules.stormModifier(PartSlot.roof, windowBreached: false), 1.0);
    });

    test('แนวกันไฟลดความเสียหายจากไฟ', () {
      final level = data
          .levelById('s8')!
          .withHazards(const [HazardStep(Hazard.fire, Severity.severe)]);
      final h = house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain',
          x: 3, y: 3);
      final bare = sim.run(designOn(level, h), level.hazards, 3);
      final guarded = sim.run(
          designOn(level, h, elements: const [
            PlacedElement(ElementType.firebreak, 2, 2),
            PlacedElement(ElementType.firebreak, 5, 2),
            PlacedElement(ElementType.firebreak, 2, 5),
            PlacedElement(ElementType.firebreak, 5, 5),
          ]),
          level.hazards,
          3);
      expect(Simulation.integrityOf(guarded.finalHp),
          greaterThan(Simulation.integrityOf(bare.finalHp)));
    });

    test('บ้านแข็งแรงได้คะแนนดีกว่าบ้านอ่อนแอในทุกภัย', () {
      final level = data.levelById('s1')!;
      for (final hz in Hazard.values) {
        final l = level.withHazards([HazardStep(hz, Severity.medium)]);
        final weak =
            play(l, house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'));
        final strong = play(
            l,
            house('f_concrete_stilt', 'w_rc', 'r_metal_clip', 'd_steel',
                'g_shutter'));
        expect(strong.structure, greaterThan(weak.structure), reason: hz.name);
      }
    });
  });

  group('คะแนน', () {
    test('ดาว 50/70/90', () {
      expect(Scoring.starsFor(49), 0);
      expect(Scoring.starsFor(50), 1);
      expect(Scoring.starsFor(70), 2);
      expect(Scoring.starsFor(90), 3);
    });

    test('ความคุ้มค่างบ: เกินงบ = 0, เหลือ 40% ขึ้นไป = 100', () {
      expect(Scoring.budgetScore(1000, 1001), 0);
      expect(Scoring.budgetScore(1000, 1000), 40);
      expect(Scoring.budgetScore(1000, 600), 100);
      expect(Scoring.budgetScore(null, 99999), 100);
    });

    test('ราคาบ้านขึ้นกับขนาดและจำนวนชั้น', () {
      final level = data.levelById('s1')!;
      final small = designOn(
          level, house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'));
      final big = small.copyWith(house: small.house.copyWith(w: 4, h: 4));
      final tall = small.copyWith(house: small.house.copyWith(floors: 2));
      expect(data.designCost(small), 50 + 60 + 40 + 20 + 20);
      expect(data.designCost(big), greaterThan(data.designCost(small)));
      expect(data.designCost(tall), greaterThan(data.designCost(small)));
    });
  });

  group('คำแนะนำ', () {
    test('เลือก 2–3 ข้อ และแนะนำบานเกล็ดเมื่อหน้าต่างแตก', () {
      final level = data
          .levelById('s9')!
          .withHazards(const [HazardStep(Hazard.storm, Severity.severe)]);
      final d = designOn(
          level, house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'));
      final r = sim.run(d, level.hazards, 9);
      final tips = Advisor(data).advise(d, r);
      expect(tips.length, inInclusiveRange(2, 3));
      expect(tips.map((t) => t.id), contains('a_window_broken'));
    });

    test('ไม่แนะนำวัสดุที่ใช้อยู่แล้ว', () {
      final level = data.levelById('s2')!;
      final d = designOn(
          level,
          house('f_concrete_stilt', 'w_rc', 'r_metal_clip', 'd_flood',
              'g_shutter'));
      final r = sim.run(d, level.hazards, 1);
      final tips = Advisor(data).advise(d, r);
      for (final t in tips) {
        if (t.suggest != null && t.part != null) {
          expect(d.house.parts[t.part], isNot(t.suggest));
        }
      }
    });

    test('การ์ดความรู้ตรงกับภัย', () {
      final level = data.levelById('s5')!;
      final d = designOn(
          level, house('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'));
      final r = sim.run(d, level.hazards, 1);
      for (var i = 0; i < 6; i++) {
        final c = Advisor(data).card(r, i);
        expect(c.hazard == null || c.hazard == Hazard.fire, isTrue);
      }
    });
  });

  group('ข้อมูล JSON', () {
    test('วัสดุตรงตาราง GDD 3.2', () {
      final m = data.material('f_concrete_stilt');
      expect([m.cost, m.wind, m.water, m.quake, m.fire], [250, 75, 90, 70, 80]);
      final g = data.material('g_plain');
      expect([g.cost, g.wind, g.water, g.quake, g.fire], [20, 15, 40, 20, 30]);
      expect(data.materialsFor(PartSlot.foundation).length, 4);
      for (final p in PartSlot.structural.skip(1)) {
        expect(data.materialsFor(p).length, 3, reason: p.name);
      }
      expect(data.materialsFor(PartSlot.extra).length, 4);
    });

    test('เนื้อเรื่อง 12 ด่าน + เกาะ 8×8 ความสูง 0–3', () {
      expect(data.storyLevels.length, 12);
      for (final l in data.levels) {
        expect(l.heights.length, 8, reason: l.id);
        for (final row in l.heights) {
          expect(row.length, 8, reason: l.id);
          expect(row.every((v) => v >= 0 && v <= 3), isTrue, reason: l.id);
        }
        for (final id in l.unlocks) {
          expect(data.materials.containsKey(id), isTrue, reason: id);
        }
        expect(l.initialDesign().canPlaceHouse(const House(x: 0, y: 0)).runtimeType,
            bool);
      }
    });

    test('คำแนะนำและการ์ดความรู้อย่างน้อย 20 ข้อ', () {
      expect(data.advice.length + data.cards.length, greaterThanOrEqualTo(20));
      expect(data.advice.length, greaterThanOrEqualTo(20));
      for (final a in data.advice) {
        if (a.suggest != null) {
          expect(data.materials.containsKey(a.suggest), isTrue, reason: a.id);
        }
      }
    });
  });
}
