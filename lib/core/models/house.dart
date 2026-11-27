import 'part_slot.dart';

/// องค์ประกอบรอบบ้านที่วางบนกริด (GDD 3.1)
enum ElementType {
  seawall('กำแพงกันคลื่น', 40),
  drain('รางระบายน้ำ', 30),
  windbreak('ต้นไม้กันลม', 20),
  firebreak('แนวกันไฟ', 15);

  const ElementType(this.th, this.cost);
  final String th;
  final int cost;

  static ElementType parse(String s) =>
      ElementType.values.firstWhere((e) => e.name == s);
}

class PlacedElement {
  const PlacedElement(this.type, this.x, this.y, {this.preset = false});
  final ElementType type;
  final int x;
  final int y;

  /// มีอยู่เดิมในด่าน (ไม่คิดเงิน)
  final bool preset;

  Map<String, dynamic> toJson() =>
      {'type': type.name, 'x': x, 'y': y, if (preset) 'preset': true};

  factory PlacedElement.fromJson(Map<String, dynamic> j) => PlacedElement(
        ElementType.parse(j['type'] as String),
        j['x'] as int,
        j['y'] as int,
        preset: j['preset'] as bool? ?? false,
      );
}

/// บ้าน 1 หลัง: ตำแหน่งบนกริด 8×8, ขนาด 2×2–4×4, 1–2 ชั้น, วัสดุแต่ละส่วน
class House {
  const House({
    this.x = 2,
    this.y = 2,
    this.w = 2,
    this.h = 2,
    this.floors = 1,
    this.parts = const {},
    this.extras = const {},
    this.skin = 'default',
  });

  final int x;
  final int y;
  final int w;
  final int h;
  final int floors;

  /// วัสดุที่เลือกของ 5 ส่วนหลัก (ยังไม่เลือก = ไม่มี key)
  final Map<PartSlot, String> parts;

  /// อุปกรณ์เสริม (id วัสดุ)
  final Set<String> extras;
  final String skin;

  static const minSize = 2;
  static const maxSize = 4;

  int get area => w * h;

  bool get complete => PartSlot.structural.every(parts.containsKey);

  bool covers(int tx, int ty) =>
      tx >= x && tx < x + w && ty >= y && ty < y + h;

  House copyWith({
    int? x,
    int? y,
    int? w,
    int? h,
    int? floors,
    Map<PartSlot, String>? parts,
    Set<String>? extras,
    String? skin,
  }) =>
      House(
        x: x ?? this.x,
        y: y ?? this.y,
        w: w ?? this.w,
        h: h ?? this.h,
        floors: floors ?? this.floors,
        parts: parts ?? this.parts,
        extras: extras ?? this.extras,
        skin: skin ?? this.skin,
      );

  House withPart(PartSlot slot, String id) =>
      copyWith(parts: {...parts, slot: id});

  House toggleExtra(String id) => copyWith(
      extras: extras.contains(id)
          ? ({...extras}..remove(id))
          : {...extras, id});

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'floors': floors,
        'parts': parts.map((k, v) => MapEntry(k.name, v)),
        'extras': extras.toList(),
        'skin': skin,
      };

  factory House.fromJson(Map<String, dynamic> j) => House(
        x: j['x'] as int,
        y: j['y'] as int,
        w: j['w'] as int,
        h: j['h'] as int,
        floors: j['floors'] as int? ?? 1,
        parts: (j['parts'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(PartSlot.parse(k), v as String)),
        extras: {...(j['extras'] as List? ?? []).cast<String>()},
        skin: j['skin'] as String? ?? 'default',
      );
}

/// แบบบ้าน = บ้าน + องค์ประกอบรอบบ้าน บนเกาะ (ความสูงพื้นดิน 8×8)
class Design {
  const Design({
    required this.heights,
    required this.house,
    this.elements = const [],
  });

  /// heights[y][x] = 0..3
  final List<List<int>> heights;
  final House house;
  final List<PlacedElement> elements;

  static const gridSize = 8;

  int heightAt(int x, int y) => heights[y][x];

  bool inBounds(int x, int y) =>
      x >= 0 && y >= 0 && x < gridSize && y < gridSize;

  /// ความสูงพื้นใต้บ้าน (ต่ำสุดของพื้นที่บ้าน — น้ำเข้าจุดต่ำสุดก่อน)
  int get baseHeight {
    var m = 99;
    for (var yy = house.y; yy < house.y + house.h; yy++) {
      for (var xx = house.x; xx < house.x + house.w; xx++) {
        if (heights[yy][xx] < m) m = heights[yy][xx];
      }
    }
    return m;
  }

  /// ความสูงพื้นสูงสุดใต้บ้าน (ใช้กับลมบนเนิน)
  int get topHeight {
    var m = 0;
    for (var yy = house.y; yy < house.y + house.h; yy++) {
      for (var xx = house.x; xx < house.x + house.w; xx++) {
        if (heights[yy][xx] > m) m = heights[yy][xx];
      }
    }
    return m;
  }

  /// ระยะ (ช่อง) จากบ้านถึงขอบเกาะที่ใกล้สุด
  int get distanceToEdge {
    final hx = house.x, hy = house.y;
    final right = gridSize - (hx + house.w);
    final bottom = gridSize - (hy + house.h);
    return [hx, hy, right, bottom].reduce((a, b) => a < b ? a : b);
  }

  /// ระยะเชบีเชฟจากช่อง (x,y) ถึงพื้นที่บ้าน (0 = อยู่บนบ้าน)
  int distanceToHouse(int x, int y) {
    final dx = x < house.x
        ? house.x - x
        : (x >= house.x + house.w ? x - (house.x + house.w - 1) : 0);
    final dy = y < house.y
        ? house.y - y
        : (y >= house.y + house.h ? y - (house.y + house.h - 1) : 0);
    return dx > dy ? dx : dy;
  }

  bool isEdge(int x, int y) =>
      x == 0 || y == 0 || x == gridSize - 1 || y == gridSize - 1;

  PlacedElement? elementAt(int x, int y) {
    for (final e in elements) {
      if (e.x == x && e.y == y) return e;
    }
    return null;
  }

  /// บ้านวางที่นี่ได้ไหม (อยู่ในกริด ไม่ทับองค์ประกอบ)
  bool canPlaceHouse(House h) {
    if (h.x < 0 || h.y < 0) return false;
    if (h.x + h.w > gridSize || h.y + h.h > gridSize) return false;
    for (final e in elements) {
      if (h.covers(e.x, e.y)) return false;
    }
    return true;
  }

  Design copyWith({House? house, List<PlacedElement>? elements}) => Design(
        heights: heights,
        house: house ?? this.house,
        elements: elements ?? this.elements,
      );

  Map<String, dynamic> toJson() => {
        'house': house.toJson(),
        'elements': elements.map((e) => e.toJson()).toList(),
      };

  factory Design.fromJson(Map<String, dynamic> j, List<List<int>> heights) =>
      Design(
        heights: heights,
        house: House.fromJson(j['house'] as Map<String, dynamic>),
        elements: (j['elements'] as List? ?? [])
            .map((e) => PlacedElement.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
