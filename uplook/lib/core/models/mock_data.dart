import 'checkpoint.dart';
import 'favorite_photo.dart';
import 'route_place.dart';
import 'route_plan.dart';
import 'spot.dart';
import 'trip_record.dart';

/// 函館のダミーデータ。Places API にはまだ接続しない。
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

  /// 現在地が取れないときの函館ダミー出発地。
  static const hakodateStation = RoutePlace(
    id: 'hakodate-station',
    name: '函館駅',
    area: '若松町',
    latitude: 41.7736,
    longitude: 140.7264,
  );

  static const motomachiParkOrigin = RoutePlace(
    id: 'motomachi-origin',
    name: '元町公園',
    area: '元町',
    latitude: 41.7660,
    longitude: 140.7100,
  );

  static const extraWaypointCandidates = <RoutePlace>[
    RoutePlace(
      id: 'suehiro',
      name: '末広町',
      area: '末広町',
      latitude: 41.7674,
      longitude: 140.7152,
    ),
    RoutePlace(
      id: 'toyokawa',
      name: '豊川町',
      area: '豊川町',
      latitude: 41.7688,
      longitude: 140.7180,
    ),
  ];

  static RoutePlace placeFromSpot(Spot spot) {
    return RoutePlace(
      id: spot.id,
      name: spot.name,
      area: spot.area,
      latitude: spot.latitude,
      longitude: spot.longitude,
    );
  }

  static RoutePlace placeFromPhoto(FavoritePhoto photo) {
    return RoutePlace(
      id: photo.id,
      name: photo.title,
      area: photo.address,
      latitude: photo.latitude,
      longitude: photo.longitude,
    );
  }

  static List<RoutePlace> get waypointCandidates {
    return [
      for (final spot in spots) placeFromSpot(spot),
      ...extraWaypointCandidates,
    ];
  }

  static const spots = <Spot>[
    Spot(
      id: 'kanemori',
      name: '金森赤レンガ倉庫',
      area: '末広町',
      address: '北海道函館市末広町14-12',
      latitude: 41.7667,
      longitude: 140.7168,
      category: 'ショップ・観光スポット',
      openingHours: '9:30–19:00',
      phoneNumber: '0138-27-0001',
      walkMinutes: 22,
    ),
    Spot(
      id: 'hachimanzaka',
      name: '八幡坂',
      area: '元町',
      address: '北海道函館市元町',
      latitude: 41.7636,
      longitude: 140.7133,
      category: '坂・撮影スポット',
      openingHours: '終日見学可',
      phoneNumber: '0138-21-0002',
      walkMinutes: 18,
    ),
    Spot(
      id: 'goryokaku',
      name: '五稜郭',
      area: '五稜郭',
      address: '北海道函館市五稜郭町44',
      latitude: 41.7969,
      longitude: 140.7567,
      category: '公園・史跡',
      openingHours: '5:00–19:00',
      phoneNumber: '0138-51-0003',
      walkMinutes: 75,
    ),
    Spot(
      id: 'orthodox',
      name: '函館ハリストス正教会',
      area: '元町',
      address: '北海道函館市元町3-13',
      latitude: 41.7628,
      longitude: 140.7122,
      category: '教会・観光スポット',
      openingHours: '10:00–17:00',
      phoneNumber: '0138-23-0004',
      walkMinutes: 16,
    ),
    Spot(
      id: 'motomachi',
      name: '元町公園',
      area: '元町',
      address: '北海道函館市元町',
      latitude: 41.7660,
      longitude: 140.7100,
      category: '公園・撮影スポット',
      openingHours: '終日見学可',
      phoneNumber: '0138-21-0005',
      walkMinutes: 14,
    ),
  ];

  static final favoritePhotos = <FavoritePhoto>[
    FavoritePhoto(
      id: 'fav-suehiro',
      title: '末広町・街角',
      address: '北海道函館市 末広町',
      latitude: 41.7674,
      longitude: 140.7152,
      capturedAt: DateTime(2026, 10, 14, 11, 35),
      distanceMeters: 1100,
      spotId: 'kanemori',
    ),
    FavoritePhoto(
      id: 'fav-kanemori',
      title: '金森赤レンガ倉庫',
      address: '北海道函館市末広町14-12',
      latitude: 41.7667,
      longitude: 140.7168,
      capturedAt: DateTime(2026, 10, 14, 12, 25),
      distanceMeters: 280,
      spotId: 'kanemori',
    ),
  ];
}
