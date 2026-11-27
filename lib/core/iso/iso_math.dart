/// แปลงพิกัดกริด ↔ จอ แบบ Isometric (Dart ล้วน ไม่ใช้ dart:ui)
///
/// ไทล์พื้น 64×32 px, ความสูงพื้นดิน 1 ชั้น = 16 px, หมุนมุมมองได้ 4 ทิศ
library;

class IsoPoint {
  const IsoPoint(this.x, this.y);
  final double x;
  final double y;

  IsoPoint operator +(IsoPoint o) => IsoPoint(x + o.x, y + o.y);
  IsoPoint operator -(IsoPoint o) => IsoPoint(x - o.x, y - o.y);

  @override
  bool operator ==(Object other) =>
      other is IsoPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'IsoPoint($x, $y)';
}

class GridPos {
  const GridPos(this.x, this.y);
  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is GridPos && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'GridPos($x, $y)';
}

class IsoMath {
  const IsoMath({
    this.gridSize = 8,
    this.tileW = 64,
    this.tileH = 32,
    this.heightStep = 16,
    this.rotation = 0,
  });

  final int gridSize;
  final double tileW;
  final double tileH;

  /// ความสูงพื้นดิน 1 ระดับ (px)
  final double heightStep;

  /// 0..3 (หมุนทีละ 90°)
  final int rotation;

  IsoMath rotated(int r) => IsoMath(
        gridSize: gridSize,
        tileW: tileW,
        tileH: tileH,
        heightStep: heightStep,
        rotation: r % 4,
      );

  /// พิกัดกริดจริง → พิกัดกริดหลังหมุนมุมมอง (ใช้ค่าทศนิยมได้ เช่น มุมไทล์)
  (double, double) rotate(double x, double y) {
    final n = gridSize.toDouble();
    return switch (rotation % 4) {
      0 => (x, y),
      1 => (n - y, x),
      2 => (n - x, n - y),
      _ => (y, n - x),
    };
  }

  /// พิกัดหลังหมุน → พิกัดกริดจริง
  (double, double) unrotate(double rx, double ry) {
    final n = gridSize.toDouble();
    return switch (rotation % 4) {
      0 => (rx, ry),
      1 => (ry, n - rx),
      2 => (n - rx, n - ry),
      _ => (n - ry, rx),
    };
  }

  /// จุดบนพื้นกริด (x,y ทศนิยมได้) ที่ความสูง z (ระดับดิน) → จุดบนจอ
  /// จุด (0,0) ของจอ = มุมบนของเกาะเมื่อไม่หมุน
  IsoPoint toScreen(double x, double y, [double z = 0]) {
    final (rx, ry) = rotate(x, y);
    return IsoPoint(
      (rx - ry) * tileW / 2,
      (rx + ry) * tileH / 2 - z * heightStep,
    );
  }

  /// มุมทั้งสี่ของหน้าไทล์ (x,y) ที่ความสูง z: บน, ขวา, ล่าง, ซ้าย (บนจอ)
  List<IsoPoint> tileCorners(int x, int y, double z) {
    final pts = [
      toScreen(x.toDouble(), y.toDouble(), z),
      toScreen(x + 1.0, y.toDouble(), z),
      toScreen(x + 1.0, y + 1.0, z),
      toScreen(x.toDouble(), y + 1.0, z),
    ];
    // เรียงตามตำแหน่งบนจอ: บนสุด, ขวาสุด, ล่างสุด, ซ้ายสุด
    pts.sort((a, b) => a.y.compareTo(b.y));
    final top = pts.first, bottom = pts.last;
    final mid = [pts[1], pts[2]]..sort((a, b) => a.x.compareTo(b.x));
    return [top, mid[1], bottom, mid[0]];
  }

  /// ศูนย์กลางไทล์บนจอ
  IsoPoint tileCenter(int x, int y, double z) =>
      toScreen(x + 0.5, y + 0.5, z);

  /// ลำดับความลึก (วาดจากน้อยไปมาก = หลังไปหน้า)
  double depth(double x, double y) {
    final (rx, ry) = rotate(x, y);
    return rx + ry;
  }

  /// ขอบเขตจอของเกาะทั้งหมด (minX, minY, maxX, maxY) รวมความสูงสูงสุด + เผื่อด้านบน
  (double, double, double, double) bounds({double maxZ = 3, double top = 0}) {
    final n = gridSize.toDouble();
    final c = [
      toScreen(0, 0),
      toScreen(n, 0),
      toScreen(n, n),
      toScreen(0, n),
    ];
    var minX = c.first.x, maxX = c.first.x, minY = c.first.y, maxY = c.first.y;
    for (final p in c) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    return (minX, minY - maxZ * heightStep - top, maxX, maxY);
  }

  /// จุดบนจอ → ไทล์ที่ถูกแตะ (เลือกไทล์ที่อยู่หน้าสุดที่หน้าบนครอบจุดนั้น)
  GridPos? hitTest(IsoPoint p, int Function(int x, int y) heightAt) {
    GridPos? best;
    var bestDepth = -1e9;
    for (var y = 0; y < gridSize; y++) {
      for (var x = 0; x < gridSize; x++) {
        final z = heightAt(x, y).toDouble();
        final c = tileCenter(x, y, z);
        final dx = (p.x - c.x).abs() / (tileW / 2);
        final dy = (p.y - c.y).abs() / (tileH / 2);
        if (dx + dy < 1) {
          final d = depth(x + 0.5, y + 0.5);
          if (d > bestDepth) {
            bestDepth = d;
            best = GridPos(x, y);
          }
        }
      }
    }
    return best;
  }
}
