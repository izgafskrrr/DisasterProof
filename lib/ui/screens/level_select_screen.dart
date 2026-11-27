import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../widgets/pixel_route.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../../services/audio_manager.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import 'build_screen.dart';
import 'disaster_select_screen.dart';

/// โหมดท้าทายเปิดหลังผ่านเนื้อเรื่องด่านนี้
const challengeUnlockAfter = 5;

/// ตำแหน่งด่านบนแผนที่ (0..1) เป็นทางคดเคี้ยวรอบเกาะ
const _nodes = [
  Offset(.14, .82), Offset(.32, .88), Offset(.50, .80), Offset(.68, .86),
  Offset(.86, .74), Offset(.76, .58), Offset(.56, .60), Offset(.36, .62),
  Offset(.18, .48), Offset(.32, .32), Offset(.56, .36), Offset(.76, .20),
];

/// หน้าเลือกโหมด/ด่าน (GDD หัวข้อ 4)
class LevelSelectScreen extends ConsumerStatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  ConsumerState<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends ConsumerState<LevelSelectScreen> {
  int _tab = 0;

  void _play(Level level) {
    ref.read(gameControllerProvider.notifier).start(level);
    pushPixel<void>(context, const BuildScreen()).then((_) {
      AudioManager.instance.music(Music.menu);
    });
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(gameDataProvider).value;
    final progress = ref.watch(progressProvider);
    if (data == null) {
      return const Scaffold(
          backgroundColor: DPColors.bg,
          body: Center(child: CircularProgressIndicator()));
    }
    final story = data.storyLevels;
    final reached = progress.storyReached(story);
    final storyDone = progress.storyDone(story);
    final challengeOpen = reached > challengeUnlockAfter || storyDone;

    Widget tab(int i, String label, PxIcon icon, {bool locked = false}) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.half),
            child: PixelButton(
              label: label,
              pxIcon: locked ? PxIcon.lock : icon,
              compact: true,
              expand: true,
              variant: _tab == i ? ButtonVariant.primary : ButtonVariant.secondary,
              onPressed: () => setState(() => _tab = i),
            ),
          ),
        );

    final body = switch (_tab) {
      0 => _StoryMap(
          levels: story, progress: progress, reached: reached, onPlay: _play,
          onLocked: () => _toast('ผ่านด่านก่อนหน้าให้ได้อย่างน้อย 1 ดาวก่อนนะ')),
      1 => _ChallengeList(
          levels: data.challengeLevels,
          progress: progress,
          open: challengeOpen,
          onPlay: _play),
      _ => _SandboxPanel(open: storyDone, data: data),
    };

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          PixelHeader(
            title: 'เลือกด่าน',
            onBack: () => Navigator.of(context).maybePop(),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              PixelBadge(text: '${progress.totalStars}', pxIcon: PxIcon.star),
              const SizedBox(width: Space.x1),
              PixelBadge(text: '${progress.coins}', pxIcon: PxIcon.coin),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.x1, Space.x1, Space.x1, Space.x1),
            child: Row(children: [
              tab(0, 'เนื้อเรื่อง', PxIcon.map),
              tab(1, 'ท้าทาย', PxIcon.fire, locked: !challengeOpen),
              tab(2, 'Sandbox', PxIcon.hammer, locked: !storyDone),
            ]),
          ),
          Expanded(child: body),
        ]),
      ),
    );
  }
}

