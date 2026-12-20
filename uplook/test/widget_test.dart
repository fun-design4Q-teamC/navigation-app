import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:uplook/main.dart';

void main() {
  testWidgets('下部タブで履歴・地図・設定が切り替わる', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    expect(find.text('場所を検索'), findsOneWidget);
    expect(find.text('お気に入り写真'), findsOneWidget);
    expect(find.text('金森赤レンガ倉庫'), findsWidgets);

    await tester.tap(find.text('履歴'));
    await tester.pumpAndSettle();
    expect(find.text('旅の履歴'), findsOneWidget);
    expect(find.text('函館山・教会群'), findsOneWidget);

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();
    expect(find.text('アプリの動作'), findsOneWidget);
    expect(find.text('利用規約'), findsOneWidget);

    await tester.tap(find.text('地図'));
    await tester.pumpAndSettle();
    expect(find.text('場所を検索'), findsOneWidget);
  });

  testWidgets('検索・スポット詳細・電話確認・ここへ行くが動く', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('場所を検索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '八幡坂');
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
    expect(find.text('案内を開始'), findsOneWidget);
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

    await tester.tap(find.text('ここへ行く'));
    await tester.pumpAndSettle();
    expect(find.text('案内を開始'), findsOneWidget);
  });
}
