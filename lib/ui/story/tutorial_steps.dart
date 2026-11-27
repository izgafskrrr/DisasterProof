import '../../core/models/level.dart';
import '../../core/models/part_slot.dart';
import '../../state/game_controller.dart';
import 'characters.dart';

/// หนึ่งประโยคในบทสอน
class DialogueLine {
  const DialogueLine(
    this.speaker,
    this.text, {
    this.mood = Mood.normal,
    this.focus,
    this.until,
    this.hint,
  });

  final Speaker speaker;
  final Mood mood;
  final String text;

  /// id ของ TutorialTarget ที่จะกะพริบ
  final String? focus;

  /// ถ้ามี = รอให้ผู้เล่นทำตามก่อน (ไม่ต้องแตะกล่องข้อความ)
  final bool Function(BuildSession s)? until;

  /// ข้อความสั้นตอนรอผู้เล่นทำ
  final String? hint;

  bool get waits => until != null;
}

const _a = Speaker.architect;
const _e = Speaker.engineer;

bool _has(BuildSession s, PartSlot p) => s.design.house.parts.containsKey(p);
String? _id(BuildSession s, PartSlot p) => s.design.house.parts[p];

/// เนื้อเรื่องด่าน 1–5 ตาม GDD หัวข้อ 4 (ด่าน 6–12 ใช้บทนำสั้นจาก lesson)
final Map<String, List<DialogueLine>> tutorialScripts = {
  's1': [
    const DialogueLine(_a,
        'สวัสดี! ฉันชื่อมายด์ เป็นสถาปนิก ส่วนคนใส่หมวกเหลืองคือช่างต้น วิศวกรของเรา',
        mood: Mood.happy),
    const DialogueLine(_e,
        'เกาะนี้เจอพายุ น้ำท่วม แผ่นดินไหว และไฟป่าบ่อยมาก เรามาช่วยกันสร้างบ้านที่รอดทุกภัยกันเถอะ!',
        mood: Mood.happy),
    DialogueLine(_a,
        'บ้านหนึ่งหลังมี 5 ส่วน เริ่มจาก "ฐานราก" ก่อน ฐานรากรับน้ำหนักทั้งบ้าน ถ้าฐานพัง บ้านพังทั้งหลัง',
        focus: 'tab_foundation',
        until: (s) => _has(s, PartSlot.foundation),
        hint: 'แตะแท็บ "ฐาน" แล้วเลือกการ์ดวัสดุ 1 ใบ'),
    DialogueLine(_a, 'ต่อไปเลือก "ผนัง" ผนังกันลมฝนและรับน้ำหนักหลังคา',
        focus: 'tab_wall',
        until: (s) => _has(s, PartSlot.wall),
        hint: 'แตะแท็บ "ผนัง" แล้วเลือกวัสดุ'),
    DialogueLine(_e,
        'แล้วก็ "หลังคา" แถบสีบนการ์ดคือค่าต้านทาน ลม น้ำ แผ่นดินไหว ไฟ ยิ่งยาวยิ่งทน',
        focus: 'tab_roof',
        until: (s) => _has(s, PartSlot.roof),
        hint: 'แตะแท็บ "หลังคา" แล้วเลือกวัสดุ'),
    DialogueLine(_a, 'เหลือ "ประตู" กับ "หน้าต่าง" เลือกให้ครบเลย',
        focus: 'tab_door',
        until: (s) => _has(s, PartSlot.door),
        hint: 'แตะแท็บ "ประตู" แล้วเลือกวัสดุ'),
    DialogueLine(_a, 'อีกนิดเดียว! หน้าต่างล่ะ',
        focus: 'tab_window',
        until: (s) => _has(s, PartSlot.window),
        hint: 'แตะแท็บ "หน้าต่าง" แล้วเลือกวัสดุ'),
    const DialogueLine(_e,
        'ตรงนี้คืองบประมาณที่เหลือ วัสดุแข็งแรงมักแพง ต้องเลือกให้คุ้ม ถ้าใช้งบเหลือจะได้คะแนนความคุ้มค่าด้วย',
        focus: 'budget'),
    const DialogueLine(_a,
        'บ้านครบแล้ว! กดปุ่ม TEST เพื่อทดสอบกับฝนลมเบา ๆ ดูว่าบ้านเราทนแค่ไหน',
        mood: Mood.happy,
        focus: 'test'),
  ],
  's2': [
    const DialogueLine(_e, 'ระวัง! ด่านนี้น้ำจะท่วมเกาะ', mood: Mood.surprised),
    const DialogueLine(_a,
        'รู้ไหมว่าทำไมบ้านไทยโบราณถึงยกใต้ถุนสูง? เพราะน้ำหลากมาทุกปี การยกพื้นบ้านขึ้นทำให้น้ำไหลผ่านใต้บ้านไปได้ โดยไม่เข้ามาในบ้าน'),
    DialogueLine(_e,
        'ลองเปลี่ยนฐานรากเป็น "เสายกใต้ถุน" ดูสิ ฐานติดดินจะโดนน้ำเต็ม ๆ',
        focus: 'tab_foundation',
        until: (s) =>
            ['f_wood_stilt', 'f_concrete_stilt'].contains(_id(s, PartSlot.foundation)),
        hint: 'เลือกฐานแบบเสายกใต้ถุน'),
    const DialogueLine(_a,
        'อีกเคล็ดลับ: ไทล์ที่สูงกว่าน้ำจะขึ้นช้ากว่า แท็บ "ผัง" ใช้ย้ายบ้านไปตั้งบนเนินได้ ส่วนผนังไม้โดนน้ำแช่นาน ๆ จะผุ',
        focus: 'tab_layout'),
    const DialogueLine(_e, 'พร้อมแล้วกด TEST ได้เลย!', mood: Mood.happy, focus: 'test'),
  ],
  's3': [
    const DialogueLine(_e, 'ลมแรงกำลังมา! ด่านนี้เป็นพายุ', mood: Mood.worried),
    const DialogueLine(_a,
        'จุดอ่อนของบ้านในพายุคือหน้าต่าง ถ้ากระจกแตก ลมจะพุ่งเข้าไปดันหลังคาจากข้างใน หลังคาจึงปลิวง่ายขึ้นมาก'),
    DialogueLine(_e,
        'ด่านนี้ปลดล็อก "บานเกล็ดกันพายุ" แล้ว ลองใช้กับหน้าต่าง หรือใช้กระจกลามิเนตที่แตกแล้วไม่หลุด',
        focus: 'tab_window',
        until: (s) => _id(s, PartSlot.window) != 'g_plain' && _has(s, PartSlot.window),
        hint: 'เปลี่ยนหน้าต่างให้ทนลมขึ้น'),
    DialogueLine(_a,
        'หลังคาก็สำคัญ เมทัลชีทยึดคลิปจะยึดกับโครงแน่นกว่าสังกะสีตอกตะปูธรรมดา',
        focus: 'tab_roof',
        until: (s) => _has(s, PartSlot.roof),
        hint: 'เลือกหลังคาที่ทนลม'),
    const DialogueLine(_e,
        'พายุมักมีฟ้าผ่า "สายล่อฟ้า" ในแท็บเสริมจะนำกระแสไฟลงดิน ไม่ให้หลังคาเสียหาย',
        focus: 'tab_extra'),
    const DialogueLine(_a, 'ไปทดสอบกันเลย!', mood: Mood.happy, focus: 'test'),
  ],
  's4': [
    const DialogueLine(_e, 'พื้นเริ่มสั่น! ด่านนี้คือแผ่นดินไหว', mood: Mood.surprised),
    const DialogueLine(_e,
        'แรงแผ่นดินไหวที่กระทำกับบ้าน แปรตามน้ำหนักของบ้าน บ้านยิ่งหนัก แรงเหวี่ยงยิ่งมาก'),
    DialogueLine(_a,
        'หลังคากระเบื้องหนักบนผนังอิฐที่ไม่เสริมเหล็กพังง่ายที่สุด ลองหลังคาที่เบากว่าดูไหม',
        focus: 'tab_roof',
        until: (s) => _id(s, PartSlot.roof) != 'r_tile' && _has(s, PartSlot.roof),
        hint: 'เลือกหลังคาที่เบากว่ากระเบื้อง'),
    DialogueLine(_e,
        'ผนังคอนกรีตเสริมเหล็กมีเหล็กเส้นยึดเสาและคานไว้ด้วยกัน พอพื้นสั่นจะไม่แตกออกเป็นก้อน ปลดล็อกแล้วในด่านนี้',
        focus: 'tab_wall',
        until: (s) => _has(s, PartSlot.wall),
        hint: 'ดูวัสดุผนังที่ทนแผ่นดินไหว'),
    const DialogueLine(_a,
        'บ้าน 2 ชั้นก็โยกมากกว่าบ้านชั้นเดียว ถ้างบน้อย ลดน้ำหนักบ้านก่อนเป็นวิธีที่คุ้มที่สุด',
        focus: 'tab_layout'),
    const DialogueLine(_e, 'กด TEST!', mood: Mood.happy, focus: 'test'),
  ],
  's5': [
    const DialogueLine(_a, 'ควันลอยมาจากขอบเกาะ... ไฟป่า!', mood: Mood.worried),
    const DialogueLine(_e,
        'ไฟลามจากขอบเกาะเข้ามา ต้นไม้และหญ้าแห้งคือเชื้อเพลิง บ้านไม้ที่มีต้นไม้ชิดจะติดไฟง่ายมาก'),
    DialogueLine(_a,
        'เราทำ "แนวกันไฟ" ได้ คือแนวดินที่ไม่มีเชื้อเพลิง ไฟจะลามข้ามได้ยาก ลองวางรอบบ้านสัก 1 ช่อง',
        focus: 'tool_firebreak',
        until: (s) => s.design.elements.any((e) => e.type.name == 'firebreak'),
        hint: 'แตะเครื่องมือ "แนวกันไฟ" แล้วแตะไทล์ข้างบ้าน'),
    const DialogueLine(_e,
        'วัสดุก็ช่วยได้ อิฐ คอนกรีต และหลังคาโลหะไม่ติดไฟ ส่วนในแท็บเสริมมี "สปริงเกอร์" ปลดล็อกแล้ว',
        focus: 'tab_extra'),
    const DialogueLine(_a,
        'ห่างจากขอบเกาะมากเท่าไหร่ ไฟยิ่งมาถึงช้าและอ่อนลง สู้ ๆ นะ!',
        mood: Mood.happy,
        focus: 'test'),
  ],
};

/// บทนำสั้นสำหรับด่านที่ไม่มีบทสอนเต็ม
List<DialogueLine> introFor(Level l) {
  final full = tutorialScripts[l.id];
  if (full != null) return full;
  final hz = l.hazards.map((s) => '${s.hazard.th}${s.severity.th}').join(' แล้วตามด้วย');
  return [
    DialogueLine(_e, 'ด่าน ${l.number}: ${l.nameTh} — จะเจอ$hz',
        mood: l.hazards.length > 1 ? Mood.worried : Mood.normal),
    DialogueLine(_a, l.lesson, focus: l.budget == null ? null : 'budget'),
  ];
}
