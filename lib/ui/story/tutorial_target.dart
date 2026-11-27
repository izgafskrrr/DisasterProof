import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';

/// ปุ่ม/พื้นที่ที่บทสอนกำลังชี้อยู่ (null = ไม่มี)
class TutorialFocus extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

final tutorialFocusProvider =
    NotifierProvider<TutorialFocus, String?>(TutorialFocus.new);

/// ครอบวิดเจ็ตที่บทสอนชี้ได้ — กะพริบกรอบทองเมื่อถูกชี้
class TutorialTarget extends ConsumerStatefulWidget {
  const TutorialTarget({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  ConsumerState<TutorialTarget> createState() => _TutorialTargetState();
}

class _TutorialTargetState extends ConsumerState<TutorialTarget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(tutorialFocusProvider) == widget.id;
    if (on && !_a.isAnimating) {
      _a.repeat(reverse: true);
    } else if (!on && _a.isAnimating) {
      _a.stop();
    }
    if (!on) return widget.child;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(
            color: Color.lerp(DPColors.gold, DPColors.cream, _a.value)!,
            width: 3 + _a.value * 2,
          ),
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}
