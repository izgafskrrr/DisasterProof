import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'text.dart';

/// ขอบพิกเซลหนา (มุมตัดเป็นขั้นบันได) ใช้ร่วมกันทุกวิดเจ็ต
class PixelBoxPainter extends CustomPainter {
  PixelBoxPainter({
    required this.fill,
    this.border = DPColors.ink,
    this.highlight,
    this.shadow,
    this.px = 3,
  });

  final Color fill;
  final Color border;
  final Color? highlight;
  final Color? shadow;
  final double px;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    final w = size.width, h = size.height;
    // ขอบนอก (เว้นมุม 1 พิกเซล = มุมมนแบบพิกเซล)
    p.color = border;
    canvas.drawRect(Rect.fromLTWH(px, 0, w - 2 * px, h), p);
    canvas.drawRect(Rect.fromLTWH(0, px, w, h - 2 * px), p);
    // พื้น
    p.color = fill;
    canvas.drawRect(Rect.fromLTWH(px, px, w - 2 * px, h - 2 * px), p);
    // ไฮไลต์บน-ซ้าย
    if (highlight != null) {
      p.color = highlight!;
      canvas.drawRect(Rect.fromLTWH(px, px, w - 2 * px, px), p);
      canvas.drawRect(Rect.fromLTWH(px, px, px, h - 2 * px), p);
    }
    // เงาล่าง-ขวา
    if (shadow != null) {
      p.color = shadow!;
      canvas.drawRect(Rect.fromLTWH(px, h - 2 * px, w - 2 * px, px), p);
      canvas.drawRect(Rect.fromLTWH(w - 2 * px, px, px, h - 2 * px), p);
    }
  }

  @override
  bool shouldRepaint(PixelBoxPainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.highlight != highlight ||
      old.shadow != shadow ||
      old.px != px;
}

Color _shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl
      .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
      .toColor();
}

