import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/game_data.dart';
import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/fx_painter.dart';
import '../painters/iso_draw.dart';
import '../painters/scene_painter.dart';
import '../story/dialogue_overlay.dart';
import '../story/tutorial_steps.dart';
import '../story/tutorial_target.dart';
import '../theme/colors.dart';
import '../theme/pixel_icons.dart';
import '../theme/pixel_widgets.dart';
import '../theme/tokens.dart';
import '../widgets/iso_scene_view.dart';
import '../widgets/material_card.dart';
import '../widgets/pixel_route.dart';
import 'disaster_select_screen.dart';

/// ไอคอนพิกเซลของแต่ละหมวด
const categoryIcons = {
  PartSlot.foundation: PxIcon.foundation,
  PartSlot.wall: PxIcon.wall,
  PartSlot.roof: PxIcon.roof,
  PartSlot.door: PxIcon.door,
  PartSlot.window: PxIcon.window,
  PartSlot.extra: PxIcon.bolt,
};

/// ชื่อสั้นของแท็บหมวด
const categoryShort = {
  PartSlot.foundation: 'ฐาน',
  PartSlot.wall: 'ผนัง',
  PartSlot.roof: 'หลังคา',
  PartSlot.door: 'ประตู',
  PartSlot.window: 'หน้าต่าง',
  PartSlot.extra: 'เสริม',
};

/// ไอคอนพิกเซลของเครื่องมือจัดผัง
const toolIcons = {
  BuildTool.house: PxIcon.home,
  BuildTool.seawall: PxIcon.seawall,
  BuildTool.drain: PxIcon.water,
  BuildTool.windbreak: PxIcon.tree,
  BuildTool.firebreak: PxIcon.firebreak,
  BuildTool.erase: PxIcon.close,
};

/// หน้า Build Mode (GDD หัวข้อ 4)
class BuildScreen extends ConsumerStatefulWidget {
  const BuildScreen({super.key, this.onTest, this.overlay});

  /// กด TEST (ถ้า null = ไปหน้าเลือกภัย)
  final VoidCallback? onTest;

  /// ชั้นบนสุด เช่น กล่องบทพูดเนื้อเรื่อง
  final Widget? overlay;

  @override
  ConsumerState<BuildScreen> createState() => _BuildScreenState();
}

class _BuildScreenState extends ConsumerState<BuildScreen> {
  final _testShake = ShakeController();
  final _budgetShake = ShakeController();

  /// เอฟเฟกต์ฝุ่นตอนวางชิ้นส่วน (ไม่มีภัย)
  final _fx = DisasterFx()..intensity = 0;

  /// ชิ้นส่วนที่กำลังตกลงมาเข้าที่: เวลาเริ่ม (วินาที)
  final Map<PartSlot, double> _drops = {};
  final Set<PartSlot> _dusted = {};
  double _now = 0;
  double? _last;
  static const _dropTime = .42;

  /// ด่านที่ปิดบทพูดไปแล้วในหน้านี้ / ขอดูบทพูดซ้ำ
  String? _dismissedLevel;
  bool _replayStory = false;

  @override
  void initState() {
    super.initState();
    AudioManager.instance
      ..music(Music.build)
      ..ambient(const {});
  }

  void _tick(double t) {
    final dt = _last == null ? 0.0 : math.min(.1, t - _last!);
    _last = t;
    _now = t;
    _fx.update(dt);
    if (_drops.isEmpty) return;
    // ชิ้นส่วนตกถึงพื้นครั้งแรก (bounceOut ≈ 36%) → ฝุ่น
    final session = ref.read(gameControllerProvider);
    final data = ref.read(gameDataProvider).value;
    for (final e in _drops.entries) {
      final k = (t - e.value) / _dropTime;
      if (k >= .36 && _dusted.add(e.key) && session != null && data != null) {
        final hv = houseViewFor(data, session.design);
        _fx.dust(partAnchor(IsoDraw(session.iso), hv, e.key) + const Offset(0, 6),
            n: e.key == PartSlot.extra ? 6 : 12);
      }
    }
    _drops.removeWhere((_, s) => t - s > _dropTime);
    if (_drops.isEmpty) _dusted.clear();
    setState(() {});
  }

