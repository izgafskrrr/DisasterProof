import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/house.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/scene_painter.dart';
import '../widgets/pixel_route.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../../services/audio_manager.dart';
import '../theme/text.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import '../widgets/iso_scene_view.dart';
import 'build_screen.dart';
import 'level_select_screen.dart' show challengeUnlockAfter;

/// แบบบ้านที่บันทึกไว้ สูงสุด 10 แบบ (GDD หัวข้อ 4)
class MyHouseScreen extends ConsumerWidget {
  const MyHouseScreen({super.key});

  static Level? levelFor(GameData data, String id) => id == 'sandbox'
      ? data.sandbox(const [HazardStep(Hazard.storm, Severity.medium)])
      : data.levelById(id);

  static bool levelOpen(Progress p, GameData data, Level l) {
    final reached = p.storyReached(data.storyLevels);
    final done = p.storyDone(data.storyLevels);
    return switch (l.mode) {
      LevelMode.story => l.number <= reached,
      LevelMode.challenge => reached > challengeUnlockAfter || done,
      LevelMode.sandbox => done,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(gameDataProvider).value;
    final progress = ref.watch(progressProvider);
    if (data == null) {
      return const Scaffold(
          backgroundColor: DPColors.bg,
          body: Center(child: CircularProgressIndicator()));
    }
    final saved = [...progress.saved]
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          PixelHeader(
            title: 'บ้านของฉัน',
            onBack: () => Navigator.of(context).maybePop(),
            trailing: PixelBadge(
                text: '${saved.length}/${Progress.maxSaved}', pxIcon: PxIcon.save),
          ),
          Expanded(
            child: saved.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: PixelPanel(
                        child: Text(
                          'ยังไม่มีแบบบ้านที่บันทึกไว้\nในหน้าสร้างบ้าน กดเมนู ⋮ แล้วเลือก "บันทึกแบบบ้าน"',
                          textAlign: TextAlign.center,
                          style: AppFonts.thai(size: 14),
                        ),
                      ),
                    ),
                  )
                : ListView(padding: const EdgeInsets.all(10), children: [
                    for (final s in saved)
                      _SavedTile(entry: s, data: data, progress: progress),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _SavedTile extends ConsumerWidget {
  const _SavedTile(
      {required this.entry, required this.data, required this.progress});
  final SavedDesign entry;
  final GameData data;
  final Progress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = MyHouseScreen.levelFor(data, entry.levelId);
    final design = level == null ? null : Design.fromJson(entry.design, level.heights);
    final parts = design == null
        ? ''
        : PartSlot.structural
            .map((p) => design.house.parts[p])
            .whereType<String>()
            .map((id) => data.materials[id]?.nameTh ?? id)
            .join(' · ');
    final d = entry.savedAt;
    final tip = [
      entry.name,
      if (level != null) level.nameTh,
      if (design != null) 'ราคา ${data.designCost(design)}',
      if (parts.isNotEmpty) parts,
    ].join('\n');
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.x1),
      child: Tooltip(
        message: tip,
        triggerMode: TooltipTriggerMode.longPress,
        child: GestureDetector(
        onTapDown: (_) => AudioManager.instance.sfx(Sfx.panelOpen),
        onTap: design == null || level == null
            ? null
            : () => _preview(context, ref, level, design),
        child: PixelPanel(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            const PixelIcon(PxIcon.home, color: DPColors.gold, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.name,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.thai(size: 15, weight: FontWeight.w700)),
                Text(
                    '${level?.nameTh ?? 'ด่านไม่พบ'} · ${d.day}/${d.month}/${d.year + 543}',
                    style: AppFonts.thai(size: 12, color: DPColors.muted)),
                if (parts.isNotEmpty)
                  Text(parts,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.thai(size: 12, color: DPColors.teal)),
              ]),
            ),
            const PixelIcon(PxIcon.play, color: DPColors.muted, size: 16),
          ]),
        ),
        ),
      ),
    );
  }

  void _preview(BuildContext context, WidgetRef ref, Level level, Design design) {
    final open = MyHouseScreen.levelOpen(progress, data, level);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: PixelPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(entry.name,
                  style: AppFonts.thai(
                      size: 18, weight: FontWeight.w700, color: DPColors.gold)),
              const SizedBox(height: 6),
              SizedBox(
                height: 240,
                child: IsoSceneView(
                  interactive: false,
                  model: SceneModel(
                    heights: design.heights,
                    elements: design.elements,
                    house: houseViewFor(data, design, skin: progress.skin),
                    rotation: 0,
                    showGrid: false,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                  'ราคา ${data.designCost(design)}${level.budget == null ? '' : ' / งบด่าน ${level.budget}'}',
                  style: AppFonts.thai(size: 13, color: DPColors.muted)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: PixelButton(
                    label: 'ลบ',
                    pxIcon: PxIcon.close,
                    expand: true,
                    variant: ButtonVariant.danger,
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: ctx,
                        builder: (c2) => Dialog(
                          backgroundColor: Colors.transparent,
                          insetPadding: Space.all2,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 400),
                            child: PixelPanel(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text('ลบแบบ "${entry.name}" ใช่ไหม?',
                                    textAlign: TextAlign.center, style: AppText.body()),
                                const SizedBox(height: Space.x2),
                                Row(children: [
                                  Expanded(
                                    child: PixelButton(
                                        label: 'ไม่ลบ',
                                        expand: true,
                                        variant: ButtonVariant.secondary,
                                        onPressed: () => Navigator.of(c2).pop(false)),
                                  ),
                                  const SizedBox(width: Space.x2),
                                  Expanded(
                                    child: PixelButton(
                                        label: 'ลบ',
                                        expand: true,
                                        variant: ButtonVariant.danger,
                                        onPressed: () => Navigator.of(c2).pop(true)),
                                  ),
                                ]),
                              ]),
                            ),
                          ),
                        ),
                      );
                      if (yes != true) return;
                      ref.read(progressProvider.notifier).deleteDesign(entry.name);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: PixelButton(
                    label: 'โหลดไปสร้างต่อ',
                    pxIcon: PxIcon.hammer,
                    expand: true,
                    enabled: open,
                    onDisabledTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('ด่านของแบบนี้ยังล็อกอยู่'))),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      ref.read(gameControllerProvider.notifier).start(level, from: design);
                      pushPixel<void>(context, const BuildScreen());
                    },
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
