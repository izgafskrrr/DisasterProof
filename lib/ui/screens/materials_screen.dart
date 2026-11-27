import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/material.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/house_painter.dart' show materialColor;
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../../services/audio_manager.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import '../widgets/material_card.dart';
import 'build_screen.dart' show categoryIcons, categoryShort;

/// สารานุกรมวัสดุ (GDD หัวข้อ 4): กรองตามส่วน แตะดูรายละเอียด
class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  PartSlot? _filter;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(gameDataProvider).value;
    final progress = ref.watch(progressProvider);
    if (data == null) {
      return const Scaffold(
          backgroundColor: DPColors.bg,
          body: Center(child: CircularProgressIndicator()));
    }
    final list = [
      for (final p in PartSlot.values)
        if (_filter == null || _filter == p) ...data.materialsFor(p),
    ];

    Widget chip(PartSlot? p) {
      final on = _filter == p;
      return Padding(
        padding: const EdgeInsets.only(right: Space.x1),
        child: PixelButton(
          label: p == null ? 'ทั้งหมด' : categoryShort[p]!,
          pxIcon: p == null ? PxIcon.book : categoryIcons[p],
          compact: true,
          variant: on ? ButtonVariant.primary : ButtonVariant.secondary,
          onPressed: () => setState(() => _filter = p),
        ),
      );
    }

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          PixelHeader(
            title: 'สารานุกรมวัสดุ',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(Space.x2, Space.half, Space.x2, Space.x1),
              children: [chip(null), for (final p in PartSlot.values) chip(p)],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(Space.x2, Space.x1, Space.x2, Space.x2),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 176,
                crossAxisSpacing: Space.x1,
                mainAxisSpacing: Space.x1,
              ),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final m = list[i];
                final locked = !progress.materialUnlocked(m, data);
                return MaterialCard(
                  m: m,
                  price: m.cost,
                  selected: false,
                  locked: locked,
                  affordable: true,
                  lockText: m.unlockLevel > 0
                      ? 'ปลดด่าน ${m.unlockLevel}'
                      : 'ซื้อในร้าน',
                  onTap: () {
                    AudioManager.instance.sfx(Sfx.panelOpen);
                    showMaterialDetail(context, m, locked: locked);
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// กล่องรายละเอียดวัสดุ (ใช้ซ้ำในร้านค้า)
Future<void> showMaterialDetail(BuildContext context, BuildMaterial m,
    {bool locked = false}) {
  Widget row(PxIcon icon, String title, String text, Color c) => Padding(
        padding: const EdgeInsets.only(top: Space.x1),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PixelIcon(icon, size: 16, color: c),
          const SizedBox(width: Space.x1),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: '$title  ',
                  style: AppText.small(color: c, weight: FontWeight.w700)),
              TextSpan(text: text, style: AppText.small(color: DPColors.cream)),
            ], style: const TextStyle(height: 1.45)),
            ),
          ),
        ]),
      );

  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: Space.all2,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: PixelPanel(
          child: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: materialColor(m.id),
                        border: Border.all(color: DPColors.ink, width: 3),
                      ),
                      child: Center(
                        child: PixelIcon(categoryIcons[m.part]!,
                            size: 24, color: DPColors.ink.withValues(alpha: .6)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.nameTh,
                                style: AppText.title(color: DPColors.gold)),
                            Text('${m.nameEn} · ${m.part.th}',
                                style: AppText.small()),
                          ]),
                    ),
                    PixelButton(
                      label: '',
                      tooltip: 'ปิด',
                      pxIcon: PxIcon.close,
                      compact: true,
                      variant: ButtonVariant.secondary,
                      sound: Sfx.back,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (m.part != PartSlot.extra) ResistBars(m: m),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    PixelBadge(text: 'ราคา ${m.cost}', pxIcon: PxIcon.coin),
                    PixelBadge(
                        text: 'น้ำหนัก ${m.weight.toStringAsFixed(1)}',
                        pxIcon: PxIcon.hammer),
                    if (m.raise > 0)
                      PixelBadge(
                          text: 'ยกสูง ${m.raise.toStringAsFixed(1)} ม.',
                          pxIcon: PxIcon.foundation),
                    if (locked) const PixelBadge(text: 'ยังล็อก', pxIcon: PxIcon.lock),
                  ]),
                  const SizedBox(height: 6),
                  Text(m.desc, style: AppText.body().copyWith(height: 1.45)),
                  row(PxIcon.check, 'ข้อดี', m.pros, DPColors.ok),
                  row(PxIcon.close, 'ข้อเสีย', m.cons, DPColors.dangerText),
                  row(PxIcon.map, 'ใช้จริงที่', m.realUse, DPColors.teal),
                ]),
          ),
        ),
      ),
    ),
  );
}
