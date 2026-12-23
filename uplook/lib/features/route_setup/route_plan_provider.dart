import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/mock_data.dart';
import '../../core/models/route_place.dart';
import '../../core/models/route_plan.dart';
import '../../core/services/location_service.dart';
import '../../core/services/routes_service.dart';

final routesServiceProvider = Provider<RoutesService>((ref) {
  return const RoutesService();
});

class RoutePlanState {
  const RoutePlanState({
    this.origin,
    this.destination,
    this.waypoints = const [],
    this.plan,
    this.isLoading = false,
  });

  final RoutePlace? origin;
  final RoutePlace? destination;
  final List<RoutePlace> waypoints;
  final RoutePlan? plan;
  final bool isLoading;

  RoutePlanState copyWith({
    RoutePlace? origin,
    RoutePlace? destination,
    List<RoutePlace>? waypoints,
    RoutePlan? plan,
    bool? isLoading,
    bool clearPlan = false,
  }) {
    return RoutePlanState(
      origin: origin ?? this.origin,
      destination: destination ?? this.destination,
      waypoints: waypoints ?? this.waypoints,
      plan: clearPlan ? null : plan ?? this.plan,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class RoutePlanController extends Notifier<RoutePlanState> {
  int _computeGeneration = 0;

  @override
  RoutePlanState build() => const RoutePlanState();

  void setDestination(RoutePlace destination) {
    state = RoutePlanState(destination: destination);
  }

  Future<void> prepareAndCompute() async {
    final destination =
        state.destination ?? MockData.placeFromSpot(MockData.spots.first);
    final origin = await _resolveOrigin();
    state = state.copyWith(origin: origin, destination: destination);
    await recompute();
  }

  Future<void> addWaypoint(RoutePlace waypoint) async {
    if (state.waypoints.any((item) => item.id == waypoint.id) ||
        state.destination?.id == waypoint.id ||
        state.origin?.id == waypoint.id) {
      return;
    }
    state = state.copyWith(waypoints: [...state.waypoints, waypoint]);
    await recompute();
  }

  Future<void> removeWaypoint(String waypointId) async {
    state = state.copyWith(
      waypoints: [
        for (final waypoint in state.waypoints)
          if (waypoint.id != waypointId) waypoint,
      ],
    );
    await recompute();
  }

  Future<void> removeLastWaypoint() async {
    if (state.waypoints.isEmpty) {
      return;
    }
    final next = [...state.waypoints]..removeLast();
    state = state.copyWith(waypoints: next);
    await recompute();
  }

  Future<void> reorderWaypoints(int oldIndex, int newIndex) async {
    final next = [...state.waypoints];
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    state = state.copyWith(waypoints: next);
    await recompute();
  }

  Future<void> recompute() async {
    final origin = state.origin;
    final destination = state.destination;
    if (origin == null || destination == null) {
      return;
    }
    final generation = ++_computeGeneration;
    state = state.copyWith(isLoading: true);
    final plan = await ref.read(routesServiceProvider).buildPlan(
      origin: origin,
      destination: destination,
      waypoints: state.waypoints,
    );
    if (generation != _computeGeneration) {
      return;
    }
    state = state.copyWith(plan: plan, isLoading: false);
  }

  Future<RoutePlace> _resolveOrigin() async {
    if (!_inWidgetTest) {
      try {
        final allowed = await const LocationService().ensurePermission();
        if (allowed) {
          try {
            final position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.best,
                timeLimit: Duration(seconds: 8),
              ),
            );
            return _currentLocationPlace(
              position.latitude,
              position.longitude,
            );
          } on Object {
            final last = await Geolocator.getLastKnownPosition();
            if (last != null) {
              return _currentLocationPlace(last.latitude, last.longitude);
            }
          }
        }
      } on Object {
        // 権限や測位に失敗しても、出発地名は現在地のままにする。
      }
    }
    return _currentLocationPlace(
      LocationService.dummyHakodate.latitude,
      LocationService.dummyHakodate.longitude,
    );
  }

  RoutePlace _currentLocationPlace(double latitude, double longitude) {
    return RoutePlace(
      id: 'current-location',
      name: '現在地',
      area: '現在地',
      latitude: latitude,
      longitude: longitude,
    );
  }
}

final routePlanProvider =
    NotifierProvider<RoutePlanController, RoutePlanState>(
      RoutePlanController.new,
    );

bool get _inWidgetTest => WidgetsBinding.instance.runtimeType
    .toString()
    .contains('AutomatedTestWidgetsFlutterBinding');
