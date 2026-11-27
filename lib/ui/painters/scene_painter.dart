import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/iso/iso_math.dart';
import '../../core/models/house.dart';
import '../theme/colors.dart';
import 'house_painter.dart';
import 'iso_draw.dart';
import 'island_painter.dart';

/// ทุกอย่างที่ต้องวาดในฉากเกาะ 1 เฟรม
class SceneModel {
  const SceneModel({
    required this.heights,
    required this.elements,
    required this.house,
    this.rotation = 0,
    this.hover,
    this.showGrid = true,
    this.waterLevel,
    this.fireFront,
    this.wind = 0,
  });

  final List<List<int>> heights;
  final List<PlacedElement> elements;
  final HouseView? house;
  final int rotation;
  final GridPos? hover;
  final bool showGrid;

  /// ระดับน้ำท่วม (หน่วยความสูงพื้น) — null = ไม่มีน้ำ
  final double? waterLevel;

  /// ไฟลามเข้ามาจากขอบกี่ช่อง — null = ไม่มีไฟ
  final double? fireFront;
  final double wind;

  IsoMath get iso => const IsoMath().rotated(rotation);

  int distToEdge(int x, int y) =>
      [x, y, 7 - x, 7 - y].reduce((a, b) => a < b ? a : b);

  bool isFirebreak(int x, int y) => elements
      .any((e) => e.x == x && e.y == y && e.type == ElementType.firebreak);

  bool burnt(int x, int y) {
    final f = fireFront;
    if (f == null) return false;
    if (isFirebreak(x, y)) return false;
    return distToEdge(x, y) + 0.5 < f;
  }
}

/// เอฟเฟกต์เพิ่มเติม (ฝน ไฟ ฯลฯ) — ดู fx_painter.dart
abstract class SceneFx {
  /// เลื่อนทั้งฉาก (จอสั่น)
  Offset get shake;

  /// วาดในพิกัดโลก หลังวาดเกาะ+บ้าน
  void paintWorld(Canvas canvas, IsoDraw draw, SceneModel model);

  /// วาดในพิกัดจอ (ฝน, ฟ้าแลบ)
  void paintScreen(Canvas canvas, Size size);
}

/// คำนวณการย่อ/ขยายและตำแหน่งฉากให้พอดีจอ
class SceneLayout {
  SceneLayout(this.size, this.iso, {this.topRoom = 110});
  final Size size;
  final IsoMath iso;
  final double topRoom;

  late final (double, double, double, double) _b =
      iso.bounds(maxZ: 3, top: topRoom);

  double get worldW => _b.$3 - _b.$1 + 24;
  double get worldH => _b.$4 - _b.$2 + 24;

  /// ขยายทีละ 0.5 เท่า (≥ 2 เป็นจำนวนเต็ม), จอเล็กลดทีละ 0.25
  /// ภาพวาดเวกเตอร์ปิด anti-alias จึงคมทุกขนาด ส่วน sprite PNG ใช้ FilterQuality.none
  late final double scale = () {
    final s = math.min(size.width / worldW, size.height / worldH);
    if (s >= 2) return s.floorToDouble();
    if (s >= 1) return (s * 2).floorToDouble() / 2;
    return math.max(0.25, (s * 4).floorToDouble() / 4);
  }();

  late final Offset origin = Offset(
    ((size.width - (_b.$3 + _b.$1) * scale) / 2).roundToDouble(),
    ((size.height - (_b.$4 + _b.$2 - 10) * scale) / 2).roundToDouble(),
  );

  IsoPoint toWorld(Offset local) =>
      IsoPoint((local.dx - origin.dx) / scale, (local.dy - origin.dy) / scale);

  Offset toScreen(Offset world) => origin + world * scale;
}

