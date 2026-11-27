import 'part_slot.dart';

/// นิยามภัย 1 ชนิด (GDD 3.3) โหลดจาก disasters.json
class DisasterDef {
  const DisasterDef({
    required this.hazard,
    required this.nameTh,
    required this.force,
    required this.exposure,
    required this.peaks,
    required this.rise,
    required this.holdEnd,
    required this.tail,
    this.params = const {},
  });

  final Hazard hazard;
  final String nameTh;
  final String force;

  /// น้ำหนักการโดนภัยของแต่ละส่วน (0–1)
  final Map<PartSlot, double> exposure;

  /// ความแรงสูงสุดตามระดับ เบา/ปานกลาง/รุนแรง
  final List<double> peaks;

  /// รูปเส้นความแรง: ขึ้นถึงพีคที่ [rise], คงพีคถึง [holdEnd], เริ่ม/จบที่ [tail]×พีค
  final double rise;
  final double holdEnd;
  final double tail;

  /// ค่าเฉพาะภัย เช่น waterPeak, lightningChance, magnitude (แต่ละค่าเป็นลิสต์ 3 ระดับ)
  final Map<String, List<double>> params;

  /// รูปเส้น 0..1 ตามเวลา u (0..1): ค่อย ๆ แรงขึ้น พีค แล้วสงบ
  double shape(double u) {
    u = u.clamp(0.0, 1.0);
    if (u < rise) return tail + (1 - tail) * (u / rise);
    if (u <= holdEnd) return 1;
    return 1 - (1 - tail) * ((u - holdEnd) / (1 - holdEnd));
  }

  /// intensity(t) ของ GDD 3.4
  double intensity(double u, Severity s) => peaks[s.index] * shape(u);

  double param(String key, Severity s, [double fallback = 0]) {
    final l = params[key];
    if (l == null || l.isEmpty) return fallback;
    return l[s.index.clamp(0, l.length - 1)];
  }

  factory DisasterDef.fromJson(Map<String, dynamic> j) {
    final exp = (j['exposure'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(PartSlot.parse(k), (v as num).toDouble()));
    final curve = j['curve'] as Map<String, dynamic>;
    final params = <String, List<double>>{};
    (j['params'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      params[k] = (v as List).map((e) => (e as num).toDouble()).toList();
    });
    return DisasterDef(
      hazard: Hazard.parse(j['id'] as String),
      nameTh: j['nameTh'] as String,
      force: j['force'] as String? ?? '',
      exposure: exp,
      peaks: (j['peaks'] as List).map((e) => (e as num).toDouble()).toList(),
      rise: (curve['rise'] as num).toDouble(),
      holdEnd: (curve['holdEnd'] as num).toDouble(),
      tail: (curve['tail'] as num).toDouble(),
      params: params,
    );
  }
}
