# PROGRESS — ความคืบหน้า DisasterProof

| ช่วง | งาน | สถานะ |
|---|---|---|
| 0 | ตั้งโปรเจกต์ + ธีม + วิดเจ็ตพิกเซล + หน้า Start ชั่วคราว | ✅ เสร็จ |
| 1 | ข้อมูล JSON + models + เอนจินจำลอง + คะแนน + คำแนะนำ + เทสต์ | ⏳ |
| 2 | Build Mode | ⏳ |
| 3 | Disaster Select + Simulation | ⏳ |
| 4 | Test Result | ⏳ |
| 5 | Level Select, เนื้อเรื่อง, Materials, My House, Shop, บันทึก, Start ฉบับจริง | ⏳ |
| 6 | เสียง, ไอคอน/splash, GitHub Pages, README | ⏳ |

## ช่วง 0
- `flutter create --project-name disaster_proof --platforms ios,web .`
- โครงโฟลเดอร์ตาม GDD หัวข้อ 6 (`lib/core`, `lib/state`, `lib/ui/...`, `assets/...`)
- ธีม `lib/ui/theme`: `colors.dart` (พาเลตต์ GDD), `text.dart` (ฟอนต์), `pixel_widgets.dart` (PixelButton, PixelPanel, PixelBar, PixelBadge, Shake)
- หน้า Start ชั่วคราว: โลโก้ DISASTER/PROOF + ปุ่ม PLAY / วัสดุ / บ้านของฉัน / ร้านค้า
- `flutter analyze` ไม่มีปัญหา, `flutter test` ผ่าน
