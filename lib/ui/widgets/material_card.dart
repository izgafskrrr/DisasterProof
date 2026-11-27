import 'package:material_ui/material_ui.dart';

import '../../core/models/material.dart';
import '../../core/models/part_slot.dart';
import '../theme/colors.dart';
import '../theme/pixel_widgets.dart';
import '../theme/text.dart';

/// ไอคอนค่าความต้านทาน 4 ด้าน
const hazardIcons = {
  Hazard.storm: Icons.air,
  Hazard.flood: Icons.water_drop,
  Hazard.quake: Icons.vibration,
  Hazard.fire: Icons.local_fire_department,
};

const hazardColors = {
  Hazard.storm: Color(0xFF9FC6E8),
  Hazard.flood: Color(0xFF4FA3D9),
  Hazard.quake: Color(0xFFD9A35B),
  Hazard.fire: DPColors.fire,
};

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
            padding: EdgeInsets.only(top: dense ? 2 : 3),
            child: Row(children: [
              Icon(hazardIcons[h], size: dense ? 12 : 14, color: hazardColors[h]),
              const SizedBox(width: 4),
              Expanded(
                child: PixelBar(
                  value: m.resist(h) / 100,
                  height: dense ? 8 : 10,
                  segments: 10,
                  color: hazardColors[h],
                ),
              ),
              if (!dense) ...[
                const SizedBox(width: 4),
                SizedBox(
                    width: 22,
                    child: Text('${m.resist(h)}',
                        style: AppFonts.mono(size: 11), textAlign: TextAlign.right)),
              ],
            ]),
          ),
      ],
    );
  }
}

/// การ์ดเลือกวัสดุในหน้า Build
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

  @override
  Widget build(BuildContext context) {
    final disabled = widget.locked || (!widget.affordable && !widget.selected);
    final fill = widget.selected
        ? DPColors.panelHi
        : disabled
            ? const Color(0xFF2A3440)
            : DPColors.panel;
    final card = CustomPaint(
      painter: PixelBoxPainter(
        fill: fill,
        border: widget.selected ? DPColors.gold : DPColors.ink,
        px: widget.selected ? 4 : 3,
      ),
      child: Opacity(
        opacity: disabled ? .55 : 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(
                  child: Text(widget.m.nameTh,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.thai(size: 13, weight: FontWeight.w600, height: 1.15)),
                ),
                if (widget.locked)
                  const Icon(Icons.lock, size: 16, color: DPColors.muted)
                else if (widget.selected)
                  const Icon(Icons.check_box, size: 16, color: DPColors.gold),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.monetization_on, size: 14, color: DPColors.gold),
                const SizedBox(width: 3),
                Text('${widget.price}',
                    style: AppFonts.mono(
                        size: 13,
                        color: widget.affordable || widget.selected
                            ? DPColors.cream
                            : DPColors.danger)),
                if (widget.locked) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(widget.lockText,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.thai(size: 10, color: DPColors.muted)),
                  ),
                ],
              ]),
              if (widget.m.part != PartSlot.extra)
                ResistBars(m: widget.m, dense: true)
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(widget.m.pros,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.thai(size: 11, color: DPColors.teal, height: 1.2)),
                ),
            ],
          ),
        ),
      ),
    );
    return Shake(
      controller: _shake,
      child: SizedBox(
        width: widget.width,
        child: Semantics(
          button: true,
          selected: widget.selected,
          label: widget.m.nameTh,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (disabled) _shake.shake();
              widget.onTap();
            },
            child: card,
          ),
        ),
      ),
    );
  }
}
