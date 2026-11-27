import 'package:disaster_proof/services/sound_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('เสียงสังเคราะห์ทุกแบบเป็นไฟล์ WAV ถูกต้อง', () {
    for (final s in Sfx.values) {
      final b = SoundService.synthesize(s);
      expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF', reason: s.name);
      expect(String.fromCharCodes(b.sublist(8, 12)), 'WAVE');
      expect(b.length, greaterThan(44 + 500));
    }
  });

  test('ยังไม่ init = ไม่เล่นเสียง ไม่ error (เช่นในเทสต์)', () async {
    await SoundService.instance.sfx(Sfx.place);
    await SoundService.instance.play(Music.build);
  });

  test('รายชื่อไฟล์เสียงที่ควรใส่', () {
    expect(SoundService.expectedFiles, contains('assets/audio/music_build.mp3'));
    expect(SoundService.expectedFiles, contains('assets/audio/sfx_thunder.wav'));
  });
}
