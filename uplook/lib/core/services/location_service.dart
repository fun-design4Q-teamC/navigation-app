import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';

import '../models/checkpoint.dart';
import '../models/geo_point.dart';

/// 現在地とコンパスのスナップショット。
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    this.heading,
    this.fromDevice = false,
  });

  final double latitude;
  final double longitude;
  final double? heading;
  final bool fromDevice;
}

/// ターゲットまでの案内値。
class TargetGuidance {
  const TargetGuidance({
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.directionLabel,
    required this.distanceLabel,
    required this.arrowTurns,
    required this.compassAvailable,
  });

  final double distanceMeters;
  final double bearingDegrees;
  final String directionLabel;
  final String distanceLabel;
  final double arrowTurns;
  final bool compassAvailable;

  String get summary => '$directionLabel $distanceLabel';
}

/// GPS と電子コンパス。取れない環境ではダミー値へ落とす。
class LocationService {
  const LocationService();

  static const dummyHakodate = GeoPoint(41.7660, 140.7100);

  Future<bool> ensurePermission() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return false;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } on Object {
      return false;
    }
  }

  Future<bool> ensureBackgroundPermission() async {
    final allowed = await ensurePermission();
    if (!allowed) {
      return false;
    }
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.whileInUse) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } on Object {
      return allowed;
    }
  }

  LocationSettings locationSettings({bool background = false}) {
    if (background) {
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 3,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 3,
    );
  }

  Stream<LocationFix> watchFixes({
    GeoPoint fallback = dummyHakodate,
    bool background = false,
  }) async* {
    yield LocationFix(
      latitude: fallback.latitude,
      longitude: fallback.longitude,
    );

    final allowed = background
        ? await ensureBackgroundPermission()
        : await ensurePermission();
    if (!allowed) {
      return;
    }

    try {
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 4),
        ),
      );
      yield LocationFix(
        latitude: current.latitude,
        longitude: current.longitude,
        heading: _validHeading(current.heading),
        fromDevice: true,
      );
    } on Object {
      // 初回取得に失敗しても、以降のストリームとダミー値で案内を続ける。
    }

    try {
      final positions = Geolocator.getPositionStream(
        locationSettings: locationSettings(background: background),
      );
      await for (final position in positions) {
        yield LocationFix(
          latitude: position.latitude,
          longitude: position.longitude,
          heading: _validHeading(position.heading),
          fromDevice: true,
        );
      }
    } on Object {
      // シミュレータや権限拒否でもクラッシュさせない。
    }
  }

  Stream<double?> watchHeading() {
    try {
      final events = FlutterCompass.events;
      if (events == null) {
        return Stream<double?>.value(null);
      }
      return events
          .map((event) => _validHeading(event.heading))
          .handleError((_) {});
    } on Object {
      return Stream<double?>.value(null);
    }
  }

  TargetGuidance guidanceTo({
    required LocationFix from,
    required Checkpoint target,
    double? compassHeading,
  }) {
    final origin = GeoPoint(from.latitude, from.longitude);
    final destination = GeoPoint(target.latitude, target.longitude);
    final distance = distanceMeters(origin, destination);
    final bearing = bearingDegrees(origin, destination);
    final heading = compassHeading ?? from.heading;
    final relative = heading == null ? 0.0 : (bearing - heading + 360) % 360;
    return TargetGuidance(
      distanceMeters: distance,
      bearingDegrees: bearing,
      directionLabel: directionLabel(bearing),
      distanceLabel: formatDistance(distance),
      arrowTurns: relative / 360,
      compassAvailable: heading != null,
    );
  }

  /// ハバーサイン公式で2点間の距離（メートル）を求める。
  static double distanceMeters(GeoPoint from, GeoPoint to) {
    const earthRadius = 6371000.0;
    final dLat = _rad(to.latitude - from.latitude);
    final dLon = _rad(to.longitude - from.longitude);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(from.latitude)) *
            math.cos(_rad(to.latitude)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 2 * earthRadius * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double bearingDegrees(GeoPoint from, GeoPoint to) {
    final lat1 = _rad(from.latitude);
    final lat2 = _rad(to.latitude);
    final dLon = _rad(to.longitude - from.longitude);
    final y = math.sin(dLon) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  static String directionLabel(double bearing) {
    const labels = [
      '北',
      '北北東',
      '北東',
      '東北東',
      '東',
      '東南東',
      '南東',
      '南南東',
      '南',
      '南南西',
      '南西',
      '西南西',
      '西',
      '西北西',
      '北西',
      '北北西',
    ];
    final index = ((bearing + 11.25) % 360 / 22.5).floor();
    return labels[index];
  }

  static String formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)}km';
    }
    return '${meters.round()}m';
  }

  static double? _validHeading(double? heading) {
    if (heading == null || heading < 0) {
      return null;
    }
    return heading % 360;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
}