  Map<PartSlot, double> get _lift => {
        for (final e in _drops.entries)
          e.key: (1 - Curves.bounceOut.transform(((_now - e.value) / _dropTime).clamp(0.0, 1.0))) *
              1.3,
      };

  Future<void> _saveDialog(BuildSession session) async {
    final ctrlText = TextEditingController(
      text:
          '${session.level.nameTh} ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
    );
    AudioManager.instance.sfx(Sfx.panelOpen);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: Space.all2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PixelPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const PixelIcon(PxIcon.save, size: 22, color: DPColors.gold),
                  const SizedBox(width: Space.x1),
                  Text('บันทึกแบบบ้าน', style: AppText.title(color: DPColors.gold)),
                ]),
                const SizedBox(height: Space.x2),
                TextField(
                  controller: ctrlText,
                  autofocus: true,
                  maxLength: 24,
                  style: AppText.body(),
                  decoration: const InputDecoration(labelText: 'ชื่อแบบบ้าน'),
                  onSubmitted: (v) => Navigator.of(ctx).pop(v),
                ),
                const SizedBox(height: Space.x1),
                Row(children: [
                  Expanded(
                    child: PixelButton(
                      label: 'ยกเลิก',
                      expand: true,
                      variant: ButtonVariant.secondary,
                      sound: Sfx.back,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                  const SizedBox(width: Space.x2),
                  Expanded(
                    child: PixelButton(
                      label: 'บันทึก',
                      expand: true,
                      onPressed: () => Navigator.of(ctx).pop(ctrlText.text),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final ok = ref
        .read(progressProvider.notifier)
        .saveDesign(name.trim(), session.level.id, session.design);
    if (ok) AudioManager.instance.sfx(Sfx.unlock);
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

  /// ผลตอบกลับทันทีของการแก้แบบบ้าน (เสียง + ภาพ ภายในเฟรมเดียว)
  void _report(EditResult r, {PartSlot? slot, String? materialId}) {
    switch (r) {
      case EditResult.overBudget:
        UiFeedback.denied();
        _budgetShake.shake();
        _toast('งบไม่พอ ลองเลือกวัสดุที่ถูกกว่า');
      case EditResult.blocked:
        UiFeedback.denied();
        _toast('วางตรงนี้ไม่ได้');
      case EditResult.locked:
        UiFeedback.denied();
        _toast('วัสดุนี้ยังล็อกอยู่');
      case EditResult.ok:
        UiFeedback.place(materialId ?? 'w_wood');
        if (slot != null && !Motion.reduced) {
          _drops[slot] = _now;
          _dusted.remove(slot);
        }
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

    final scene = Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: IsoSceneView(
            fx: _fx,
            onTick: _tick,
            model: SceneModel(
              heights: session.design.heights,
              elements: session.design.elements,
              house: houseViewFor(data, session.design, skin: progress.skin, lift: _lift),
              rotation: session.rotation,
            ),
            onTapTile: (p) {
              if (!session.layoutTab) ctrl.openLayout();
              _report(ctrl.tapTile(p), materialId: 'w_brick');
            },
          ),
        ),
      ),
      // ปุ่มลอยบนฉาก: ย้อน / หมุน
      Positioned(
        left: Space.x1,
        bottom: Space.x1,
        child: Row(children: [
          PixelButton(
            label: '',
            tooltip: 'ย้อนกลับหนึ่งขั้น',
            pxIcon: PxIcon.undo,
            compact: true,
            variant: ButtonVariant.secondary,
            sound: Sfx.back,
            onPressed: session.history.isEmpty
                ? null
                : () {
                    if (!ctrl.undo()) _toast('ไม่มีอะไรให้ย้อน');
                  },
          ),
          const SizedBox(width: Space.x1),
          PixelButton(
            label: '',
            tooltip: 'หมุนมุมมอง',
            pxIcon: PxIcon.rotate,
            compact: true,
            variant: ButtonVariant.secondary,
            onPressed: ctrl.rotate,
          ),
        ]),
      ),
    ]);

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
                  testShake: _testShake,
                  budgetShake: _budgetShake,
                  onTest: () {
                    if (!session.design.house.complete) {
                      _testShake.shake();
                      UiFeedback.denied();
                      final missing = PartSlot.structural
                          .where((p) => !session.design.house.parts.containsKey(p))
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
                      pushPixel<void>(context, const DisasterSelectScreen());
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
                      height: (c.maxHeight * .38).clamp(236.0, 310.0),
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
                  ref.read(progressProvider.notifier).markStorySeen(session.level.id);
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
    required this.onTest,
    required this.testShake,
    required this.budgetShake,
    required this.compact,
    required this.story,
    required this.onSave,
    required this.onHelp,
  });

  final VoidCallback onSave;
  final VoidCallback onHelp;
  final BuildSession session;
  final int spent;
  final VoidCallback onTest;
  final ShakeController testShake;
  final ShakeController budgetShake;
  final bool compact;
  final bool story;

  Future<void> _menu(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset(0, box.size.height));
    AudioManager.instance.sfx(Sfx.panelOpen);
    final v = await showMenu<int>(
      context: context,
      color: DPColors.panel,
      position: RelativeRect.fromLTRB(origin.dx, origin.dy, origin.dx + 1, origin.dy + 1),
      items: [
        PopupMenuItem(
          value: 0,
          child: Row(children: [
            const PixelIcon(PxIcon.save, size: 18, color: DPColors.gold),
            const SizedBox(width: Space.x1),
            Text('บันทึกแบบบ้าน', style: AppText.body()),
          ]),
        ),
        if (story)
          PopupMenuItem(
            value: 1,
            child: Row(children: [
              const PixelIcon(PxIcon.book, size: 18, color: DPColors.gold),
              const SizedBox(width: Space.x1),
              Text('ฟังบทสอนอีกครั้ง', style: AppText.body()),
            ]),
          ),
      ],
    );
    if (v == 0) onSave();
    if (v == 1) onHelp();
  }

  @override
  Widget build(BuildContext context) {
    final budget = session.level.budget;
    final left = budget == null ? null : budget - spent;
    final complete = session.design.house.complete;
    final over = left != null && left < 0;
    final budgetStyle = AppText.number(
        size: compact ? 15 : 16, color: over ? DPColors.dangerText : DPColors.cream);
    return Container(
      color: DPColors.panelLo,
      padding: const EdgeInsets.fromLTRB(Space.x1, Space.x1, Space.x1, Space.x1),
      child: Row(
        children: [
          PixelButton(
            label: '',
            tooltip: 'ย้อนกลับ',
            pxIcon: PxIcon.back,
            compact: true,
            variant: ButtonVariant.secondary,
            sound: Sfx.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: Space.x1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  session.level.mode == LevelMode.story
                      ? (compact
                          ? 'ด่าน ${session.level.number}'
                          : 'ด่าน ${session.level.number}: ${session.level.nameTh}')
                      : session.level.nameTh,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(color: DPColors.gold, weight: FontWeight.w700)
                      .copyWith(height: 1.35),
                ),
                if (!compact)
                  Text(
                    session.level.hazards
                        .map((s) => '${s.hazard.th}(${s.severity.th})')
                        .join(' → '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.small().copyWith(height: 1.35),
                  ),
              ],
            ),
          ),
          TutorialTarget(
            id: 'budget',
            child: Shake(
              controller: budgetShake,
              child: CustomPaint(
                painter: PixelFramePainter(
                    fill: DPColors.panelHi,
                    border: over ? DPColors.dangerText : DPColors.ink,
                    px: 2,
                    shadowOffset: 2,
                    bevel: false),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.x1, Space.half, Space.x1 + 2, Space.half + 2),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const PixelIcon(PxIcon.coin, size: 18, semanticLabel: 'งบ'),
                    const SizedBox(width: Space.half + 2),
                    if (left == null)
                      Text('∞', style: budgetStyle)
                    else
                      CountText(left,
                          style: budgetStyle,
                          duration: Motion.normal,
                          format: (n) => compact ? '$n' : '$n/$budget'),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.x1),
          Builder(
            builder: (ctx) => PixelButton(
              label: '',
              tooltip: 'เมนู',
              pxIcon: PxIcon.more,
              compact: true,
              variant: ButtonVariant.secondary,
              sound: null,
              onPressed: () => _menu(ctx),
            ),
          ),
          const SizedBox(width: Space.x1),
          TutorialTarget(
            id: 'test',
            child: Shake(
              controller: testShake,
              child: PixelButton(
                label: 'TEST',
                pixelFont: true,
                compact: true,
                // ยังไม่ครบ = ดูเป็นปุ่มรอง แต่ยังกดได้เพื่อบอกว่าขาดอะไร
                variant: complete ? ButtonVariant.primary : ButtonVariant.secondary,
                onPressed: onTest,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Reporter = void Function(EditResult r, {PartSlot? slot, String? materialId});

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
  final _Reporter onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final tabs = Row(
      children: [
        _Tab(
          id: 'tab_layout',
          icon: PxIcon.map,
          label: 'ผัง',
          selected: session.layoutTab,
          onTap: ctrl.openLayout,
        ),
        for (final p in PartSlot.values)
          _Tab(
            id: 'tab_${p.name}',
            icon: PxIcon.part(p),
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
        ? _LayoutTools(session: session, onReport: onReport)
        : _MaterialList(
            data: data,
            session: session,
            progress: progress,
            wide: wide,
            onReport: onReport,
          );
    return Container(
      color: DPColors.panelLo,
      padding: const EdgeInsets.all(Space.x1),
      child: Column(
        children: [
          tabs,
          const SizedBox(height: Space.x1),
          Expanded(
            child: AnimatedSwitcher(
              duration: Motion.reduced ? Duration.zero : Motion.fast,
              child: KeyedSubtree(
                key: ValueKey(session.layoutTab ? 'layout' : session.category.name),
                child: body,
              ),
            ),
          ),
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
  final PxIcon icon;
  final String label;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? DPColors.ink : DPColors.cream;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: TutorialTarget(
          id: id,
          child: Semantics(
            button: true,
            selected: selected,
            label: label,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => UiFeedback.tap(),
                onTap: onTap,
                child: CustomPaint(
                  painter: PixelBoxPainter(
                    fill: selected ? DPColors.gold : DPColors.navy,
                    px: 2,
                  ),
                  child: SizedBox(
                    height: 54,
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PixelIcon(icon, size: 20, color: fg),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  style: AppText.small(color: fg, weight: FontWeight.w600)
                                      .copyWith(height: 1.3),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (done)
                          Positioned(
                            right: 3,
                            top: 3,
                            child: Container(
                                width: 6,
                                height: 6,
                                color: selected ? DPColors.ink : DPColors.ok),
                          ),
                      ],
                    ),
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
  final _Reporter onReport;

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
            lockText: m.unlockLevel > 0 ? 'ปลดด่าน ${m.unlockLevel} / ร้าน' : 'ซื้อในร้าน',
            width: wide ? null : 156,
            onTap: () {
              if (locked) {
                onReport(EditResult.locked);
                return;
              }
              final r = ctrl.selectMaterial(slot, m.id);
              // เอาอุปกรณ์เสริมออก = ไม่ต้องตกลงมา
              final removed = slot == PartSlot.extra && selected;
              onReport(r, slot: removed ? null : slot, materialId: m.id);
            },
          );
        }(),
    ];
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Space.half, 0, Space.half, Space.x1),
      child: Text(
        slot == PartSlot.extra
            ? 'อุปกรณ์เสริม (เลือกได้หลายชิ้น) · แตะค้างดูรายละเอียด'
            : '${slot.th}: แตะการ์ดเพื่อเลือก · แตะค้างดูรายละเอียด',
        style: AppText.small().copyWith(height: 1.35),
      ),
    );
    if (wide) {
      return Column(
        children: [
          header,
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 360 ? 2 : 1;
              return GridView.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: Space.x1,
                  crossAxisSpacing: Space.x1,
                  mainAxisExtent: 150,
                ),
                padding: const EdgeInsets.only(top: Space.half, bottom: Space.x1),
                itemCount: cards.length,
                itemBuilder: (_, i) => cards[i],
              );
            }),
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
            padding: const EdgeInsets.only(top: Space.half, right: Space.x1),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: Space.x1),
            itemBuilder: (_, i) => Align(alignment: Alignment.topCenter, child: cards[i]),
          ),
        ),
      ],
    );
  }
}

class _LayoutTools extends ConsumerWidget {
  const _LayoutTools({required this.session, required this.onReport});

  final BuildSession session;
  final _Reporter onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(gameControllerProvider.notifier);
    final h = session.design.house;
    Widget stepper(String label, int value, int min, int max, void Function(int) set) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: AppText.body()),
            const SizedBox(width: Space.half),
            PixelButton(
              label: '',
              tooltip: 'ลด$label',
              pxIcon: PxIcon.minus,
              compact: true,
              variant: ButtonVariant.secondary,
              onPressed: value > min ? () => set(value - 1) : null,
            ),
            SizedBox(
              width: 28,
              child: Text('$value', textAlign: TextAlign.center, style: AppText.number()),
            ),
            PixelButton(
              label: '',
              tooltip: 'เพิ่ม$label',
              pxIcon: PxIcon.plus,
              compact: true,
              variant: ButtonVariant.secondary,
              onPressed: value < max ? () => set(value + 1) : null,
            ),
          ],
        );
    final tools = Wrap(
      spacing: Space.x1,
      runSpacing: Space.x1,
      children: [
        for (final t in BuildTool.values)
          TutorialTarget(
            id: 'tool_${t.name}',
            child: PixelButton(
              label: t.th,
              pxIcon: toolIcons[t],
              compact: true,
              variant: session.tool == t ? ButtonVariant.primary : ButtonVariant.secondary,
              onPressed: () => ctrl.setTool(t),
            ),
          ),
      ],
    );
    final hint = switch (session.tool) {
      BuildTool.house => 'แตะช่องบนเกาะเพื่อย้ายบ้าน',
      BuildTool.erase => 'แตะองค์ประกอบเพื่อลบ',
      final t => 'แตะช่องเพื่อวาง${t.th} (ราคา ${t.element!.cost}) แตะซ้ำเพื่อเอาออก',
    };
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.x1),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.half, 0, Space.half, Space.x1),
          child: Text(hint, style: AppText.small().copyWith(height: 1.35)),
        ),
        tools,
        const SizedBox(height: Space.x2),
        Wrap(
          spacing: Space.x2,
          runSpacing: Space.x1,
          children: [
            stepper('กว้าง', h.w, 2, 4, (v) => onReport(ctrl.resize(v, h.h), materialId: 'w_wood')),
            stepper('ยาว', h.h, 2, 4, (v) => onReport(ctrl.resize(h.w, v), materialId: 'w_wood')),
            stepper('ชั้น', h.floors, 1, 2,
                (v) => onReport(ctrl.setFloors(v), materialId: 'w_brick')),
          ],
        ),
      ],
    );
  }
}
