import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/models/part_slot.dart';

/// เพลง (assets/audio/music/`file`.{ogg,mp3,wav})
enum Music {
  menu('menu'),
  build('build'),
  disaster('disaster'),
  resultWin('result_win', loop: false),
  resultLose('result_lose', loop: false);

  const Music(this.file, {this.loop = true});
  final String file;
  final bool loop;
}

/// เอฟเฟกต์ (assets/audio/sfx/`file`.{ogg,mp3,wav})
enum Sfx {
  click('click'),
  hover('hover', volume: .5),
  back('back'),
  panelOpen('panel_open'),
  coin('coin'),
  noMoney('no_money'),
  unlock('unlock'),
  type('type', volume: .5),
  tick('tick', volume: .6),
  star('star'),
  placeWood('place_wood'),
  placeBrick('place_brick'),
  placeMetal('place_metal'),
  placeConcrete('place_concrete'),
  rain('rain', volume: .45),
  wind('wind', volume: .5),
  wave('wave', volume: .5),
  quake('quake', volume: .7),
  fire('fire', volume: .6),
  thunder('thunder'),
  woodBreak('wood_break'),
  glassBreak('glass_break'),
  collapse('collapse');

  const Sfx(this.file, {this.volume = 1});
  final String file;
  final double volume;

  /// เสียงวางชิ้นส่วนตามวัสดุ
  static Sfx placeFor(String materialId) {
    final id = materialId.toLowerCase();
    if (id.contains('wood') || id.contains('earth')) return Sfx.placeWood;
    if (id.contains('brick') || id.contains('tile')) return Sfx.placeBrick;
    if (id.contains('rc') || id.contains('concrete') || id.contains('raft')) {
      return Sfx.placeConcrete;
    }
    return Sfx.placeMetal; // zinc, metal, steel, glass, อุปกรณ์เสริม
  }

  /// เสียงประจำภัย
  static Sfx forHazard(Hazard h) => switch (h) {
        Hazard.storm => Sfx.wind,
        Hazard.flood => Sfx.wave,
        Hazard.quake => Sfx.quake,
        Hazard.fire => Sfx.fire,
      };

  /// เสียงบรรยากาศวนลูประหว่างจำลองภัย
  static Set<Sfx> ambientFor(Hazard h) => switch (h) {
        Hazard.storm => const {Sfx.rain, Sfx.wind},
        Hazard.flood => const {Sfx.rain, Sfx.wave},
        Hazard.quake => const {Sfx.quake},
        Hazard.fire => const {Sfx.fire},
      };
}

/// ระบบเสียงกลาง: แยกช่องเพลง/เอฟเฟกต์ ปรับระดับได้ ปิดเสียงได้
/// ถ้ายังไม่ init (เช่นในเทสต์) ทุกคำสั่งไม่ทำอะไร
class AudioManager {
  AudioManager._();
  static final instance = AudioManager._();

  static const exts = ['ogg', 'mp3', 'wav'];
  static const maxSameSfx = 3;
  static const crossfade = Duration(milliseconds: 800);

  bool _ready = false;
  bool _muted = false;
  double _musicVol = .6;
  double _sfxVol = .8;

  /// เว็บ: เล่นเสียงได้หลังผู้ใช้แตะครั้งแรก
  bool _unlocked = !kIsWeb;
  final Set<String> _assets = {};
  final _rng = math.Random();

  // เพลง: 2 ช่องไว้ crossfade
  final List<AudioPlayer?> _deck = [null, null];
  int _live = 0;
  Music? _music;
  Timer? _fade;

  final Map<Sfx, List<AudioPlayer>> _pools = {};
  final Map<Sfx, AudioPlayer> _ambient = {};
  Set<Sfx> _ambientWanted = {};

  bool get ready => _ready;
  bool get unlocked => _unlocked;
  Music? get currentMusic => _music;

  /// ไฟล์ทั้งหมดที่เกมใช้ (ไว้เช็ก/ทำเอกสาร)
  static List<String> get expectedFiles => [
        for (final m in Music.values) 'assets/audio/music/${m.file}.wav',
        for (final s in Sfx.values) 'assets/audio/sfx/${s.file}.wav',
      ];

