import 'checkpoint.dart';
import 'route_plan.dart';
import 'trip_record.dart';

/// Phase 0 用の函館ダミーデータ。API には接続しない。
abstract final class MockData {
  static const featuredCheckpoint = Checkpoint(
    id: 'kanemori',
    name: '金森赤レンガ倉庫',
    area: '末広町',
    latitude: 41.7656,
    longitude: 140.7184,
    targetViewLabel: '目標景色: 金森赤レンガ倉庫周辺',
    order: 1,
  );

  static const hakodateBayRoute = RoutePlan(
    id: 'hakodate-bay',
    title: '函館元町・ベイエリア',
    estimatedDistanceMeters: 2800,
    estimatedDuration: Duration(minutes: 75),
    checkpoints: [
      Checkpoint(
        id: 'motomachi',
        name: '元町公園',
        area: '元町',
        latitude: 41.7660,
        longitude: 140.7100,
        targetViewLabel: '目標景色: 元町の坂道',
        order: 1,
      ),
      Checkpoint(
        id: 'orthodox',
        name: '函館ハリストス正教会',
        area: '元町',
        latitude: 41.7628,
        longitude: 140.7122,
        targetViewLabel: '目標景色: 教会の白い壁',
        order: 2,
      ),
      featuredCheckpoint,
    ],
  );

  static final tripRecords = <TripRecord>[
    TripRecord(
      id: 'trip-20261014',
      date: DateTime(2026, 10, 14),
      title: '函館元町・ベイエリア',
      duration: const Duration(minutes: 75),
      distanceMeters: 2800,
      helpCount: 0,
      styleLabel: 'マイペース散策家',
    ),
    TripRecord(
      id: 'trip-20260928',
      date: DateTime(2026, 9, 28),
      title: '函館山・教会群',
      duration: const Duration(minutes: 110),
      distanceMeters: 4200,
      helpCount: 1,
      styleLabel: '景色優先さんぽ',
    ),
    TripRecord(
      id: 'trip-20260815',
      date: DateTime(2026, 8, 15),
      title: '五稜郭・散策',
      duration: const Duration(minutes: 90),
      distanceMeters: 3500,
      helpCount: 0,
      styleLabel: '公園まわり',
    ),
  ];
}