/// แผงพื้นหลังสไตล์พิกเซล
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.color = DPColors.panel,
    this.padding = const EdgeInsets.all(12),
    this.borderColor = DPColors.ink,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: PixelBoxPainter(
        fill: color,
        border: borderColor,
        highlight: _shade(color, .06),
        shadow: _shade(color, -.06),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// ปุ่มพิกเซล: กดแล้วยุบลง, ปิดใช้งาน = สีเทา + สั่นเมื่อแตะ
class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color = DPColors.gold,
    this.textColor = DPColors.ink,
    this.icon,
    this.enabled = true,
    this.onDisabledTap,
    this.compact = false,
    this.expand = false,
    this.pixelFont = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final IconData? icon;
  final bool enabled;
  final VoidCallback? onDisabledTap;
  final bool compact;
  final bool expand;
  final bool pixelFont;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _down = false;
  final _shake = ShakeController();

  bool get _enabled => widget.enabled && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final fill = _enabled ? widget.color : const Color(0xFF5A6572);
    final txt = _enabled ? widget.textColor : const Color(0xFFB8C1CA);
    final drop = _down ? 0.0 : 4.0;
    final minH = widget.compact ? 40.0 : 52.0;
    final style = widget.pixelFont
        ? AppFonts.pixel(size: widget.compact ? 10 : 13, color: txt)
        : AppFonts.thai(
            size: widget.compact ? 14 : 17,
            weight: FontWeight.w600,
            color: txt,
            height: 1.1);
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: widget.compact ? 18 : 22, color: txt),
          if (widget.label.isNotEmpty) const SizedBox(width: 8),
        ],
        if (widget.label.isNotEmpty)
          Flexible(
            child: Text(widget.label,
                style: style,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
      ],
    );
    return Shake(
      controller: _shake,
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: () {
            if (_enabled) {
              widget.onPressed!();
            } else {
              _shake.shake();
              widget.onDisabledTap?.call();
            }
          },
          child: Padding(
            padding: EdgeInsets.only(top: 4 - drop),
            child: CustomPaint(
              painter: _ButtonShadowPainter(drop),
              child: Padding(
                padding: EdgeInsets.only(bottom: drop),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minH, minWidth: minH),
                  child: CustomPaint(
                    painter: PixelBoxPainter(
                      fill: fill,
                      highlight: _shade(fill, .12),
                      shadow: _shade(fill, -.12),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: widget.compact ? 10 : 16, vertical: 8),
                      child: Center(widthFactor: 1, child: content),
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

class _ButtonShadowPainter extends CustomPainter {
  _ButtonShadowPainter(this.drop);
  final double drop;
  @override
  void paint(Canvas canvas, Size size) {
    if (drop <= 0) return;
    final p = Paint()
      ..color = DPColors.ink
      ..isAntiAlias = false;
    canvas.drawRect(
        Rect.fromLTWH(3, size.height - drop - 3, size.width - 6, drop + 3), p);
  }

  @override
  bool shouldRepaint(_ButtonShadowPainter old) => old.drop != drop;
}

/// แถบ HP พิกเซลแบบแบ่งช่อง สีเขียว→เหลือง→แดงตามค่า
class PixelBar extends StatelessWidget {
  const PixelBar({
    super.key,
    required this.value,
    this.height = 18,
    this.segments = 20,
    this.color,
    this.label,
  });

  /// 0..1
  final double value;
  final double height;
  final int segments;
  final Color? color;
  final String? label;

  static Color hpColor(double v) {
    if (v > .6) return DPColors.ok;
    if (v > .3) return DPColors.warn;
    return DPColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final bar = SizedBox(
      height: height,
      child: CustomPaint(
        painter: _BarPainter(
            value.clamp(0.0, 1.0), segments, color ?? hpColor(value)),
        size: Size.infinite,
      ),
    );
    if (label == null) return bar;
    return Row(children: [
      SizedBox(
          width: 86,
          child: Text(label!,
              style: AppFonts.thai(size: 13), overflow: TextOverflow.ellipsis)),
      Expanded(child: bar),
    ]);
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.value, this.segments, this.color);
  final double value;
  final int segments;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    p.color = DPColors.ink;
    canvas.drawRect(Offset.zero & size, p);
    p.color = DPColors.panelLo;
    canvas.drawRect(Rect.fromLTWH(2, 2, size.width - 4, size.height - 4), p);
    final inner = size.width - 4;
    final segW = inner / segments;
    final filled = (value * segments).ceil();
    for (var i = 0; i < segments; i++) {
      if (i >= filled) break;
      final x = 2 + i * segW;
      p.color = color;
      canvas.drawRect(
          Rect.fromLTWH(x.floorToDouble(), 2,
              math.max(1, segW.floorToDouble() - 1), size.height - 4),
          p);
      p.color = _shade(color, .15);
      canvas.drawRect(
          Rect.fromLTWH(x.floorToDouble(), 2,
              math.max(1, segW.floorToDouble() - 1), 2),
          p);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value || old.color != color || old.segments != segments;
}

/// ป้ายเล็ก (เหรียญ, ดาว, ราคา)
class PixelBadge extends StatelessWidget {
  const PixelBadge({
    super.key,
    required this.text,
    this.icon,
    this.color = DPColors.panelHi,
    this.textColor = DPColors.cream,
    this.iconColor = DPColors.gold,
  });

  final String text;
  final IconData? icon;
  final Color color;
  final Color textColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: PixelBoxPainter(fill: color, px: 2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 5),
          ],
          Text(text, style: AppFonts.mono(size: 14, color: textColor)),
        ]),
      ),
    );
  }
}

/// ตัวสั่ง [Shake]
class ShakeController extends ChangeNotifier {
  void shake() => notifyListeners();
}

/// สั่นซ้าย-ขวาเมื่อ [controller] สั่ง (ใช้กับการ์ด/ปุ่มที่กดไม่ได้)
class Shake extends StatefulWidget {
  const Shake({super.key, required this.controller, required this.child});
  final ShakeController controller;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 360));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_go);
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_go);
      widget.controller.addListener(_go);
    }
  }

  void _go() => _a.forward(from: 0);

  @override
  void dispose() {
    widget.controller.removeListener(_go);
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) {
        final t = _a.value;
        final dx = t == 0 || t == 1
            ? 0.0
            : (math.sin(t * math.pi * 6) * 6 * (1 - t)).roundToDouble();
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// หัวข้อหน้าจอแบบพิกเซล + ปุ่มย้อนกลับ
class PixelHeader extends StatelessWidget {
  const PixelHeader({super.key, required this.title, this.trailing, this.onBack});
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(children: [
        PixelButton(
          label: '',
          icon: Icons.arrow_back,
          compact: true,
          color: DPColors.panelHi,
          textColor: DPColors.cream,
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title,
              style: AppFonts.thai(
                  size: 22, weight: FontWeight.w700, color: DPColors.gold),
              overflow: TextOverflow.ellipsis),
        ),
        ?trailing,
      ]),
    );
  }
}
