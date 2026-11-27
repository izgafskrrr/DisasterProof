import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../services/audio_manager.dart';
import '../../services/feedback.dart';
import '../painters/sprites.dart';
import 'colors.dart';
import 'pixel_icons.dart';
import 'text.dart';
import 'tokens.dart';

Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
}

/// กรอบพิกเซลแบบ 9-slice: มุมขั้นบันได + ขอบหนา + ไฮไลต์/เงาใน + เงาแข็งเยื้อง 4px
///
/// ถ้ามี sprite `ui/frame_<name>` (PNG 24×24, มุม 8px) ใน manifest จะใช้ drawImageNine แทน
class PixelFramePainter extends CustomPainter {
  PixelFramePainter({
    required this.fill,
    this.border = DPColors.ink,
    this.shadowOffset = Space.shadow,
    this.bevel = true,
    this.px = 3,
    this.sprite,
  });

  final Color fill;
  final Color border;

  /// 0 = ไม่มีเงา
  final double shadowOffset;
  final bool bevel;
  final double px;
  final String? sprite;

  void _stepRect(Canvas c, Rect r, Paint p) {
    c.drawRect(Rect.fromLTRB(r.left + px, r.top, r.right - px, r.bottom), p);
    c.drawRect(Rect.fromLTRB(r.left, r.top + px, r.right, r.bottom - px), p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    final s = shadowOffset;
    final box = Rect.fromLTWH(0, 0, size.width - s, size.height - s);
    if (s > 0) {
      p.color = DPColors.ink;
      _stepRect(canvas, box.shift(Offset(s, s)), p);
    }
    final img = sprite == null ? null : SpriteRegistry.instance['ui/frame_$sprite'];
    if (img != null) {
      final cs = img.width / 3;
      canvas.drawImageNine(
        img,
        Rect.fromLTWH(cs, cs, cs, cs),
        box,
        Paint()..filterQuality = ui.FilterQuality.none,
      );
      return;
    }
    p.color = border;
    _stepRect(canvas, box, p);
    p.color = fill;
    final inner = box.deflate(px);
    canvas.drawRect(inner, p);
    if (bevel) {
      p.color = shade(fill, .07);
      canvas.drawRect(Rect.fromLTWH(inner.left, inner.top, inner.width, px), p);
      canvas.drawRect(Rect.fromLTWH(inner.left, inner.top, px, inner.height), p);
      p.color = shade(fill, -.07);
      canvas.drawRect(Rect.fromLTWH(inner.left, inner.bottom - px, inner.width, px), p);
      canvas.drawRect(Rect.fromLTWH(inner.right - px, inner.top, px, inner.height), p);
    }
  }

  @override
  bool shouldRepaint(PixelFramePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.shadowOffset != shadowOffset ||
      old.bevel != bevel ||
      old.px != px ||
      old.sprite != sprite;
}

/// เดิม: ใช้ในแท็บ/การ์ด/โหนดด่าน (ไม่มีเงาเยื้อง)
class PixelBoxPainter extends PixelFramePainter {
  PixelBoxPainter({required super.fill, super.border, super.px})
      : super(shadowOffset: 0);
}

enum PanelTone { normal, raised, sunken }

/// แผงพื้นหลัง: ทุกแผงในเกมใช้ตัวนี้
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.tone = PanelTone.normal,
    this.padding = Space.all2,
    this.borderColor = DPColors.ink,
    this.shadow = true,
  });

  final Widget child;
  final PanelTone tone;
  final EdgeInsetsGeometry padding;
  final Color borderColor;
  final bool shadow;

  Color get fill => switch (tone) {
        PanelTone.normal => DPColors.panel,
        PanelTone.raised => DPColors.panelHi,
        PanelTone.sunken => DPColors.panelLo,
      };

  @override
  Widget build(BuildContext context) {
    final s = shadow ? Space.shadow : 0.0;
    return CustomPaint(
      painter: PixelFramePainter(
          fill: fill, border: borderColor, shadowOffset: s, sprite: 'panel'),
      child: Padding(
        padding: EdgeInsets.only(right: s, bottom: s),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// ปุ่ม 3 แบบตามระบบ
enum ButtonVariant {
  /// ส้มทอง — การกระทำหลักของหน้า
  primary,

  /// กรมท่าขอบครีม — การกระทำรอง/แท็บ
  secondary,

  /// แดง — ลบ/รีเซ็ต
  danger,
}

/// ปุ่มพิกเซล: ปกติ / hover / กด (ยุบลง 4px ทับเงา) / ปิดใช้งาน
/// แตะได้อย่างน้อย 48×48, มีเสียง + haptic ทันทีที่กด
class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = ButtonVariant.primary,
    this.icon,
    this.pxIcon,
    this.enabled = true,
    this.onDisabledTap,
    this.compact = false,
    this.expand = false,
    this.pixelFont = false,
    this.selected = false,
    this.tooltip,
    this.sound = Sfx.click,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final IconData? icon;
  final PxIcon? pxIcon;
  final bool enabled;
  final VoidCallback? onDisabledTap;
  final bool compact;
  final bool expand;
  final bool pixelFont;

  /// แท็บ/ตัวเลือกที่ถูกเลือก (ขอบทอง)
  final bool selected;
  final String? tooltip;
  final Sfx? sound;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _down = false;
  bool _hover = false;
  final _shake = ShakeController();

  bool get _enabled => widget.enabled && widget.onPressed != null;

  (Color fill, Color text, Color border) get _colors {
    if (!_enabled) return (DPColors.disabled, DPColors.disabledText, DPColors.ink);
    final (f, t, b) = switch (widget.variant) {
      ButtonVariant.primary => (DPColors.gold, DPColors.ink, DPColors.ink),
      ButtonVariant.secondary => (
          DPColors.navy,
          DPColors.cream,
          widget.selected ? DPColors.gold : DPColors.cream
        ),
      ButtonVariant.danger => (DPColors.dangerDeep, DPColors.cream, DPColors.ink),
    };
    return (_hover ? shade(f, .06) : f, t, b);
  }

  @override
  Widget build(BuildContext context) {
    final (fill, txt, border) = _colors;
    final drop = _down ? Space.shadow : 0.0;
    final style = widget.pixelFont
        ? AppText.pixel(size: widget.compact ? 11 : 14, color: txt)
        : AppFonts.thai(
            size: widget.compact ? 15 : 17,
            weight: FontWeight.w600,
            color: txt,
            height: 1.25);
    final iconSize = widget.compact ? 20.0 : 24.0;
    final iconW = widget.pxIcon != null
        ? PixelIcon(widget.pxIcon!, size: iconSize, color: txt)
        : widget.icon != null
            ? Icon(widget.icon, size: iconSize, color: txt)
            : null;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (iconW != null) ...[
          iconW,
          if (widget.label.isNotEmpty) const SizedBox(width: Space.x1),
        ],
        if (widget.label.isNotEmpty)
          Flexible(
            // คำเดียว (ไม่มีช่องว่าง) ห้ามหักกลางคำ — ย่อให้พอดีแทน
            child: widget.label.contains(' ')
                ? Text(widget.label,
                    style: style, textAlign: TextAlign.center, softWrap: true, maxLines: 2)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.label,
                        style: style, textAlign: TextAlign.center, maxLines: 1)),
          ),
      ],
    );

    Widget button = MouseRegion(
      cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      onEnter: (_) {
        if (!_enabled) return;
        setState(() => _hover = true);
        AudioManager.instance.sfx(Sfx.hover);
      },
      onExit: (_) => setState(() {
        _hover = false;
        _down = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (!_enabled) return;
          setState(() => _down = true);
          // ผลตอบกลับภายใน 100ms: เสียง+haptic ตอนนิ้วแตะ ไม่ต้องรอปล่อย
          if (widget.sound != null) UiFeedback.tap(widget.sound!);
        },
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          if (_enabled) {
            widget.onPressed!();
          } else {
            _shake.shake();
            UiFeedback.denied();
            widget.onDisabledTap?.call();
          }
        },
        child: Transform.translate(
          offset: Offset(drop, drop),
          child: CustomPaint(
            painter: PixelFramePainter(
              fill: fill,
              border: border,
              shadowOffset: Space.shadow - drop,
              px: 3,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                  right: Space.shadow - drop, bottom: Space.shadow - drop),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    minHeight: Space.tap, minWidth: Space.tap),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? Space.x1 + 2 : Space.x2,
                      vertical: Space.half + 2),
                  child: Center(widthFactor: 1, heightFactor: 1, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return Shake(
      controller: _shake,
      child: Semantics(
        button: true,
        enabled: _enabled,
        selected: widget.selected,
        label: widget.label.isEmpty ? widget.tooltip : widget.label,
        child: button,
      ),
    );
  }
}

