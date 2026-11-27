import 'dart:io';

import 'package:disaster_proof/core/models/game_data.dart';
import 'package:disaster_proof/core/models/house.dart';
import 'package:disaster_proof/core/models/level.dart';
import 'package:disaster_proof/core/models/part_slot.dart';

/// โหลด JSON จริงจาก assets/data (เทสต์ Dart ล้วน ไม่ใช้ rootBundle)
GameData loadData() {
  String read(String f) => File('assets/data/$f').readAsStringSync();
  return GameData.fromJsonStrings(
    materials: read('materials.json'),
    disasters: read('disasters.json'),
    levels: read('levels.json'),
    tips: read('tips.json'),
  );
}

House house(
  String foundation,
  String wall,
  String roof,
  String door,
  String window, {
  int x = 3,
  int y = 3,
  int floors = 1,
  Set<String> extras = const {},
}) =>
    House(
      x: x,
      y: y,
      floors: floors,
      parts: {
        PartSlot.foundation: foundation,
        PartSlot.wall: wall,
        PartSlot.roof: roof,
        PartSlot.door: door,
        PartSlot.window: window,
      },
      extras: extras,
    );

Design designOn(Level level, House h, {List<PlacedElement>? elements}) =>
    Design(
      heights: level.heights,
      house: h,
      elements: elements ?? const [],
    );
