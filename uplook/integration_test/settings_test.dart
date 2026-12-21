import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uplook/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('スプラッシュ後に設定とアプリ情報を開閉できる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await binding.takeScreenshot('splash');
    await tester.pumpAndSettle();

    expect(find.text('場所を検索'), findsOneWidget);
    await binding.takeScreenshot('home-after-splash');

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    expect(find.text('アプリの動作'), findsOneWidget);
    expect(find.text('通知'), findsOneWidget);
    expect(find.text('バイブレーション'), findsOneWidget);
    expect(find.text('uplook v1.0.0'), findsOneWidget);
    await binding.takeScreenshot('settings');

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('アプリの使い方'));
    await tester.pumpAndSettle();
    expect(find.text('目的地を選ぶ'), findsOneWidget);
    expect(find.text('旅の記録を振り返る'), findsOneWidget);
    await binding.takeScreenshot('settings-howto');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('お知らせ'));
    await tester.pumpAndSettle();
    expect(find.text('函館エリアに対応'), findsOneWidget);
    await binding.takeScreenshot('settings-news');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('利用規約'));
    await tester.pumpAndSettle();
    expect(find.textContaining('利用規約の掲載予定箇所'), findsOneWidget);
    await binding.takeScreenshot('settings-terms');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ライセンス'));
    await tester.pumpAndSettle();
    expect(find.text('uplook'), findsWidgets);
    await binding.takeScreenshot('settings-licenses');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('アプリ情報'), findsOneWidget);
  });
}
