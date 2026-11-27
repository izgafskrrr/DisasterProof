import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';

/// ตัวละครจากโปสเตอร์ (GDD หัวข้อ 5)
enum Speaker {
  architect('มายด์', 'สถาปนิก'),
  engineer('ช่างต้น', 'วิศวกร');

  const Speaker(this.name, this.role);
  final String name;
  final String role;
}

/// อารมณ์ 4 แบบ
enum Mood { normal, happy, worried, surprised }

const _palette = {
  'k': DPColors.ink,
  's': Color(0xFFE8B98F), // ผิว
  'h': Color(0xFF2B1E1A), // ผม
  'y': Color(0xFFF2C230), // หมวกนิรภัย
  'Y': Color(0xFFC99A18),
  'o': Color(0xFFF07A2A), // เสื้อสะท้อนแสง
  'r': Color(0xFFE8EEF2), // แถบสะท้อนแสง
  't': Color(0xFF3F9C8C), // เสื้อสถาปนิก
  'b': Color(0xFF2F64B8), // พิมพ์เขียว
  'w': Color(0xFFDCE8F8),
  'e': Color(0xFF1A1A22), // ตา
  'm': Color(0xFF8A3A2E), // ปาก
  'p': Color(0xFFE39A8A), // แก้ม
  'g': Color(0xFF6B4A2B), // สายกระเป๋า
};

const _engineer = [
  '....kkkkkkkk....',
  '...kyyyyyyyyk...',
  '..kyyyyYyyyyyk..',
  '.kkkkkkkkkkkkkk.',
  '..kssssssssssk..',
  '..ksseesseessk..',
  '..kpssssssssp k.',
  '..ksssmmmmsssk..',
  '...kssssssssk...',
  '....kkssssk.....',
  '..kkoooooooookk.',
  '.kooroooooorook.',
  '.koorrrrrrrrook.',
  '.kooooooooooook.',
  '.kooooooooooook.',
  '.kkkkkkkkkkkkkk.',
];

const _architect = [
  '....kkkkkkkk....',
  '...khhhhhhhhk...',
  '..khhhhhhhhhhk..',
  '..khhsssssshhk..',
  '.khhsssssssshhk.',
  '.khhseesseeshhk.',
  '.khhpssssssphhk.',
  '.khhssmmmmsshhk.',
  '.khhhsssssshhhk.',
  '.khhhkkssskkhhk.',
  '..kkttgtttttkk..',
  '.ktttttgttbbbbk.',
  '.kttttttgtbwwbk.',
  '.ktttttttgbbbbk.',
  '.kttttttttkkkk..',
  '.kkkkkkkkkkkk...',
];

/// วาดหน้าตัวละครพิกเซล 16×16 ตามอารมณ์
class CharacterPainter extends CustomPainter {
  CharacterPainter(this.speaker, this.mood,
      {this.blink = false, this.mouthOpen = false, this.bob = 0});
  final Speaker speaker;
  final Mood mood;

  /// หลับตา 1 จังหวะ, อ้าปากตอนพูด, หายใจ (เลื่อนตัวขึ้นลงเป็นพิกเซล)
  final bool blink;
  final bool mouthOpen;
  final int bob;

