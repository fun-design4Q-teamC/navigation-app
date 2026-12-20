import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/mock_data.dart';
import '../../core/models/route_place.dart';
import '../../core/models/route_plan.dart';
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
    final origin = state.origin ?? await _resolveOrigin(destination);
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

  Future<RoutePlace> _resolveOrigin(RoutePlace destination) async {
    if (!_inWidgetTest) {
      try {
        final permission = await Geolocator.checkPermission();
        final allowed =
            permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse;
        if (allowed) {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 4),
            ),
          );
          return RoutePlace(
            id: 'current-location',
            name: '現在地',
            area: '函館',
            latitude: position.latitude,
            longitude: position.longitude,
          );
        }
      } on Object {
        // 現在地が取れないときは函館のダミー出発地を使う。
      }
    }
    return _dummyOrigin(destination);
  }

  RoutePlace _dummyOrigin(RoutePlace destination) {
    final station = MockData.hakodateStation;
    final nearStation =
        (destination.latitude - station.latitude).abs() < 0.002 &&
        (destination.longitude - station.longitude).abs() < 0.002;
    if (nearStation || destination.id == MockData.motomachiParkOrigin.id) {
      return MockData.hakodateStation;
    }
    if (destination.id == 'motomachi') {
      return MockData.hakodateStation;
    }
    return MockData.motomachiParkOrigin;
  }
}

final routePlanProvider =
    NotifierProvider<RoutePlanController, RoutePlanState>(
      RoutePlanController.new,
    );

bool get _inWidgetTest =>
    WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