class _StoryMap extends StatelessWidget {
  const _StoryMap({
    required this.levels,
    required this.progress,
    required this.reached,
    required this.onPlay,
    required this.onLocked,
  });
  final List<Level> levels;
  final Progress progress;
  final int reached;
  final ValueChanged<Level> onPlay;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // แผนที่สัดส่วนคงที่ ให้อยู่กลางจอเสมอ
      final w = math.min(c.maxWidth, c.maxHeight * 1.25);
      final h = math.min(c.maxHeight, w * 1.0);
      final node = (w / 9).clamp(44.0, 72.0);
      return Center(
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: CustomPaint(
                  painter: _MapPainter(reached: reached, count: levels.length)),
            ),
            for (var i = 0; i < levels.length && i < _nodes.length; i++)
              Positioned(
                left: _nodes[i].dx * w - node / 2,
                top: _nodes[i].dy * h - node / 2,
                width: node,
                height: node + 16,
                child: _LevelNode(
                  level: levels[i],
                  stars: progress.starsOf(levels[i].id),
                  locked: levels[i].number > reached,
                  current: levels[i].number == reached,
                  size: node,
                  onTap: levels[i].number > reached
                      ? onLocked
                      : () => onPlay(levels[i]),
                ),
              ),
          ]),
        ),
      );
    });
  }
}

class _LevelNode extends StatelessWidget {
  const _LevelNode({
    required this.level,
    required this.stars,
    required this.locked,
    required this.current,
    required this.size,
    required this.onTap,
  });
  final Level level;
  final int stars;
  final bool locked;
  final bool current;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = locked
        ? DPColors.rockDark
        : current
            ? DPColors.gold
            : DPColors.teal;
    return Tooltip(
      message: '${level.number}. ${level.nameTh}',
      child: GestureDetector(
        onTapDown: (_) => AudioManager.instance.sfx(locked ? Sfx.noMoney : Sfx.click),
        onTap: onTap,
        child: Column(children: [
          SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: PixelBoxPainter(fill: color),
              child: Center(
                child: locked
                    ? const PixelIcon(PxIcon.lock, color: DPColors.muted, size: 20)
                    : Text('${level.number}',
                        style: AppText.pixel(size: size * .26, color: DPColors.ink)),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var s = 0; s < 3; s++)
              PixelIcon(s < stars ? PxIcon.star : PxIcon.starEmpty, size: 14),
          ]),
        ]),
      ),
    );
  }
}

/// พื้นหลังแผนที่: ทะเล + เกาะพิกเซล + ทางเดินจุดเชื่อมด่าน
class _MapPainter extends CustomPainter {
  _MapPainter({required this.reached, required this.count});
  final int reached;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final px = math.max(4.0, (size.width / 64).floorToDouble());
    final p = Paint()..isAntiAlias = false;
    // ทะเล
    p.color = DPColors.sea;
    canvas.drawRect(Offset.zero & size, p);
    // เกาะแบบบล็อกพิกเซล (วงรีหยาบ)
    final cx = size.width / 2, cy = size.height * .55;
    final rx = size.width * .48, ry = size.height * .46;
    for (var y = 0.0; y < size.height; y += px) {
      for (var x = 0.0; x < size.width; x += px) {
        final dx = (x + px / 2 - cx) / rx, dy = (y + px / 2 - cy) / ry;
        final d = dx * dx + dy * dy;
        final wobble = math.sin(x * .05) * .05 + math.cos(y * .07) * .05;
        if (d > 1.0 + wobble) {
          if (d < 1.12 + wobble) {
            p.color = DPColors.foam.withValues(alpha: .35);
            canvas.drawRect(Rect.fromLTWH(x, y, px, px), p);
          }
          continue;
        }
        p.color = d > .86 + wobble
            ? DPColors.dirt
            : ((x / px + y / px) % 7 == 0
                ? DPColors.grassDark
                : (d < .25 ? DPColors.grassLight : DPColors.grass));
        canvas.drawRect(Rect.fromLTWH(x, y, px, px), p);
      }
    }
    // ทางเดินระหว่างด่าน
    for (var i = 0; i < count - 1 && i + 1 < _nodes.length; i++) {
      final a = Offset(_nodes[i].dx * size.width, _nodes[i].dy * size.height);
      final b =
          Offset(_nodes[i + 1].dx * size.width, _nodes[i + 1].dy * size.height);
      final open = i + 2 <= reached;
      p.color = open ? DPColors.cream : DPColors.rockDark;
      final n = ((b - a).distance / (px * 2.5)).floor();
      for (var k = 1; k < n; k++) {
        final q = Offset.lerp(a, b, k / n)!;
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset((q.dx / px).floorToDouble() * px,
                    (q.dy / px).floorToDouble() * px),
                width: px,
                height: px),
            p);
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.reached != reached || old.count != count;
}

