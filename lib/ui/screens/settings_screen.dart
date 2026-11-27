import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../../state/progress_store.dart';
import '../theme/colors.dart';
import '../theme/pixel_icons.dart';
import '../theme/pixel_widgets.dart';
import '../theme/tokens.dart';
import '../widgets/appear.dart';

/// หน้าตั้งค่า: เสียงเพลง/เอฟเฟกต์, ลดการเคลื่อนไหว, ภาษา, รีเซ็ตความคืบหน้า
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: Space.all2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PixelPanel(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('รีเซ็ตความคืบหน้า?', style: AppText.title(color: DPColors.dangerText)),
              const SizedBox(height: Space.x1),
              Text(
                'ดาว เหรียญ ด่านที่ปลด ของที่ซื้อ และแบบบ้านที่บันทึกไว้จะหายทั้งหมด และย้อนกลับไม่ได้',
                style: AppText.body(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.x2),
              Row(children: [
                Expanded(
                  child: PixelButton(
                    label: 'ยกเลิก',
                    expand: true,
                    variant: ButtonVariant.secondary,
                    sound: Sfx.back,
                    onPressed: () => Navigator.of(ctx).pop(false),
                  ),
                ),
                const SizedBox(width: Space.x2),
                Expanded(
                  child: PixelButton(
                    label: 'รีเซ็ต',
                    expand: true,
                    variant: ButtonVariant.danger,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
    if (yes != true || !context.mounted) return;
    ref.read(progressProvider.notifier).resetProgress();
    UiFeedback.heavy(Sfx.woodBreak);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('รีเซ็ตความคืบหน้าแล้ว')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final ctrl = ref.read(progressProvider.notifier);

    Widget section(int i, String title, Widget child) => Appear(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: Space.x2),
            child: PixelPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: AppText.body(color: DPColors.gold, weight: FontWeight.w700)),
                const SizedBox(height: Space.x1),
                child,
              ]),
            ),
          ),
        );

    Widget slider(PxIcon icon, String label, double v, ValueChanged<double> onChanged,
            {VoidCallback? onEnd}) =>
        Row(children: [
          PixelIcon(icon, size: 22, color: DPColors.cream),
          const SizedBox(width: Space.x1),
          SizedBox(width: 92, child: Text(label, style: AppText.body())),
          Expanded(
            child: Slider(
              value: v,
              onChanged: p.sound ? onChanged : null,
              onChangeEnd: (_) => onEnd?.call(),
              semanticFormatterCallback: (x) => '${(x * 100).round()}%',
            ),
          ),
          SizedBox(
            width: 44,
            child: Text('${(v * 100).round()}%',
                textAlign: TextAlign.right, style: AppText.number(size: 14)),
          ),
        ]);

    Widget toggle(String label, String hint, bool on, ValueChanged<bool> set) => Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: AppText.body()),
              Text(hint, style: AppText.small()),
            ]),
          ),
          const SizedBox(width: Space.x1),
          PixelButton(
            label: on ? 'เปิด' : 'ปิด',
            compact: true,
            variant: on ? ButtonVariant.primary : ButtonVariant.secondary,
            onPressed: () => set(!on),
          ),
        ]);

    return Scaffold(
      backgroundColor: DPColors.bg,
      body: SafeArea(
        child: Column(children: [
          const PixelHeader(title: 'ตั้งค่า'),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(padding: Space.all2, children: [
                  section(
                    0,
                    'เสียง',
                    Column(children: [
                      toggle('เสียงทั้งหมด', 'ปิดเพื่อเงียบทั้งเพลงและเอฟเฟกต์', p.sound,
                          (_) => ctrl.toggleSound()),
                      const SizedBox(height: Space.x1),
                      slider(PxIcon.soundOn, 'เพลง', p.musicVolume, ctrl.setMusicVolume),
                      slider(PxIcon.soundOn, 'เอฟเฟกต์', p.sfxVolume, ctrl.setSfxVolume,
                          onEnd: () => AudioManager.instance.sfx(Sfx.coin)),
                    ]),
                  ),
                  section(
                    1,
                    'การแสดงผล',
                    toggle('ลดการเคลื่อนไหว', 'ปิดจอสั่น แฟลชฟ้าแลบ และแอนิเมชันเด้ง',
                        p.reduceMotion, ctrl.setReduceMotion),
                  ),
                  section(
                    2,
                    'ภาษา',
                    Row(children: [
                      PixelButton(
                        label: 'ไทย',
                        compact: true,
                        variant: ButtonVariant.secondary,
                        selected: p.language == 'th',
                        onPressed: () => ctrl.setLanguage('th'),
                      ),
                      const SizedBox(width: Space.x1),
                      const PixelButton(
                        label: 'English',
                        compact: true,
                        variant: ButtonVariant.secondary,
                        enabled: false,
                        tooltip: 'ยังไม่รองรับ',
                      ),
                      const SizedBox(width: Space.x1),
                      Expanded(child: Text('ภาษาอังกฤษยังไม่รองรับ', style: AppText.small())),
                    ]),
                  ),
                  section(
                    3,
                    'ข้อมูลเกม',
                    Row(children: [
                      Expanded(
                        child: Text('ลบดาว เหรียญ และแบบบ้านทั้งหมด (ค่าตั้งค่ายังอยู่)',
                            style: AppText.small()),
                      ),
                      const SizedBox(width: Space.x1),
                      PixelButton(
                        label: 'รีเซ็ต',
                        compact: true,
                        variant: ButtonVariant.danger,
                        onPressed: () => _confirmReset(context, ref),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
