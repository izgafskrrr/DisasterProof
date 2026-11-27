// สังเคราะห์เสียง 8-bit ทั้งหมดของเกม (แนว sfxr + chiptune tracker เล็ก ๆ)
// รัน:  dart run tool/gen_audio.dart
// ได้ไฟล์ assets/audio/sfx/*.wav และ assets/audio/music/*.wav
// อยากได้เสียงที่ดีกว่า: วางไฟล์ชื่อเดียวกันทับได้เลย (รองรับ .wav/.mp3/.ogg — AudioManager เลือก .ogg > .mp3 > .wav)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const rate = 22050;
final _rng = math.Random(2026);

// ───────────────────────── พื้นฐาน ─────────────────────────

double noteHz(String n) {
  const names = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
  var i = 0;
  var semi = names[n[i++]]!;
  if (n[i] == '#') {
    semi++;
    i++;
  } else if (n[i] == 'b') {
    semi--;
    i++;
  }
  final oct = int.parse(n.substring(i));
  final midi = 12 * (oct + 1) + semi;
  return 440.0 * math.pow(2, (midi - 69) / 12);
}

enum Wave { square, triangle, saw, sine, noise }

/// ออสซิลเลเตอร์ที่จำเฟสไว้ (เปลี่ยนความถี่ได้ไม่มีเสียงคลิก)
class Osc {
  Osc(this.wave, {this.duty = .5});
  final Wave wave;
  final double duty;
  double _ph = 0;
  double _noise = 0;

  double next(double hz) {
    final prev = _ph;
    _ph = (_ph + hz / rate) % 1.0;
    switch (wave) {
      case Wave.square:
        return _ph < duty ? 1 : -1;
      case Wave.triangle:
        return 1 - 4 * (_ph - .5).abs();
      case Wave.saw:
        return 2 * _ph - 1;
      case Wave.sine:
        return math.sin(2 * math.pi * _ph);
      case Wave.noise:
        // noise แบบ sample-and-hold ตามความถี่ (เหมือนชิปเสียงยุค 8-bit)
        if (_ph < prev) _noise = _rng.nextDouble() * 2 - 1;
        return _noise;
    }
  }
}

/// envelope แบบ sfxr: attack → sustain → decay (วินาที)
double env(double t, double a, double s, double d, {double punch = 0}) {
  if (t < a) return a == 0 ? 1 : t / a;
  t -= a;
  if (t < s) return 1 + punch * (1 - t / s);
  t -= s;
  if (t < d) return math.pow(1 - t / d, 2).toDouble();
  return 0;
}

/// สเปกเสียงเอฟเฟกต์แบบ sfxr
class Sfx {
  const Sfx({
    required this.wave,
    required this.freq,
    this.slide = 0,
    this.attack = 0,
    this.sustain = .05,
    this.decay = .1,
    this.punch = 0,
    this.duty = .5,
    this.vibrato = 0,
    this.vibratoHz = 0,
    this.arp = const [],
    this.arpStep = .05,
    this.volume = .8,
    this.minFreq = 20,
  });
  final Wave wave;
  final double freq;

  /// การเปลี่ยนความถี่ต่อวินาที (คูณ)
  final double slide;
  final double attack, sustain, decay, punch, duty;
  final double vibrato, vibratoHz;

  /// อัตราส่วนความถี่ไล่ทีละขั้น (เช่นเสียงเหรียญ)
  final List<double> arp;
  final double arpStep;
  final double volume;
  final double minFreq;

  double get length => attack + sustain + decay;

  List<double> render() {
    final n = (length * rate).ceil();
    final o = Osc(wave, duty: duty);
    final out = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final t = i / rate;
      var f = freq * math.pow(2, slide * t);
      if (arp.isNotEmpty) f *= arp[math.min(arp.length - 1, (t / arpStep).floor())];
      if (vibrato > 0) f *= 1 + vibrato * math.sin(2 * math.pi * vibratoHz * t);
      f = math.max(minFreq, f);
      out[i] = o.next(f) * env(t, attack, sustain, decay, punch: punch) * volume;
    }
    return out;
  }
}

List<double> mix(List<List<double>> parts, [List<double>? offsets]) {
  var len = 0;
  for (var k = 0; k < parts.length; k++) {
    final off = ((offsets?[k] ?? 0) * rate).round();
    len = math.max(len, off + parts[k].length);
  }
  final out = List<double>.filled(len, 0);
  for (var k = 0; k < parts.length; k++) {
    final off = ((offsets?[k] ?? 0) * rate).round();
    for (var i = 0; i < parts[k].length; i++) {
      out[off + i] += parts[k][i];
    }
  }
  return out;
}

