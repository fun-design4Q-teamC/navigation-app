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
  const NavigationProgress({
    required this.plan,
    required this.currentIndex,
    this.viewHeadingOffset = 0,
  });

  final RoutePlan plan;
  final int currentIndex;
  final double viewHeadingOffset;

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

  /// 案内画面で選んだ見本写真の方角。
  double get viewHeading => (current.heading + viewHeadingOffset) % 360;

  Checkpoint get currentViewTarget => current.copyWith(heading: viewHeading);
}

class NavigationProgressController extends Notifier<NavigationProgress> {
  @override
  NavigationProgress build() {
    final plan = ref.watch(routePlanProvider).plan ?? MockData.hakodateBayRoute;
    return NavigationProgress(plan: plan, currentIndex: 0);
  }

  void startFromPlan(RoutePlan plan, {GeoPoint? from}) {
    state = NavigationProgress(plan: plan, currentIndex: 0);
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

  void rotateViewpoint() {
    state = NavigationProgress(
      plan: state.plan,
      currentIndex: state.currentIndex,
      viewHeadingOffset: (state.viewHeadingOffset + 90) % 360,
    );
  }
}

final navigationProgressProvider =
    NotifierProvider<NavigationProgressController, NavigationProgress>(
      NavigationProgressController.new,
    );

class NavigationSessionController extends Notifier<bool> {
  @override
  bool build() => false;

  void markStarted() => state = true;

  void reset() => state = false;
}

/// 案内セッション中かどうか。撮影から戻ったときに進捗を消さない。
final navigationSessionStartedProvider =
    NotifierProvider<NavigationSessionController, bool>(
      NavigationSessionController.new,
    );
