import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/iso/iso_math.dart';
import '../../core/models/game_data.dart';
import '../../core/models/house.dart';
import '../../core/models/part_slot.dart';
import '../painters/house_painter.dart';
import '../painters/scene_painter.dart';

/// สร้าง HouseView จากแบบบ้าน
HouseView houseViewFor(
  GameData data,
  Design d, {
  Map<PartSlot, double> hp = const {},
  bool collapsed = false,
  PartSlot? highlight,
  bool highlightOn = false,
  String skin = 'default',
  double wind = 0,
  double burning = 0,
  double wet = 0,
  Map<PartSlot, double> lift = const {},
  Map<PartSlot, double> hurt = const {},
}) =>
    HouseView(
      house: d.house,
      mats: {
        for (final e in d.house.parts.entries) e.key: data.material(e.value)
      },
      extras: [for (final id in d.house.extras) data.material(id)],
      baseHeight: d.baseHeight,
      topHeight: d.topHeight,
      hp: hp,
      collapsed: collapsed,
      highlight: highlight,
      highlightOn: highlightOn,
      skin: skin,
      wind: wind,
      burning: burning,
      wet: wet,
      lift: lift,
      hurt: hurt,
    );

/// ฉากเกาะ Isometric: เวลาเดินด้วย Ticker, บีบซูม/ลากเลื่อน, แตะไทล์
class IsoSceneView extends StatefulWidget {
  const IsoSceneView({
    super.key,
    required this.model,
    this.onTapTile,
    this.fx,
    this.interactive = true,
    this.onTick,
  });

  final SceneModel model;
  final ValueChanged<GridPos>? onTapTile;
  final SceneFx? fx;
  final bool interactive;

  /// เรียกทุกเฟรมพร้อมเวลา (วินาที) — ใช้ขับแอนิเมชันจำลอง
  final ValueChanged<double>? onTick;

  /// ปิดในเทสต์ (Ticker วนไม่จบ)
  static bool animate = true;

  @override
  State<IsoSceneView> createState() => _IsoSceneViewState();
}

class _IsoSceneViewState extends State<IsoSceneView>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  Ticker? _ticker;
  GridPos? _hover;
  final _tc = TransformationController();

  @override
  void initState() {
    super.initState();
    if (IsoSceneView.animate) {
      _ticker = createTicker((elapsed) {
        final t = elapsed.inMicroseconds / 1e6;
        _time.value = t;
        widget.onTick?.call(t);
      })
        ..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _time.dispose();
    _tc.dispose();
    super.dispose();
  }

  GridPos? _hit(Offset local, Size size) {
    final m = widget.model;
    final layout = SceneLayout(size, m.iso);
    final w = layout.toWorld(local);
    return m.iso.hitTest(w, (x, y) => m.heights[y][x]);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = c.biggest;
      final model = widget.model;
      final scene = SceneModel(
        heights: model.heights,
        elements: model.elements,
        house: model.house,
        rotation: model.rotation,
        hover: _hover,
        showGrid: model.showGrid,
        waterLevel: model.waterLevel,
        fireFront: model.fireFront,
        wind: model.wind,
      );
      Widget paint = CustomPaint(
        size: size,
        painter: ScenePainter(
          model: scene,
          time: _time,
          fx: widget.fx,
          repaint: _time,
        ),
      );
      if (widget.onTapTile != null) {
        paint = MouseRegion(
          onHover: (e) {
            final h = _hit(e.localPosition, size);
            if (h != _hover) setState(() => _hover = h);
          },
          onExit: (_) => setState(() => _hover = null),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final h = _hit(d.localPosition, size);
              if (h != null) widget.onTapTile!(h);
            },
            child: paint,
          ),
        );
      }
      if (!widget.interactive) return ClipRect(child: paint);
      return ClipRect(
        child: InteractiveViewer(
          transformationController: _tc,
          minScale: 1,
          maxScale: 4,
          child: SizedBox.fromSize(size: size, child: paint),
        ),
      );
    });
  }
}
