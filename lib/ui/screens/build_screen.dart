import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/sound_service.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/scene_painter.dart';
import '../story/dialogue_overlay.dart';
import '../story/tutorial_steps.dart';
import '../story/tutorial_target.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import '../widgets/iso_scene_view.dart';
import '../widgets/material_card.dart';
import 'disaster_select_screen.dart';

/// ไอคอน+ชื่อสั้นของแท็บหมวด
const categoryIcons = {
  PartSlot.foundation: Icons.foundation,
  PartSlot.wall: Icons.grid_view,
  PartSlot.roof: Icons.roofing,
  PartSlot.door: Icons.door_front_door,
  PartSlot.window: Icons.window,
  PartSlot.extra: Icons.bolt,
};

const categoryShort = {
  PartSlot.foundation: 'ฐาน',
  PartSlot.wall: 'ผนัง',
  PartSlot.roof: 'หลังคา',
  PartSlot.door: 'ประตู',
  PartSlot.window: 'หน้าต่าง',
  PartSlot.extra: 'เสริม',
};

const toolIcons = {
  BuildTool.house: Icons.home,
  BuildTool.seawall: Icons.waves,
  BuildTool.drain: Icons.water,
  BuildTool.windbreak: Icons.park,
  BuildTool.firebreak: Icons.fire_extinguisher,
  BuildTool.erase: Icons.delete_outline,
};

/// หน้า Build Mode (GDD หัวข้อ 4)
class BuildScreen extends ConsumerStatefulWidget {
  const BuildScreen({super.key, this.onTest, this.overlay});

  /// กด TEST (ถ้า null = แจ้งว่ายังไม่พร้อม)
  final VoidCallback? onTest;

  /// ชั้นบนสุด เช่น กล่องบทพูดเนื้อเรื่อง
  final Widget? overlay;

  @override
  ConsumerState<BuildScreen> createState() => _BuildScreenState();
}

class _BuildScreenState extends ConsumerState<BuildScreen> {
  final _testShake = ShakeController();

  /// ด่านที่ปิดบทพูดไปแล้วในหน้านี้ / ขอดูบทพูดซ้ำ
  String? _dismissedLevel;
  bool _replayStory = false;

