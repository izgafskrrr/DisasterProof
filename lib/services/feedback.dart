import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_manager.dart';

/// ผลตอบกลับทันทีของทุกการกระทำ: เสียง + สั่นเบา ๆ (iOS/Android)
abstract final class UiFeedback {
  static bool get _hapticOk =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static void tap([Sfx sound = Sfx.click]) {
    AudioManager.instance.sfx(sound);
    if (_hapticOk) HapticFeedback.selectionClick();
  }

  static void place(String materialId) {
    AudioManager.instance.sfx(Sfx.placeFor(materialId));
    if (_hapticOk) HapticFeedback.lightImpact();
  }

  static void denied() {
    AudioManager.instance.sfx(Sfx.noMoney);
    if (_hapticOk) HapticFeedback.lightImpact();
  }

  static void heavy([Sfx sound = Sfx.collapse]) {
    AudioManager.instance.sfx(sound);
    if (_hapticOk) HapticFeedback.heavyImpact();
  }
}
