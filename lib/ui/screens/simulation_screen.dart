import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Simulation;

import '../../core/engine/simulation.dart';
import '../../core/iso/iso_math.dart';
import '../../core/models/part_slot.dart';
import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/fx_painter.dart';
import '../painters/house_painter.dart';
import '../painters/iso_draw.dart';
import '../painters/scene_painter.dart';
import '../widgets/pixel_route.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import '../widgets/iso_scene_view.dart';
import 'disaster_select_screen.dart';
import 'result_screen.dart';

/// หน้าจำลองภัย (GDD 3.4, 4, 5): เล่น SimFrame ที่คำนวณไว้แล้วด้วย Ticker 60fps
class SimulationScreen extends ConsumerStatefulWidget {
  const SimulationScreen({super.key, required this.run});
  final TestRun run;

  @override
  ConsumerState<SimulationScreen> createState() => _SimulationScreenState();
}

class _SimulationScreenState extends ConsumerState<SimulationScreen> {
  final _fx = DisasterFx();
  double _simT = 0;
  double? _last;
  double _speed = 1;
  int _frame = 0;
  bool _finished = false;
  bool _left = false;
  String? _banner;
  double _bannerT = 0;

  /// ชิ้นส่วนที่เพิ่งโดน (1 → 0) ใช้กะพริบแดง
  final Map<PartSlot, double> _hurt = {};

  List<SimFrame> get frames => widget.run.result.frames;

  @override
  void initState() {
    super.initState();
    _applyHazard(frames.first);
    _banner = frames.first.hazard.th;
    _bannerT = 1.6;
    AudioManager.instance
      ..music(Music.disaster)
      ..ambient(Sfx.ambientFor(frames.first.hazard));
  }

  @override
  void dispose() {
    AudioManager.instance.ambient(const {});
    super.dispose();
  }

  void _applyHazard(SimFrame f) {
    _fx.hazard = f.hazard;
    _fx.severity = f.severity.level;
  }

  HouseView _houseView(SimFrame a, SimFrame b, double k) {
    final data = ref.read(gameDataProvider).requireValue;
    final d = widget.run.design;
    final hp = {
      for (final p in PartSlot.structural)
        p: lerpDouble(a.hp[p], b.hp[p], k)!,
    };
    final probe = houseViewFor(data, d);
    final water = lerpDouble(a.waterLevel, b.waterLevel, k)!;
    final wet = b.hazard == Hazard.flood
        ? ((water - probe.floorZ) / (probe.wallTop - probe.floorZ)).clamp(0.0, 1.0)
        : 0.0;
    final front = lerpDouble(a.fireFront, b.fireFront, k)!;
    final burning = b.hazard == Hazard.fire
        ? (front - d.distanceToEdge + .5).clamp(0.0, 1.0)
        : 0.0;
    return houseViewFor(
      data,
      d,
      hp: hp,
      collapsed: b.collapsed && k > .5 || a.collapsed,
      skin: ref.read(progressProvider).skin,
      wind: b.hazard == Hazard.storm ? b.intensity : 0,
      wet: wet,
      burning: burning,
      hurt: Map.of(_hurt),
    );
  }

  void _onTick(double t) {
    final dt = _last == null ? 0.0 : math.min(.1, t - _last!);
    _last = t;
    if (_finished) {
      _fx.update(dt);
      return;
    }
    _simT = math.min(Simulation.duration, _simT + dt * _speed);
    final target = (_simT / Simulation.tick).floor().clamp(0, frames.length - 1);
    while (_frame < target) {
      _frame++;
      _onFrame(frames[_frame]);
    }
    _fx.update(dt * _speed);
    for (final p in _hurt.keys.toList()) {
      final v = _hurt[p]! - dt * 1.4;
      if (v <= 0) {
        _hurt.remove(p);
      } else {
        _hurt[p] = v;
      }
    }
    if (_bannerT > 0) _bannerT -= dt;
    if (_simT >= Simulation.duration && !_finished) {
      _finished = true;
      Future.delayed(const Duration(milliseconds: 900), _goResult);
    }
    if (mounted) setState(() {});
  }

