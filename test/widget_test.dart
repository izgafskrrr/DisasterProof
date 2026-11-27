import 'package:disaster_proof/ui/screens/start_screen.dart';
import 'package:disaster_proof/ui/theme/text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() => AppFonts.useGoogleFonts = false);

  testWidgets('หน้า Start มีโลโก้และปุ่มหลักครบ', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StartScreen()));
    expect(find.text('DISASTER'), findsOneWidget);
    expect(find.text('PROOF'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('วัสดุ'), findsOneWidget);
    expect(find.text('บ้านของฉัน'), findsOneWidget);
    expect(find.text('ร้านค้า'), findsOneWidget);
  });
}
