import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/game_data.dart';
import '../core/models/house.dart';
import '../core/models/level.dart';
import '../core/models/material.dart';

/// แบบบ้านที่บันทึกไว้ (My House สูงสุด 10 แบบ)
class SavedDesign {
  const SavedDesign({
    required this.name,
    required this.levelId,
    required this.design,
    required this.savedAt,
  });

  final String name;
  final String levelId;

  /// Design.toJson() (ความสูงเกาะโหลดจากด่านตอนเปิด)
  final Map<String, dynamic> design;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'name': name,
        'levelId': levelId,
        'design': design,
        'savedAt': savedAt.toIso8601String(),
      };

  factory SavedDesign.fromJson(Map<String, dynamic> j) => SavedDesign(
        name: j['name'] as String,
        levelId: j['levelId'] as String,
        design: j['design'] as Map<String, dynamic>,
        savedAt: DateTime.tryParse(j['savedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// ความคืบหน้าทั้งหมดของผู้เล่น
class Progress {
  const Progress({
    this.stars = const {},
    this.best = const {},
    this.attempts = const {},
    this.coins = 0,
    this.purchased = const {},
    this.skin = 'default',
    this.saved = const [],
    this.sound = true,
    this.seenStory = const {},
    this.musicVolume = .6,
    this.sfxVolume = .8,
    this.reduceMotion = false,
    this.language = 'th',
  });

  /// ดาวสูงสุดต่อด่าน
  final Map<String, int> stars;

  /// คะแนนสูงสุดต่อด่าน
  final Map<String, int> best;

  /// จำนวนครั้งที่ทดสอบต่อด่าน
  final Map<String, int> attempts;
  final int coins;

  /// วัสดุ/สกินที่ซื้อในร้าน
  final Set<String> purchased;
  final String skin;
  final List<SavedDesign> saved;
  final bool sound;

  /// ด่านเนื้อเรื่องที่ดูบทสอนแล้ว
  final Set<String> seenStory;

  /// ตั้งค่า (ไม่มีผลต่อตรรกะเกม)
  final double musicVolume;
  final double sfxVolume;
  final bool reduceMotion;
  final String language;

  static const maxSaved = 10;

  int starsOf(String id) => stars[id] ?? 0;

  int get totalStars => stars.values.fold(0, (a, b) => a + b);

  /// ด่านเนื้อเรื่องที่เปิดเล่นได้ถึงด่านไหน (ผ่านด่านก่อนหน้า ≥ 1 ดาว)
  int storyReached(List<Level> story) {
    var n = 1;
    for (final l in story) {
      if (starsOf(l.id) >= 1) {
        n = l.number + 1;
      } else {
        break;
      }
    }
    return n.clamp(1, story.length);
  }

  bool storyDone(List<Level> story) =>
      story.isNotEmpty && story.every((l) => starsOf(l.id) >= 1);

  /// วัสดุใช้ได้ไหม (Sandbox ใช้ได้ทั้งหมด)
  bool materialUnlocked(BuildMaterial m, GameData data, {LevelMode? mode}) {
    if (mode == LevelMode.sandbox) return true;
    if (purchased.contains(m.id)) return true;
    if (m.unlockLevel == 0) return true;
    if (m.unlockLevel < 0) return false;
    return storyReached(data.storyLevels) >= m.unlockLevel;
  }

  Progress copyWith({
    Map<String, int>? stars,
    Map<String, int>? best,
    Map<String, int>? attempts,
    int? coins,
    Set<String>? purchased,
    String? skin,
    List<SavedDesign>? saved,
    bool? sound,
    Set<String>? seenStory,
    double? musicVolume,
    double? sfxVolume,
    bool? reduceMotion,
    String? language,
  }) =>
      Progress(
        stars: stars ?? this.stars,
        best: best ?? this.best,
        attempts: attempts ?? this.attempts,
        coins: coins ?? this.coins,
        purchased: purchased ?? this.purchased,
        skin: skin ?? this.skin,
        saved: saved ?? this.saved,
        sound: sound ?? this.sound,
        seenStory: seenStory ?? this.seenStory,
        musicVolume: musicVolume ?? this.musicVolume,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        language: language ?? this.language,
      );

  Map<String, dynamic> toJson() => {
        'v': 1,
        'stars': stars,
        'best': best,
        'attempts': attempts,
        'coins': coins,
        'purchased': purchased.toList(),
        'skin': skin,
        'saved': saved.map((s) => s.toJson()).toList(),
        'sound': sound,
        'seenStory': seenStory.toList(),
        'musicVolume': musicVolume,
        'sfxVolume': sfxVolume,
        'reduceMotion': reduceMotion,
        'language': language,
      };

  factory Progress.fromJson(Map<String, dynamic> j) {
    Map<String, int> ints(Object? o) =>
        (o as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, v as int));
    return Progress(
      stars: ints(j['stars']),
      best: ints(j['best']),
      attempts: ints(j['attempts']),
      coins: j['coins'] as int? ?? 0,
      purchased: {...(j['purchased'] as List? ?? []).cast<String>()},
      skin: j['skin'] as String? ?? 'default',
      saved: (j['saved'] as List? ?? [])
          .map((e) => SavedDesign.fromJson(e as Map<String, dynamic>))
          .toList(),
      sound: j['sound'] as bool? ?? true,
      seenStory: {...(j['seenStory'] as List? ?? []).cast<String>()},
      musicVolume: (j['musicVolume'] as num? ?? .6).toDouble(),
      sfxVolume: (j['sfxVolume'] as num? ?? .8).toDouble(),
      reduceMotion: j['reduceMotion'] as bool? ?? false,
      language: j['language'] as String? ?? 'th',
    );
  }
}

/// เก็บ/โหลด Progress ใน shared_preferences
class ProgressStore {
  ProgressStore(this._prefs);
  final SharedPreferences _prefs;
  static const key = 'disasterproof.progress.v1';

  static Future<ProgressStore> open() async =>
      ProgressStore(await SharedPreferences.getInstance());

  Progress load() {
    final raw = _prefs.getString(key);
    if (raw == null) return const Progress();
    try {
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const Progress();
    }
  }

  Future<void> save(Progress p) => _prefs.setString(key, jsonEncode(p.toJson()));
}

final progressStoreProvider = Provider<ProgressStore>(
  (ref) => throw UnimplementedError('override progressStoreProvider ใน main'),
);

/// ผลการบันทึกคะแนนหนึ่งรอบ
class RecordOutcome {
  const RecordOutcome({
    required this.coinsEarned,
    required this.previousBest,
    required this.newStars,
  });
  final int coinsEarned;
  final int? previousBest;
  final int newStars;
}

class ProgressController extends Notifier<Progress> {
  @override
  Progress build() => ref.read(progressStoreProvider).load();

  void _set(Progress p) {
    state = p;
    ref.read(progressStoreProvider).save(p);
  }

  /// บันทึกผลทดสอบ: ให้เหรียญตามดาวที่ได้เพิ่ม (+ เล็กน้อยทุกครั้งที่ผ่าน)
  RecordOutcome record(String levelId, int score, int stars) {
    final prevStars = state.starsOf(levelId);
    final prevBest = state.best[levelId];
    final gained = stars > prevStars ? stars - prevStars : 0;
    final coins = gained * 60 + (stars > 0 ? 10 : 0);
    _set(state.copyWith(
      stars: {...state.stars, levelId: stars > prevStars ? stars : prevStars},
      best: {
        ...state.best,
        levelId: prevBest == null || score > prevBest ? score : prevBest,
      },
      attempts: {...state.attempts, levelId: (state.attempts[levelId] ?? 0) + 1},
      coins: state.coins + coins,
    ));
    return RecordOutcome(
        coinsEarned: coins, previousBest: prevBest, newStars: gained);
  }

  int attemptsOf(String levelId) => state.attempts[levelId] ?? 0;

  bool buy(String itemId, int price) {
    if (state.purchased.contains(itemId) || state.coins < price) return false;
    _set(state.copyWith(
      coins: state.coins - price,
      purchased: {...state.purchased, itemId},
    ));
    return true;
  }

  void setSkin(String skin) => _set(state.copyWith(skin: skin));

  void toggleSound() => _set(state.copyWith(sound: !state.sound));

  void setMusicVolume(double v) => _set(state.copyWith(musicVolume: v.clamp(0.0, 1.0)));
  void setSfxVolume(double v) => _set(state.copyWith(sfxVolume: v.clamp(0.0, 1.0)));
  void setReduceMotion(bool v) => _set(state.copyWith(reduceMotion: v));
  void setLanguage(String v) => _set(state.copyWith(language: v));

  /// ล้างความคืบหน้าเกม แต่เก็บค่าตั้งค่าไว้
  void resetProgress() => _set(Progress(
        sound: state.sound,
        musicVolume: state.musicVolume,
        sfxVolume: state.sfxVolume,
        reduceMotion: state.reduceMotion,
        language: state.language,
      ));

  void markStorySeen(String levelId) =>
      _set(state.copyWith(seenStory: {...state.seenStory, levelId}));

  /// บันทึกแบบบ้าน (ชื่อซ้ำ = เขียนทับ) คืน false ถ้าเต็ม 10 แบบ
  bool saveDesign(String name, String levelId, Design d) {
    final list = [...state.saved];
    final i = list.indexWhere((s) => s.name == name);
    final entry = SavedDesign(
        name: name, levelId: levelId, design: d.toJson(), savedAt: DateTime.now());
    if (i >= 0) {
      list[i] = entry;
    } else {
      if (list.length >= Progress.maxSaved) return false;
      list.add(entry);
    }
    _set(state.copyWith(saved: list));
    return true;
  }

  void deleteDesign(String name) => _set(state.copyWith(
      saved: state.saved.where((s) => s.name != name).toList()));

  /// สำหรับเทสต์/รีเซ็ต
  void reset() => _set(const Progress());
}

final progressProvider =
    NotifierProvider<ProgressController, Progress>(ProgressController.new);
