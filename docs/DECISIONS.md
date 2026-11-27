# DECISIONS — การตัดสินใจระหว่างพัฒนา

บันทึกจุดที่ GDD ไม่ได้ระบุ หรือที่ต้องเลือกทางเอง

## ช่วง 0 — ตั้งโปรเจกต์
- **Flutter 3.50.1 / Dart 3.14** (ตัวเดียวกับ Aqua Farm) ในเวอร์ชันนี้ Material แยกเป็นแพ็กเกจ `material_ui` จึง import `package:material_ui/material_ui.dart` แทน `package:flutter/material.dart` เหมือน Aqua Farm
- **state = Riverpod 3** (flutter_riverpod ^3.5) ตาม Aqua Farm
- **ฟอนต์** ใช้ `google_fonts` (Press Start 2P / Kanit / JetBrains Mono) ตาม GDD — Press Start 2P ไม่มีอักษรไทย จึงตั้ง Kanit เป็น fallback ของหัวข้อ ในเทสต์ปิด google_fonts (`AppFonts.useGoogleFonts = false`) เพราะเทสต์ไม่มีเน็ต
- **ไม่มี docs/poster.jpg** ในเครื่อง (ไฟล์ภาพใน Downloads ไม่ใช่โปสเตอร์เกมนี้) จึงยึดคำบรรยายภาพใน GDD หัวข้อ 5 แทน
- งาน GDD แปลงเป็น Markdown ไว้ที่ `docs/GDD.md` (ใน PDF ไม่มีหัวข้อ 2 — คงเลขหัวข้อตามต้นฉบับ)
