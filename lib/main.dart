import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'services/audio_manager.dart';
import 'state/progress_store.dart';
import 'ui/app.dart';
import 'ui/painters/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.open();
  final progress = store.load();
  await SpriteRegistry.load();
  await AudioManager.instance.init(
    muted: !progress.sound,
    musicVolume: progress.musicVolume,
    sfxVolume: progress.sfxVolume,
  );
  DisasterProofApp.applySettings(progress);
  runApp(ProviderScope(
    overrides: [progressStoreProvider.overrideWithValue(store)],
    child: const DisasterProofApp(),
  ));
}
