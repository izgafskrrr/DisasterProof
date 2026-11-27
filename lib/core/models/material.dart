import 'part_slot.dart';

/// ผลพิเศษของอุปกรณ์เสริม
enum ExtraEffect { none, lightningRod, sprinkler, solar, pump }

/// วัสดุก่อสร้าง 1 ชนิด (GDD 3.2) — ชื่อ BuildMaterial เพื่อไม่ชนกับ Material ของ Flutter
class BuildMaterial {
  const BuildMaterial({
    required this.id,
    required this.nameTh,
    required this.nameEn,
    required this.part,
    required this.cost,
    required this.wind,
    required this.water,
    required this.quake,
    required this.fire,
    required this.weight,
    required this.desc,
    this.pros = '',
    this.cons = '',
    this.realUse = '',
    this.raise = 0,
    this.reinforced = false,
    this.effect = ExtraEffect.none,
    this.unlockLevel = 0,
    this.shopPrice = 0,
  });

  final String id;
  final String nameTh;
  final String nameEn;
  final PartSlot part;
  final int cost;
  final int wind;
  final int water;
  final int quake;
  final int fire;

  /// น้ำหนัก 1–5 (ใช้กับกฎแผ่นดินไหว)
  final double weight;
  final String desc;
  final String pros;
  final String cons;
  final String realUse;

  /// ฐานราก: ยกพื้นบ้านสูงจากดินกี่ "ชั้นดิน" (ใต้ถุน)
  final double raise;

  /// ผนัง: เสริมเหล็กหรือไม่ (กฎหลังคาหนักบนผนังไม่เสริมเหล็ก)
  final bool reinforced;
  final ExtraEffect effect;

  /// ด่านเนื้อเรื่องที่ปลดให้ฟรี (0 = มีตั้งแต่ต้น, -1 = ร้านค้าเท่านั้น)
  final int unlockLevel;

  /// ราคาซื้อปลดล็อกก่อนในร้าน (เหรียญ)
  final int shopPrice;

  int resist(Hazard h) => switch (h) {
        Hazard.storm => wind,
        Hazard.flood => water,
        Hazard.quake => quake,
        Hazard.fire => fire,
      };

  bool get isHeavy => weight >= 3.5;

  factory BuildMaterial.fromJson(Map<String, dynamic> j) => BuildMaterial(
        id: j['id'] as String,
        nameTh: j['nameTh'] as String,
        nameEn: j['nameEn'] as String,
        part: PartSlot.parse(j['part'] as String),
        cost: j['cost'] as int,
        wind: j['wind'] as int,
        water: j['water'] as int,
        quake: j['quake'] as int,
        fire: j['fire'] as int,
        weight: (j['weight'] as num).toDouble(),
        desc: j['desc'] as String? ?? '',
        pros: j['pros'] as String? ?? '',
        cons: j['cons'] as String? ?? '',
        realUse: j['realUse'] as String? ?? '',
        raise: (j['raise'] as num?)?.toDouble() ?? 0,
        reinforced: j['reinforced'] as bool? ?? false,
        effect: ExtraEffect.values.firstWhere(
            (e) => e.name == (j['effect'] ?? 'none'),
            orElse: () => ExtraEffect.none),
        unlockLevel: j['unlockLevel'] as int? ?? 0,
        shopPrice: j['shopPrice'] as int? ?? 0,
      );
}
