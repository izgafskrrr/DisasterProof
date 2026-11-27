import 'package:disaster_proof/state/game_controller.dart';
import 'package:disaster_proof/state/progress_store.dart';
import 'package:disaster_proof/ui/screens/result_screen.dart';
import 'package:disaster_proof/ui/theme/text.dart';
import 'package:disaster_proof/ui/widgets/iso_scene_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  setUp(() {
    AppFonts.useGoogleFonts = false;
    IsoSceneView.animate = false;
  });

  testWidgets('หน้า Result แสดงคะแนน การ์ดความรู้ และบันทึกความคืบหน้า',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await ProgressStore.open();
    final data = loadData();
    final container = ProviderContainer(overrides: [
      progressStoreProvider.overrideWithValue(store),
      gameDataProvider.overrideWith((ref) async => data),
    ]);
    addTearDown(container.dispose);
    await container.read(gameDataProvider.future);

    final level = data.storyLevels.first;
    final ctrl = container.read(gameControllerProvider.notifier);
    ctrl.start(level,
        from: designOn(
            level, house('f_earth', 'w_brick', 'r_zinc', 'd_wood', 'g_plain')));
    final run = ctrl.runTest(attempt: 0);

    await tester.binding.setSurfaceSize(const Size(1024, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: ResultScreen(run: run)),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    expect(find.textContaining('การ์ดความรู้'), findsOneWidget);
    expect(find.text('${run.score.total}'), findsOneWidget);
    expect(find.text('แก้แบบ'), findsOneWidget);
    expect(find.text('ทดสอบซ้ำ'), findsOneWidget);
    expect(container.read(progressProvider).attempts[level.id], 1);
    expect(container.read(progressProvider).best[level.id], run.score.total);
  });
}
