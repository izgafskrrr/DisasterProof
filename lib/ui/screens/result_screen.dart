import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/audio_manager.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/scene_painter.dart';
import '../story/characters.dart';
import '../theme/colors.dart';
import '../theme/pixel_icons.dart';
import '../theme/pixel_widgets.dart';
import '../theme/tokens.dart';
import '../widgets/appear.dart';
import '../widgets/iso_scene_view.dart';
import '../widgets/pixel_route.dart';
import 'simulation_screen.dart';

/// หน้าผลการทดสอบ (GDD 3.5): คะแนนนับขึ้น ดาวเด้งทีละดวง คะแนนย่อย คำแนะนำ การ์ดความรู้
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key, required this.run});
  final TestRun run;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> with TickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// พลุพิกเซลตอนได้ 3 ดาว
  late final AnimationController _fireworks = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  RecordOutcome? _outcome;
  int? _previous;
  PartSlot? _highlight;
  double _hlUntil = 0;
  double _time = 0;

  // เสียงประกอบตามจังหวะแอนิเมชัน
  int _lastTick = 0;
  int _starsPlayed = 0;

  static const _scoreEnd = .45;
  static double starStart(int i) => .48 + i * .12;

  @override
  void initState() {
    super.initState();
    final session = ref.read(gameControllerProvider);
    _previous = session?.previousScore;
    final win = widget.run.score.stars >= 1;
    AudioManager.instance
      ..ambient(const {})
      ..music(win ? Music.resultWin : Music.resultLose);
    _anim.addListener(_sounds);
    if (Motion.reduced) {
      _anim.value = 1;
    } else {
      _anim.forward();
    }
    // บันทึกผลหลังเฟรมแรก (ห้ามแก้ provider ระหว่าง build)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final level = ref.read(gameControllerProvider)?.level;
      if (level == null || level.mode == LevelMode.sandbox) return;
      final s = widget.run.score;
      setState(() {
        _outcome = ref.read(progressProvider.notifier).record(level.id, s.total, s.stars);
      });
    });
  }

  void _sounds() {
    final v = _anim.value;
    final total = widget.run.score.total;
    // ติ๊กตามคะแนนที่นับขึ้น (ทุก 4 คะแนน)
    final shown = (total * _iv(0, _scoreEnd)).round();
    if (shown - _lastTick >= 4 || (shown == total && _lastTick != total)) {
      _lastTick = shown;
      AudioManager.instance.sfx(Sfx.tick);
    }
    // ดาวเด้งทีละดวง
    final stars = widget.run.score.stars;
    while (_starsPlayed < stars && v >= starStart(_starsPlayed)) {
      _starsPlayed++;
      AudioManager.instance.sfx(Sfx.star);
      if (_starsPlayed == 3 && !Motion.reduced) _fireworks.forward(from: 0);
    }
    if (v >= .7 && _outcome != null && _outcome!.coinsEarned > 0 && _lastTick >= 0) {
      _lastTick = -1 << 20; // เล่นเสียงเหรียญครั้งเดียว
      AudioManager.instance.sfx(Sfx.coin);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _fireworks.dispose();
    super.dispose();
  }

  double _iv(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((_anim.value - a) / (b - a)).clamp(0.0, 1.0));

  void _tapAdvice(Advice a) {
    if (a.part == null) return;
    AudioManager.instance.sfx(Sfx.click);
    setState(() {
      _highlight = a.part;
      _hlUntil = _time + 3;
    });
  }

  void _fix() {
    AudioManager.instance.music(Music.build);
    Navigator.of(context).pop();
  }

  void _retry() {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final s = ref.read(gameControllerProvider);
    if (s == null) return;
    final p = ref.read(progressProvider);
    final run = ctrl.runTest(
      attempt: p.attempts[s.level.id] ?? 0,
      previousBest: p.best[s.level.id],
    );
    replacePixel<void>(context, SimulationScreen(run: run));
  }

  Level? _nextLevel(GameData data, Level l) {
    final list = switch (l.mode) {
      LevelMode.story => data.storyLevels,
      LevelMode.challenge => data.challengeLevels,
      LevelMode.sandbox => const <Level>[],
    };
    final i = list.indexWhere((x) => x.id == l.id);
    if (i < 0 || i + 1 >= list.length) return null;
    return list[i + 1];
  }

  void _next(Level next) {
    AudioManager.instance
      ..sfx(Sfx.unlock)
      ..music(Music.build);
    ref.read(gameControllerProvider.notifier).start(next);
    Navigator.of(context).pop();
  }

  String _verdict(int stars, bool collapsed) {
    if (collapsed) return 'บ้านพังถล่ม! ลองเสริมฐานรากให้แข็งแรงขึ้นนะ';
    return switch (stars) {
      3 => 'ยอดเยี่ยม! บ้านนี้พร้อมรับภัยจริง',
      2 => 'ดีมาก! เหลืออีกนิดเดียวก็สมบูรณ์แบบ',
      1 => 'ผ่านแล้ว! แต่ยังปรับให้ดีขึ้นได้อีก',
      _ => 'บ้านยังไม่รอด ลองปรับแบบใหม่นะ',
    };
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(gameDataProvider).requireValue;
    final session = ref.watch(gameControllerProvider);
    final level = session?.level;
    final run = widget.run;
    final r = run.result;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final blinkOn = _highlight != null && _time < _hlUntil && (_time * 4).floor().isEven;
    final model = SceneModel(
      heights: run.design.heights,
      elements: run.design.elements,
      house: houseViewFor(
        data,
        run.design,
        hp: r.finalHp,
        collapsed: r.collapsed,
        highlight: _time < _hlUntil ? _highlight : null,
        highlightOn: blinkOn,
        skin: ref.watch(progressProvider).skin,
      ),
      rotation: session?.rotation ?? 0,
      showGrid: false,
    );
    final scene = RepaintBoundary(
      child: IsoSceneView(
        model: model,
        interactive: false,
        onTick: (t) {
          _time = t;
          if (_highlight == null) return;
          setState(() {
            if (t > _hlUntil) _highlight = null;
          });
        },
      ),
    );

    final next = level == null ? null : _nextLevel(data, level);
    final passed = run.score.stars >= 1;
    final buttons = Row(
      children: [
        Expanded(
          child: PixelButton(
            label: 'แก้แบบ',
            pxIcon: PxIcon.hammer,
            expand: true,
            compact: true,
            variant: ButtonVariant.secondary,
            sound: Sfx.back,
            onPressed: _fix,
          ),
        ),
        const SizedBox(width: Space.x1),
        Expanded(
          child: PixelButton(
            label: 'ทดสอบซ้ำ',
            pxIcon: PxIcon.rotate,
            expand: true,
            compact: true,
            variant: next == null || !passed ? ButtonVariant.primary : ButtonVariant.secondary,
            onPressed: _retry,
          ),
        ),
        if (next != null) ...[
          const SizedBox(width: Space.x1),
          Expanded(
            child: PixelButton(
              label: 'ถัดไป',
              pxIcon: PxIcon.play,
              expand: true,
              compact: true,
              enabled: passed,
              onDisabledTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ต้องได้อย่างน้อย 1 ดาวก่อนนะ')),
              ),
              onPressed: () => _next(next),
            ),
          ),
        ],
      ],
    );

    final body = AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final details = _Details(state: this, data: data, level: level);
        if (wide) {
          return Row(
            children: [
              Expanded(flex: 5, child: scene),
              SizedBox(
                width: math.min(480, MediaQuery.sizeOf(context).width * .48),
                child: Padding(
                  padding: Space.all2,
                  child: Column(
                    children: [
                      Expanded(child: SingleChildScrollView(child: details)),
                      const SizedBox(height: Space.x2),
                      buttons,
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * .26, child: scene),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(Space.x2, 0, Space.x2, Space.x1),
                child: details,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.x2, 0, Space.x2, Space.x2),
              child: buttons,
            ),
          ],
        );
      },
    );

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: Stack(children: [
        SafeArea(child: body),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _fireworks,
                builder: (context, _) => _fireworks.isAnimating
                    ? CustomPaint(painter: _FireworksPainter(_fireworks.value))
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.state, required this.data, required this.level});
  final _ResultScreenState state;
  final GameData data;
  final Level? level;

  @override
  Widget build(BuildContext context) {
    final run = state.widget.run;
    final s = run.score;
    final shown = (s.total * state._iv(0, _ResultScreenState._scoreEnd)).round();
    final outcome = state._outcome;
    final prev = state._previous;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // คะแนนรวม + ดาว
        PixelPanel(
          tone: PanelTone.raised,
          child: Column(
            children: [
              if (level != null)
                Text(level!.nameTh, textAlign: TextAlign.center, style: AppText.small()),
              const SizedBox(height: Space.half),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [for (var i = 0; i < 3; i++) _star(i, s.stars)],
              ),
              const SizedBox(height: Space.x1),
              Text('$shown', style: AppText.pixel(size: 40, color: DPColors.gold)),
              Text('คะแนน / 100', style: AppText.small()),
              if (prev != null) ...[
                const SizedBox(height: Space.x1),
                _compare(prev, s.total),
              ],
              const SizedBox(height: Space.x1),
              Opacity(
                opacity: state._iv(.55, .75),
                child: Text(
                  state._verdict(s.stars, run.result.collapsed),
                  textAlign: TextAlign.center,
                  style: AppText.body(weight: FontWeight.w600).copyWith(height: 1.4),
                ),
              ),
              if (outcome != null && outcome.coinsEarned > 0) ...[
                const SizedBox(height: Space.x1),
                Transform.scale(
                  scale: Motion.enter.transform(state._iv(.7, .85, Curves.linear)),
                  child: Center(
                    child: PixelBadge(text: '+${outcome.coinsEarned} เหรียญ', pxIcon: PxIcon.coin),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.x2),
        // คะแนนย่อย
        PixelPanel(
          child: Column(
            children: [
              _sub('โครงสร้าง', PxIcon.home, s.structure, .30),
              _sub('รับมือภัย', PxIcon.check, s.hazard, .38),
              _sub(
                level?.budget == null
                    ? 'งบ (ไม่จำกัด)'
                    : 'งบ ${s.spent}/${level!.budget}',
                PxIcon.coin,
                s.budget,
                .46,
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.x2),
        // คำแนะนำจากวิศวกร (เลื่อนเข้าทีละข้อ)
        if (run.advice.isNotEmpty)
          PixelPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Portrait(
                      speaker: Speaker.engineer,
                      mood: s.stars >= 2 ? Mood.happy : Mood.worried,
                      size: 44,
                    ),
                    const SizedBox(width: Space.x1),
                    Expanded(
                      child: Text(
                        '${Speaker.engineer.name} แนะนำ',
                        style: AppText.body(color: DPColors.teal, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.x1),
                for (final (i, a) in run.advice.indexed)
                  Appear(
                    index: i,
                    delay: const Duration(milliseconds: 1500),
                    offset: const Offset(48, 0),
                    child: _advice(a),
                  ),
                Text('แตะคำแนะนำเพื่อดูส่วนที่ต้องแก้บนบ้าน', style: AppText.small()),
              ],
            ),
          ),
        const SizedBox(height: Space.x2),
        // การ์ดความรู้
        PixelPanel(
          tone: PanelTone.raised,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const PixelIcon(PxIcon.book, color: DPColors.gold, size: 20),
                  const SizedBox(width: Space.x1),
                  Expanded(
                    child: Text(
                      'การ์ดความรู้: ${run.card.title}',
                      style: AppText.body(color: DPColors.gold, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.half),
              Text(run.card.text, style: AppText.body().copyWith(height: 1.45)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _star(int i, int stars) {
    final start = _ResultScreenState.starStart(i);
    final k = state._iv(start, start + .18, Curves.linear);
    final on = i < stars;
    final scale = on ? Motion.enter.transform(k) : 1.0;
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        // ประกายรอบดาวตอนเด้งเข้า
        if (on && k > 0 && k < 1)
          Positioned.fill(child: CustomPaint(painter: _SparklePainter(k))),
        Transform.scale(
          scale: scale,
          child: PixelIcon(on ? PxIcon.star : PxIcon.starEmpty,
              size: 40, semanticLabel: on ? 'ได้ดาว' : 'ยังไม่ได้ดาว'),
        ),
      ]),
    );
  }

  Widget _compare(int prev, int now) {
    final diff = now - prev;
    final col = diff > 0
        ? DPColors.ok
        : diff < 0
            ? DPColors.dangerText
            : DPColors.muted;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.x1,
      children: [
        Text('ก่อนหน้า $prev', style: AppText.small()),
        const Text('→', style: TextStyle(color: DPColors.muted)),
        Text('ครั้งนี้ $now', style: AppText.small(color: DPColors.cream, weight: FontWeight.w700)),
        Text(diff > 0 ? '(+$diff)' : '($diff)', style: AppText.number(size: 13, color: col)),
      ],
    );
  }

  Widget _sub(String label, PxIcon icon, int v, double start) {
    final k = state._iv(start, start + .25);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.half),
      child: Row(
        children: [
          PixelIcon(icon, size: 18, color: DPColors.gold),
          const SizedBox(width: Space.x1),
          SizedBox(
            width: 112,
            child: Text(label, style: AppText.small(color: DPColors.cream).copyWith(height: 1.35)),
          ),
          Expanded(child: PixelBar(value: v / 100 * k, height: 14)),
          SizedBox(
            width: 36,
            child: Text(
              '${(v * k).round()}',
              textAlign: TextAlign.right,
              style: AppText.number(size: 14, color: PixelBar.hpColor(v / 100)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _advice(Advice a) {
    final sel = state._highlight == a.part && a.part != null;
    final suggest = a.suggest == null ? null : data.materials[a.suggest];
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.x1),
      child: Semantics(
        button: a.part != null,
        child: GestureDetector(
          onTap: () => state._tapAdvice(a),
          child: CustomPaint(
            painter: PixelFramePainter(
              fill: sel ? DPColors.panelHi : DPColors.panelLo,
              border: sel ? DPColors.gold : DPColors.ink,
              px: 2,
              shadowOffset: 0,
              bevel: false,
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.x1 + 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PixelIcon(a.part == null ? PxIcon.info : PxIcon.part(a.part!),
                      size: 18, color: DPColors.gold),
                  const SizedBox(width: Space.x1),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.text, style: AppText.small(color: DPColors.cream).copyWith(height: 1.45)),
                        if (suggest != null)
                          Text('ลองใช้: ${suggest.nameTh}',
                              style: AppText.small(color: DPColors.teal).copyWith(height: 1.45)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ประกายพิกเซล 8 ทิศรอบดาว
class _SparklePainter extends CustomPainter {
  _SparklePainter(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = 14 + k * 26;
    final p = Paint()..color = DPColors.cream.withValues(alpha: 1 - k);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + .3;
      final o = c + Offset(math.cos(a), math.sin(a)) * r;
      final s = i.isEven ? 4.0 : 3.0;
      canvas.drawRect(Rect.fromCenter(center: o, width: s, height: s), p);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.k != k;
}

/// พลุพิกเซล (คำนวณจากเวลา ไม่ต้องเก็บอนุภาค)
class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.t);
  final double t;

  static const _colors = [DPColors.gold, DPColors.cream, DPColors.teal, DPColors.fire];

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(42);
    const bursts = 6;
    for (var b = 0; b < bursts; b++) {
      final start = b * .12;
      final k = (t - start) / .55;
      if (k <= 0 || k >= 1) {
        rng.nextDouble();
        rng.nextDouble();
        continue;
      }
      final center = Offset(
        size.width * (.15 + rng.nextDouble() * .7),
        size.height * (.12 + rng.nextDouble() * .35),
      );
      final color = _colors[b % _colors.length];
      final ease = Curves.easeOutCubic.transform(k);
      final paint = Paint()..color = color.withValues(alpha: (1 - k).clamp(0.0, 1.0));
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi * 2 / 16;
        final o = center +
            Offset(math.cos(a), math.sin(a)) * (ease * 70) +
            Offset(0, k * k * 40); // ตกลงตามแรงโน้มถ่วง
        final s = k < .6 ? 5.0 : 3.0;
        canvas.drawRect(
            Rect.fromLTWH((o.dx / 2).floorToDouble() * 2, (o.dy / 2).floorToDouble() * 2, s, s),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => old.t != t;
}
