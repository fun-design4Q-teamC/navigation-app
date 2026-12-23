import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import 'location_service.dart';

/// 案内中の接近・ゴール付近・停滞を判定する。
class GuidanceAlertTracker {
  String? _approachedCheckpointId;
  bool _goalNotified = false;
  DateTime? _lastMovedAt;
  GeoPoint? _lastPoint;
  DateTime? _lastReminderAt;

  static const approachMeters = 10.0;
  static const goalMeters = 20.0;
  static const linger = Duration(seconds: 90);
  static const reminderCooldown = Duration(minutes: 3);
  static const offRouteMeters = 80.0;

  void reset() {
    _approachedCheckpointId = null;
    _goalNotified = false;
    _lastMovedAt = null;
    _lastPoint = null;
    _lastReminderAt = null;
  }

  GuidanceAlertDecision evaluate({
    required LocationFix fix,
    required Checkpoint current,
    required Checkpoint destination,
    required bool isLast,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final here = GeoPoint(fix.latitude, fix.longitude);
    final currentPoint = GeoPoint(current.latitude, current.longitude);
    final destinationPoint = GeoPoint(
      destination.latitude,
      destination.longitude,
    );
    final distanceToCurrent = LocationService.distanceMeters(here, currentPoint);
    final distanceToGoal = LocationService.distanceMeters(
      here,
      destinationPoint,
    );

    var approached = false;
    if (distanceToCurrent <= approachMeters &&
        _approachedCheckpointId != current.id) {
      _approachedCheckpointId = current.id;
      approached = true;
    }

    var goalNearby = false;
    if (isLast && distanceToGoal <= goalMeters && !_goalNotified) {
      _goalNotified = true;
      goalNearby = true;
    }

    final moved =
        _lastPoint == null ||
        LocationService.distanceMeters(_lastPoint!, here) >= 8;
    if (moved) {
      _lastPoint = here;
      _lastMovedAt = clock;
    }
    _lastMovedAt ??= clock;

    var reminder = false;
    final lingered = clock.difference(_lastMovedAt!) >= linger;
    final farFromTarget = distanceToCurrent >= offRouteMeters;
    final cooledDown =
        _lastReminderAt == null ||
        clock.difference(_lastReminderAt!) >= reminderCooldown;
    if (!approached && cooledDown && (lingered || farFromTarget)) {
      reminder = true;
      _lastReminderAt = clock;
    }

    return GuidanceAlertDecision(
      approached: approached,
      goalNearby: goalNearby,
      reminder: reminder,
      distanceToCurrent: distanceToCurrent,
    );
  }
}

class GuidanceAlertDecision {
  const GuidanceAlertDecision({
    required this.approached,
    required this.goalNearby,
    required this.reminder,
    required this.distanceToCurrent,
  });

  final bool approached;
  final bool goalNearby;
  final bool reminder;
  final double distanceToCurrent;
}
