import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uplook/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('検索から経路表示・経由地追加・カウントダウンまで進める', (tester) async {
    await dotenv.load(fileName: '.env', isOptional: true);
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('場所を検索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '金森赤レンガ倉庫');
    await tester.pumpAndSettle();
    await tester.tap(find.text('金森赤レンガ倉庫').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle(const Duration(seconds: 8));

    expect(find.text('徒歩ルート'), findsOneWidget);
    expect(find.text('案内スタート'), findsOneWidget);
    expect(find.textContaining('km'), findsWidgets);
    await binding.takeScreenshot('route-setup');

    await tester.tap(find.text('経由地を追加'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('waypoint-picker');
    await tester.tap(find.text('八幡坂'));
    await tester.pumpAndSettle(const Duration(seconds: 8));
    expect(find.text('八幡坂'), findsWidgets);
    expect(find.text('経由地を追加'), findsOneWidget);
    expect(find.text('経由地を外す'), findsNothing);
    await binding.takeScreenshot('waypoint-added');

    await tester.tap(find.text('案内スタート'));
    await tester.pump();
    expect(find.text('3秒'), findsOneWidget);
    await binding.takeScreenshot('countdown-3');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2秒'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1秒'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('GO！'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('探索フェーズ'), findsOneWidget);
    expect(find.text('カメラ起動'), findsOneWidget);
    expect(find.text('迷った？'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await binding.takeScreenshot('navigation');

    await tester.tap(find.text('迷った？'));
    await tester.pumpAndSettle();
    expect(find.text('迷ったときのヒント'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await binding.takeScreenshot('navigation-help');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await binding.takeScreenshot('navigation-photo');

    await tester.tap(find.text('ツール'));
    await tester.pumpAndSettle();
    expect(find.text('案内ツール'), findsOneWidget);
    expect(find.text('1回'), findsOneWidget);
    await binding.takeScreenshot('navigation-tools');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('カメラ起動'));
    await tester.pumpAndSettle();
    expect(find.text('撮影'), findsOneWidget);
  });
}
