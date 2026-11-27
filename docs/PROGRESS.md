# PROGRESS — ความคืบหน้า DisasterProof

| ช่วง | งาน | สถานะ |
|---|---|---|
| 0 | ตั้งโปรเจกต์ + ธีม + วิดเจ็ตพิกเซล + หน้า Start ชั่วคราว | ✅ เสร็จ |
| 1 | ข้อมูล JSON + models + เอนจินจำลอง + คะแนน + คำแนะนำ + เทสต์ | ✅ เสร็จ |
| 2 | Build Mode | ✅ เสร็จ |
| 3 | Disaster Select + Simulation | ✅ เสร็จ |
| 4 | Test Result | ✅ |
| 5 | Level Select, เนื้อเรื่อง, Materials, My House, Shop, บันทึก, Start ฉบับจริง | ✅ |
| 6 | เสียง, ไอคอน/splash, GitHub Pages, README | ✅ |

## ช่วง 0
- `flutter create --project-name disaster_proof --platforms ios,web .`
- โครงโฟลเดอร์ตาม GDD หัวข้อ 6 (`lib/core`, `lib/state`, `lib/ui/...`, `assets/...`)
- ธีม `lib/ui/theme`: `colors.dart` (พาเลตต์ GDD), `text.dart` (ฟอนต์), `pixel_widgets.dart` (PixelButton, PixelPanel, PixelBar, PixelBadge, Shake)
- หน้า Start ชั่วคราว: โลโก้ DISASTER/PROOF + ปุ่ม PLAY / วัสดุ / บ้านของฉัน / ร้านค้า
- `flutter analyze` ไม่มีปัญหา, `flutter test` ผ่าน

## ช่วง 1
- `assets/data/`: materials.json (20 วัสดุตามตาราง 3.2), disasters.json (4 ภัย × 3 ระดับ), levels.json (เนื้อเรื่อง 12 + ท้าทาย 4), tips.json (คำแนะนำ 29 + การ์ดความรู้ 15)
- `lib/core/models`: BuildMaterial, PartSlot/Hazard/Severity, House/Design/PlacedElement, DisasterDef, Level, GameData
- `lib/core/engine`: simulation.dart (61 SimFrame), damage_rules.dart, scoring.dart, advisor.dart
- `test/engine_test.dart` 19 เทสต์ รวม 4 ข้อบังคับ, `tool/calibrate.dart` ตารางบาลานซ์
## ช่วง 2
- `lib/core/iso/iso_math.dart` แปลงกริด ↔ จอ (ไทล์ 64×32, สูง 16/ชั้น) หมุน 4 ทิศ + hit test
- `lib/state/game_controller.dart` (BuildSession, วาง/ย้าย/ลบ, งบ, Undo), `progress_store.dart` (ดาว เหรียญ ปลดล็อก แบบบ้าน)
- `lib/ui/painters/*` วาดเกาะ บ้าน 3 สถานะ องค์ประกอบ, `lib/ui/screens/build_screen.dart`, `lib/ui/widgets/material_card.dart`
- ตรวจบน Chrome (web-server): เลือกวัสดุแล้วบ้านเปลี่ยนตาม งบลดถูกต้อง
## ช่วง 3
- `disaster_select_screen.dart` การ์ด 4 ภัย + ความแรง + START
- `simulation_screen.dart` HUD House Integrity (เขียว→เหลือง→แดง), ตัวจับเวลา, ปุ่ม 2× และข้าม, แบนเนอร์ภัย/บ้านพัง
- `fx_painter.dart` แอนิเมชันพิกเซลครบ 4 ภัย, เศษบ้านปลิว, ตัวเลขความเสียหาย
- ตรวจบน Chrome: Build → TEST → เลือกภัย → START → จำลอง 30 วิ## ช่วง 4
- `result_screen.dart` คะแนนนับขึ้น ดาวเด้งทีละดวง แถบคะแนนย่อย 3 ด้าน (โครงสร้าง/รับมือภัย/งบ)
- คำแนะนำจากช่างต้น 2–3 ข้อ แตะแล้วส่วนนั้นบนบ้านกะพริบ 3 วิ + การ์ดความรู้
- ปุ่ม แก้แบบ / ทดสอบซ้ำ / ด่านถัดไป (ต้อง ≥ 1 ดาว), แสดง "ก่อนหน้า → ครั้งนี้" เมื่อเล่นซ้ำ
- บันทึกดาว/คะแนนสูงสุด/เหรียญลง shared_preferences, `test/result_screen_test.dart`
## ช่วง 5
- `level_select_screen.dart` แผนที่เกาะ 12 ด่าน (ปลดทีละด่านเมื่อได้ ≥ 1 ดาว) + แท็บท้าทาย + Sandbox
- `story/characters.dart` หน้าตัวละครพิกเซล 16×16 (มายด์ สถาปนิก / ช่างต้น วิศวกร) 4 อารมณ์
- `story/tutorial_steps.dart` บทด่าน 1–5 ตาม GDD (ด่าน 6–12 ใช้บทนำสั้นจาก lesson), `story/dialogue_overlay.dart` พิมพ์ทีละตัว ชี้ปุ่ม รอผู้เล่นทำตาม
- `materials_screen.dart` สารานุกรม กรองตามส่วน แตะดูข้อดี/ข้อเสีย/ใช้จริง
- `my_house_screen.dart` บันทึก/โหลด/ลบแบบบ้าน 10 แบบ (ปุ่มบันทึกอยู่ในเมนู ⋮ หน้า Build), `shop_screen.dart` ซื้อวัสดุและสกิน 5 แบบด้วยเหรียญ
- หน้า Start ฉบับจริง: เกาะคืนพายุ ฝน ฟ้าแลบ ลมโยกต้นไม้ + ปุ่มเปิด/ปิดเสียง
- ตรวจบน Chrome: Start → เลือกด่าน → บทสอนด่าน 1 → สร้างบ้าน → ทดสอบ → Result 72 คะแนน 2 ดาว +130 เหรียญ
- เทสต์เพิ่ม: Level Select, บทสอนไปต่อเมื่อเลือกวัสดุ, ความคืบหน้ายังอยู่หลังเปิดแอปใหม่
## ช่วง 6
- `lib/services/sound_service.dart` เพลง build/disaster + SFX 7 แบบ ใช้ไฟล์ใน `assets/audio/` ถ้ามี ไม่มีก็สังเคราะห์เสียง 8-bit (WAV) แทน, ปุ่มปิดเสียงหน้า Start
- ไอคอนพิกเซล (บ้านบนเกาะ + ฟ้าผ่า) สร้างด้วย `tool/gen_icons.ps1` ทั้งเว็บและ iOS, splash เว็บสีพื้น #0F1B2A + แถบโหลดพิกเซล, ชื่อแอป iOS "DisasterProof", LaunchScreen สีพื้นเดียวกัน
- `.github/workflows/deploy.yml` analyze + test + `flutter build web --release --no-web-resources-cdn --base-href /DisasterProof/` แล้ว deploy Pages (build release บนเครื่องผ่าน)
- README ภาษาไทย: วิธีรัน, deploy, build iOS บน Mac, รายชื่อไฟล์เสียงที่ต้องใส่
- Responsive ตรวจที่ 375×812 และ 1440×900 (และ 800×1048) ปุ่มหลักไม่ล้น ไม่ต้องเลื่อนหา

