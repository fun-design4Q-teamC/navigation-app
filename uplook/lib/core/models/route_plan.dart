import 'checkpoint.dart';
import 'geo_point.dart';
import 'route_place.dart';

/// 出発前に確認する経路。経由地は [waypoints] の並び順。
class RoutePlan {
  const RoutePlan({
    required this.id,
    required this.title,
    required this.checkpoints,
    required this.estimatedDistanceMeters,
    required this.estimatedDuration,
    this.origin,
    this.destination,
    this.waypoints = const [],
    this.polyline = const [],
    this.stepHints = const [],
    this.usedFallback = false,
  });

  final String id;
  final String title;
  final List<Checkpoint> checkpoints;
  final int estimatedDistanceMeters;
  final Duration estimatedDuration;
  final RoutePlace? origin;
  final RoutePlace? destination;
  final List<RoutePlace> waypoints;
  final List<GeoPoint> polyline;
  final List<String> stepHints;
  final bool usedFallback;
}
