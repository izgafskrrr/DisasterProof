import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// ทะเบียนภาพ sprite PNG (ตัวเลือก)
///
/// ตอนนี้ทุกอย่างวาดด้วย CustomPainter ถ้าใส่ไฟล์ PNG ใน assets/sprites/ แล้วเพิ่มชื่อ
/// ลงใน assets/sprites/manifest.json (เช่น "parts/w_brick_normal") painter จะใช้ภาพนั้นแทน
/// อัตโนมัติ โดยไม่ต้องแก้ตรรกะเกม — ดูรายชื่อ key ทั้งหมดใน assets/sprites/README.md
class SpriteRegistry {
  SpriteRegistry._(this._images);
  final Map<String, ui.Image> _images;

  static SpriteRegistry empty = SpriteRegistry._({});
  static SpriteRegistry instance = empty;

  ui.Image? operator [](String key) => _images[key];
  bool get isEmpty => _images.isEmpty;

  /// โหลดตาม manifest (ไม่มีไฟล์/อ่านไม่ได้ = ว่าง ใช้ภาพวาดด้วยโค้ด)
  static Future<SpriteRegistry> load() async {
    final images = <String, ui.Image>{};
    try {
      final raw = await rootBundle.loadString('assets/sprites/manifest.json');
      final keys = (jsonDecode(raw) as List).cast<String>();
      for (final k in keys) {
        try {
          final data = await rootBundle.load('assets/sprites/$k.png');
          final codec =
              await ui.instantiateImageCodec(data.buffer.asUint8List());
          images[k] = (await codec.getNextFrame()).image;
        } catch (_) {
          // ไฟล์หาย → ข้าม
        }
      }
    } catch (_) {}
    instance = SpriteRegistry._(images);
    return instance;
  }

  /// วาดภาพให้พอดีกรอบ โดยไม่เบลอ (FilterQuality.none)
  static void drawFit(Canvas canvas, ui.Image img, Rect dst) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }
}