  Future<void> init({
    required bool muted,
    required double musicVolume,
    required double sfxVolume,
  }) async {
    _muted = muted;
    _musicVol = musicVolume;
    _sfxVol = sfxVolume;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _assets.addAll(manifest.listAssets());
    } catch (_) {}
    _ready = true;
  }

  /// โหลดไฟล์ล่วงหน้า (หน้าโหลด) — คืนจำนวนไฟล์ที่โหลด
  Future<int> preload({void Function(double)? onProgress}) async {
    if (!_ready) return 0;
    final files = [
      for (final m in Music.values) _path('music/${m.file}'),
      for (final s in Sfx.values) _path('sfx/${s.file}'),
    ].whereType<String>().toList();
    var done = 0;
    for (final f in files) {
      try {
        await rootBundle.load('assets/$f');
      } catch (_) {}
      done++;
      onProgress?.call(done / files.length);
    }
    return files.length;
  }

  /// เส้นทางไฟล์ (สัมพัทธ์กับ assets/) — เลือก .ogg > .mp3 > .wav
  String? _path(String base) {
    for (final e in exts) {
      final p = 'audio/$base.$e';
      if (_assets.contains('assets/$p')) return p;
    }
    return null;
  }

  // ───────── ตั้งค่า ─────────

  set muted(bool v) {
    _muted = v;
    if (!_ready) return;
    _applyMusicVolume();
    for (final p in _ambient.values) {
      p.setVolume(v ? 0 : _sfxVol * .5);
    }
  }

  set musicVolume(double v) {
    _musicVol = v;
    if (_ready) _applyMusicVolume();
  }

  set sfxVolume(double v) {
    _sfxVol = v;
    if (!_ready) return;
    _ambient.forEach((s, p) => p.setVolume(_muted ? 0 : v * s.volume));
  }

  double get _mVol => _muted ? 0 : _musicVol;

  void _applyMusicVolume() {
    _fade?.cancel();
    _deck[_live]?.setVolume(_mVol);
    _deck[1 - _live]?.setVolume(0);
  }

  /// แตะครั้งแรกบนเว็บแล้ว → เริ่มเพลงที่ค้างไว้
  void unlock() {
    if (_unlocked) return;
    _unlocked = true;
    final m = _music;
    _music = null;
    if (m != null) music(m);
    final amb = _ambientWanted;
    _ambientWanted = {};
    ambient(amb);
  }

  // ───────── เพลง ─────────

  /// เปลี่ยนเพลงแบบ crossfade 800ms (null = หยุด)
  Future<void> music(Music? m) async {
    if (!_ready || m == _music) return;
    _music = m;
    if (!_unlocked) return;
    final old = _deck[_live];
    final path = m == null ? null : _path('music/${m.file}');
    AudioPlayer? next;
    if (m != null && path != null) {
      _live = 1 - _live;
      try {
        next = _deck[_live] ??= AudioPlayer();
        await next.stop();
        await next.setReleaseMode(m.loop ? ReleaseMode.loop : ReleaseMode.stop);
        await next.setVolume(0);
        await next.play(AssetSource(path), volume: 0);
      } catch (e) {
        debugPrint('music error: $e');
        next = null;
      }
    }
    _crossfade(old, next);
  }

  void _crossfade(AudioPlayer? out, AudioPlayer? inn) {
    _fade?.cancel();
    const step = Duration(milliseconds: 40);
    final steps = crossfade.inMilliseconds ~/ step.inMilliseconds;
    var i = 0;
    _fade = Timer.periodic(step, (t) {
      i++;
      final k = (i / steps).clamp(0.0, 1.0);
      inn?.setVolume(_mVol * k);
      out?.setVolume(_mVol * (1 - k));
      if (k >= 1) {
        t.cancel();
        if (out != null && out != inn) out.stop();
      }
    });
  }

  // ───────── เอฟเฟกต์ ─────────

  /// เล่นเอฟเฟกต์ (เสียงเดียวกันพร้อมกันได้ไม่เกิน 3, สุ่มดัง/เร็ว ±5%)
  Future<void> sfx(Sfx s, {double volume = 1}) async {
    if (!_ready || _muted || !_unlocked || _sfxVol <= 0) return;
    final path = _path('sfx/${s.file}');
    if (path == null) return;
    final pool = _pools.putIfAbsent(s, () => []);
    AudioPlayer? p;
    for (final q in pool) {
      if (q.state != PlayerState.playing) {
        p = q;
        break;
      }
    }
    if (p == null) {
      if (pool.length >= maxSameSfx) return; // ซ้อนเกิน 3 แล้ว ข้าม
      p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      pool.add(p);
    }
    final vary = .95 + _rng.nextDouble() * .1;
    try {
      await p.stop();
      await p.setPlaybackRate(.95 + _rng.nextDouble() * .1);
      await p.play(AssetSource(path),
          volume: (_sfxVol * s.volume * volume * vary).clamp(0.0, 1.0));
    } catch (e) {
      debugPrint('sfx error: $e');
    }
  }

  /// เสียงบรรยากาศวนซ้ำ (ฝน ลม คลื่น พื้นสั่น ไฟ) — ส่งชุดที่ต้องการ ที่เหลือหยุด
  Future<void> ambient(Set<Sfx> wanted) async {
    if (!_ready) return;
    _ambientWanted = wanted;
    if (!_unlocked) return;
    for (final s in _ambient.keys.toList()) {
      if (!wanted.contains(s)) {
        final p = _ambient.remove(s)!;
        p.stop();
        p.dispose();
      }
    }
    for (final s in wanted) {
      if (_ambient.containsKey(s)) continue;
      final path = _path('sfx/${s.file}');
      if (path == null) continue;
      final p = AudioPlayer();
      _ambient[s] = p;
      try {
        await p.setReleaseMode(ReleaseMode.loop);
        await p.play(AssetSource(path), volume: _muted ? 0 : _sfxVol * s.volume);
      } catch (e) {
        debugPrint('ambient error: $e');
      }
    }
  }
}