class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.model,
    required this.time,
    this.fx,
    super.repaint,
  });

  final SceneModel model;
  final ValueNotifier<double> time;
  final SceneFx? fx;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final iso = model.iso;
    final layout = SceneLayout(size, iso);
    final draw = IsoDraw(iso);
    final island = IslandArt(draw);
    final houseArt = HouseArt(draw);

    // พื้นหลังทะเลเต็มจอ
    island.paintSea(canvas, Offset.zero & size, t, rough: model.wind);

    canvas.save();
    final shake = fx?.shake ?? Offset.zero;
    canvas.translate(layout.origin.dx + shake.dx, layout.origin.dy + shake.dy);
    canvas.scale(layout.scale);

    island.paintShore(canvas, t);

    // ไทล์ตามลำดับความลึก
    final tiles = <(int, int)>[
      for (var y = 0; y < 8; y++)
        for (var x = 0; x < 8; x++) (x, y)
    ]..sort((p, q) =>
        iso.depth(p.$1 + .5, p.$2 + .5).compareTo(iso.depth(q.$1 + .5, q.$2 + .5)));
    final water = model.waterLevel;
    for (final (x, y) in tiles) {
      final h = model.heights[y][x];
      final el = model.elements.where((e) => e.x == x && e.y == y);
      island.paintTile(canvas, x, y, h,
          cleared: el.any((e) => e.type == ElementType.firebreak),
          burnt: model.burnt(x, y),
          hover: model.hover?.x == x && model.hover?.y == y,
          grid: model.showGrid);
      if (water != null && water > h) {
        final (a, c, b, e) = draw.rrect(x.toDouble(), y.toDouble(), x + 1.0, y + 1.0);
        final top = IsoBox(draw, a, c, b, e, h.toDouble(), water).top;
        IsoDraw.polygon(canvas, top, DPColors.seaLight.withValues(alpha: .72));
        if ((x + y + (t * 3).floor()) % 4 == 0) {
          final cpt = Offset.lerp(top[0], top[2], .5)!;
          canvas.drawRect(Rect.fromLTWH(cpt.dx - 4, cpt.dy, 8, 2),
              IsoDraw.fill(DPColors.foam));
        }
      }
    }

    // องค์ประกอบ + บ้าน เรียงตามความลึก
    final objects = <(double, void Function())>[];
    for (final el in model.elements) {
      if (el.type == ElementType.firebreak || el.type == ElementType.drain) {
        objects.add((-1e3 + iso.depth(el.x + .5, el.y + .5), () {
          island.paintElement(canvas, el, model.heights[el.y][el.x], t);
        }));
        continue;
      }
      final burnt = model.burnt(el.x, el.y);
      objects.add((iso.depth(el.x + .5, el.y + .5), () {
        island.paintElement(canvas, el, model.heights[el.y][el.x], t,
            wind: model.wind,
            burnt: burnt,
            burning: !burnt &&
                model.fireFront != null &&
                model.distToEdge(el.x, el.y) < model.fireFront! + .5);
      }));
    }
    final hv = model.house;
    if (hv != null) {
      final hh = hv.house;
      objects.add((iso.depth(hh.x + hh.w / 2, hh.y + hh.h / 2) + .01, () {
        houseArt.paint(canvas, hv, t);
        if (water != null && water > hv.baseHeight) {
          final (a, c, b, e) = draw.rrect(hh.x - .05, hh.y - .05,
              hh.x + hh.w + .05, hh.y + hh.h + .05);
          final box = IsoBox(draw, a, c, b, e, hv.baseHeight.toDouble(), water);
          final wc = DPColors.seaLight.withValues(alpha: .55);
          IsoDraw.polygon(canvas, box.leftPoly, wc);
          IsoDraw.polygon(canvas, box.rightPoly, wc);
          IsoDraw.line(canvas, box.left.at(0, water), box.left.at(box.left.length, water), DPColors.foam, 2);
          IsoDraw.line(canvas, box.right.at(0, water), box.right.at(box.right.length, water), DPColors.foam, 2);
        }
      }));
    }
    objects.sort((p, q) => p.$1.compareTo(q.$1));
    for (final o in objects) {
      o.$2();
    }

    fx?.paintWorld(canvas, draw, model);
    canvas.restore();
    island.paintClouds(canvas, size, t, wind: model.wind);
    fx?.paintScreen(canvas, size);
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      old.model != model || old.fx != fx;
}
