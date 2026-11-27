import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/house.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/sound_service.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/fx_painter.dart';
import '../painters/scene_painter.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import '../widgets/iso_scene_view.dart';
import 'level_select_screen.dart';
import 'materials_screen.dart';
import 'my_house_screen.dart';
import 'shop_screen.dart';

/// หน้า Start (GDD หัวข้อ 4): ฉากเกาะคืนพายุเคลื่อนไหวอยู่หลังโลโก้
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final data = ref.watch(gameDataProvider).value;
    void go(Widget page) {
      // เบราว์เซอร์อนุญาตให้เล่นเสียงหลังผู้ใช้แตะครั้งแรก
      SoundService.instance
        ..play(Music.build)
        ..sfx(Sfx.click);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    final menu = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PixelButton(
          label: 'PLAY',
          pixelFont: true,
          icon: Icons.play_arrow,
          onPressed: () => go(const LevelSelectScreen()),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: PixelButton(
                label: 'วัสดุ',
                icon: Icons.menu_book,
                expand: true,
                color: DPColors.teal,
                onPressed: () => go(const MaterialsScreen())),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PixelButton(
                label: 'ร้านค้า',
                icon: Icons.storefront,
                expand: true,
                color: DPColors.grassLight,
                onPressed: () => go(const ShopScreen())),
          ),
        ]),
        const SizedBox(height: 10),
        PixelButton(
            label: 'บ้านของฉัน',
            icon: Icons.home,
            color: DPColors.cream,
            onPressed: () => go(const MyHouseScreen())),
      ],
    );

    final topRow = Row(children: [
      PixelBadge(text: '${progress.totalStars}', icon: Icons.star),
      const SizedBox(width: 6),
      PixelBadge(text: '${progress.coins}', icon: Icons.monetization_on),
      const Spacer(),
      PixelButton(
        label: '',
        icon: progress.sound ? Icons.volume_up : Icons.volume_off,
        compact: true,
        color: DPColors.panelHi,
        textColor: DPColors.cream,
        onPressed: () => ref.read(progressProvider.notifier).toggleSound(),
      ),
    ]);

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: Stack(children: [
        if (data != null) Positioned.fill(child: _StormIsland(data: data)),
        SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth > c.maxHeight && c.maxWidth >= 700;
            if (wide) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  topRow,
                  Expanded(
                    child: Row(children: [
                      SizedBox(
                        width: 380,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Logo(size: 34),
                            const SizedBox(height: 32),
                            menu,
                          ],
                        ),
                      ),
                      const Spacer(),
                    ]),
                  ),
                ]),
              );
            }
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(children: [
                    topRow,
                    const SizedBox(height: 12),
                    const Logo(),
                    const Spacer(),
                    menu,
                  ]),
                ),
              ),
            );
          }),
        ),
      ]),
    );
  }
}

/// ฉากหลัง: บ้านบนเกาะในคืนพายุ ฝนตก ฟ้าแลบเป็นระยะ
class _StormIsland extends StatefulWidget {
  const _StormIsland({required this.data});
  final GameData data;

  @override
  State<_StormIsland> createState() => _StormIslandState();
}

class _StormIslandState extends State<_StormIsland> {
  final _fx = DisasterFx()
    ..hazard = Hazard.storm
    ..severity = 1
    ..intensity = .45;
  late final Design _design = _makeDesign(widget.data);
  double? _last;
  double _nextFlash = 2.5;
  final _rng = math.Random(3);

  static Design _makeDesign(GameData data) {
    final base = data
        .sandbox(const [HazardStep(Hazard.storm, Severity.light)])
        .initialDesign();
    var h = base.house.copyWith(x: 3, y: 3);
    for (final e in const {
      PartSlot.foundation: 'f_wood_stilt',
      PartSlot.wall: 'w_wood',
      PartSlot.roof: 'r_metal_clip',
      PartSlot.door: 'd_wood',
      PartSlot.window: 'g_laminated',
    }.entries) {
      h = h.withPart(e.key, e.value);
    }
    return base.copyWith(house: h.toggleExtra('x_rod'), elements: const [
      PlacedElement(ElementType.windbreak, 1, 5),
      PlacedElement(ElementType.windbreak, 6, 2),
      PlacedElement(ElementType.windbreak, 1, 2),
    ]);
  }

  void _tick(double t) {
    final dt = _last == null ? 0.0 : math.min(.1, t - _last!);
    _last = t;
    _fx.update(dt);
    _fx.intensity = .4 + math.sin(t * .6) * .12;
    if (t > _nextFlash) {
      _fx.lightning(Offset(-120 + _rng.nextDouble() * 240, -40));
      _nextFlash = t + 3 + _rng.nextDouble() * 4;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IsoSceneView(
      interactive: false,
      fx: _fx,
      onTick: _tick,
      model: SceneModel(
        heights: _design.heights,
        elements: _design.elements,
        house: houseViewFor(widget.data, _design, wind: .5),
        rotation: 0,
        showGrid: false,
        wind: .5,
      ),
    );
  }
}

/// โลโก้ DISASTER (ครีม) PROOF (ส้มทอง)
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) {
    final shadow = [
      const Shadow(color: DPColors.ink, offset: Offset(3, 3)),
      const Shadow(color: DPColors.ink, offset: Offset(-1, -1)),
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(children: [
        Text('DISASTER',
            style: AppFonts.pixel(size: size, color: DPColors.cream)
                .copyWith(shadows: shadow)),
        const SizedBox(height: 8),
        Text('PROOF',
            style: AppFonts.pixel(size: size * 1.35, color: DPColors.gold)
                .copyWith(shadows: shadow)),
      ]),
    );
  }
}
