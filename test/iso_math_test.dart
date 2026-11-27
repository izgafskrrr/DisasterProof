import 'package:disaster_proof/core/iso/iso_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ไทล์ 64×32: กริด (1,0) อยู่ขวาล่างของ (0,0)', () {
    const iso = IsoMath();
    expect(iso.toScreen(0, 0), const IsoPoint(0, 0));
    expect(iso.toScreen(1, 0), const IsoPoint(32, 16));
    expect(iso.toScreen(0, 1), const IsoPoint(-32, 16));
    expect(iso.toScreen(0, 0, 1), const IsoPoint(0, -16));
  });

  test('แปลงกริด → จอ → กริด ได้ไทล์เดิมทุกทิศการหมุน', () {
    // ความสูงต่างกันไม่เกิน 1 ระหว่างไทล์ข้างกัน (ไทล์หน้าที่สูงกว่า 2 ชั้นจะบังไทล์หลังจริง)
    final heights =
        List.generate(8, (y) => List.generate(8, (x) => (x ~/ 3 + y ~/ 2) % 2));
    for (var r = 0; r < 4; r++) {
      final iso = const IsoMath().rotated(r);
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          final c = iso.tileCenter(x, y, heights[y][x].toDouble());
          final hit = iso.hitTest(c, (gx, gy) => heights[gy][gx]);
          expect(hit, GridPos(x, y), reason: 'r=$r ($x,$y)');
        }
      }
    }
  });

  test('rotate/unrotate ย้อนกลับได้', () {
    for (var r = 0; r < 4; r++) {
      final iso = const IsoMath().rotated(r);
      final (rx, ry) = iso.rotate(2.5, 6);
      final (x, y) = iso.unrotate(rx, ry);
      expect(x, closeTo(2.5, 1e-9));
      expect(y, closeTo(6, 1e-9));
    }
  });

  test('หมุน 4 ครั้งกลับมาที่เดิม', () {
    expect(const IsoMath().rotated(4).rotation, 0);
    expect(const IsoMath().rotated(5).rotation, 1);
  });
}
