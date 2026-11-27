import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/material.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/house_painter.dart' show materialColor;
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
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
        padding: const EdgeInsets.only(right: 6),
        child: PixelButton(
          label: p == null ? 'ทั้งหมด' : categoryShort[p]!,
          icon: p == null ? Icons.apps : categoryIcons[p],
          compact: true,
          color: on ? DPColors.gold : DPColors.panelHi,
          textColor: on ? DPColors.ink : DPColors.cream,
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
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              children: [chip(null), for (final p in PartSlot.values) chip(p)],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 172,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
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
                  onTap: () => showMaterialDetail(context, m, locked: locked),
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
  Widget row(IconData icon, String title, String text, Color c) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: c),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: '$title  ',
                  style: AppFonts.thai(size: 13, weight: FontWeight.w700, color: c)),
              TextSpan(text: text, style: AppFonts.thai(size: 13)),
            ])),
          ),
        ]),
      );

  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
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
                      child: Icon(categoryIcons[m.part],
                          color: DPColors.ink.withValues(alpha: .6)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.nameTh,
                                style: AppFonts.thai(
                                    size: 18,
                                    weight: FontWeight.w700,
                                    color: DPColors.gold)),
                            Text('${m.nameEn} · ${m.part.th}',
                                style: AppFonts.thai(
                                    size: 12, color: DPColors.muted)),
                          ]),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: DPColors.cream),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (m.part != PartSlot.extra) ResistBars(m: m),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    PixelBadge(text: 'ราคา ${m.cost}', icon: Icons.monetization_on),
                    PixelBadge(
                        text: 'น้ำหนัก ${m.weight.toStringAsFixed(1)}',
                        icon: Icons.fitness_center),
                    if (m.raise > 0)
                      PixelBadge(
                          text: 'ยกสูง ${m.raise.toStringAsFixed(1)} ม.',
                          icon: Icons.height),
                    if (locked) const PixelBadge(text: 'ยังล็อก', icon: Icons.lock),
                  ]),
                  const SizedBox(height: 6),
                  Text(m.desc, style: AppFonts.thai(size: 14)),
                  row(Icons.thumb_up, 'ข้อดี', m.pros, DPColors.ok),
                  row(Icons.thumb_down, 'ข้อเสีย', m.cons, DPColors.danger),
                  row(Icons.public, 'ใช้จริงที่', m.realUse, DPColors.teal),
                ]),
          ),
        ),
      ),
    ),
  );
}