/// แถบ HP พิกเซลแบ่งช่อง + แถบหน่วงสีขาวตามหลังเวลาค่าลด
class PixelBar extends StatefulWidget {
  const PixelBar({
    super.key,
    required this.value,
    this.height = 18,
    this.segments = 20,
    this.color,
    this.trail = false,
  });

  /// 0..1
  final double value;
  final double height;
  final int segments;
  final Color? color;

  /// แสดงแถบสีขาวที่ค่อย ๆ ลดตามค่าจริง
  final bool trail;

  static Color hpColor(double v) {
    if (v > .6) return DPColors.ok;
    if (v > .3) return DPColors.warn;
    return DPColors.danger;
  }

  @override
  State<PixelBar> createState() => _PixelBarState();
}

class _PixelBarState extends State<PixelBar> with SingleTickerProviderStateMixin {
  late double _trail = widget.value;
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700))
    ..addListener(() => setState(() {
          final k = Curves.easeIn.transform(((_a.value - .35) / .65).clamp(0.0, 1.0));
          _trail = _from + (_to - _from) * k;
        }));
  double _from = 0, _to = 0;

  @override
  void didUpdateWidget(PixelBar old) {
    super.didUpdateWidget(old);
    if (!widget.trail) {
      _trail = widget.value;
      return;
    }
    if (widget.value < _trail - .002) {
      // ค้างไว้แป๊บหนึ่งแล้วค่อยลดตาม (ช่วงแรก 35% ของเวลาเป็นช่วงค้าง)
      if (!_a.isAnimating) {
        _from = _trail;
        _to = widget.value;
        _a.forward(from: 0);
      } else {
        _to = widget.value;
      }
    } else if (widget.value > _trail) {
      _trail = widget.value;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value.clamp(0.0, 1.0);
    return SizedBox(
      height: widget.height,
      child: CustomPaint(
        painter: _BarPainter(v, _trail.clamp(v, 1.0), widget.segments,
            widget.color ?? PixelBar.hpColor(v)),
        size: Size.infinite,
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.value, this.trail, this.segments, this.color);
  final double value;
  final double trail;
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
    final trailed = (trail * segments).ceil();
    for (var i = 0; i < trailed; i++) {
      final x = (2 + i * segW).floorToDouble();
      final w = math.max(1.0, segW.floorToDouble() - 1);
      final c = i < filled ? color : DPColors.cream;
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x, 2, w, size.height - 4), p);
      if (i < filled) {
        p.color = shade(c, .15);
        canvas.drawRect(Rect.fromLTWH(x, 2, w, 2), p);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value || old.trail != trail || old.color != color || old.segments != segments;
}

/// ป้ายเล็ก (เหรียญ ดาว ราคา)
class PixelBadge extends StatelessWidget {
  const PixelBadge({
    super.key,
    required this.text,
    this.icon,
    this.pxIcon,
    this.textColor = DPColors.cream,
    this.iconColor = DPColors.gold,
  });

  final String text;
  final IconData? icon;
  final PxIcon? pxIcon;
  final Color textColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: PixelFramePainter(fill: DPColors.panelHi, px: 2, shadowOffset: 2, bevel: false),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.x1, Space.half, Space.x1 + 2, Space.half + 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (pxIcon != null) ...[
            PixelIcon(pxIcon!, size: 18, color: iconColor),
            const SizedBox(width: Space.half + 2),
          ] else if (icon != null) ...[
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: Space.half + 2),
          ],
          Flexible(
            child: Text(text,
                style: AppFonts.thai(
                    size: 14, weight: FontWeight.w600, color: textColor, height: 1.3)),
          ),
        ]),
      ),
    );
  }
}

