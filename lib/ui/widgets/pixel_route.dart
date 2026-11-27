import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// เปลี่ยนหน้าแบบ pixel dissolve (300ms) — ลดการเคลื่อนไหว = จางธรรมดา
class PixelRoute<T> extends PageRouteBuilder<T> {
  PixelRoute(Widget page)
      : super(
          transitionDuration: Motion.page,
          reverseTransitionDuration: const Duration(milliseconds: 250),
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (context, anim, _, child) {
            if (Motion.reduced) {
              return FadeTransition(opacity: anim, child: child);
            }
            return AnimatedBuilder(
              animation: anim,
              child: child,
              builder: (context, child) {
                final t = anim.status == AnimationStatus.reverse
                    ? Motion.exit.transform(anim.value)
                    : Curves.easeOut.transform(anim.value);
                if (t >= 1) return child!;
                return ClipPath(clipper: _DissolveClipper(t), child: child);
              },
            );
          },
        );
}

/// เผยหน้าใหม่ทีละบล็อก 24px ตามลำดับสุ่มคงที่
class _DissolveClipper extends CustomClipper<Path> {
  _DissolveClipper(this.t);
  final double t;
  static const block = 24.0;

  static double _order(int x, int y) {
    final v = math.sin(x * 12.9898 + y * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  Path getClip(Size size) {
    final path = Path();
    final cols = (size.width / block).ceil();
    final rows = (size.height / block).ceil();
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        // ไล่จากล่างขึ้นบนเล็กน้อย + สุ่ม ให้ดูเป็นฝุ่นพิกเซล
        final o = _order(x, y) * .75 + (1 - y / rows) * .25;
        if (o < t) {
          path.addRect(Rect.fromLTWH(x * block, y * block, block, block));
        }
      }
    }
    return path;
  }

  @override
  bool shouldReclip(_DissolveClipper old) => old.t != t;
}

/// ไปหน้าใหม่ด้วยทรานซิชันพิกเซล
Future<T?> pushPixel<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(PixelRoute<T>(page));

Future<T?> replacePixel<T>(BuildContext context, Widget page) =>
    Navigator.of(context).pushReplacement<T, Object?>(PixelRoute<T>(page));