/// low-pass ง่าย ๆ ให้ noise นุ่มลง (ฝน ลม คลื่น)
List<double> lowpass(List<double> s, double k) {
  var y = 0.0;
  return [for (final x in s) y += k * (x - y)];
}

// ───────────────────────── WAV ─────────────────────────

Uint8List wav(List<double> samples, {double gain = 1}) {
  final pcm = Uint8List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i] * gain).clamp(-1.0, 1.0);
    pcm[i] = (128 + v * 127).round().clamp(0, 255);
  }
  final b = BytesBuilder();
  void str(String s) => b.add(s.codeUnits);
  void u32(int v) => b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) => b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  str('RIFF');
  u32(36 + pcm.length);
  str('WAVE');
  str('fmt ');
  u32(16);
  u16(1);
  u16(1);
  u32(rate);
  u32(rate);
  u16(1);
  u16(8);
  str('data');
  u32(pcm.length);
  b.add(pcm);
  return b.toBytes();
}

/// ปรับให้ดังสุดเท่ากับ peak (กันเสียงแตก)
List<double> normalize(List<double> s, [double peak = .9]) {
  var m = 0.0;
  for (final x in s) {
    m = math.max(m, x.abs());
  }
  if (m == 0) return s;
  return [for (final x in s) x / m * peak];
}

/// ทำ loop ไร้รอยต่อ: เฟดหัว/ท้ายไขว้กันสั้น ๆ
List<double> seamless(List<double> s, {double fade = .03}) {
  final n = (fade * rate).round();
  final out = [...s];
  for (var i = 0; i < n; i++) {
    final k = i / n;
    out[i] = s[i] * k + s[s.length - n + i] * (1 - k);
  }
  return out.sublist(0, s.length - n);
}

// ───────────────────────── เอฟเฟกต์ ─────────────────────────

List<double> noiseBed(double dur, {required double lp, double vol = .6, double Function(double t)? amp}) {
  final o = Osc(Wave.noise);
  final n = (dur * rate).round();
  final raw = [
    for (var i = 0; i < n; i++) o.next(9000) * vol * (amp?.call(i / rate) ?? 1),
  ];
  return lowpass(raw, lp);
}

