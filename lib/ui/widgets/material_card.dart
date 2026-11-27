import 'package:material_ui/material_ui.dart';

import '../../core/models/material.dart';
import '../../core/models/part_slot.dart';
import '../theme/colors.dart';
import '../theme/pixel_icons.dart';
import '../theme/pixel_widgets.dart';
import '../theme/tokens.dart';

/// สีแถบค่าต้านทานของแต่ละภัย
const hazardColors = hazardTint;

/// แถบค่าความต้านทานของวัสดุ (ลม/น้ำ/แผ่นดินไหว/ไฟ)
class ResistBars extends StatelessWidget {
  const ResistBars({super.key, required this.m, this.dense = false});
  final BuildMaterial m;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final h in Hazard.values)
          Padding(
            padding: EdgeInsets.only(top: dense ? 2 : Space.half),
            child: Row(children: [
              PixelIcon(PxIcon.hazard(h),
                  size: dense ? 12 : 16, color: hazardTint[h], semanticLabel: h.th),
              const SizedBox(width: Space.half),
              Expanded(
                child: PixelBar(
                  value: m.resist(h) / 100,
                  height: dense ? 8 : 12,
                  segments: 10,
                  color: hazardTint[h],
                ),
              ),
              if (!dense) ...[
                const SizedBox(width: Space.half),
                SizedBox(
                    width: 28,
                    child: Text('${m.resist(h)}',
                        style: AppText.number(size: 13), textAlign: TextAlign.right)),
              ],
            ]),
          ),
      ],
    );
  }
}

/// การ์ดเลือกวัสดุในหน้า Build — เลือกแล้วยกขึ้น, แตะค้างดูคำอธิบาย
class MaterialCard extends StatefulWidget {
  const MaterialCard({
    super.key,
    required this.m,
    required this.price,
    required this.selected,
    required this.locked,
    required this.affordable,
    required this.onTap,
    this.lockText = '',
    this.width,
  });

  final BuildMaterial m;
  final int price;
  final bool selected;
  final bool locked;
  final bool affordable;
  final VoidCallback onTap;
  final String lockText;
  final double? width;

  @override
  State<MaterialCard> createState() => _MaterialCardState();
}

class _MaterialCardState extends State<MaterialCard> {
  final _shake = ShakeController();
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final disabled = widget.locked || (!widget.affordable && !widget.selected);
    final lift = widget.selected ? Space.shadow : (_hover && !disabled ? 2.0 : 0.0);
    final fill = widget.selected
        ? DPColors.panelHi
        : disabled
            ? const Color(0xFF1E2833)
            : DPColors.panel;
    final textColor = disabled ? DPColors.disabledText : DPColors.cream;

    final card = CustomPaint(
      painter: PixelFramePainter(
        fill: fill,
        border: widget.selected ? DPColors.gold : DPColors.ink,
        px: 3,
        shadowOffset: lift,
      ),
      child: Padding(
        padding: EdgeInsets.only(right: lift, bottom: lift),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.x1 + 2, Space.x1, Space.x1 + 2, Space.x1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(m.nameTh,
                      style: AppText.small(color: textColor, weight: FontWeight.w600)
                          .copyWith(height: 1.3)),
                ),
                if (widget.locked)
                  const PixelIcon(PxIcon.lock, size: 16, color: DPColors.muted)
                else if (widget.selected)
                  const PixelIcon(PxIcon.check, size: 16, color: DPColors.gold),
              ]),
              const SizedBox(height: Space.half),
              Row(children: [
                const PixelIcon(PxIcon.coin, size: 14),
                const SizedBox(width: Space.half),
                Text('${widget.price}',
                    style: AppText.number(
                        size: 14,
                        color: widget.affordable || widget.selected
                            ? textColor
                            : DPColors.dangerText)),
                if (widget.locked) ...[
                  const SizedBox(width: Space.x1),
                  Flexible(child: Text(widget.lockText, style: AppText.small())),
                ],
              ]),
              const SizedBox(height: Space.half),
              if (m.part != PartSlot.extra)
                Opacity(opacity: disabled ? .6 : 1, child: ResistBars(m: m, dense: true))
              else
                Text(m.pros, style: AppText.small(color: DPColors.teal).copyWith(height: 1.3)),
            ],
          ),
        ),
      ),
    );

    return Shake(
      controller: _shake,
      child: SizedBox(
        width: widget.width,
        child: Tooltip(
          message: '${m.nameTh}\n${m.desc}',
          triggerMode: TooltipTriggerMode.longPress,
          child: Semantics(
            button: true,
            selected: widget.selected,
            label: '${m.nameTh} ราคา ${widget.price}${widget.locked ? ' ล็อก' : ''}',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hover = true),
              onExit: (_) => setState(() => _hover = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (disabled) _shake.shake();
                  widget.onTap();
                },
                // ยกขึ้นเมื่อเลือก (เงาแข็งโผล่ใต้การ์ด)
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
        ),
      ),
    );
  }
}
