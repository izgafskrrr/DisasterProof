import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../story/tutorial_target.dart';
import '../widgets/pixel_route.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import 'simulation_screen.dart';

/// ไอคอนพิกเซลของแต่ละภัย
const disasterIcons = {
  Hazard.storm: PxIcon.wind,
  Hazard.flood: PxIcon.water,
  Hazard.quake: PxIcon.quake,
  Hazard.fire: PxIcon.fire,
};

const disasterTint = {
  Hazard.storm: Color(0xFF5F8FB8),
  Hazard.flood: Color(0xFF2F78A8),
  Hazard.quake: Color(0xFFB4834A),
  Hazard.fire: Color(0xFFD9602F),
};

/// หน้าเลือกภัย (GDD หัวข้อ 4) — เนื้อเรื่อง/ท้าทาย เกมเลือกภัยให้, Sandbox เลือกเอง
class DisasterSelectScreen extends ConsumerStatefulWidget {
  const DisasterSelectScreen({super.key});

  @override
  ConsumerState<DisasterSelectScreen> createState() =>
      _DisasterSelectScreenState();
}

class _DisasterSelectScreenState extends ConsumerState<DisasterSelectScreen> {
  final _picked = <Hazard>[];
  Severity _sev = Severity.medium;

  @override
  void initState() {
    super.initState();
    final s = ref.read(gameControllerProvider);
    if (s != null) {
      _picked.addAll(s.level.hazards.map((h) => h.hazard));
      _sev = s.level.hazards.first.severity;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameControllerProvider);
    if (session == null) return const SizedBox();
    final free = session.level.mode == LevelMode.sandbox;
    final steps = free
        ? [for (final h in _picked) HazardStep(h, _sev)]
        : session.level.hazards;

    void start() {
      if (steps.isEmpty) return;
      ref.read(tutorialFocusProvider.notifier).set(null);
      final ctrl = ref.read(gameControllerProvider.notifier);
      if (free) ctrl.setHazards(steps);
      final progress = ref.read(progressProvider);
      final run = ctrl.runTest(
        attempt: progress.attempts[session.level.id] ?? 0,
        previousBest: progress.best[session.level.id],
      );
      replacePixel<void>(context, SimulationScreen(run: run));
    }

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          const PixelHeader(title: 'เลือกภัยพิบัติ'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              free
                  ? 'Sandbox: เลือกภัยได้หลายชนิด (ตามลำดับที่แตะ) และระดับความแรง'
                  : 'ด่านนี้กำหนดภัยไว้แล้ว: ${steps.map((s) => '${s.hazard.th} (${s.severity.th})').join(' → ')}',
              style: AppText.small().copyWith(height: 1.4),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 900 ? 4 : 2;
              final cardW = (c.maxWidth - 32 - (cols - 1) * 10) / cols;
              final rows = (4 / cols).ceil();
              final cardH = ((c.maxHeight - 24) / rows - 10).clamp(110.0, 260.0);
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final h in Hazard.values)
                        SizedBox(
                          width: cardW,
                          height: cardH,
                          child: _HazardCard(
                            hazard: h,
                            order: steps.indexWhere((s) => s.hazard == h),
                            severity: steps
                                .where((s) => s.hazard == h)
                                .map((s) => s.severity)
                                .firstOrNull,
                            enabled: free,
                            onTap: () => setState(() {
                              UiFeedback.tap(Sfx.forHazard(h));
                              if (_picked.contains(h)) {
                                _picked.remove(h);
                              } else {
                                _picked.add(h);
                              }
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
          if (free)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(children: [
                Text('ความแรง', style: AppText.body()),
                const SizedBox(width: 10),
                for (final s in Severity.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: PixelButton(
                        label: s.th,
                        compact: true,
                        variant: _sev == s ? ButtonVariant.primary : ButtonVariant.secondary,
                        onPressed: () => setState(() => _sev = s),
                      ),
                    ),
                  ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: TutorialTarget(
                id: 'start',
                child: PixelButton(
                  label: 'START',
                  pixelFont: true,
                  expand: true,
                  onPressed: steps.isEmpty ? null : start,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HazardCard extends StatefulWidget {
  const _HazardCard({
    required this.hazard,
    required this.order,
    required this.severity,
    required this.enabled,
    required this.onTap,
  });

  final Hazard hazard;
  final int order;
  final Severity? severity;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_HazardCard> createState() => _HazardCardState();
}

class _HazardCardState extends State<_HazardCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.order >= 0;
    final tint = disasterTint[widget.hazard]!;
    final lift = on ? Space.shadow : (_hover && widget.enabled ? 2.0 : 0.0);
    final card = CustomPaint(
      painter: PixelFramePainter(
        fill: on ? shade(tint, -.25) : DPColors.panel,
        border: on ? DPColors.gold : DPColors.ink,
        px: on ? 4 : 3,
        shadowOffset: lift,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(Space.x1 + 2, Space.x1 + 2, Space.x1 + 2 + lift, Space.x1 + 2 + lift),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: PixelIcon(disasterIcons[widget.hazard]!,
                      size: 48, color: on ? DPColors.cream : hazardTint[widget.hazard]),
                ),
              ),
            ),
            const SizedBox(height: Space.half),
            Text(widget.hazard.en.toUpperCase(), style: AppText.pixel(size: 10)),
            Text(widget.hazard.th,
                style: AppText.body(weight: FontWeight.w600).copyWith(height: 1.35)),
            if (on)
              Text('${widget.order + 1}. ${widget.severity?.th ?? ''}',
                  style: AppText.small(color: DPColors.gold).copyWith(height: 1.35)),
          ],
        ),
      ),
    );
    return Semantics(
      button: widget.enabled,
      selected: on,
      label: widget.hazard.th,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.enabled ? widget.onTap : null,
          child: AnimatedOpacity(
            opacity: on ? 1 : .6,
            duration: Motion.fast,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: -lift),
              duration: Motion.reduced ? Duration.zero : Motion.fast,
              curve: Motion.enter,
              builder: (context, dy, child) =>
                  Transform.translate(offset: Offset(0, dy), child: child),
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}
