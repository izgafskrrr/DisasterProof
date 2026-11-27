import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'state/progress_store.dart';
import 'ui/app.dart';
import 'ui/painters/sprites.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await ProgressStore.open();
  await SpriteRegistry.load();
  runApp(ProviderScope(
    overrides: [progressStoreProvider.overrideWithValue(store)],
    child: const DisasterProofApp(),
  ));
}
