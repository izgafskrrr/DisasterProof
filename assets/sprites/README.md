# Sprites (ตัวเลือก)

ตอนนี้ภาพทั้งหมดวาดด้วยโค้ด (`CustomPainter` ใน `lib/ui/painters/`) ถ้าต้องการใช้ภาพพิกเซล PNG แทน:

1. วางไฟล์ PNG ตาม key ด้านล่าง เช่น `assets/sprites/parts/w_brick_normal.png`
2. เพิ่ม key (ไม่ต้องมี `.png`) ลงใน `assets/sprites/manifest.json` เช่น `["parts/w_brick_normal", "tiles/h1"]`
3. รันใหม่ — painter จะวาดภาพนั้นแทนภาพวาดด้วยโค้ดเอง (`FilterQuality.none` ไม่เบลอ) ไม่ต้องแก้ตรรกะเกม

## key ที่รองรับ
| key | ขนาดแนะนำ | ใช้ที่ |
|---|---|---|
| `tiles/h0` … `tiles/h3` | 64×32 | หน้าบนไทล์พื้นตามความสูง |
| `parts/<materialId>_<state>` | 64×64 ต่อช่อง | ฐานราก/ผนัง/หลังคา, state = `normal` / `damaged` / `broken` |

materialId ดูใน `assets/data/materials.json` (เช่น `f_concrete_stilt`, `w_rc`, `r_tile`)
