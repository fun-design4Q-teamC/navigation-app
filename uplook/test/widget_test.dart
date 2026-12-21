import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:uplook/core/theme/app_theme.dart';
import 'package:uplook/features/goal/goal_screen.dart';
import 'package:uplook/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('下部タブで履歴・地図・設定が切り替わる', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    expect(find.text('場所を検索'), findsOneWidget);
    expect(find.text('お気に入り写真'), findsOneWidget);
    expect(find.text('金森赤レンガ倉庫'), findsWidgets);

    await tester.tap(find.text('履歴'));
    await tester.pumpAndSettle();
    expect(find.text('旅の履歴'), findsOneWidget);
    expect(find.text('履歴を検索'), findsOneWidget);
    expect(find.text('新しい順'), findsOneWidget);
    expect(find.text('函館山・教会群'), findsOneWidget);
    expect(find.text('記録を削除'), findsNothing);

    await tester.enterText(find.byType(TextField), '五稜郭');
    await tester.pumpAndSettle();
    expect(find.text('五稜郭・散策'), findsOneWidget);
    expect(find.text('函館山・教会群'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('新しい順'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('古い順'));
    await tester.pumpAndSettle();
    expect(find.text('古い順'), findsOneWidget);

    await tester.ensureVisible(find.text('函館山・教会群'));
    await tester.tap(find.text('函館山・教会群'));
    await tester.pumpAndSettle();
    expect(find.text('ルート記録'), findsOneWidget);
    expect(find.text('GOAL! 目的地に到着'), findsOneWidget);
    expect(find.text('元町公園'), findsWidgets);
    expect(find.text('旅スタイル診断'), findsNothing);
    expect(find.textContaining('バランス探検家'), findsNothing);
    expect(find.text('撮影時間'), findsOneWidget);
    await tester.tap(find.text('撮影時間'));
    await tester.pumpAndSettle();
    expect(find.text('スタート'), findsNothing);
    await tester.tap(find.text('撮影時間'));
    await tester.pumpAndSettle();
    expect(find.text('スタート'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('記録を削除'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('記録を削除'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('函館山ロープウェイ'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -220));
    await tester.pumpAndSettle();
    await tester.tap(find.text('函館山ロープウェイ').first);
    await tester.pumpAndSettle();
    expect(find.text('お気に入り'), findsOneWidget);
    expect(find.text('デバイスに保存'), findsOneWidget);
    expect(find.byTooltip('タイトルを編集'), findsOneWidget);
    expect(find.text('2026年09月28日'), findsWidgets);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    expect(find.text('アプリの動作'), findsOneWidget);
    expect(find.text('利用規約'), findsOneWidget);
    expect(find.text('uplook v1.0.0'), findsOneWidget);

    await tester.tap(find.text('アプリの使い方'));
    await tester.pumpAndSettle();
    expect(find.text('目的地を選ぶ'), findsOneWidget);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('お知らせ'));
    await tester.pumpAndSettle();
    expect(find.text('函館エリアに対応'), findsOneWidget);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('利用規約'));
    await tester.pumpAndSettle();
    expect(find.textContaining('利用規約の掲載予定箇所'), findsOneWidget);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('地図'));
    await tester.pumpAndSettle();
    expect(find.text('場所を検索'), findsOneWidget);
  });

  testWidgets('旅の記録を1件ずつ削除できる', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('履歴'));
    await tester.pumpAndSettle();
    expect(find.text('函館山・教会群'), findsOneWidget);
    expect(find.text('函館元町・ベイエリア'), findsOneWidget);
    expect(find.text('記録を削除'), findsNothing);

    await tester.tap(find.text('函館山・教会群'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('記録を削除'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('記録を削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('記録を削除'));
    await tester.pumpAndSettle();
    expect(find.text('この旅の記録を削除しますか？削除した記録は元に戻せません。'), findsOneWidget);
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();
    expect(find.text('旅の記録を削除しました'), findsOneWidget);
    expect(find.text('旅の履歴'), findsOneWidget);
    expect(find.text('函館山・教会群'), findsNothing);
    expect(find.text('函館元町・ベイエリア'), findsOneWidget);
    expect(find.text('五稜郭・散策'), findsOneWidget);
  });

  testWidgets('検索・スポット詳細・電話確認・ここへ行くが動く', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('場所を検索'));
    await tester.pumpAndSettle();
    expect(find.text('最近の検索履歴はありません'), findsOneWidget);
    expect(find.byIcon(Icons.mic_none), findsNothing);
    await tester.enterText(find.byType(TextField), '八幡坂');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('八幡坂'), findsWidgets);

    await tester.tap(find.text('八幡坂').last);
    await tester.pumpAndSettle();
    expect(find.text('ここへ行く'), findsOneWidget);
    expect(find.text('電話'), findsOneWidget);

    await tester.tap(find.text('電話'));
    await tester.pumpAndSettle();
    expect(find.text('お店への電話'), findsOneWidget);
    expect(find.text('キャンセル'), findsOneWidget);
    expect(find.text('発信する'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle();
    expect(find.text('徒歩ルート'), findsOneWidget);
    expect(find.text('案内スタート'), findsOneWidget);
    expect(find.text('八幡坂'), findsWidgets);
  });

  testWidgets('お気に入り写真を開いて経路画面へ進める', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('お気に入り写真'));
    await tester.pumpAndSettle();
    expect(find.text('末広町・街角'), findsWidgets);

    await tester.tap(find.text('末広町・街角').first);
    await tester.pumpAndSettle();
    expect(find.text('撮影地点を地図で表示'), findsOneWidget);
    expect(find.text('お気に入りに登録済み'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byTooltip('お気に入りを解除'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('お気に入りを解除しました'), findsOneWidget);
    expect(find.text('お気に入りから外れています'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsWidgets);
    expect(find.byTooltip('お気に入りに登録'), findsOneWidget);

    await tester.tap(find.byTooltip('お気に入りに登録'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('お気に入りに登録しました'), findsOneWidget);
    expect(find.text('お気に入りに登録済み'), findsOneWidget);

    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle();
    expect(find.text('徒歩ルート'), findsOneWidget);
    expect(find.text('案内スタート'), findsOneWidget);
  });

  testWidgets('経由地の追加と案内スタートのカウントダウンが動く', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('場所を検索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '金森赤レンガ倉庫');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('金森赤レンガ倉庫').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle();

    expect(find.text('徒歩ルート'), findsOneWidget);
    expect(find.textContaining('km'), findsWidgets);
    expect(find.textContaining('チェックポイント'), findsOneWidget);

    await tester.tap(find.text('経由地を追加'));
    await tester.pumpAndSettle();
    expect(find.text('経由地候補'), findsOneWidget);
    await tester.tap(find.text('八幡坂'));
    await tester.pumpAndSettle();
    expect(find.text('八幡坂'), findsWidgets);
    expect(find.text('経由地を追加'), findsOneWidget);
    expect(find.text('経由地を外す'), findsNothing);

    await tester.tap(find.text('案内スタート'));
    await tester.pump();
    expect(find.text('案内に切り替わります'), findsOneWidget);
    expect(find.text('3秒'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2秒'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1秒'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('GO！'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('次の地点を上に表示'), findsNothing);
    expect(find.text('ルート案内の開始マップ'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('ルート案内'), findsOneWidget);
    expect(find.text('次のチェックポイントを目指そう'), findsOneWidget);
    expect(find.textContaining('CP 1 /'), findsOneWidget);
    expect(find.textContaining('進行方向の景色'), findsNothing);
    expect(find.text('この景色が見える方向へ進んでください'), findsOneWidget);
    expect(find.text('カメラ起動'), findsOneWidget);
    expect(find.text('迷った？'), findsOneWidget);
    expect(find.text('詳細'), findsOneWidget);
    expect(find.byKey(const Key('change-viewpoint')), findsOneWidget);

    await tester.tap(find.text('迷った？'));
    await tester.pumpAndSettle();
    expect(find.text('迷ったときのヒント'), findsOneWidget);
    expect(find.text('正解ルートの地図'), findsOneWidget);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('詳細'));
    await tester.pumpAndSettle();
    expect(find.text('案内の詳細'), findsOneWidget);
    expect(find.text('1回'), findsOneWidget);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('カメラ起動'));
    await tester.pumpAndSettle();
    expect(find.text('チェックポイントの照合'), findsOneWidget);
    expect(find.text('重ねる'), findsOneWidget);
    expect(find.text('スキップ'), findsOneWidget);
    expect(find.text('カメラプレビュー（ダミー）'), findsOneWidget);
    expect(find.byTooltip('戻る'), findsOneWidget);

    final overlayButton = find.byKey(const Key('hold-overlay'));
    final gesture = await tester.startGesture(tester.getCenter(overlayButton));
    await tester.pump();
    expect(find.byKey(const Key('target-overlay')), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const Key('target-overlay')), findsNothing);

    await tester.tap(find.byKey(const Key('camera-skip')));
    await tester.pumpAndSettle();
    expect(find.text('このチェックポイントをスキップしますか？'), findsOneWidget);
    expect(find.textContaining('画像は保存されません'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.text('チェックポイントの照合'), findsOneWidget);
  });

  testWidgets('ゴール画面に所要時間と保存ボタンが出る', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const GoalScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('旅の記録'), findsOneWidget);
    expect(find.text('GOAL! 目的地に到着'), findsOneWidget);
    expect(find.text('函館元町・ベイエリア'), findsWidgets);
    expect(find.text('時間'), findsOneWidget);
    expect(find.text('距離'), findsOneWidget);
    expect(find.text('ヘルプ'), findsOneWidget);
    expect(find.text('通過ルートの地図'), findsOneWidget);
    expect(find.text('スタート'), findsOneWidget);
    expect(find.text('旅スタイル診断'), findsNothing);
    expect(find.textContaining('マイペース散策家'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('記録を保存して履歴へ'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('記録を保存して履歴へ'), findsOneWidget);
    expect(find.text('ホームへ戻る'), findsNothing);
  });
}
