/// ส่วนประกอบบ้าน 6 ส่วน (GDD 3.2)
enum PartSlot {
  foundation('ฐานราก', 'Foundation'),
  wall('ผนัง', 'Wall'),
  roof('หลังคา', 'Roof'),
  door('ประตู', 'Door'),
  window('หน้าต่าง', 'Window'),
  extra('อุปกรณ์เสริม', 'Extra');

  const PartSlot(this.th, this.en);
  final String th;
  final String en;

  /// ส่วนที่มี HP (อุปกรณ์เสริมไม่มี HP)
  static const structural = [foundation, wall, roof, door, window];

  static PartSlot parse(String s) =>
      PartSlot.values.firstWhere((p) => p.name == s,
          orElse: () => throw ArgumentError('unknown part $s'));
}

/// ภัย 4 ชนิด (GDD 3.3)
enum Hazard {
  storm('พายุ', 'Typhoon'),
  flood('น้ำท่วม', 'Flood'),
  quake('แผ่นดินไหว', 'Earthquake'),
  fire('ไฟไหม้', 'Wildfire');

  const Hazard(this.th, this.en);
  final String th;
  final String en;

  static Hazard parse(String s) =>
      Hazard.values.firstWhere((h) => h.name == s,
          orElse: () => throw ArgumentError('unknown hazard $s'));
}

/// ระดับความแรง
enum Severity {
  light('เบา'),
  medium('ปานกลาง'),
  severe('รุนแรง');

  const Severity(this.th);
  final String th;

  static Severity fromLevel(int n) => Severity.values[(n - 1).clamp(0, 2)];
  int get level => index + 1;
}
