# DisasterProof

เกมพิกเซลอาร์ต Isometric สำหรับเรียนรู้การออกแบบบ้านให้รอดจากภัยพิบัติ ผู้เล่นเลือกฐานราก ผนัง หลังคา ประตู หน้าต่าง และอุปกรณ์เสริมภายใต้งบประมาณ แล้วทดสอบบ้านกับพายุ น้ำท่วม แผ่นดินไหว และไฟป่า จากนั้นได้คะแนน 0–100 พร้อมคำแนะนำจากวิศวกร

- เล่นบนเว็บ: https://izgafskrrr.github.io/DisasterProof/
- เอกสารออกแบบเกม: [docs/GDD.md](docs/GDD.md)
- ความคืบหน้า: [docs/PROGRESS.md](docs/PROGRESS.md)
- เหตุผลที่ตัดสินใจระหว่างทำ: [docs/DECISIONS.md](docs/DECISIONS.md)

## ภายในเกมมีอะไรบ้าง

| หน้าจอ | รายละเอียด |
|---|---|
| Start | เกาะคืนพายุเคลื่อนไหว ปุ่ม PLAY / วัสดุ / ร้านค้า / บ้านของฉัน / ปิดเสียง |
| เลือกด่าน | แผนที่เนื้อเรื่อง 12 ด่าน, โหมดท้าทาย (เปิดหลังด่าน 5), Sandbox (เปิดหลังจบเนื้อเรื่อง) |
| สร้างบ้าน | กริด 8×8 ซูม/หมุน 4 ทิศ, แท็บผังเกาะ + 6 หมวดวัสดุ, งบ, Undo, บันทึกแบบบ้าน |
| เลือกภัย / จำลอง | 4 ภัย × 3 ระดับ, ฉากจำลอง 30 วินาที, แถบ House Integrity, เร่ง 2×, ข้าม |
| ผลทดสอบ | คะแนนนับขึ้น ดาว คะแนนย่อย คำแนะนำ (แตะแล้วไฮไลต์บนบ้าน) การ์ดความรู้ |
| เนื้อเรื่อง | สถาปนิก "มายด์" กับวิศวกร "ช่างต้น" พาเล่นด่าน 1–5 ทีละขั้น |
| วัสดุ / บ้านของฉัน / ร้านค้า | สารานุกรม 20 วัสดุ, บันทึกแบบบ้าน 10 แบบ, ใช้เหรียญปลดวัสดุและสกิน |

## วิธีรัน

ต้องมี [Flutter](https://docs.flutter.dev/get-started/install) 3.50 ขึ้นไป

```bash
git clone https://github.com/izgafskrrr/DisasterProof.git
cd DisasterProof
flutter pub get
flutter run -d chrome
```

คำสั่งอื่นที่ใช้บ่อย

```bash
flutter analyze             # ตรวจโค้ด
flutter test                # รันเทสต์ทั้งหมด (เอนจินจำลอง คะแนน หน้าจอ)
dart run tool/calibrate.dart  # ตารางบาลานซ์คะแนนแต่ละด่าน
flutter build web --release --no-web-resources-cdn --base-href /DisasterProof/
```

## Deploy ขึ้น GitHub Pages

ไฟล์ `.github/workflows/deploy.yml` จะ build เว็บและ deploy ให้อัตโนมัติทุกครั้งที่ push เข้า `main`

1. push โค้ดขึ้น GitHub: `git push origin main`
2. ครั้งแรกให้เปิด repo บน GitHub → **Settings → Pages → Source: GitHub Actions**
3. รอแท็บ **Actions** ทำงานเสร็จ แล้วเปิด https://izgafskrrr.github.io/DisasterProof/

ถ้าเปลี่ยนชื่อ repo ต้องแก้ `--base-href /DisasterProof/` ใน workflow ให้ตรงกับชื่อใหม่

## วิธี build iOS (ต้องใช้ Mac)

1. ติดตั้ง Xcode จาก App Store แล้วรัน `sudo xcodebuild -runFirstLaunch`
2. ติดตั้ง CocoaPods: `sudo gem install cocoapods` (หรือ `brew install cocoapods`)
3. ในโฟลเดอร์โปรเจกต์
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   flutter build ios --release
   ```
4. เปิด `ios/Runner.xcworkspace` ด้วย Xcode (ไม่ใช่ `.xcodeproj`)
5. เลือก target **Runner** → แท็บ **Signing & Capabilities** → เลือก Team (Apple ID) และเปลี่ยน Bundle Identifier ให้ไม่ซ้ำ เช่น `com.yourname.disasterproof`
6. เสียบ iPhone แล้วกด ▶ Run หรือเลือก **Product → Archive** เพื่อส่งขึ้น TestFlight / App Store
7. ทดสอบบน iPhone แบบเร็ว ๆ ได้ด้วย `flutter run --release` ขณะเสียบเครื่อง

ชื่อแอปบนหน้าจอคือ "DisasterProof" และไอคอนพิกเซลอยู่ใน `ios/Runner/Assets.xcassets/AppIcon.appiconset` (สร้างใหม่ได้ด้วย `powershell -File tool/gen_icons.ps1` บน Windows)

## ไฟล์ที่ยังใส่เพิ่มได้

### เสียง (`assets/audio/`)
ตอนนี้ระบบเสียงพร้อมแล้ว ถ้ายังไม่มีไฟล์ เกมจะใช้เสียงเอฟเฟกต์ 8-bit ที่สังเคราะห์เองและไม่มีเพลง ใส่ไฟล์ตามชื่อนี้แล้วเกมจะใช้ไฟล์จริงทันที

| ไฟล์ | ใช้ตอน |
|---|---|
| `music_build.mp3` | เพลง chiptune สบาย ๆ หน้าเมนูและหน้าสร้างบ้าน (วนซ้ำ) |
| `music_disaster.mp3` | เพลงตึงเครียดตอนจำลองภัย (วนซ้ำ) |
| `sfx_place.wav` | วางชิ้นส่วน/เลือกวัสดุ |
| `sfx_thunder.wav` | ฟ้าผ่า |
| `sfx_water.wav` | น้ำท่วมเริ่ม |
| `sfx_break.wav` | ชิ้นส่วนแตก หลังคาปลิว บ้านพัง |
| `sfx_click.wav` | กดปุ่มเมนู |
| `sfx_win.wav` / `sfx_lose.wav` | ผ่าน / ไม่ผ่านด่าน |

### ภาพ sprite (`assets/sprites/`)
ภาพทั้งหมดตอนนี้วาดด้วยโค้ด สลับเป็น PNG ได้โดยไม่แก้ตรรกะเกม ดูวิธีใน [assets/sprites/README.md](assets/sprites/README.md)

## โครงสร้างโค้ด

```
lib/
  core/        ตรรกะเกม Dart ล้วน (ไม่ import Flutter)
    models/    วัสดุ ภัย บ้าน ด่าน ข้อมูลเกม
    engine/    simulation.dart, damage_rules.dart, scoring.dart, advisor.dart
    iso/       คณิตศาสตร์ Isometric
  state/       Riverpod: game_controller.dart, progress_store.dart (shared_preferences)
  services/    sound_service.dart
  ui/
    painters/  CustomPainter เกาะ บ้าน เอฟเฟกต์ภัย
    screens/   start, level_select, build, disaster_select, simulation, result, materials, my_house, shop
    story/     ตัวละคร บทสอน กล่องบทพูด
    theme/     สี ฟอนต์ ปุ่มพิกเซล
assets/data/   materials.json, disasters.json, levels.json, tips.json
```
