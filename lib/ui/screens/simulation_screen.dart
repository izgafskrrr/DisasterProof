import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Simulation;

import '../../core/engine/simulation.dart';
import '../../core/iso/iso_math.dart';
import '../../core/models/part_slot.dart';
import '../../services/sound_service.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/fx_painter.dart';
import '../painters/house_painter.dart';
import '../painters/iso_draw.dart';
import '../painters/scene_painter.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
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

  List<SimFrame> get frames => widget.run.result.frames;

  @override
  void initState() {
    super.initState();
    _applyHazard(frames.first);
    _banner = frames.first.hazard.th;
    _bannerT = 1.6;
    SoundService.instance.play(Music.disaster);
    if (frames.first.hazard == Hazard.flood) SoundService.instance.sfx(Sfx.water);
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
          if (f.hazard == Hazard.flood) SoundService.instance.sfx(Sfx.water);
        case SimEventType.lightning:
          _fx.lightning(partAnchor(draw, hv, PartSlot.roof));
          SoundService.instance.sfx(Sfx.thunder);
        case SimEventType.lightningBlocked:
          _fx.lightning(partAnchor(draw, hv, PartSlot.roof) + const Offset(0, -24));
          SoundService.instance.sfx(Sfx.thunder);
        case SimEventType.roofTorn:
          final roof = hv.mats[PartSlot.roof];
          _fx.debris(partAnchor(draw, hv, PartSlot.roof),
              roof == null ? DPColors.muted : materialColor(roof.id), n: 18);
          SoundService.instance.sfx(Sfx.breakPart);
        case SimEventType.windowBroken:
          _fx.debris(partAnchor(draw, hv, PartSlot.window), DPColors.foam, n: 8);
          SoundService.instance.sfx(Sfx.breakPart);
        case SimEventType.wallCrack:
        case SimEventType.destroyed:
          final p = e.part ?? PartSlot.wall;
          final m = hv.mats[p];
          _fx.debris(partAnchor(draw, hv, p),
              m == null ? DPColors.muted : materialColor(m.id), n: 6);
        case SimEventType.collapse:
          final w = hv.mats[PartSlot.wall];
          _fx.debris(partAnchor(draw, hv, PartSlot.wall),
              w == null ? DPColors.muted : materialColor(w.id), n: 30);
          _banner = 'บ้านพัง!';
          SoundService.instance.sfx(Sfx.breakPart);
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
    }
  }

  void _goResult() {
    if (!mounted) return;
    if (_left) return;
    _left = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultScreen(run: widget.run)));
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
    return Scaffold(
      backgroundColor: DPColors.bg,
      body: Stack(children: [
        Positioned.fill(
          child: IsoSceneView(
            model: model,
            fx: _fx,
            interactive: false,
            onTick: _onTick,
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              PixelPanel(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(children: [
                  Row(children: [
                    Icon(disasterIcons[b.hazard], color: DPColors.gold, size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${b.hazard.th} · ${b.severity.th}',
                          style: AppFonts.thai(size: 15, weight: FontWeight.w600)),
                    ),
                    const Icon(Icons.timer, size: 16, color: DPColors.muted),
                    const SizedBox(width: 4),
                    Text('${_simT.toStringAsFixed(1)} / 30 วิ',
                        style: AppFonts.mono(size: 13)),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    Text('House Integrity',
                        style: AppFonts.pixel(size: 8, color: DPColors.cream)),
                    const SizedBox(width: 8),
                    Expanded(child: PixelBar(value: integrity / 100, height: 16)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 34,
                      child: Text('${integrity.round()}',
                          textAlign: TextAlign.right,
                          style: AppFonts.mono(
                              size: 15, color: PixelBar.hpColor(integrity / 100))),
                    ),
                  ]),
                ]),
              ),
              const Spacer(),
              if (_banner != null && _bannerT > 0)
                Opacity(
                  opacity: _bannerT.clamp(0.0, 1.0),
                  child: PixelPanel(
                    color: DPColors.panelHi,
                    child: Text(_banner!,
                        style: AppFonts.thai(
                            size: 24, weight: FontWeight.w700, color: DPColors.gold)),
                  ),
                ),
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                PixelButton(
                  label: '2×',
                  pixelFont: true,
                  compact: true,
                  color: _speed > 1 ? DPColors.gold : DPColors.panelHi,
                  textColor: _speed > 1 ? DPColors.ink : DPColors.cream,
                  onPressed: () => setState(() => _speed = _speed > 1 ? 1 : 2),
                ),
                const SizedBox(width: 8),
                PixelButton(
                  label: 'ข้าม',
                  icon: Icons.skip_next,
                  compact: true,
                  color: DPColors.panelHi,
                  textColor: DPColors.cream,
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