/// ตัวเลขที่นับขึ้น/ลงไปหาค่าใหม่ (งบ คะแนน เหรียญ)
class CountText extends StatelessWidget {
  const CountText(this.value,
      {super.key, required this.style, this.duration = Motion.slow, this.format});
  final int value;
  final TextStyle style;
  final Duration duration;
  final String Function(int)? format;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: Motion.reduced ? Duration.zero : duration,
      curve: Motion.move,
      builder: (context, v, _) {
        final n = v.round();
        return Text(format?.call(n) ?? '$n', style: style);
      },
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
        final amp = Motion.reduced ? 2.0 : 6.0;
        final dx = t == 0 || t == 1
            ? 0.0
            : (math.sin(t * math.pi * 6) * amp * (1 - t)).roundToDouble();
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// หัวข้อหน้าจอ + ปุ่มย้อนกลับ (ทุกหน้าย่อยใช้ตัวนี้)
class PixelHeader extends StatelessWidget {
  const PixelHeader({super.key, required this.title, this.trailing, this.onBack});
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.x2, Space.x1, Space.x2, Space.x1),
      child: Row(children: [
        PixelButton(
          label: '',
          pxIcon: PxIcon.back,
          tooltip: 'ย้อนกลับ',
          compact: true,
          variant: ButtonVariant.secondary,
          sound: Sfx.back,
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: Space.x2),
        Expanded(
          child: Text(title,
              style: AppText.title(color: DPColors.gold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        if (trailing != null) ...[const SizedBox(width: Space.x1), trailing!],
      ]),
    );
  }
}