  List<String> _map() {
    final base = [...(speaker == Speaker.engineer ? _engineer : _architect)]
        .map((r) => r.padRight(16, '.').substring(0, 16).split(''))
        .toList();
    final eyeRow = 5, mouthRow = 7;
    // หาตำแหน่งปาก/ตาเดิม
    final mouthCols = [
      for (var i = 0; i < 16; i++)
        if (base[mouthRow][i] == 'm') i
    ];
    final eyeCols = [
      for (var i = 0; i < 16; i++)
        if (base[eyeRow][i] == 'e') i
    ];
    void set(int r, int c, String ch) {
      if (r >= 0 && r < 16 && c >= 0 && c < 16) base[r][c] = ch;
    }

    switch (mood) {
      case Mood.normal:
        break;
      case Mood.happy:
        // ยิ้ม: มุมปากยกขึ้น + ตาโค้ง
        for (final c in mouthCols) {
          set(mouthRow, c, 's');
        }
        set(mouthRow, mouthCols.first - 1, 'm');
        set(mouthRow, mouthCols.last + 1, 'm');
        for (final c in mouthCols) {
          set(mouthRow + 1, c, 'm');
        }
        for (final c in eyeCols) {
          set(eyeRow, c, 's');
          set(eyeRow - 1, c, 'e');
        }
      case Mood.worried:
        // คิ้วตก ปากเล็กเบี้ยว
        for (final c in mouthCols) {
          set(mouthRow, c, 's');
        }
        set(mouthRow + 1, mouthCols.first, 'm');
        set(mouthRow, mouthCols.first + 1, 'm');
        set(mouthRow, mouthCols.first + 2, 'm');
        set(mouthRow + 1, mouthCols.last, 'm');
        if (eyeCols.length >= 4) {
          set(eyeRow - 1, eyeCols[0] - 1, 'k');
          set(eyeRow - 1, eyeCols[3] + 1, 'k');
        }
      case Mood.surprised:
        // ปากกลม ตาโต
        for (final c in mouthCols) {
          set(mouthRow, c, 's');
        }
        final mid = mouthCols.isEmpty ? 7 : mouthCols[mouthCols.length ~/ 2];
        set(mouthRow, mid - 1, 'e');
        set(mouthRow, mid, 'e');
        set(mouthRow + 1, mid - 1, 'e');
        set(mouthRow + 1, mid, 'e');
        for (final c in eyeCols) {
          set(eyeRow - 1, c, 'e');
        }
    }
    if (mouthOpen && mood != Mood.surprised && mouthCols.isNotEmpty) {
      final mid = mouthCols[mouthCols.length ~/ 2];
      set(mouthRow + 1, mid - 1, 'e');
      set(mouthRow + 1, mid, 'e');
    }
    if (blink) {
      for (var c = 0; c < 16; c++) {
        if (base[eyeRow][c] == 'e') base[eyeRow][c] = 's';
        if (base[eyeRow - 1][c] == 'e') base[eyeRow - 1][c] = 's';
      }
    }
    return [for (final r in base) r.join()];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final px = (size.shortestSide / 16).floorToDouble().clamp(1.0, 64.0);
    final off = Offset(((size.width - px * 16) / 2).floorToDouble(),
        ((size.height - px * 16) / 2).floorToDouble());
    final paint = Paint()..isAntiAlias = false;
    final map = _map();
    for (var y = 0; y < 16; y++) {
      for (var x = 0; x < 16; x++) {
        final c = _palette[map[y][x]];
        if (c == null) continue;
        paint.color = c;
        // หายใจ: ทั้งตัวขยับลง 1 พิกเซลครึ่งจังหวะ
        final dy = bob;
        canvas.drawRect(
            Rect.fromLTWH(off.dx + x * px, off.dy + (y + dy) * px, px, px), paint);
      }
    }
  }

  @override
  bool shouldRepaint(CharacterPainter old) =>
      old.speaker != speaker ||
      old.mood != mood ||
      old.blink != blink ||
      old.mouthOpen != mouthOpen ||
      old.bob != bob;
}

/// รูปหน้าตัวละครในกรอบพิกเซล: หายใจ กะพริบตา และขยับปากตอนพูด
class Portrait extends StatefulWidget {
  const Portrait({
    super.key,
    required this.speaker,
    this.mood = Mood.normal,
    this.size = 64,
    this.talking = false,
  });
  final Speaker speaker;
  final Mood mood;
  final double size;
  final bool talking;

  /// ปิดในเทสต์ได้
  static bool animate = true;

  @override
  State<Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<Portrait> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void initState() {
    super.initState();
    if (Portrait.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: widget.speaker == Speaker.engineer
            ? const Color(0xFF2B4A63)
            : const Color(0xFF3C3354),
        border: Border.all(color: DPColors.ink, width: 3),
      ),
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final ms = t * 3600;
            return CustomPaint(
              painter: CharacterPainter(
                widget.speaker,
                widget.mood,
                // กะพริบตา 2 ครั้งต่อรอบ
                blink: (ms > 1500 && ms < 1620) || (ms > 3300 && ms < 3420),
                // ขยับปากทุก ~110ms ระหว่างพิมพ์
                mouthOpen: widget.talking && (ms ~/ 110).isEven,
                bob: t > .5 ? 1 : 0,
              ),
            );
          },
        ),
      ),
    );
  }
}
