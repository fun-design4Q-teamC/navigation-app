import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uplook/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('検索から経路表示・経由地追加・案内開始まで進める', (tester) async {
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
    await tester.enterText(find.byType(TextField), '八幡坂');
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.text('八幡坂').last);
    await tester.pumpAndSettle(const Duration(seconds: 8));
    expect(find.text('八幡坂'), findsWidgets);
    expect(find.text('経由地を追加'), findsOneWidget);
    expect(find.text('経由地を外す'), findsNothing);
    await binding.takeScreenshot('waypoint-added');

    await tester.tap(find.text('案内スタート'));
    await tester.pump();
    expect(find.text('次のチェックポイントへ向かいます'), findsOneWidget);
    expect(find.text('3秒'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await binding.takeScreenshot('guidance-intro');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('ルート案内'), findsOneWidget);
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

    await tester.tap(find.text('詳細'));
    await tester.pumpAndSettle();
    expect(find.text('案内の詳細'), findsOneWidget);
    expect(find.text('1回'), findsOneWidget);
    await binding.takeScreenshot('navigation-tools');
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('カメラ起動'));
    await tester.pumpAndSettle();
    expect(find.text('チェックポイントの照合'), findsOneWidget);
    expect(find.text('重ねる'), findsOneWidget);
    expect(find.text('スキップ'), findsOneWidget);
    expect(find.text('撮影'), findsOneWidget);
    expect(find.textContaining('ダミー'), findsNothing);
    await binding.takeScreenshot('camera');

    final overlayButton = find.byKey(const Key('hold-overlay'));
    final gesture = await tester.startGesture(tester.getCenter(overlayButton));
    await tester.pump();
    expect(find.byKey(const Key('target-overlay')), findsOneWidget);
    await binding.takeScreenshot('camera-overlay');
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const Key('target-overlay')), findsNothing);

    await tester.tap(find.byKey(const Key('camera-shutter')));
    await tester.pump();
    var settled = false;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
      if (find.textContaining('通過').evaluate().isNotEmpty ||
          find.text('惜しい、もう一度撮影').evaluate().isNotEmpty) {
        settled = true;
        break;
      }
    }
    await binding.takeScreenshot('camera-after-shutter');
    expect(settled, isTrue);
    expect(find.textContaining('段階クリア'), findsNothing);
    await binding.takeScreenshot('camera-success');

    if (find.text('次へ').evaluate().isNotEmpty) {
      await tester.tap(find.text('次へ'));
      await tester.pump();
      expect(find.text('通過マップ'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await binding.takeScreenshot('pass-map-overview');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('ルート案内'), findsOneWidget);
      await binding.takeScreenshot('after-pass-map');
    }
  });
}
