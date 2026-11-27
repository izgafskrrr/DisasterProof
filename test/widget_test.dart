import 'package:disaster_proof/core/models/part_slot.dart';
import 'package:disaster_proof/state/game_controller.dart';
import 'package:disaster_proof/state/progress_store.dart';
import 'package:disaster_proof/ui/screens/build_screen.dart';
import 'package:disaster_proof/ui/screens/level_select_screen.dart';
import 'package:disaster_proof/ui/screens/start_screen.dart';
import 'package:disaster_proof/ui/story/dialogue_overlay.dart';
import 'package:disaster_proof/ui/story/tutorial_target.dart';
import 'package:disaster_proof/ui/theme/pixel_icons.dart';
import 'package:disaster_proof/ui/theme/text.dart';
import 'package:disaster_proof/ui/widgets/iso_scene_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final store = await ProgressStore.open();
  final data = loadData();
  final c = ProviderContainer(overrides: [
    progressStoreProvider.overrideWithValue(store),
    gameDataProvider.overrideWith((ref) async => data),
  ]);
  await c.read(gameDataProvider.future);
  return c;
}

void main() {
  setUp(() {
    AppFonts.useGoogleFonts = false;
    IsoSceneView.animate = false;
    DialogueOverlay.instantText = true;
  });

  testWidgets('หน้า Start มีโลโก้และปุ่มหลักครบ', (tester) async {
    final c = await _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: StartScreen())));
    await tester.pump();
    expect(find.text('DISASTER'), findsOneWidget);
    expect(find.text('PROOF'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('วัสดุ'), findsOneWidget);
    expect(find.text('บ้านของฉัน'), findsOneWidget);
    expect(find.text('ร้านค้า'), findsOneWidget);
  });

  testWidgets('Level Select: ด่าน 1 เปิด ด่าน 2 ล็อก ท้าทาย/Sandbox ล็อก',
      (tester) async {
    final c = await _container();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: LevelSelectScreen())));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(
        find.byWidgetPredicate((w) => w is PixelIcon && w.icon == PxIcon.lock),
        findsWidgets);
  });

  testWidgets('เนื้อเรื่องด่าน 1: บทพูดชี้แท็บ และไปต่อเมื่อผู้เล่นเลือกวัสดุ',
      (tester) async {
    final c = await _container();
    addTearDown(c.dispose);
    final data = c.read(gameDataProvider).requireValue;
    c.read(gameControllerProvider.notifier).start(data.storyLevels.first);
    await tester.binding.setSurfaceSize(const Size(1024, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: BuildScreen())));
    await tester.pump();
    await tester.pump();
    // 2 ประโยคแรกแตะเพื่อไปต่อ
    expect(find.textContaining('มายด์'), findsWidgets);
    await tester.tap(find.textContaining('แตะเพื่อไปต่อ'));
    await tester.pump();
    await tester.tap(find.textContaining('แตะเพื่อไปต่อ'));
    await tester.pump();
    expect(c.read(tutorialFocusProvider), 'tab_foundation');
    // เลือกฐานราก → บทถัดไปชี้แท็บผนัง
    c.read(gameControllerProvider.notifier)
        .selectMaterial(PartSlot.foundation, 'f_earth');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(c.read(tutorialFocusProvider), 'tab_wall');
  });

  test('ความคืบหน้ายังอยู่หลังเปิดแอปใหม่', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await ProgressStore.open();
    final c1 = ProviderContainer(
        overrides: [progressStoreProvider.overrideWithValue(store)]);
    c1.read(progressProvider.notifier).record('s1', 80, 2);
    c1.dispose();
    final store2 = await ProgressStore.open();
    final c2 = ProviderContainer(
        overrides: [progressStoreProvider.overrideWithValue(store2)]);
    addTearDown(c2.dispose);
    final p = c2.read(progressProvider);
    expect(p.starsOf('s1'), 2);
    expect(p.best['s1'], 80);
    expect(p.coins, 130);
  });
}
