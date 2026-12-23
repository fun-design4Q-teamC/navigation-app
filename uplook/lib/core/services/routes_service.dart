import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../config/env_config.dart';
import '../models/checkpoint.dart';
import '../models/geo_point.dart';
import '../models/route_place.dart';
import '../models/route_plan.dart';
import 'place_address_service.dart';

/// 徒歩ルートの計算結果。
class WalkingRouteResult {
  const WalkingRouteResult({
    required this.polyline,
    required this.distanceMeters,
    required this.duration,
    required this.stepHints,
    required this.usedFallback,
  });

  final List<GeoPoint> polyline;
  final int distanceMeters;
  final Duration duration;
  final List<String> stepHints;
  final bool usedFallback;
}

/// Routes API（徒歩）と、失敗時のモック経路。
class RoutesService {
  const RoutesService();

  static const _walkMetersPerMinute = 80.0;
  static const _checkpointIntervalMeters = 150.0;
  static const _turnThresholdDegrees = 35.0;

  Future<RoutePlan> buildPlan({
    required RoutePlace origin,
    required RoutePlace destination,
    required List<RoutePlace> waypoints,
  }) async {
    final result = await computeWalkingRoute(
      origin: origin,
      destination: destination,
      waypoints: waypoints,
    );
    final checkpoints = await _withAddresses(
      extractCheckpoints(
        polyline: result.polyline,
        destination: destination,
      ),
      destination: destination,
    );
    return RoutePlan(
      id: 'route-${destination.id}',
      title: destination.name,
      origin: origin,
      destination: destination,
      waypoints: waypoints,
      polyline: result.polyline,
      estimatedDistanceMeters: result.distanceMeters,
      estimatedDuration: result.duration,
      stepHints: result.stepHints,
      checkpoints: checkpoints,
      usedFallback: result.usedFallback,
    );
  }

  Future<WalkingRouteResult> computeWalkingRoute({
    required RoutePlace origin,
    required RoutePlace destination,
    required List<RoutePlace> waypoints,
  }) async {
    final apiKey = EnvConfig.googleMapsApiKey;
    if (apiKey.isEmpty) {
      return mockWalkingRoute(
        origin: origin,
        destination: destination,
        waypoints: waypoints,
      );
    }

    try {
      return await _computeWithRoutesApi(
        apiKey: apiKey,
        origin: origin,
        destination: destination,
        waypoints: waypoints,
      );
    } on Object {
      return mockWalkingRoute(
        origin: origin,
        destination: destination,
        waypoints: waypoints,
      );
    }
  }

