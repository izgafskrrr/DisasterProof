// ignore_for_file: avoid_print
// ตารางคะแนนสำหรับบาลานซ์ค่าใน JSON: dart run tool/calibrate.dart
import 'dart:io';

import 'package:disaster_proof/core/engine/scoring.dart';
import 'package:disaster_proof/core/engine/simulation.dart';
import 'package:disaster_proof/core/models/game_data.dart';
import 'package:disaster_proof/core/models/house.dart';
import 'package:disaster_proof/core/models/part_slot.dart';

void main() {
  String read(String f) => File('assets/data/$f').readAsStringSync();
  final data = GameData.fromJsonStrings(
    materials: read('materials.json'),
    disasters: read('disasters.json'),
    levels: read('levels.json'),
    tips: read('tips.json'),
  );
  final sim = Simulation(data);
  House h(String f, String w, String r, String d, String g) => House(
        x: 3,
        y: 3,
        parts: {
          PartSlot.foundation: f,
          PartSlot.wall: w,
          PartSlot.roof: r,
          PartSlot.door: d,
          PartSlot.window: g,
        },
      );
  final houses = {
    'cheap wood   ': h('f_earth', 'w_wood', 'r_zinc', 'd_wood', 'g_plain'),
    'brick tile   ': h('f_earth', 'w_brick', 'r_tile', 'd_steel', 'g_plain'),
    'wood stilts  ': h('f_wood_stilt', 'w_wood', 'r_zinc', 'd_wood', 'g_laminated'),
    'conc stilts  ': h('f_concrete_stilt', 'w_brick', 'r_metal_clip', 'd_steel', 'g_laminated'),
    'storm ready  ': h('f_earth', 'w_brick', 'r_metal_clip', 'd_steel', 'g_shutter'),
    'quake ready  ': h('f_raft_isolator', 'w_rc', 'r_metal_clip', 'd_steel', 'g_laminated'),
    'all best     ': h('f_concrete_stilt', 'w_rc', 'r_metal_clip', 'd_flood', 'g_shutter'),
  };
  for (final level in data.levels) {
    print('\n== ${level.id} ${level.nameTh} budget ${level.budget} '
        '${level.hazards.map((s) => '${s.hazard.name}${s.severity.level}').join('+')}');
    houses.forEach((name, house) {
      final d = Design(
          heights: level.heights,
          house: house.copyWith(x: level.startX, y: level.startY),
          elements: level.presetElements);
      final r = sim.run(d, level.hazards, level.seed);
      final cost = data.designCost(d);
      final s = Scoring.score(data, level, r, cost);
      final hp = PartSlot.structural
          .map((p) => r.finalHp[p]!.round().toString().padLeft(3))
          .join(' ');
      print('$name cost ${cost.toString().padLeft(4)}  score ${s.total.toString().padLeft(3)} '
          '(S${s.structure} H${s.hazard} B${s.budget}) ★${s.stars}  hp[$hp]'
          '${r.collapsed ? ' COLLAPSE' : ''}');
    });
  }
}
