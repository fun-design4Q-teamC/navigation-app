import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uplook/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('検索履歴と予測変換からスポット詳細へ進める', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    expect(find.text('場所を検索'), findsOneWidget);
    expect(find.byIcon(Icons.mic_none), findsNothing);
    expect(find.text('八幡坂'), findsNothing);

    await tester.tap(find.text('場所を検索'));
    await tester.pumpAndSettle();
    expect(find.text('最近の検索履歴はありません'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '八幡坂');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('八幡坂'), findsWidgets);

    await tester.tap(find.text('八幡坂').last);
    await tester.pumpAndSettle();
    expect(find.text('ここへ行く'), findsOneWidget);
    expect(find.text('電話'), findsNothing);

    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle();
    expect(find.text('徒歩ルート'), findsOneWidget);
  });
}
