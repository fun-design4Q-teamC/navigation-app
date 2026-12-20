import 'package:flutter_test/flutter_test.dart';
import 'package:uplook/core/models/checkpoint.dart';
import 'package:uplook/core/models/geo_point.dart';
import 'package:uplook/core/services/location_service.dart';

void main() {
  const service = LocationService();

  test('ハバーサインで函館の近距離を計算できる', () {
    final meters = LocationService.distanceMeters(
      const GeoPoint(41.7660, 140.7100),
      const GeoPoint(41.7656, 140.7184),
    );
    expect(meters, greaterThan(600));
    expect(meters, lessThan(900));
  });

  test('方角ラベルと距離表示を組み立てる', () {
    expect(LocationService.directionLabel(0), '北');
    expect(LocationService.directionLabel(247.5), '西南西');
    expect(LocationService.formatDistance(120.4), '120m');
    expect(LocationService.formatDistance(1280), '1.3km');
  });

  test('コンパスがあるときは矢印を相対角で回す', () {
    const target = Checkpoint(
      id: 'east',
      name: '東の地点',
      area: '元町',
      latitude: 41.7660,
      longitude: 140.7200,
      targetViewLabel: '目標景色: 東',
      order: 1,
    );
    final guidance = service.guidanceTo(
      from: const LocationFix(latitude: 41.7660, longitude: 140.7100),
      target: target,
      compassHeading: 0,
    );
    expect(guidance.directionLabel, '東');
    expect(guidance.compassAvailable, isTrue);
    expect(guidance.arrowTurns, closeTo(0.25, 0.05));
  });

  test('コンパスが無いときは静止アイコン向けに 0 回転へ落とす', () {
    const target = Checkpoint(
      id: 'east',
      name: '東の地点',
      area: '元町',
      latitude: 41.7660,
      longitude: 140.7200,
      targetViewLabel: '目標景色: 東',
      order: 1,
    );
    final guidance = service.guidanceTo(
      from: const LocationFix(latitude: 41.7660, longitude: 140.7100),
      target: target,
    );
    expect(guidance.compassAvailable, isFalse);
    expect(guidance.arrowTurns, 0);
    expect(guidance.summary, contains('東'));
  });
}
