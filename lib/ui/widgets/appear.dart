import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// เด้งเข้าแบบไล่ลำดับ (stagger): เลื่อนขึ้น + จางเข้า ด้วย easeOutBack
class Appear extends StatefulWidget {
  const Appear({
    super.key,
    required this.child,
    this.index = 0,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 24),
    this.duration = Motion.normal,
  });

  final Widget child;

  /// ลำดับในรายการ (ช้าลงทีละ 60ms)
  final int index;
  final Duration delay;
  final Offset offset;
  final Duration duration;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  // หน่วงด้วยตัว controller เอง (ไม่ใช้ Timer) — ช่วงแรกคือรอ, ช่วงหลังคือเล่น
  late final Duration _wait = widget.delay + Motion.stagger * widget.index;
  late final AnimationController _a =
      AnimationController(vsync: this, duration: _wait + widget.duration);
  late final double _start =
      _wait.inMicroseconds / (_wait + widget.duration).inMicroseconds;

  @override
  void initState() {
    super.initState();
    if (Motion.reduced) {
      _a.value = 1;
      return;
    }
    _a.forward();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) {
        final t = ((_a.value - _start) / (1 - _start)).clamp(0.0, 1.0);
        final move = Motion.enter.transform(t);
        return Opacity(
          opacity: Curves.easeOut.transform(t),
          child: Transform.translate(
            offset: widget.offset * (1 - move),
            child: child,
          ),
        );
      },
    );
  }
}