## เหลือให้ผู้ใช้ทำ
- `git push origin main` (เครื่องที่สร้างไม่มีสิทธิ์ push) แล้วเปิด Settings → Pages → Source: GitHub Actions
- ใส่ไฟล์เสียงจริงตามรายชื่อใน README (ไม่ใส่ก็เล่นได้)
- ภาพ sprite PNG (ไม่ใส่ก็เล่นได้ ใช้ภาพวาดด้วยโค้ด)
- build iOS บน Mac และตั้ง Signing Team ใน Xcode
## Polish — ความสวยและความรู้สึกตอนเล่น (ไม่แตะตรรกะเกม/คะแนน)
- **ระบบออกแบบ** `lib/ui/theme/tokens.dart` (ระยะ 8px, ตัวอักษร 4 ขนาด display 28 / title 20 / body 16 / small 13, Motion), สีโปสเตอร์ที่ผ่าน WCAG AA (`muted` #9FB2C4, `dangerText`, `dangerDeep`), กรอบพิกเซลเงาแข็ง 4px (9-slice ได้ถ้ามี sprite `ui/frame_*`)
- **ปุ่ม 3 แบบ** primary ทอง / secondary กรมท่าขอบครีม / danger แดง มีสถานะ ปกติ-hover-กด(จม 4px)-disabled, เป้ากดขั้นต่ำ 48px, เสียง+haptic ตอนนิ้วแตะ
- **ไอคอนพิกเซลชุดเดียว** `pixel_icons.dart` ลม น้ำ แผ่นดินไหว ไฟ เหรียญ ดาว ตั้งค่า และไอคอนหมวด/เครื่องมือทั้งหมด แทน Material icons
- **ทรานซิชันพิกเซล** `pixel_route.dart` 300ms (ย้อนกลับ 250ms), `appear.dart` เด้งเข้าไล่ทีละ 60ms easeOutBack
- **ฉากมีชีวิต** เมฆลอย, วงคลื่นซัดรอบเกาะ, ไฟหน้าต่างกะพริบ, ตัวละครหายใจ/กะพริบตา/ขยับปากตอนพูด
- **Start** โลโก้ squash & stretch, ปุ่มไล่เข้า, ฟ้าแลบเป็นระยะ, ปุ่มตั้งค่า
- **Build** ชิ้นส่วนตกลงมาเด้งเข้าที่ + ฝุ่นพิกเซล, งบนับลง (สั่นเมื่อเกินงบ), การ์ดยกเมื่อเลือก, แตะค้างดูรายละเอียด, ปุ่มย้อน/หมุนลอยบนฉาก
- **Simulation** จอสั่นตามความแรงและแรงกระแทก, แฟลชขาว 1 เฟรมตอนฟ้าผ่า, ชิ้นส่วนที่โดนกะพริบแดง + เศษปลิว, แถบ HP มีแถบขาวตามหลัง, ตัวเลขความเสียหายลอยแล้วจาง, เสียงบรรยากาศตามภัย
- **Result** คะแนนนับขึ้นพร้อมเสียงติ๊ก, ดาวเด้งทีละดวงพร้อมประกาย, พลุพิกเซลเมื่อได้ 3 ดาว, คำแนะนำเลื่อนเข้าทีละข้อ
- **ตั้งค่า** (`settings_screen.dart`) เสียงเพลง/เอฟเฟกต์แยก, ลดการเคลื่อนไหว (ปิดจอสั่น/แฟลช/เด้ง), ภาษา, รีเซ็ตความคืบหน้า (มีกล่องยืนยัน) — บันทึกใน shared_preferences
- **หน้าโหลด** `boot_screen.dart` โหลดฟอนต์ ข้อมูล และเสียงล่วงหน้า, บนเว็บมี "▶ แตะเพื่อเริ่ม" ก่อนเริ่มเพลง
- **ประสิทธิภาพ** RepaintBoundary แยกฉากเคลื่อนไหวจาก UI, อนุภาคใช้ pool และจำกัด 300 ชิ้น
- **เสียง** `lib/services/audio_manager.dart` ช่องเพลง/เอฟเฟกต์แยก, crossfade 800ms, ปิดเสียงจำค่าไว้, สูงสุด 3 เสียงซ้อนต่อไฟล์ ±5%; `lib/services/feedback.dart` เสียง+haptic iOS

### ไฟล์เสียงทั้งหมด (สร้างโดย `dart run tool/gen_audio.dart`, 8-bit 22050 Hz, รวม ~1.8 MB)
**เพลง (`assets/audio/music/`)** — สลับกันแบบ crossfade 800ms

| ไฟล์ | ใช้ตอน | วนซ้ำ |
|---|---|---|
| `menu.wav` | หน้าโหลด หน้าเมนู เลือกด่าน ร้านค้า ตั้งค่า | ✓ |
| `build.wav` | หน้าสร้างบ้าน | ✓ |
| `disaster.wav` | ตอนจำลองภัย | ✓ |
| `result_win.wav` | ผลการทดสอบ ได้ ≥ 1 ดาว | – |
| `result_lose.wav` | ผลการทดสอบ ไม่ผ่าน | – |

**เอฟเฟกต์ (`assets/audio/sfx/`)** — เล่นพร้อมกันได้สูงสุด 3 เสียงต่อไฟล์ สุ่มความดัง/ระดับเสียง ±5%

| กลุ่ม | ไฟล์ |
|---|---|
| UI | `click.wav` `hover.wav` `back.wav` `panel_open.wav` |
| เงิน | `coin.wav` (ซื้อ/ได้เหรียญ) `no_money.wav` (เงินไม่พอ/กดไม่ได้) |
| วางชิ้นส่วน | `place_wood.wav` `place_brick.wav` `place_metal.wav` `place_concrete.wav` |
| ภัย (วนซ้ำเป็นบรรยากาศ) | `rain.wav` `wind.wav` `wave.wav` `quake.wav` `fire.wav` `thunder.wav` |
| แตกหัก | `wood_break.wav` `glass_break.wav` `collapse.wav` |
| ผลและเนื้อเรื่อง | `tick.wav` (นับคะแนน) `star.wav` `unlock.wav` `type.wav` (ตัวพิมพ์บทพูด) |