Map<String, List<double>> buildSfx() {
  List<double> place(Wave w, double f, double dur, {double duty = .5, double noise = 0}) {
    final tone = Sfx(wave: w, freq: f, slide: -2.5, sustain: .02, decay: dur, punch: .6, duty: duty).render();
    if (noise == 0) return tone;
    final thud = Sfx(wave: Wave.noise, freq: 1800, slide: -3, sustain: .01, decay: dur * .8, volume: noise).render();
    return mix([tone, thud]);
  }

  return {
    // ── UI ──
    'click': const Sfx(wave: Wave.square, freq: 880, slide: 1, sustain: .01, decay: .05, duty: .25, volume: .5).render(),
    'hover': const Sfx(wave: Wave.triangle, freq: 1320, sustain: .005, decay: .03, volume: .25).render(),
    'back': const Sfx(wave: Wave.square, freq: 660, slide: -2, sustain: .01, decay: .08, duty: .25, volume: .5).render(),
    'panel_open': const Sfx(wave: Wave.triangle, freq: 330, slide: 3, sustain: .02, decay: .12, volume: .6).render(),
    'coin': const Sfx(wave: Wave.square, freq: 988, arp: [1, 1.335], arpStep: .06, sustain: .08, decay: .18, duty: .5, volume: .5).render(),
    'no_money': const Sfx(wave: Wave.square, freq: 196, sustain: .06, decay: .14, duty: .5, vibrato: .06, vibratoHz: 18, volume: .5).render(),
    'unlock': const Sfx(wave: Wave.square, freq: 523, arp: [1, 1.26, 1.5, 2], arpStep: .07, sustain: .25, decay: .25, duty: .25, volume: .5).render(),
    'type': const Sfx(wave: Wave.square, freq: 1500, sustain: .004, decay: .02, duty: .125, volume: .22).render(),
    'tick': const Sfx(wave: Wave.square, freq: 1760, sustain: .004, decay: .025, duty: .25, volume: .3).render(),
    'star': mix([
      const Sfx(wave: Wave.square, freq: 1047, arp: [1, 1.26, 1.5, 2], arpStep: .045, sustain: .14, decay: .3, duty: .25, volume: .45).render(),
      const Sfx(wave: Wave.triangle, freq: 2093, sustain: .05, decay: .35, vibrato: .02, vibratoHz: 12, volume: .3).render(),
    ]),

    // ── วางชิ้นส่วน: เสียงต่างกันตามวัสดุ ──
    'place_wood': place(Wave.triangle, 330, .12, noise: .35),
    'place_brick': place(Wave.square, 180, .14, duty: .25, noise: .5),
    'place_metal': mix([
      place(Wave.square, 1200, .25, duty: .125),
      const Sfx(wave: Wave.triangle, freq: 1870, sustain: .02, decay: .3, vibrato: .01, vibratoHz: 30, volume: .3).render(),
    ]),
    'place_concrete': place(Wave.noise, 400, .2, noise: .7),

    // ── บรรยากาศภัย (เล่นวน) ──
    'rain': seamless(noiseBed(2.03, lp: .18, vol: .5, amp: (t) => .85 + .15 * math.sin(t * 9))),
    'wind': seamless(noiseBed(3.03, lp: .05, vol: 1, amp: (t) => .4 + .6 * math.pow(math.sin(t * math.pi / 3), 2))),
    'wave': seamless(noiseBed(3.03, lp: .07, vol: 1, amp: (t) => math.pow(math.sin(t * math.pi / 1.5), 4).toDouble())),
    'quake': seamless(mix([
      noiseBed(2.03, lp: .02, vol: 1.4),
      Sfx(wave: Wave.triangle, freq: 42, sustain: 2.03, decay: 0, vibrato: .3, vibratoHz: 7, volume: .5).render(),
    ])),
    'fire': seamless(mix([
      noiseBed(2.03, lp: .3, vol: .25),
      for (var k = 0; k < 14; k++)
        Sfx(wave: Wave.noise, freq: 4000 + _rng.nextDouble() * 4000, sustain: .005, decay: .03 + _rng.nextDouble() * .04, volume: .5).render(),
    ], [0, for (var k = 0; k < 14; k++) _rng.nextDouble() * 1.9])),

    // ── เหตุการณ์ ──
    'thunder': mix([
      const Sfx(wave: Wave.noise, freq: 6000, slide: -1.2, sustain: .03, decay: .25, punch: 1, volume: 1).render(),
      lowpass(const Sfx(wave: Wave.noise, freq: 900, slide: -.5, attack: .05, sustain: .3, decay: 1.2, volume: 1).render(), .06),
    ]),
    'wood_break': mix([
      for (var k = 0; k < 4; k++)
        Sfx(wave: Wave.noise, freq: 2500 - k * 300.0, slide: -2, sustain: .01, decay: .07, punch: .8, volume: .8).render(),
      const Sfx(wave: Wave.square, freq: 140, slide: -2, sustain: .02, decay: .15, duty: .25, volume: .4).render(),
    ], [0, .05, .11, .19, 0]),
    'glass_break': mix([
      const Sfx(wave: Wave.noise, freq: 9000, sustain: .01, decay: .2, punch: 1, volume: .7).render(),
      for (var k = 0; k < 6; k++)
        Sfx(wave: Wave.triangle, freq: 2500 + _rng.nextDouble() * 2500, sustain: .005, decay: .06, volume: .35).render(),
    ], [0, for (var k = 0; k < 6; k++) .02 + k * .045]),
    'collapse': mix([
      lowpass(const Sfx(wave: Wave.noise, freq: 1500, slide: -1, sustain: .2, decay: 1.1, punch: .8, volume: 1).render(), .1),
      const Sfx(wave: Wave.square, freq: 110, slide: -1.6, sustain: .1, decay: .6, duty: .5, volume: .45).render(),
      for (var k = 0; k < 5; k++)
        Sfx(wave: Wave.noise, freq: 3000, slide: -2, sustain: .01, decay: .08, volume: .6).render(),
    ], [0, 0, .1, .3, .45, .62, .8]),
  };
}

// ───────────────────────── เพลง ─────────────────────────

const chordTones = {
  'C': ['C', 'E', 'G'],
  'Dm': ['D', 'F', 'A'],
  'Em': ['E', 'G', 'B'],
  'F': ['F', 'A', 'C'],
  'G': ['G', 'B', 'D'],
  'Am': ['A', 'C', 'E'],
  'Bb': ['Bb', 'D', 'F'],
  'E': ['E', 'G#', 'B'],
};

class Track {
  Track({
    required this.bpm,
    required this.chords,
    required this.melody,
    this.leadWave = Wave.square,
    this.leadDuty = .5,
    this.leadVol = .32,
    this.bassStyle = 'root',
    this.bassVol = .34,
    this.arpVol = .12,
    this.drums = '',
    this.drumVol = .25,
    this.loop = true,
    this.tailBeats = 0,
  });

