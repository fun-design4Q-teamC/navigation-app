import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:uplook/main.dart';

void main() {
  testWidgets('下部タブで履歴・地図・設定が切り替わる', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: UplookApp()));
    await tester.pumpAndSettle();

    expect(find.text('函館の地図'), findsOneWidget);
    expect(find.text('この景色を目指す'), findsOneWidget);
    expect(find.text('金森赤レンガ倉庫'), findsOneWidget);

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
    expect(find.text('この景色を目指す'), findsOneWidget);
  });
}
