import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// เพลงประกอบ (GDD หัวข้อ 5)
enum Music {
  build('audio/music_build.mp3'),
  disaster('audio/music_disaster.mp3');

  const Music(this.asset);
  final String asset;
}

/// เสียงประกอบ: ถ้ามีไฟล์ใน assets/audio ใช้ไฟล์ ไม่มีก็สังเคราะห์เสียงพิกเซลแทน
enum Sfx {
  place('audio/sfx_place.wav'),
  thunder('audio/sfx_thunder.wav'),
  water('audio/sfx_water.wav'),
  breakPart('audio/sfx_break.wav'),
  click('audio/sfx_click.wav'),
  win('audio/sfx_win.wav'),
  lose('audio/sfx_lose.wav');

  const Sfx(this.asset);
  final String asset;
}

/// ระบบเสียงทั้งเกม — เรียกได้ทุกที่ ถ้ายังไม่ init (เช่นในเทสต์) จะไม่ทำอะไร
class SoundService {
  SoundService._();
  static final instance = SoundService._();

  bool _ready = false;
  bool _enabled = true;
  final Set<String> _assets = {};
  final Map<Sfx, Uint8List> _synth = {};
  AudioPlayer? _music;
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  Music? _current;

  bool get enabled => _enabled;

  /// รายการไฟล์ที่ควรใส่ (ใช้ใน README / log)
  static List<String> get expectedFiles => [
        for (final m in Music.values) 'assets/${m.asset}',
        for (final s in Sfx.values) 'assets/${s.asset}',
      ];

  Future<void> init({required bool enabled}) async {
    _enabled = enabled;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _assets.addAll(manifest.listAssets());
    } catch (_) {}
    final missing = expectedFiles.where((f) => !_assets.contains(f)).toList();
    if (missing.isNotEmpty) {
      debugPrint('DisasterProof: ไม่มีไฟล์เสียง ${missing.join(', ')} — ใช้เสียงสังเคราะห์แทน SFX และปิดเพลง');
    }
    _ready = true;
  }

  bool _has(String asset) => _assets.contains('assets/$asset');

  set enabled(bool v) {
    _enabled = v;
    if (!_ready) return;
    if (!v) {
      _music?.pause();
    } else if (_current != null) {
      final m = _current!;
      _current = null;
      play(m);
    }
  }

  /// เปลี่ยนเพลง (เล่นวนซ้ำ)
  Future<void> play(Music m) async {
    if (!_ready || _current == m) return;
    _current = m;
    if (!_enabled || !_has(m.asset)) return;
    try {
      final p = _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      await p.stop();
      await p.setVolume(.45);
      await p.play(AssetSource(m.asset));
    } catch (e) {
      debugPrint('music error: $e');
    }
  }

  Future<void> sfx(Sfx s) async {
    if (!_ready || !_enabled) return;
    try {
      if (_pool.length < 4) _pool.add(AudioPlayer());
      final p = _pool[_next++ % _pool.length];
      await p.stop();
      if (_has(s.asset)) {
        await p.play(AssetSource(s.asset), volume: .8);
      } else {
        await p.play(BytesSource(_synth[s] ??= synthesize(s), mimeType: 'audio/wav'),
            volume: .6);
      }
    } catch (e) {
      debugPrint('sfx error: $e');
    }
  }

  // ---------- สังเคราะห์เสียง 8-bit ----------

  static const _rate = 22050;

  /// สร้าง WAV 8-bit mono ของเสียงแต่ละแบบ (public ไว้เทสต์)
  static Uint8List synthesize(Sfx s) {
    final rng = math.Random(s.index + 1);
    double square(double f, double t) => math.sin(2 * math.pi * f * t) >= 0 ? 1 : -1;
    double noise() => rng.nextDouble() * 2 - 1;

    final (double dur, double Function(double t, double u) wave) = switch (s) {
      Sfx.place => (.08, (t, u) => square(660 + 440 * u, t) * (1 - u)),
      Sfx.click => (.04, (t, u) => square(990, t) * (1 - u)),
      Sfx.thunder => (.9, (t, u) {
          final crack = u < .08 ? 1.0 : math.exp(-(u - .08) * 4);
          return noise() * crack * (.6 + .4 * math.sin(t * 40));
        }),
      Sfx.water => (.6, (t, u) =>
          (noise() * .5 + math.sin(2 * math.pi * (220 + 80 * math.sin(t * 18)) * t) * .5) *
              math.sin(math.pi * u)),
      Sfx.breakPart => (.35, (t, u) =>
          (noise() * .7 + square(120 - 60 * u, t) * .3) * math.pow(1 - u, 2)),
      Sfx.win => (.6, (t, u) {
          const notes = [523.25, 659.25, 783.99, 1046.5];
          return square(notes[(u * 4).floor().clamp(0, 3)], t) * .7 * (1 - u * .5);
        }),
      Sfx.lose => (.6, (t, u) {
          const notes = [392.0, 349.23, 293.66];
          return square(notes[(u * 3).floor().clamp(0, 2)], t) * .7 * (1 - u * .5);
        }),
    };

    final n = (dur * _rate).round();
    final data = Uint8List(n);
    for (var i = 0; i < n; i++) {
      final t = i / _rate;
      final v = wave(t, i / n).clamp(-1.0, 1.0);
      data[i] = (128 + v * 90).round().clamp(0, 255);
    }
    return _wav(data);
  }

  static Uint8List _wav(Uint8List pcm) {
    final b = BytesBuilder();
    void str(String s) => b.add(s.codeUnits);
    void u32(int v) => b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
    void u16(int v) => b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
    str('RIFF');
    u32(36 + pcm.length);
    str('WAVE');
    str('fmt ');
    u32(16);
    u16(1); // PCM
    u16(1); // mono
    u32(_rate);
    u32(_rate); // byte rate
    u16(1); // block align
    u16(8); // bits
    str('data');
    u32(pcm.length);
    b.add(pcm);
    return b.toBytes();
  }
}