  final double bpm;

  /// คอร์ดต่อห้อง (ห้องละ 4 จังหวะ)
  final List<String> chords;

  /// ทำนองต่อห้อง 8 ตัว (โน้ตเขบ็ต 1 ชั้น): 'E5' โน้ต, '-' ลากต่อ, '.' เงียบ
  final List<String> melody;
  final Wave leadWave;
  final double leadDuty, leadVol, bassVol, arpVol, drumVol;

  /// root = ตัวดำต่อจังหวะ, drive = เขบ็ตตามโน้ตราก, walk = ราก-ห้า
  final String bassStyle;

  /// ต่อห้อง 16 ช่อง: k = กลอง, s = สแนร์, h = ไฮแฮต, . = เงียบ
  final String drums;
  final bool loop;
  final double tailBeats;

  List<double> render() {
    final beat = 60 / bpm;
    final bars = chords.length;
    final total = ((bars * 4 + tailBeats) * beat * rate).round();
    final out = List<double>.filled(total, 0);

    void note(Wave w, double hz, double start, double dur, double vol,
        {double duty = .5, double a = .005, double d = .06, double vib = 0}) {
      final o = Osc(w, duty: duty);
      final s0 = (start * rate).round();
      final n = (dur * rate).round();
      for (var i = 0; i < n && s0 + i < total; i++) {
        final t = i / rate;
        final release = math.min(1.0, (n - i) / (d * rate));
        final attack = math.min(1.0, t / a);
        final f = hz * (1 + vib * math.sin(2 * math.pi * 5.5 * t) * math.min(1, t * 4));
        out[s0 + i] += o.next(f) * vol * attack * release;
      }
    }

    void drum(String kind, double start) {
      switch (kind) {
        case 'k':
          final s = Sfx(wave: Wave.triangle, freq: 150, slide: -6, sustain: .01, decay: .14, punch: .5, volume: drumVol * 1.6).render();
          _add(out, s, start);
        case 's':
          final s = Sfx(wave: Wave.noise, freq: 5000, sustain: .01, decay: .12, punch: .4, volume: drumVol).render();
          _add(out, s, start);
        case 'h':
          final s = Sfx(wave: Wave.noise, freq: 12000, sustain: .002, decay: .03, volume: drumVol * .45).render();
          _add(out, s, start);
      }
    }

    for (var bar = 0; bar < bars; bar++) {
      final t0 = bar * 4 * beat;
      final tones = chordTones[chords[bar]]!;
      // เบส
      for (var b = 0; b < 4; b++) {
        final root = noteHz('${tones[0]}2');
        switch (bassStyle) {
          case 'drive':
            for (var e = 0; e < 2; e++) {
              note(Wave.triangle, root, t0 + (b + e / 2) * beat, beat / 2 * .9, bassVol);
            }
          case 'walk':
            final hz = b.isEven ? root : noteHz('${tones[2]}2');
            note(Wave.triangle, hz, t0 + b * beat, beat * .9, bassVol);
          default:
            note(Wave.triangle, root, t0 + b * beat, beat * .85, bassVol);
        }
      }
      // อาร์เปจจิโอคอร์ด (เขบ็ต 2 ชั้น)
      if (arpVol > 0) {
        for (var k = 0; k < 16; k++) {
          final name = tones[k % 3];
          note(Wave.square, noteHz('${name}4'), t0 + k * beat / 4, beat / 4 * .7, arpVol, duty: .125, d: .02);
        }
      }
      // กลอง
      if (drums.isNotEmpty) {
        for (var k = 0; k < 16 && k < drums.length; k++) {
          drum(drums[k], t0 + k * beat / 4);
        }
      }
      // ทำนอง
      final tok = melody[bar % melody.length].split(' ');
      for (var k = 0; k < tok.length; k++) {
        final n = tok[k];
        if (n == '.' || n == '-') continue;
        var len = 1;
        while (k + len < tok.length && tok[k + len] == '-') {
          len++;
        }
        final isLast = !loop && bar == bars - 1 && k + len >= tok.length;
        final dur = (len * beat / 2) * .92 + (isLast ? tailBeats * beat : 0);
        note(leadWave, noteHz(n), t0 + k * beat / 2, dur, leadVol,
            duty: leadDuty, d: isLast ? dur * .8 : .05, vib: len >= 3 || isLast ? .012 : 0);
      }
    }
    final normalized = normalize(out, .85);
    return loop ? normalized : normalized;
  }
}

void _add(List<double> out, List<double> s, double start) {
  final s0 = (start * rate).round();
  for (var i = 0; i < s.length && s0 + i < out.length; i++) {
    out[s0 + i] += s[i];
  }
}

