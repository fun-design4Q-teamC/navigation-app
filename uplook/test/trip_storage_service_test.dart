import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uplook/core/models/trip_record.dart';
import 'package:uplook/core/services/trip_storage_service.dart';
import 'package:uplook/core/services/trip_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ヘルプ回数で旅スタイルを判定する', () {
    expect(diagnoseTripStyle(0), 'マイペース散策家');
    expect(diagnoseTripStyle(2), 'バランス探検家');
    expect(diagnoseTripStyle(3), '慎重派トラベラー');
  });

  test('初回は函館のダミー履歴を返す', () async {
    const service = TripStorageService();
    final records = await service.loadAll();
    expect(records, hasLength(3));
    expect(records.first.title, '函館元町・ベイエリア');
    expect(records[1].title, '函館山・教会群');
  });

  test('保存した旅記録を再読み込みできる', () async {
    const service = TripStorageService();
    await service.loadAll();
    await service.save(
      TripRecord(
        id: 'trip-saved',
        date: DateTime(2026, 12, 21, 15),
        title: '金森さんぽ',
        duration: const Duration(minutes: 40),
        distanceMeters: 1600,
        helpCount: 0,
        styleLabel: 'マイペース散策家',
        areaName: '末広町',
      ),
    );
    final records = await service.loadAll();
    expect(records.first.id, 'trip-saved');
    expect(records.first.title, '金森さんぽ');
  });

  test('1件削除しても残りの履歴は残る', () async {
    const service = TripStorageService();
    await service.loadAll();
    await service.delete('trip-20260928');
    final records = await service.loadAll();
    expect(records, hasLength(2));
    expect(records.any((record) => record.id == 'trip-20260928'), isFalse);
    expect(records.any((record) => record.id == 'trip-20261014'), isTrue);
  });

  test('すべて削除した履歴はダミーを戻さない', () async {
    const service = TripStorageService();
    await service.loadAll();
    await service.deleteAll();
    final records = await service.loadAll();
    expect(records, isEmpty);
  });
}
