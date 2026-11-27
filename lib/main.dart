import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'services/sound_service.dart';
import 'state/progress_store.dart';
import 'ui/app.dart';
import 'ui/painters/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.open();
  await SpriteRegistry.load();
  await SoundService.instance.init(enabled: store.load().sound);
  runApp(ProviderScope(
    overrides: [progressStoreProvider.overrideWithValue(store)],
    child: const DisasterProofApp(),
  ));
}
