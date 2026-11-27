import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/house.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/audio_manager.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/fx_painter.dart';
import '../painters/scene_painter.dart';
import '../theme/colors.dart';
import '../theme/pixel_icons.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/appear.dart';
import '../widgets/iso_scene_view.dart';
import '../widgets/pixel_route.dart';
import 'level_select_screen.dart';
import 'materials_screen.dart';
import 'my_house_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';

/// หน้า Start (GDD หัวข้อ 4): ฉากเกาะคืนพายุเคลื่อนไหวอยู่หลังโลโก้
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  @override
  void initState() {
    super.initState();
    AudioManager.instance
      ..music(Music.menu)
      ..ambient(const {Sfx.rain});
  }

  Future<void> _go(Widget page) async {
    await pushPixel<void>(context, page);
    // กลับมาหน้าเมนู → เพลงเมนูต่อ
    AudioManager.instance
      ..music(Music.menu)
      ..ambient(const {Sfx.rain});
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final data = ref.watch(gameDataProvider).value;

    // ปุ่มไล่เข้าทีละปุ่ม (stagger 60ms) หลังโลโก้เด้งเข้า
    const base = Duration(milliseconds: 450);
    final menu = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Appear(
          index: 0,
          delay: base,
          child: PixelButton(
            label: 'PLAY',
            pixelFont: true,
            pxIcon: PxIcon.play,
            onPressed: () {
              AudioManager.instance.ambient(const {});
              _go(const LevelSelectScreen());
            },
          ),
        ),
        const SizedBox(height: Space.x2),
        Row(children: [
          Expanded(
            child: Appear(
              index: 1,
              delay: base,
              child: PixelButton(
                  label: 'วัสดุ',
                  pxIcon: PxIcon.book,
                  expand: true,
                  variant: ButtonVariant.secondary,
                  onPressed: () => _go(const MaterialsScreen())),
            ),
          ),
          const SizedBox(width: Space.x2),
          Expanded(
            child: Appear(
              index: 2,
              delay: base,
              child: PixelButton(
                  label: 'ร้านค้า',
                  pxIcon: PxIcon.shop,
                  expand: true,
                  variant: ButtonVariant.secondary,
                  onPressed: () => _go(const ShopScreen())),
            ),
          ),
        ]),
        const SizedBox(height: Space.x2),
        Appear(
          index: 3,
          delay: base,
          child: PixelButton(
              label: 'บ้านของฉัน',
              pxIcon: PxIcon.home,
              variant: ButtonVariant.secondary,
              onPressed: () => _go(const MyHouseScreen())),
        ),
      ],
    );

    final topRow = Appear(
      offset: const Offset(0, -16),
      child: Row(children: [
        PixelBadge(text: '${progress.totalStars}', pxIcon: PxIcon.star),
        const SizedBox(width: Space.x1),
        PixelBadge(text: '${progress.coins}', pxIcon: PxIcon.coin),
        const Spacer(),
        PixelButton(
          label: '',
          tooltip: progress.sound ? 'ปิดเสียง' : 'เปิดเสียง',
          pxIcon: progress.sound ? PxIcon.soundOn : PxIcon.soundOff,
          compact: true,
          variant: ButtonVariant.secondary,
          onPressed: () => ref.read(progressProvider.notifier).toggleSound(),
        ),
        const SizedBox(width: Space.x1),
        PixelButton(
          label: '',
          tooltip: 'ตั้งค่า',
          pxIcon: PxIcon.gear,
          compact: true,
          variant: ButtonVariant.secondary,
          sound: Sfx.panelOpen,
          onPressed: () => _go(const SettingsScreen()),
        ),
      ]),
    );

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: Stack(children: [
        // ฉากหลังเคลื่อนไหวตลอด แยก layer ไม่ให้ UI วาดใหม่ตาม
        if (data != null)
          Positioned.fill(child: RepaintBoundary(child: _StormIsland(data: data))),
        SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth > c.maxHeight && c.maxWidth >= 700;
            if (wide) {
              return Padding(
                padding: Space.all2,
                child: Column(children: [
                  topRow,
                  Expanded(
                    child: Row(children: [
                      SizedBox(
                        width: 400,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const BouncyLogo(size: 34),
                            const SizedBox(height: Space.x4),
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
              padding: Space.all2,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(children: [
                    topRow,
                    const SizedBox(height: Space.x2),
                    const BouncyLogo(),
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

/// ฉากหลัง: บ้านบนเกาะในคืนพายุ ฝนบาง ๆ ฟ้าแลบเป็นระยะ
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
    ..intensity = .3;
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
    _fx.intensity = .28 + math.sin(t * .6) * .08;
    if (t > _nextFlash) {
      _fx.lightning(Offset(-120 + _rng.nextDouble() * 240, -40));
      if (!Motion.reduced) AudioManager.instance.sfx(Sfx.thunder, volume: .35);
      _nextFlash = t + 5 + _rng.nextDouble() * 5;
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
        house: houseViewFor(widget.data, _design, wind: .35),
        rotation: 0,
        showGrid: false,
        wind: .35,
      ),
    );
  }
}

/// โลโก้เด้งเข้าแบบ squash & stretch แล้วลอยขึ้นลงเบา ๆ
class BouncyLogo extends StatefulWidget {
  const BouncyLogo({super.key, this.size = 30});
  final double size;

  @override
  State<BouncyLogo> createState() => _BouncyLogoState();
}

class _BouncyLogoState extends State<BouncyLogo> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 750));
  late final AnimationController _idle = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));

  // ตก → บี้แบน → ยืดสูง → เข้าที่
  static final _sy = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .72), weight: 12),
    TweenSequenceItem(tween: Tween(begin: .72, end: 1.12), weight: 18),
    TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0), weight: 30),
  ]);
  static final _dy = TweenSequence<double>([
    TweenSequenceItem(tween: Tween<double>(begin: -140, end: 0).chain(CurveTween(curve: Curves.easeIn)), weight: 40),
    TweenSequenceItem(tween: ConstantTween<double>(0), weight: 12),
    TweenSequenceItem(tween: Tween<double>(begin: 0, end: -14).chain(CurveTween(curve: Curves.easeOut)), weight: 18),
    TweenSequenceItem(tween: Tween<double>(begin: -14, end: 0).chain(CurveTween(curve: Curves.easeIn)), weight: 30),
  ]);

  @override
  void initState() {
    super.initState();
    if (Motion.reduced) {
      _in.value = 1;
      return;
    }
    _in.forward().then((_) {
      if (mounted) _idle.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _in.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_in, _idle]),
      child: Logo(size: widget.size),
      builder: (context, child) {
        final t = _in.value;
        final sy = _sy.transform(t);
        final float = Curves.easeInOut.transform(_idle.value) * 4;
        return Opacity(
          opacity: (t * 3).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, _dy.transform(t) - float),
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1 / math.sqrt(sy), sy, 1),
              child: child,
            ),
          ),
        );
      },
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
      const Shadow(color: DPColors.ink, offset: Offset(4, 4)),
      const Shadow(color: DPColors.ink, offset: Offset(-1, -1)),
    ];
    return Semantics(
      header: true,
      label: 'DisasterProof',
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(children: [
            Text('DISASTER',
                style: AppFonts.pixel(size: size, color: DPColors.cream)
                    .copyWith(shadows: shadow)),
            const SizedBox(height: Space.x1),
            Text('PROOF',
                style: AppFonts.pixel(size: size * 1.35, color: DPColors.gold)
                    .copyWith(shadows: shadow)),
          ]),
        ),
      ),
    );
  }
}
