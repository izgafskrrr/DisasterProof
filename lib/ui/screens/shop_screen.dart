import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/material.dart';
import '../../state/game_controller.dart';
import '../../state/progress_store.dart';
import '../painters/house_painter.dart' show skinTrim, skinWallTint, materialColor;
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';
import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../theme/pixel_icons.dart';
import '../theme/tokens.dart';
import 'build_screen.dart' show categoryIcons;
import 'materials_screen.dart';

/// สกินบ้าน (เปลี่ยนสีผนัง/ขอบ ไม่มีผลต่อความทนทาน)
class HouseSkin {
  const HouseSkin(this.id, this.nameTh, this.price);
  final String id;
  final String nameTh;
  final int price;
}

const houseSkins = [
  HouseSkin('default', 'ดั้งเดิม', 0),
  HouseSkin('mono', 'มินิมอลขาว', 100),
  HouseSkin('pastel', 'พาสเทล', 150),
  HouseSkin('night', 'ฟ้ากลางคืน', 200),
  HouseSkin('thai', 'ไทยร่วมสมัย', 250),
];

/// ร้านค้า (GDD 3.6): ใช้เหรียญในเกมปลดวัสดุก่อนถึงด่าน และซื้อสกิน — ไม่มีเงินจริง
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(gameDataProvider).value;
    final progress = ref.watch(progressProvider);
    final ctrl = ref.read(progressProvider.notifier);
    if (data == null) {
      return const Scaffold(
          backgroundColor: DPColors.bg,
          body: Center(child: CircularProgressIndicator()));
    }
    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    final mats = data.materials.values.where((m) => m.shopPrice > 0).toList()
      ..sort((a, b) => a.unlockLevel.compareTo(b.unlockLevel));

    Widget matTile(BuildMaterial m) {
      final owned = progress.materialUnlocked(m, data);
      return _ShopTile(
        swatch: materialColor(m.id),
        icon: categoryIcons[m.part]!,
        title: m.nameTh,
        subtitle: owned
            ? 'ใช้ได้แล้ว'
            : 'ปลดฟรีที่ด่าน ${m.unlockLevel} หรือซื้อตอนนี้',
        price: m.shopPrice,
        owned: owned,
        affordable: progress.coins >= m.shopPrice,
        onInfo: () => showMaterialDetail(context, m, locked: !owned),
        onBuy: () {
          if (ctrl.buy(m.id, m.shopPrice)) {
            AudioManager.instance..sfx(Sfx.coin)..sfx(Sfx.unlock);
            toast('ปลดล็อก ${m.nameTh} แล้ว!');
          } else {
            UiFeedback.denied();
            toast('เหรียญไม่พอ ผ่านด่านให้ได้ดาวเพิ่มเพื่อรับเหรียญ');
          }
        },
      );
    }

    Widget skinTile(HouseSkin s) {
      final owned = s.price == 0 || progress.purchased.contains('skin_${s.id}');
      final using = progress.skin == s.id;
      return _ShopTile(
        swatch: skinWallTint(s.id) ?? const Color(0xFFB5643C),
        trim: skinTrim(s.id),
        icon: PxIcon.home,
        title: 'สกิน ${s.nameTh}',
        subtitle: using ? 'กำลังใช้' : (owned ? 'แตะเพื่อใช้' : 'เปลี่ยนสีบ้าน'),
        price: s.price,
        owned: owned,
        using: using,
        affordable: progress.coins >= s.price,
        onBuy: () {
          if (owned) {
            AudioManager.instance.sfx(Sfx.placeWood);
            ctrl.setSkin(s.id);
            return;
          }
          if (ctrl.buy('skin_${s.id}', s.price)) {
            AudioManager.instance..sfx(Sfx.coin)..sfx(Sfx.unlock);
            ctrl.setSkin(s.id);
            toast('ได้สกิน ${s.nameTh} แล้ว!');
          } else {
            UiFeedback.denied();
            toast('เหรียญไม่พอ');
          }
        },
      );
    }

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          PixelHeader(
            title: 'ร้านค้า',
            onBack: () => Navigator.of(context).maybePop(),
            trailing:
                PixelBadge(text: '${progress.coins}', pxIcon: PxIcon.coin),
          ),
          Expanded(
            child: ListView(padding: Space.all2, children: [
              Text('วัสดุ', style: AppFonts.pixel(size: 12, color: DPColors.gold)),
              const SizedBox(height: 6),
              for (final m in mats) matTile(m),
              const SizedBox(height: 10),
              Text('สกินบ้าน', style: AppFonts.pixel(size: 12, color: DPColors.gold)),
              const SizedBox(height: 6),
              for (final s in houseSkins) skinTile(s),
              const SizedBox(height: 8),
              Text('เหรียญได้จากการผ่านด่าน: ดาวใหม่ดวงละ 60 เหรียญ และผ่านด่านครั้งละ 10 เหรียญ',
                  style: AppFonts.thai(size: 12, color: DPColors.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ShopTile extends StatelessWidget {
  const _ShopTile({
    required this.swatch,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.owned,
    required this.affordable,
    required this.onBuy,
    this.trim,
    this.using = false,
    this.onInfo,
  });
  final Color swatch;
  final Color? trim;
  final PxIcon icon;
  final String title;
  final String subtitle;
  final int price;
  final bool owned;
  final bool using;
  final bool affordable;
  final VoidCallback onBuy;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.x1),
      child: PixelPanel(
        padding: const EdgeInsets.all(Space.x1),
        child: Row(children: [
          GestureDetector(
            onTap: onInfo,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: swatch,
                border: Border.all(color: trim ?? DPColors.ink, width: 3),
              ),
              child: Center(child: PixelIcon(icon, size: 24, color: DPColors.ink.withValues(alpha: .55))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: onInfo,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.thai(size: 15, weight: FontWeight.w600)),
                Text(subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.thai(size: 12, color: DPColors.muted)),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          if (using)
            const Padding(padding: EdgeInsets.all(Space.x1), child: PixelIcon(PxIcon.check, size: 24, color: DPColors.ok, semanticLabel: 'กำลังใช้'))
          else if (owned && onInfo != null)
            const Padding(padding: EdgeInsets.all(Space.x1), child: PixelIcon(PxIcon.check, size: 20, color: DPColors.ok, semanticLabel: 'มีแล้ว'))
          else
            PixelButton(
              label: owned ? 'ใช้' : '$price',
              pxIcon: owned ? null : PxIcon.coin,
              compact: true,
              variant: owned || !affordable ? ButtonVariant.secondary : ButtonVariant.primary,
              sound: null,
              onPressed: onBuy,
            ),
        ]),
      ),
    );
  }
}