  Future<void> _saveDialog(BuildSession session) async {
    final ctrlText = TextEditingController(
      text:
          '${session.level.nameTh} ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DPColors.panel,
        title: Text(
          'บันทึกแบบบ้าน',
          style: AppFonts.thai(size: 18, weight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrlText,
          autofocus: true,
          maxLength: 24,
          style: AppFonts.thai(),
          decoration: const InputDecoration(labelText: 'ชื่อแบบบ้าน'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrlText.text),
            child: const Text('บันทึก'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final ok = ref
        .read(progressProvider.notifier)
        .saveDesign(name.trim(), session.level.id, session.design);
    _toast(
      ok
          ? 'บันทึก "${name.trim()}" แล้ว'
          : 'บันทึกได้สูงสุด 10 แบบ ลบแบบเก่าในหน้า "บ้านของฉัน" ก่อน',
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }

  void _report(EditResult r) {
    switch (r) {
      case EditResult.overBudget:
        _toast('งบไม่พอ ลองเลือกวัสดุที่ถูกกว่า');
      case EditResult.blocked:
        _toast('วางตรงนี้ไม่ได้');
      case EditResult.locked:
        _toast('วัสดุนี้ยังล็อกอยู่');
      case EditResult.ok:
        SoundService.instance.sfx(Sfx.place);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameControllerProvider);
    final data = ref.watch(gameDataProvider).value;
    if (session == null || data == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final ctrl = ref.read(gameControllerProvider.notifier);
    final progress = ref.watch(progressProvider);
    final story = session.level.mode == LevelMode.story;

    final scene = IsoSceneView(
      model: SceneModel(
        heights: session.design.heights,
        elements: session.design.elements,
        house: houseViewFor(data, session.design, skin: progress.skin),
        rotation: session.rotation,
      ),
      onTapTile: (p) {
        if (!session.layoutTab) ctrl.openLayout();
        _report(ctrl.tapTile(p));
      },
    );

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth >= 600;
                final top = _TopBar(
                  session: session,
                  spent: data.designCost(session.design),
                  onUndo: () {
                    if (!ctrl.undo()) _toast('ไม่มีอะไรให้ย้อน');
                  },
                  onRotate: () => ctrl.rotate(),
                  testShake: _testShake,
                  onTest: () {
                    if (!session.design.house.complete) {
                      _testShake.shake();
                      final missing = PartSlot.structural
                          .where(
                            (p) => !session.design.house.parts.containsKey(p),
                          )
                          .map((p) => p.th)
                          .join(', ');
                      _toast('ยังไม่ได้เลือก: $missing');
                      return;
                    }
                    final focus = ref.read(tutorialFocusProvider.notifier);
                    if (ref.read(tutorialFocusProvider) == 'test') {
                      focus.set('start');
                    }
                    if (widget.onTest == null) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DisasterSelectScreen(),
                        ),
                      );
                    } else {
                      widget.onTest!();
                    }
                  },
                  compact: !wide,
                  story: story,
                  onSave: () => _saveDialog(session),
                  onHelp: () => setState(() => _replayStory = true),
                );
                final panel = _BuildPanel(
                  data: data,
                  session: session,
                  progress: progress,
                  wide: wide,
                  onReport: _report,
                );
                if (wide) {
                  return Column(
                    children: [
                      top,
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: scene),
                            SizedBox(
                              width: c.maxWidth >= 1100 ? 400 : 340,
                              child: panel,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    top,
                    Expanded(child: scene),
                    SizedBox(
                      height: (c.maxHeight * .36).clamp(220.0, 300.0),
                      child: panel,
                    ),
                  ],
                );
              },
            ),
            ?widget.overlay,
            if (story &&
                (_replayStory ||
                    (!progress.seenStory.contains(session.level.id) &&
                        _dismissedLevel != session.level.id)))
              DialogueOverlay(
                key: ValueKey('story-${session.level.id}-$_replayStory'),
                lines: introFor(session.level),
                onDone: () {
                  setState(() {
                    _dismissedLevel = session.level.id;
                    _replayStory = false;
                  });
                  ref
                      .read(progressProvider.notifier)
                      .markStorySeen(session.level.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.session,
    required this.spent,
    required this.onUndo,
    required this.onRotate,
    required this.onTest,
    required this.testShake,
    required this.compact,
    required this.story,
    required this.onSave,
    required this.onHelp,
  });

  final VoidCallback onSave;
  final VoidCallback onHelp;

  final BuildSession session;
  final int spent;
  final VoidCallback onUndo;
  final VoidCallback onRotate;
  final VoidCallback onTest;
  final ShakeController testShake;
  final bool compact;
  final bool story;

  @override
  Widget build(BuildContext context) {
    final budget = session.level.budget;
    final left = budget == null ? null : budget - spent;
    final budgetText = budget == null
        ? '∞'
        : (compact ? '$left' : '$left/$budget');
    final complete = session.design.house.complete;
    return Container(
      color: DPColors.panelLo,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(
        children: [
          PixelButton(
            label: '',
            icon: Icons.arrow_back,
            compact: true,
            color: DPColors.panelHi,
            textColor: DPColors.cream,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  session.level.mode == LevelMode.story
                      ? 'ด่าน ${session.level.number}: ${session.level.nameTh}'
                      : session.level.nameTh,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.thai(
                    size: compact ? 14 : 17,
                    weight: FontWeight.w700,
                    color: DPColors.gold,
                  ),
                ),
                if (!compact)
                  Text(
                    session.level.hazards
                        .map((s) => '${s.hazard.th}(${s.severity.th})')
                        .join(' → '),
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.thai(size: 12, color: DPColors.muted),
                  ),
              ],
            ),
          ),
          TutorialTarget(
            id: 'budget',
            child: PixelBadge(
              text: budgetText,
              icon: Icons.monetization_on,
              textColor: left != null && left < 0
                  ? DPColors.danger
                  : DPColors.cream,
            ),
          ),
          const SizedBox(width: 6),
          PixelButton(
            label: '',
            icon: Icons.undo,
            compact: true,
            color: DPColors.panelHi,
            textColor: DPColors.cream,
            onPressed: session.history.isEmpty ? null : onUndo,
          ),
          const SizedBox(width: 4),
          PixelButton(
            label: '',
            icon: Icons.rotate_90_degrees_ccw,
            compact: true,
            color: DPColors.panelHi,
            textColor: DPColors.cream,
            onPressed: onRotate,
          ),
          SizedBox(
            width: 32,
            child: PopupMenuButton<int>(
              tooltip: 'เมนู',
              color: DPColors.panel,
              padding: EdgeInsets.zero,
              iconSize: 22,
              icon: const Icon(Icons.more_vert, color: DPColors.cream),
              onSelected: (v) => v == 0 ? onSave() : onHelp(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 0,
                  child: Text('บันทึกแบบบ้าน', style: AppFonts.thai(size: 14)),
                ),
                if (story)
                  PopupMenuItem(
                    value: 1,
                    child: Text(
                      'ฟังบทสอนอีกครั้ง',
                      style: AppFonts.thai(size: 14),
                    ),
                  ),
              ],
            ),
          ),
          TutorialTarget(
            id: 'test',
            child: Shake(
              controller: testShake,
              child: PixelButton(
                label: 'TEST',
                pixelFont: true,
                compact: true,
                color: complete ? DPColors.gold : const Color(0xFF7D6A4A),
                onPressed: onTest,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildPanel extends ConsumerWidget {
  const _BuildPanel({
    required this.data,
    required this.session,
    required this.progress,
    required this.wide,
    required this.onReport,
  });

  final GameData data;
  final BuildSession session;
  final Progress progress;
  final bool wide;
  final ValueChanged<EditResult> onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final tabs = Row(
      children: [
        _Tab(
          id: 'tab_layout',
          icon: Icons.map,
          label: 'ผัง',
          selected: session.layoutTab,
          onTap: ctrl.openLayout,
        ),
        for (final p in PartSlot.values)
          _Tab(
            id: 'tab_${p.name}',
            icon: categoryIcons[p]!,
            label: categoryShort[p]!,
            selected: !session.layoutTab && session.category == p,
            done: p == PartSlot.extra
                ? session.design.house.extras.isNotEmpty
                : session.design.house.parts.containsKey(p),
            onTap: () => ctrl.setCategory(p),
          ),
      ],
    );
    final body = session.layoutTab
        ? _LayoutTools(session: session, wide: wide, onReport: onReport)
        : _MaterialList(
            data: data,
            session: session,
            progress: progress,
            wide: wide,
            onReport: onReport,
          );
    return Container(
      color: DPColors.panelLo,
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Column(
        children: [
          tabs,
          const SizedBox(height: 6),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.id,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.done = false,
  });

  final String id;
  final IconData icon;
  final String label;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: TutorialTarget(
          id: id,
          child: Semantics(
            button: true,
            selected: selected,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: CustomPaint(
                painter: PixelBoxPainter(
                  fill: selected ? DPColors.gold : DPColors.panel,
                  px: 2,
                ),
                child: SizedBox(
                  height: 50,
                  child: Stack(
                    children: [
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icon,
                              size: 20,
                              color: selected ? DPColors.ink : DPColors.cream,
                            ),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: AppFonts.thai(
                                size: 10.5,
                                color: selected ? DPColors.ink : DPColors.cream,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (done)
                        const Positioned(
                          right: 3,
                          top: 3,
                          child: Icon(
                            Icons.circle,
                            size: 7,
                            color: DPColors.ok,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MaterialList extends ConsumerWidget {
  const _MaterialList({
    required this.data,
    required this.session,
    required this.progress,
    required this.wide,
    required this.onReport,
  });

  final GameData data;
  final BuildSession session;
  final Progress progress;
  final bool wide;
  final ValueChanged<EditResult> onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final slot = session.category;
    final house = session.design.house;
    final mats = data.materialsFor(slot);
    final cards = [
      for (final m in mats)
        () {
          final locked = !progress.materialUnlocked(
            m,
            data,
            mode: session.level.mode,
          );
          final selected = slot == PartSlot.extra
              ? house.extras.contains(m.id)
              : house.parts[slot] == m.id;
          return MaterialCard(
            key: ValueKey(m.id),
            m: m,
            price: data.partCost(house, m),
            selected: selected,
            locked: locked,
            affordable: !ctrl.wouldExceed(slot, m.id),
            lockText: m.unlockLevel > 0
                ? 'ปลดด่าน ${m.unlockLevel} / ร้าน'
                : 'ซื้อในร้าน',
            width: wide ? null : 150,
            onTap: () {
              if (locked) {
                onReport(EditResult.locked);
                return;
              }
              onReport(ctrl.selectMaterial(slot, m.id));
            },
          );
        }(),
    ];
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
      child: Text(
        slot == PartSlot.extra
            ? 'อุปกรณ์เสริม (เลือกได้หลายชิ้น)'
            : '${slot.th}: แตะการ์ดเพื่อเลือกวัสดุ',
        style: AppFonts.thai(size: 12, color: DPColors.muted),
      ),
    );
    if (wide) {
      return Column(
        children: [
          header,
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: cards,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => cards[i],
          ),
        ),
      ],
    );
  }
}

class _LayoutTools extends ConsumerWidget {
  const _LayoutTools({
    required this.session,
    required this.wide,
    required this.onReport,
  });

  final BuildSession session;
  final bool wide;
  final ValueChanged<EditResult> onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final h = session.design.house;
    Widget stepper(
      String label,
      int value,
      int min,
      int max,
      void Function(int) set,
    ) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppFonts.thai(size: 13)),
        const SizedBox(width: 4),
        PixelButton(
          label: '',
          icon: Icons.remove,
          compact: true,
          color: DPColors.panelHi,
          textColor: DPColors.cream,
          onPressed: value > min ? () => set(value - 1) : null,
        ),
        SizedBox(
          width: 26,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: AppFonts.mono(size: 15),
          ),
        ),
        PixelButton(
          label: '',
          icon: Icons.add,
          compact: true,
          color: DPColors.panelHi,
          textColor: DPColors.cream,
          onPressed: value < max ? () => set(value + 1) : null,
        ),
      ],
    );
    final tools = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in BuildTool.values)
          TutorialTarget(
            id: 'tool_${t.name}',
            child: PixelButton(
              label: t.th,
              icon: toolIcons[t],
              compact: true,
              color: session.tool == t ? DPColors.gold : DPColors.panelHi,
              textColor: session.tool == t ? DPColors.ink : DPColors.cream,
              onPressed: () => ctrl.setTool(t),
            ),
          ),
      ],
    );
    final hint = switch (session.tool) {
      BuildTool.house => 'แตะช่องบนเกาะเพื่อย้ายบ้าน',
      BuildTool.erase => 'แตะองค์ประกอบเพื่อลบ',
      final t =>
        'แตะช่องเพื่อวาง${t.th} (ราคา ${t.element!.cost}) แตะซ้ำเพื่อเอาออก',
    };
    return ListView(
      scrollDirection: wide ? Axis.vertical : Axis.vertical,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(
            hint,
            style: AppFonts.thai(size: 12, color: DPColors.muted),
          ),
        ),
        tools,
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            stepper('กว้าง', h.w, 2, 4, (v) => onReport(ctrl.resize(v, h.h))),
            stepper('ยาว', h.h, 2, 4, (v) => onReport(ctrl.resize(h.w, v))),
            stepper('ชั้น', h.floors, 1, 2, (v) => onReport(ctrl.setFloors(v))),
          ],
        ),
      ],
    );
  }
}