class _ChallengeList extends StatelessWidget {
  const _ChallengeList({
    required this.levels,
    required this.progress,
    required this.open,
    required this.onPlay,
  });
  final List<Level> levels;
  final Progress progress;
  final bool open;
  final ValueChanged<Level> onPlay;

  @override
  Widget build(BuildContext context) {
    if (!open) {
      return _LockedNote(
          text: 'ผ่านเนื้อเรื่องด่าน $challengeUnlockAfter เพื่อเปิดโหมดท้าทาย\nภัยหลายชนิดต่อเนื่อง งบจำกัด');
    }
    return ListView(padding: Space.all2, children: [
      for (final l in levels)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.x2),
          child: GestureDetector(
            onTapDown: (_) => AudioManager.instance.sfx(Sfx.click),
            onTap: () => onPlay(l),
            child: PixelPanel(
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.nameTh,
                            style: AppText.title(color: DPColors.gold)),
                        Text(l.desc,
                            style: AppText.small().copyWith(height: 1.4)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 4, runSpacing: 4, children: [
                          for (final s in l.hazards)
                            PixelBadge(
                              text: '${s.hazard.th} ${s.severity.th}',
                              pxIcon: disasterIcons[s.hazard],
                              iconColor: hazardTint[s.hazard] ?? DPColors.gold,
                            ),
                          if (l.budget != null)
                            PixelBadge(
                                text: 'งบ ${l.budget}',
                                pxIcon: PxIcon.coin),
                        ]),
                      ]),
                ),
                Column(children: [
                  for (var s = 0; s < 3; s++)
                    PixelIcon(s < progress.starsOf(l.id) ? PxIcon.star : PxIcon.starEmpty, size: 18),
                ]),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _SandboxPanel extends ConsumerWidget {
  const _SandboxPanel({required this.open, required this.data});
  final bool open;
  final GameData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!open) {
      return const _LockedNote(
          text: 'จบเนื้อเรื่องครบ 12 ด่านเพื่อเปิด Sandbox\nงบไม่จำกัด ใช้วัสดุได้ทุกชิ้น เลือกภัยเอง');
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: PixelPanel(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const PixelIcon(PxIcon.hammer, color: DPColors.gold, size: 40),
            const SizedBox(height: 8),
            Text('Sandbox',
                style: AppText.pixel(size: 16, color: DPColors.gold)),
            const SizedBox(height: 6),
            Text('สร้างอิสระ งบไม่จำกัด วัสดุทุกชิ้น แล้วเลือกภัยและความแรงเองตอนทดสอบ',
                textAlign: TextAlign.center, style: AppText.body().copyWith(height: 1.45)),
            const SizedBox(height: 12),
            PixelButton(
              label: 'เริ่มสร้าง',
              pxIcon: PxIcon.play,
              onPressed: () {
                ref.read(gameControllerProvider.notifier).start(data.sandbox(
                    const [HazardStep(Hazard.storm, Severity.medium)]));
                pushPixel<void>(context, const BuildScreen());
              },
            ),
          ]),
        ),
      ),
    );
  }
}

class _LockedNote extends StatelessWidget {
  const _LockedNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: PixelPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const PixelIcon(PxIcon.lock, color: DPColors.muted, size: 36),
              const SizedBox(height: 8),
              Text(text,
                  textAlign: TextAlign.center, style: AppText.body().copyWith(height: 1.45)),
            ]),
          ),
        ),
      );
}