  Future<WalkingRouteResult> _computeWithRoutesApi({
    required String apiKey,
    required RoutePlace origin,
    required RoutePlace destination,
    required List<RoutePlace> waypoints,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(
        Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes'),
      );
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('X-Goog-Api-Key', apiKey);
      request.headers.set(
        'X-Goog-FieldMask',
        'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline,routes.legs.steps.navigationInstruction',
      );
      request.add(
        utf8.encode(
          jsonEncode({
            'origin': _latLngBody(origin),
            'destination': _latLngBody(destination),
            'intermediates': [
              for (final waypoint in waypoints) _latLngBody(waypoint),
            ],
            'travelMode': 'WALK',
            'polylineEncoding': 'ENCODED_POLYLINE',
            'languageCode': 'ja',
          }),
        ),
      );

      final response = await request.close().timeout(const Duration(seconds: 8));
      final body = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('routes api status ${response.statusCode}');
      }

      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final routes = decoded['routes'] as List<dynamic>? ?? const [];
      if (routes.isEmpty) {
        throw const FormatException('routes empty');
      }
      final route = routes.first as Map<String, dynamic>;
      final encoded =
          (route['polyline'] as Map<String, dynamic>?)?['encodedPolyline']
              as String?;
      if (encoded == null || encoded.isEmpty) {
        throw const FormatException('polyline missing');
      }

      final distance = (route['distanceMeters'] as num?)?.toInt() ?? 0;
      final duration = _parseDuration(route['duration'] as String?);
      return WalkingRouteResult(
        polyline: decodePolyline(encoded),
        distanceMeters: distance,
        duration: duration,
        stepHints: _stepHintsFromRoute(route, origin, destination, waypoints),
        usedFallback: false,
      );
    } finally {
      client.close(force: true);
    }
  }

  WalkingRouteResult mockWalkingRoute({
    required RoutePlace origin,
    required RoutePlace destination,
    required List<RoutePlace> waypoints,
  }) {
    final stops = [origin, ...waypoints, destination];
    final polyline = <GeoPoint>[];
    for (var i = 0; i < stops.length - 1; i++) {
      polyline.addAll(_mockSegment(stops[i], stops[i + 1], includeStart: i == 0));
    }
    final distance = pathDistanceMeters(polyline);
    final minutes = math.max(1, (distance / _walkMetersPerMinute).round());
    return WalkingRouteResult(
      polyline: polyline,
      distanceMeters: distance,
      duration: Duration(minutes: minutes),
      stepHints: [
        '${origin.name}を出発',
        for (final waypoint in waypoints) '${waypoint.name}へ進む',
        '${destination.name}に到着',
      ],
      usedFallback: true,
    );
  }

  List<Checkpoint> extractCheckpoints({
    required List<GeoPoint> polyline,
    required RoutePlace destination,
  }) {
    if (polyline.isEmpty) {
      return [
        Checkpoint(
          id: 'cp-dest',
          name: destination.name,
          area: destination.area,
          latitude: destination.latitude,
          longitude: destination.longitude,
          targetViewLabel: destination.area,
          order: 1,
          heading: 0,
        ),
      ];
    }

    final checkpoints = <Checkpoint>[];
    var sinceLast = 0.0;

    void addAt(int index, {required bool force}) {
      if (index >= polyline.length - 1 && !force) {
        return;
      }
      final point = polyline[index];
      final next = polyline[math.min(index + 1, polyline.length - 1)];
      final heading = headingDegrees(point, next);
      checkpoints.add(
        Checkpoint(
          id: 'cp-${checkpoints.length + 1}',
          name: 'チェックポイント ${checkpoints.length + 1}',
          area: destination.area,
          latitude: point.latitude,
          longitude: point.longitude,
          targetViewLabel: destination.area,
          order: checkpoints.length + 1,
          heading: heading,
        ),
      );
      sinceLast = 0;
    }

    addAt(0, force: true);
    for (var i = 1; i < polyline.length - 1; i++) {
      final segment = distanceMeters(polyline[i - 1], polyline[i]);
      sinceLast += segment;
      final turn = turnDegrees(polyline[i - 1], polyline[i], polyline[i + 1]);
      if (turn >= _turnThresholdDegrees ||
          sinceLast >= _checkpointIntervalMeters) {
        addAt(i, force: true);
      }
    }

    final last = polyline.last;
    final alreadyAtDestination =
        checkpoints.isNotEmpty &&
        distanceMeters(
              GeoPoint(checkpoints.last.latitude, checkpoints.last.longitude),
              last,
            ) <
            25;
    if (!alreadyAtDestination) {
      checkpoints.add(
        Checkpoint(
          id: 'cp-${checkpoints.length + 1}',
          name: destination.name,
          area: destination.area,
          latitude: last.latitude,
          longitude: last.longitude,
          targetViewLabel: destination.area,
          order: checkpoints.length + 1,
          heading: checkpoints.isEmpty
              ? 0
              : headingDegrees(
                  GeoPoint(
                    checkpoints.last.latitude,
                    checkpoints.last.longitude,
                  ),
                  last,
                ),
        ),
      );
    } else {
      final previous = checkpoints.removeLast();
      checkpoints.add(
        Checkpoint(
          id: previous.id,
          name: destination.name,
          area: destination.area,
          latitude: last.latitude,
          longitude: last.longitude,
          targetViewLabel: destination.area,
          order: previous.order,
          heading: previous.heading,
        ),
      );
    }

    return checkpoints;
  }

  Future<List<Checkpoint>> _withAddresses(
    List<Checkpoint> checkpoints, {
    required RoutePlace destination,
  }) async {
    const service = PlaceAddressService();
    final filled = <Checkpoint>[];
    for (final checkpoint in checkpoints) {
      final address = await service.lookup(
        latitude: checkpoint.latitude,
        longitude: checkpoint.longitude,
      );
      filled.add(
        checkpoint.copyWith(
          targetViewLabel: address ??
              (checkpoint.targetViewLabel.isEmpty
                  ? destination.area
                  : checkpoint.targetViewLabel),
        ),
      );
    }
    return filled;
  }

  static List<GeoPoint> decodePolyline(String encoded) {
    final points = <GeoPoint>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      final latChunk = _decodeChunk(encoded, index);
      index = latChunk.nextIndex;
      lat += latChunk.value;
      final lngChunk = _decodeChunk(encoded, index);
      index = lngChunk.nextIndex;
      lng += lngChunk.value;
      points.add(GeoPoint(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  static double headingDegrees(GeoPoint from, GeoPoint to) {
    final lat1 = _rad(from.latitude);
    final lat2 = _rad(to.latitude);
    final dLon = _rad(to.longitude - from.longitude);
    final y = math.sin(dLon) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360;
  }

  static double turnDegrees(GeoPoint a, GeoPoint b, GeoPoint c) {
    final inbound = headingDegrees(a, b);
    final outbound = headingDegrees(b, c);
    final delta = (outbound - inbound).abs() % 360;
    return delta > 180 ? 360 - delta : delta;
  }

  static int pathDistanceMeters(List<GeoPoint> points) {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += distanceMeters(points[i - 1], points[i]);
    }
    return total.round();
  }

  static double distanceMeters(GeoPoint a, GeoPoint b) {
    const earth = 6371000.0;
    final dLat = _rad(b.latitude - a.latitude);
    final dLon = _rad(b.longitude - a.longitude);
    final lat1 = _rad(a.latitude);
    final lat2 = _rad(b.latitude);
    final h =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * earth * math.asin(math.sqrt(h));
  }

  static Map<String, dynamic> _latLngBody(RoutePlace place) {
    return {
      'location': {
        'latLng': {'latitude': place.latitude, 'longitude': place.longitude},
      },
    };
  }

  static Duration _parseDuration(String? raw) {
    if (raw == null || raw.isEmpty) {
      return Duration.zero;
    }
    final seconds = int.tryParse(raw.replaceAll('s', '')) ?? 0;
    return Duration(seconds: seconds);
  }

  static List<String> _stepHintsFromRoute(
    Map<String, dynamic> route,
    RoutePlace origin,
    RoutePlace destination,
    List<RoutePlace> waypoints,
  ) {
    final hints = <String>['${origin.name}を出発'];
    final legs = route['legs'] as List<dynamic>? ?? const [];
    for (final leg in legs) {
      final steps =
          (leg as Map<String, dynamic>)['steps'] as List<dynamic>? ?? const [];
      for (final step in steps.take(3)) {
        final instruction =
            ((step as Map<String, dynamic>)['navigationInstruction']
                    as Map<String, dynamic>?)?['instructions']
                as String?;
        if (instruction != null && instruction.isNotEmpty) {
          hints.add(instruction);
        }
      }
    }
    if (hints.length == 1) {
      hints.addAll([
        for (final waypoint in waypoints) '${waypoint.name}へ進む',
        '${destination.name}に到着',
      ]);
    }
    return hints.take(4).toList();
  }

  static List<GeoPoint> _mockSegment(
    RoutePlace from,
    RoutePlace to, {
    required bool includeStart,
  }) {
    final points = <GeoPoint>[];
    const steps = 8;
    final midLat = (from.latitude + to.latitude) / 2 + 0.00035;
    final midLng = (from.longitude + to.longitude) / 2 - 0.00025;
    final start = includeStart ? 0 : 1;
    for (var i = start; i <= steps; i++) {
      final t = i / steps;
      final lat = _quad(from.latitude, midLat, to.latitude, t);
      final lng = _quad(from.longitude, midLng, to.longitude, t);
      points.add(GeoPoint(lat, lng));
    }
    return points;
  }

  static double _quad(double a, double b, double c, double t) {
    final u = 1 - t;
    return u * u * a + 2 * u * t * b + t * t * c;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  static ({int value, int nextIndex}) _decodeChunk(String encoded, int index) {
    var result = 0;
    var shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    final value = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    return (value: value, nextIndex: index);
  }
}
