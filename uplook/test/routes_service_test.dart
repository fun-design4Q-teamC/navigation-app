import 'package:flutter_test/flutter_test.dart';
import 'package:uplook/core/models/geo_point.dart';
import 'package:uplook/core/models/mock_data.dart';
import 'package:uplook/core/services/routes_service.dart';

void main() {
  const service = RoutesService();

  test('モック徒歩ルートは距離と所要時間を返す', () {
    final origin = MockData.motomachiParkOrigin;
    final destination = MockData.placeFromSpot(MockData.spots.first);
    final result = service.mockWalkingRoute(
      origin: origin,
      destination: destination,
      waypoints: const [],
    );

    expect(result.usedFallback, isTrue);
    expect(result.polyline.length, greaterThan(2));
    expect(result.distanceMeters, greaterThan(0));
    expect(result.duration.inMinutes, greaterThan(0));
  });

  test('チェックポイントに次地点への heading が付く', () {
    final origin = MockData.motomachiParkOrigin;
    final destination = MockData.placeFromSpot(MockData.spots.first);
    final result = service.mockWalkingRoute(
      origin: origin,
      destination: destination,
      waypoints: [MockData.extraWaypointCandidates.last],
    );
    final checkpoints = service.extractCheckpoints(
      polyline: result.polyline,
      destination: destination,
    );

    expect(checkpoints, isNotEmpty);
    expect(checkpoints.first.heading, inInclusiveRange(0, 360));
    expect(checkpoints.last.name, destination.name);
  });

  test('北向きの heading は 0 度付近になる', () {
    final heading = RoutesService.headingDegrees(
      const GeoPoint(41.76, 140.71),
      const GeoPoint(41.77, 140.71),
    );
    expect(heading, lessThan(5));
  });
}
