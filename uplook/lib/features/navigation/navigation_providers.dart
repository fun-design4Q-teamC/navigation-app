import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/mock_data.dart';
import '../../core/models/route_plan.dart';
import '../../core/services/location_service.dart';
import '../../core/services/street_view_service.dart';
import '../route_setup/route_plan_provider.dart';

final streetViewServiceProvider = Provider<StreetViewService>((ref) {
  return const StreetViewService();
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return const LocationService();
});

class HelpCountController extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state += 1;

  void reset() => state = 0;
}

/// 迷った？を押した回数。Phase 5 の旅スタイル診断で使う。
final helpCountProvider = NotifierProvider<HelpCountController, int>(
  HelpCountController.new,
);

class NavigationProgress {
  const NavigationProgress({required this.plan, required this.currentIndex});

  final RoutePlan plan;
  final int currentIndex;

  List<Checkpoint> get checkpoints => plan.checkpoints;

  Checkpoint get current {
    if (checkpoints.isEmpty) {
      return MockData.featuredCheckpoint;
    }
    final index = currentIndex.clamp(0, checkpoints.length - 1);
    return checkpoints[index];
  }

  int get displayIndex => checkpoints.isEmpty
      ? 1
      : currentIndex.clamp(0, checkpoints.length - 1) + 1;

  int get total => checkpoints.isEmpty ? 1 : checkpoints.length;

  bool get isLast => displayIndex >= total;

  String get progressLabel => 'CP $displayIndex / $total';
}

class NavigationProgressController extends Notifier<NavigationProgress> {
  @override
  NavigationProgress build() {
    final plan = ref.watch(routePlanProvider).plan ?? MockData.hakodateBayRoute;
    return NavigationProgress(
      plan: plan,
      currentIndex: _firstTargetIndex(plan, null),
    );
  }

  void startFromPlan(RoutePlan plan, {GeoPoint? from}) {
    state = NavigationProgress(
      plan: plan,
      currentIndex: _firstTargetIndex(plan, from),
    );
  }

  void advance() {
    if (state.isLast) {
      return;
    }
    state = NavigationProgress(
      plan: state.plan,
      currentIndex: state.currentIndex + 1,
    );
  }
}

int _firstTargetIndex(RoutePlan plan, GeoPoint? from) {
  if (plan.checkpoints.isEmpty) {
    return 0;
  }
  final origin =
      from ??
      (plan.origin == null
          ? null
          : GeoPoint(plan.origin!.latitude, plan.origin!.longitude));
  if (origin == null) {
    return 0;
  }
  var index = 0;
  while (index < plan.checkpoints.length - 1) {
    final checkpoint = plan.checkpoints[index];
    final meters = LocationService.distanceMeters(
      origin,
      GeoPoint(checkpoint.latitude, checkpoint.longitude),
    );
    if (meters > 25) {
      break;
    }
    index += 1;
  }
  return index;
}

final navigationProgressProvider =
    NotifierProvider<NavigationProgressController, NavigationProgress>(
      NavigationProgressController.new,
    );