  void _onFrame(SimFrame f) {
    final data = ref.read(gameDataProvider).requireValue;
    final draw = IsoDraw(const IsoMath()
        .rotated(ref.read(gameControllerProvider)?.rotation ?? 0));
    final hv = houseViewFor(data, widget.run.design);
    for (final e in f.events) {
      switch (e.type) {
        case SimEventType.hazardStart:
          _applyHazard(f);
          _banner = f.hazard.th;
          _bannerT = 1.6;
          AudioManager.instance
            ..ambient(Sfx.ambientFor(f.hazard))
            ..sfx(Sfx.forHazard(f.hazard));
        case SimEventType.lightning:
          _fx.lightning(partAnchor(draw, hv, PartSlot.roof));
          AudioManager.instance.sfx(Sfx.thunder);
        case SimEventType.lightningBlocked:
          _fx.lightning(partAnchor(draw, hv, PartSlot.roof) + const Offset(0, -24));
          AudioManager.instance.sfx(Sfx.thunder);
        case SimEventType.roofTorn:
          final roof = hv.mats[PartSlot.roof];
          _fx.debris(partAnchor(draw, hv, PartSlot.roof),
              roof == null ? DPColors.muted : materialColor(roof.id), n: 18);
          AudioManager.instance.sfx(Sfx.woodBreak);
          _fx.bump(.5);
        case SimEventType.windowBroken:
          _fx.debris(partAnchor(draw, hv, PartSlot.window), DPColors.foam, n: 8);
          AudioManager.instance.sfx(Sfx.glassBreak);
          _fx.bump(.25);
        case SimEventType.wallCrack:
        case SimEventType.destroyed:
          final p = e.part ?? PartSlot.wall;
          final m = hv.mats[p];
          _fx.debris(partAnchor(draw, hv, p),
              m == null ? DPColors.muted : materialColor(m.id), n: 6);
          AudioManager.instance.sfx(Sfx.woodBreak, volume: e.type == SimEventType.destroyed ? 1 : .5);
          _hurt[p] = 1;
        case SimEventType.collapse:
          final w = hv.mats[PartSlot.wall];
          _fx.debris(partAnchor(draw, hv, PartSlot.wall),
              w == null ? DPColors.muted : materialColor(w.id), n: 30);
          _banner = 'บ้านพัง!';
          UiFeedback.heavy(Sfx.collapse);
          _fx.bump(1);
          _bannerT = 2;
        default:
          break;
      }
    }
    // ตัวเลขความเสียหายเด้ง (2 ส่วนที่โดนหนักสุดใน tick นี้)
    final hits = f.damage.entries.where((e) => e.value >= 1).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final h in hits.take(2)) {
      _fx.damageNumber(partAnchor(draw, hv, h.key), h.value.round());
      _hurt[h.key] = 1;
      if (h.value >= 6) _fx.bump(math.min(.4, h.value / 40));
    }
  }

  void _goResult() {
    if (!mounted) return;
    if (_left) return;
    _left = true;
    AudioManager.instance.ambient(const {});
    replacePixel<void>(context, ResultScreen(run: widget.run));
  }

  void _skip() {
    setState(() {
      while (_frame < frames.length - 1) {
        _frame++;
      }
      _simT = Simulation.duration;
      _finished = true;
    });
    _goResult();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameControllerProvider);
    final i = (_simT / Simulation.tick).floor().clamp(0, frames.length - 1);
    final a = frames[i];
    final b = frames[math.min(i + 1, frames.length - 1)];
    final k = ((_simT - i * Simulation.tick) / Simulation.tick).clamp(0.0, 1.0);
    _fx.intensity = lerpDouble(a.intensity, b.intensity, k)! *
        (_finished ? 0 : 1);
    final integrity = lerpDouble(a.integrity, b.integrity, k)!;
    final d = widget.run.design;
    final model = SceneModel(
      heights: d.heights,
      elements: d.elements,
      house: _houseView(a, b, k),
      rotation: session?.rotation ?? 0,
      showGrid: false,
      waterLevel: b.hazard == Hazard.flood
          ? lerpDouble(a.waterLevel, b.waterLevel, k)
          : null,
      fireFront: b.hazard == Hazard.fire
          ? lerpDouble(a.fireFront, b.fireFront, k)
          : null,
      wind: b.hazard == Hazard.storm ? _fx.intensity : 0,
    );
    final bannerK = (_bannerT / 1.6).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: DPColors.bg,
      body: Stack(children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: IsoSceneView(
              model: model,
              fx: _fx,
              interactive: false,
              onTick: _onTick,
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: Space.all2,
            child: Column(children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: PixelPanel(
                    padding: const EdgeInsets.fromLTRB(Space.x2, Space.x1, Space.x2, Space.x1 + 2),
                    child: Column(children: [
                      Row(children: [
                        PixelIcon(disasterIcons[b.hazard]!,
                            size: 22, color: hazardTint[b.hazard], semanticLabel: b.hazard.th),
                        const SizedBox(width: Space.x1),
                        Expanded(
                          child: Text('${b.hazard.th} · ${b.severity.th}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(weight: FontWeight.w600).copyWith(height: 1.35)),
                        ),
                        Text('${_simT.toStringAsFixed(1)} / 30 วิ', style: AppText.number(size: 14)),
                      ]),
                      const SizedBox(height: Space.x1),
                      Row(children: [
                        Text('HP', style: AppText.pixel(size: 10)),
                        const SizedBox(width: Space.x1),
                        Expanded(
                          child: PixelBar(value: integrity / 100, height: 16, trail: true),
                        ),
                        const SizedBox(width: Space.x1),
                        SizedBox(
                          width: 36,
                          child: Text('${integrity.round()}',
                              textAlign: TextAlign.right,
                              style: AppText.number(
                                  size: 16, color: PixelBar.hpColor(integrity / 100))),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ),
              const Spacer(),
              if (_banner != null && _bannerT > 0)
                Opacity(
                  opacity: bannerK.clamp(0.0, 1.0),
                  child: Transform.scale(
                    // เด้งเข้าตอนเริ่ม (easeOutBack) แล้วจางออก
                    scale: Motion.reduced
                        ? 1
                        : .6 + .4 * Motion.enter.transform(((1 - bannerK) * 5).clamp(0.0, 1.0)),
                    child: PixelPanel(
                      tone: PanelTone.raised,
                      borderColor: DPColors.gold,
                      child: Text(_banner!,
                          style: AppText.display(color: DPColors.gold).copyWith(height: 1.35)),
                    ),
                  ),
                ),
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                PixelButton(
                  label: '2×',
                  tooltip: 'เร่งความเร็ว',
                  pixelFont: true,
                  compact: true,
                  variant: ButtonVariant.secondary,
                  selected: _speed > 1,
                  onPressed: () => setState(() => _speed = _speed > 1 ? 1 : 2),
                ),
                const SizedBox(width: Space.x1),
                PixelButton(
                  label: 'ข้าม',
                  pxIcon: PxIcon.play,
                  compact: true,
                  variant: ButtonVariant.secondary,
                  onPressed: _finished ? null : _skip,
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
