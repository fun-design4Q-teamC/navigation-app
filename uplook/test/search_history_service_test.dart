import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uplook/core/models/search_history_entry.dart';
import 'package:uplook/core/services/search_history_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('検索履歴は新しい順で最大10件まで残す', () async {
    const service = SearchHistoryService();
    for (var i = 0; i < 12; i++) {
      await service.add(
        SearchHistoryEntry(
          placeId: 'place-$i',
          name: '地点$i',
          address: '函館',
        ),
      );
    }
    final history = await service.load();
    expect(history, hasLength(10));
    expect(history.first.placeId, 'place-11');
    expect(history.last.placeId, 'place-2');
  });

  test('同じ地点は先頭へ移し、個別削除と全消去ができる', () async {
    const service = SearchHistoryService();
    await service.add(
      const SearchHistoryEntry(placeId: 'a', name: 'A', address: '函館'),
    );
    await service.add(
      const SearchHistoryEntry(placeId: 'b', name: 'B', address: '函館'),
    );
    await service.add(
      const SearchHistoryEntry(placeId: 'a', name: 'A', address: '函館'),
    );
    var history = await service.load();
    expect(history.map((item) => item.placeId), ['a', 'b']);

    history = await service.remove('a');
    expect(history.map((item) => item.placeId), ['b']);

    history = await service.clear();
    expect(history, isEmpty);
  });
}
