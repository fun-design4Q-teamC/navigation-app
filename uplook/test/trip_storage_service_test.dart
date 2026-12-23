import 'dart:convert';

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

  test('初回は函館駅から赤レンガ倉庫へのダミー履歴を返す', () async {
    const service = TripStorageService();
    final records = await service.loadAll();
    expect(records, hasLength(1));
    expect(records.first.id, 'trip-20261222');
    expect(records.first.title, '赤レンガ倉庫');
    expect(records.first.startedAt, DateTime(2026, 12, 22, 15, 30));
    expect(records.first.endedAt, DateTime(2026, 12, 22, 16));
    expect(records.first.duration, const Duration(minutes: 30));
    expect(records.first.visits, hasLength(11));
    expect(
      records.first.visits.every(
        (visit) => visit.photoBytes != null && visit.photoBytes!.isNotEmpty,
      ),
      isTrue,
    );
    expect(records.first.visits.last.passedAt, DateTime(2026, 12, 22, 16));
  });

  test('保存済みの過去のダミー3件を新しい記録に置き換える', () async {
    SharedPreferences.setMockInitialValues({
      'trip_records_v1': jsonEncode([
        for (final id in ['trip-20261014', 'trip-20260928', 'trip-20260815'])
          {
            'id': id,
            'date': '2026-10-14T12:25:00.000',
            'title': '以前の記録',
            'durationMinutes': 75,
            'distanceMeters': 2800,
            'helpCount': 0,
            'styleLabel': 'マイペース散策家',
            'visits': <Object>[],
          },
        {
          'id': 'trip-user',
          'date': '2026-12-21T15:00:00.000',
          'title': '自分の記録',
          'durationMinutes': 40,
          'distanceMeters': 1600,
          'helpCount': 0,
          'styleLabel': 'マイペース散策家',
          'visits': <Object>[],
        },
      ]),
    });
    const service = TripStorageService();
    final records = await service.loadAll();
    expect(records.any((record) => record.id == 'trip-20261014'), isFalse);
    expect(records.any((record) => record.id == 'trip-20260928'), isFalse);
    expect(records.any((record) => record.id == 'trip-20260815'), isFalse);
    expect(records.any((record) => record.id == 'trip-user'), isTrue);
    expect(records.any((record) => record.id == 'trip-20261222'), isTrue);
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
    await service.save(
      TripRecord(
        id: 'trip-saved',
        date: DateTime(2026, 12, 21, 15),
        title: '金森さんぽ',
        duration: const Duration(minutes: 40),
        distanceMeters: 1600,
        helpCount: 0,
        styleLabel: 'マイペース散策家',
      ),
    );
    await service.delete('trip-saved');
    final records = await service.loadAll();
    expect(records, hasLength(1));
    expect(records.any((record) => record.id == 'trip-saved'), isFalse);
    expect(records.any((record) => record.id == 'trip-20261222'), isTrue);
  });

  test('削除したダミー記録は再読み込みで戻らない', () async {
    const service = TripStorageService();
    await service.loadAll();
    await service.delete('trip-20261222');
    final records = await service.loadAll();
    expect(records, isEmpty);
  });

  test('すべて削除した履歴はダミーを戻さない', () async {
    const service = TripStorageService();
    await service.loadAll();
    await service.deleteAll();
    final records = await service.loadAll();
    expect(records, isEmpty);
  });
}