Map<String, List<double>> buildMusic() => {
      // อบอุ่น ฟังสบาย — C major
      'menu': Track(
        bpm: 100,
        chords: ['C', 'G', 'Am', 'F', 'C', 'G', 'F', 'C'],
        melody: [
          'E5 - G5 - C6 - B5 A5',
          'G5 - - - D5 - G5 .',
          'A5 - C6 - E6 - D6 C6',
          'A5 - - - F5 - A5 .',
          'G5 - E5 - C5 - E5 G5',
          'B5 - A5 - G5 - D5 .',
          'F5 - A5 - C6 - A5 F5',
          'E5 - - - C5 - - -',
        ],
        leadDuty: .25,
        bassStyle: 'walk',
        drums: 'k.......s.......',
        drumVol: .18,
      ).render(),
      // ชิล ช่วยมีสมาธิ — ช้า โปร่ง ไม่มีกลองหนัก
      'build': Track(
        bpm: 84,
        chords: ['F', 'Em', 'Dm', 'C', 'F', 'Em', 'Dm', 'G'],
        melody: [
          'A4 - - C5 - - E5 -',
          'G4 - - - . . B4 -',
          'A4 - - F4 - - D5 -',
          'C5 - - - . . E4 -',
          'A4 - C5 - F5 - E5 -',
          'D5 - - - B4 - G4 -',
          'F4 - A4 - D5 - C5 -',
          'B4 - - - D5 - - -',
        ],
        leadWave: Wave.triangle,
        leadVol: .4,
        arpVol: .08,
        drums: '....h.......h...',
        drumVol: .14,
      ).render(),
      // ตึงเครียด เร็ว — A minor ไล่ขึ้นไปหา E
      'disaster': Track(
        bpm: 152,
        chords: ['Am', 'Am', 'F', 'E', 'Am', 'Am', 'G', 'E'],
        melody: [
          'A5 . A5 C6 . A5 E5 .',
          'A5 . B5 C6 . D6 E6 .',
          'F5 . F5 A5 . C6 A5 .',
          'G#5 - - E5 G#5 - B5 -',
          'E6 . D6 C6 . B5 A5 .',
          'C6 . B5 A5 . G#5 A5 .',
          'G5 . G5 B5 . D6 B5 .',
          'G#5 - B5 - E6 - - -',
        ],
        leadDuty: .5,
        leadVol: .26,
        bassStyle: 'drive',
        arpVol: .07,
        drums: 'k.h.s.h.k.hks.h.',
        drumVol: .26,
      ).render(),
      // ฉลองสั้น ๆ
      'result_win': Track(
        bpm: 150,
        chords: ['C', 'G', 'C'],
        melody: ['C5 E5 G5 C6 - E5 G5 C6', 'D6 - B5 - G5 - D6 -', 'E6 - - - - - - -'],
        leadDuty: .25,
        arpVol: .1,
        drums: 'k...s...k.k.s...',
        loop: false,
        tailBeats: 2,
      ).render(),
      // ตลกเศร้า "วา วา วา วาาา"
      'result_lose': Track(
        bpm: 92,
        chords: ['C', 'C'],
        melody: ['G4 - - F#4 - - F4 -', 'E4 - - - - - - -'],
        leadWave: Wave.saw,
        leadVol: .3,
        arpVol: 0,
        bassVol: .2,
        loop: false,
        tailBeats: 1,
      ).render(),
    };

void main() {
  final root = Directory.current.path;
  final sfxDir = Directory('$root/assets/audio/sfx')..createSync(recursive: true);
  final musicDir = Directory('$root/assets/audio/music')..createSync(recursive: true);
  var bytes = 0;
  for (final e in buildSfx().entries) {
    final data = wav(normalize(e.value, e.key == 'hover' || e.key == 'type' ? .35 : .85));
    File('${sfxDir.path}/${e.key}.wav').writeAsBytesSync(data);
    bytes += data.length;
    stdout.writeln('sfx/${e.key}.wav  ${(data.length / 1024).toStringAsFixed(1)} KB');
  }
  for (final e in buildMusic().entries) {
    final data = wav(e.value);
    File('${musicDir.path}/${e.key}.wav').writeAsBytesSync(data);
    bytes += data.length;
    stdout.writeln('music/${e.key}.wav  ${(data.length / 1024).toStringAsFixed(1)} KB  '
        '${(e.value.length / rate).toStringAsFixed(1)} s');
  }
  stdout.writeln('รวม ${(bytes / 1024 / 1024).toStringAsFixed(2)} MB');
}
