import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/sound_service.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/scene_painter.dart';
import '../story/characters.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import '../widgets/iso_scene_view.dart';
import 'simulation_screen.dart';

/// หน้าผลการทดสอบ (GDD 3.5): คะแนนนับขึ้น ดาว คะแนนย่อย คำแนะนำ การ์ดความรู้
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key, required this.run});
  final TestRun run;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  RecordOutcome? _outcome;
  int? _previous;
  PartSlot? _highlight;
  double _hlUntil = 0;
  double _time = 0;

  @override
  void initState() {
    super.initState();
    final session = ref.read(gameControllerProvider);
    _previous = session?.previousScore;
    _anim.forward();
    SoundService.instance
      ..play(Music.build)
      ..sfx(widget.run.score.stars >= 1 ? Sfx.win : Sfx.lose);
    // บันทึกผลหลังเฟรมแรก (ห้ามแก้ provider ระหว่าง build)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final level = ref.read(gameControllerProvider)?.level;
      if (level == null || level.mode == LevelMode.sandbox) return;
      final s = widget.run.score;
      setState(() {
        _outcome = ref
            .read(progressProvider.notifier)
            .record(level.id, s.total, s.stars);
      });
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  double _iv(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((_anim.value - a) / (b - a)).clamp(0.0, 1.0));

  void _tapAdvice(Advice a) {
    if (a.part == null) return;
    setState(() {
      _highlight = a.part;
      _hlUntil = _time + 3;
    });
  }

  void _fix() => Navigator.of(context).pop();

  void _retry() {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final s = ref.read(gameControllerProvider);
    if (s == null) return;
    final p = ref.read(progressProvider);
    final run = ctrl.runTest(
      attempt: p.attempts[s.level.id] ?? 0,
      previousBest: p.best[s.level.id],
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => SimulationScreen(run: run)),
    );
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

    final blinkOn =
        _highlight != null && _time < _hlUntil && (_time * 4).floor().isEven;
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
    final scene = IsoSceneView(
      model: model,
      interactive: false,
      onTick: (t) {
        _time = t;
        if (_highlight == null) return;
        setState(() {
          if (t > _hlUntil) _highlight = null;
        });
      },
    );

    final next = level == null ? null : _nextLevel(data, level);
    final passed = run.score.stars >= 1;
    final buttons = Row(
      children: [
        Expanded(
          child: PixelButton(
            label: 'แก้แบบ',
            icon: Icons.build,
            expand: true,
            compact: true,
            color: DPColors.panelHi,
            textColor: DPColors.cream,
            onPressed: _fix,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: PixelButton(
            label: 'ทดสอบซ้ำ',
            icon: Icons.replay,
            expand: true,
            compact: true,
            color: DPColors.teal,
            onPressed: _retry,
          ),
        ),
        if (next != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: PixelButton(
              label: 'ถัดไป',
              icon: Icons.arrow_forward,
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

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final details = _Details(state: this, data: data, level: level);
            if (wide) {
              return Row(
                children: [
                  Expanded(flex: 5, child: scene),
                  SizedBox(
                    width: math.min(
                      480,
                      MediaQuery.sizeOf(context).width * .48,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(child: details),
                          ),
                          const SizedBox(height: 10),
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
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * .28,
                  child: scene,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: details,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: buttons,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.state,
    required this.data,
    required this.level,
  });
  final _ResultScreenState state;
  final GameData data;
  final Level? level;

  @override
  Widget build(BuildContext context) {
    final run = state.widget.run;
    final s = run.score;
    final shown = (s.total * state._iv(0, .45)).round();
    final outcome = state._outcome;
    final prev = state._previous;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // คะแนนรวม + ดาว
        PixelPanel(
          child: Column(
            children: [
              if (level != null)
                Text(
                  level!.nameTh,
                  textAlign: TextAlign.center,
                  style: AppFonts.thai(size: 14, color: DPColors.muted),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [for (var i = 0; i < 3; i++) _star(i, s.stars)],
              ),
              const SizedBox(height: 6),
              Text(
                '$shown',
                style: AppFonts.pixel(size: 40, color: DPColors.gold),
              ),
              Text(
                'คะแนน / 100',
                style: AppFonts.thai(size: 12, color: DPColors.muted),
              ),
              if (prev != null) ...[
                const SizedBox(height: 6),
                _compare(prev, s.total),
              ],
              const SizedBox(height: 6),
              Text(
                state._verdict(s.stars, run.result.collapsed),
                textAlign: TextAlign.center,
                style: AppFonts.thai(size: 15, weight: FontWeight.w600),
              ),
              if (outcome != null && outcome.coinsEarned > 0) ...[
                const SizedBox(height: 6),
                Center(
                  child: PixelBadge(
                    text: '+${outcome.coinsEarned} เหรียญ',
                    icon: Icons.monetization_on,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        // คะแนนย่อย
        PixelPanel(
          child: Column(
            children: [
              _sub('โครงสร้าง', Icons.home, s.structure, .30),
              _sub('รับมือภัย', Icons.shield, s.hazard, .38),
              _sub(
                level?.budget == null
                    ? 'งบประมาณ (ไม่จำกัด)'
                    : 'งบประมาณ ${s.spent}/${level!.budget}',
                Icons.savings,
                s.budget,
                .46,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // คำแนะนำจากวิศวกร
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${Speaker.engineer.name} แนะนำ',
                        style: AppFonts.thai(
                          size: 15,
                          weight: FontWeight.w700,
                          color: DPColors.teal,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final a in run.advice) _advice(a),
                Text(
                  'แตะคำแนะนำเพื่อดูส่วนที่ต้องแก้บนบ้าน',
                  style: AppFonts.thai(size: 11, color: DPColors.muted),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        // การ์ดความรู้
        PixelPanel(
          color: DPColors.panelHi,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.menu_book, color: DPColors.gold, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'การ์ดความรู้: ${run.card.title}',
                      style: AppFonts.thai(
                        size: 14,
                        weight: FontWeight.w700,
                        color: DPColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(run.card.text, style: AppFonts.thai(size: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _star(int i, int stars) {
    final k = state._iv(.48 + i * .12, .66 + i * .12, Curves.elasticOut);
    final on = i < stars;
    return Transform.scale(
      scale: on ? k : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(
          on ? Icons.star : Icons.star_border,
          size: 40,
          color: on ? DPColors.gold : DPColors.muted,
        ),
      ),
    );
  }

  Widget _compare(int prev, int now) {
    final diff = now - prev;
    final col = diff > 0
        ? DPColors.ok
        : diff < 0
        ? DPColors.danger
        : DPColors.muted;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ก่อนหน้า $prev',
          style: AppFonts.thai(size: 13, color: DPColors.muted),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.arrow_forward, size: 16, color: DPColors.muted),
        ),
        Text(
          'ครั้งนี้ $now',
          style: AppFonts.thai(size: 13, weight: FontWeight.w700),
        ),
        const SizedBox(width: 6),
        Text(
          diff > 0 ? '(+$diff)' : '($diff)',
          style: AppFonts.mono(size: 13, color: col),
        ),
      ],
    );
  }

  Widget _sub(String label, IconData icon, int v, double start) {
    final k = state._iv(start, start + .25);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: DPColors.gold),
          const SizedBox(width: 6),
          SizedBox(
            width: 130,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.thai(size: 13),
            ),
          ),
          Expanded(child: PixelBar(value: v / 100 * k, height: 14)),
          SizedBox(
            width: 36,
            child: Text(
              '${(v * k).round()}',
              textAlign: TextAlign.right,
              style: AppFonts.mono(size: 13, color: PixelBar.hpColor(v / 100)),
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
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: () => state._tapAdvice(a),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: sel ? DPColors.panelHi : DPColors.panelLo,
            border: Border.all(
              color: sel ? DPColors.gold : DPColors.ink,
              width: 2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                a.part == null ? Icons.lightbulb : Icons.my_location,
                size: 16,
                color: DPColors.gold,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.text, style: AppFonts.thai(size: 13)),
                    if (suggest != null)
                      Text(
                        'ลองใช้: ${suggest.nameTh}',
                        style: AppFonts.thai(size: 12, color: DPColors.teal),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
