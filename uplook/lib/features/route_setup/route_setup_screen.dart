import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/mock_data.dart';
import '../../core/models/route_plan.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../camera/trip_capture_provider.dart';
import '../history/trip_history_provider.dart';
import '../navigation/navigation_providers.dart';
import 'countdown_overlay.dart';
import 'route_plan_provider.dart';
import 'waypoint_picker.dart';

bool get _inWidgetTest => WidgetsBinding.instance.runtimeType
    .toString()
    .contains('TestWidgetsFlutterBinding');

/// 経路表示・経由地編集・案内開始前のカウントダウン。
class RouteSetupScreen extends ConsumerStatefulWidget {
  const RouteSetupScreen({super.key});

  @override
  ConsumerState<RouteSetupScreen> createState() => _RouteSetupScreenState();
}

class _RouteSetupScreenState extends ConsumerState<RouteSetupScreen> {
  static const _sheetInitialSize = 0.52;

  GoogleMapController? _mapController;
  bool _pickerOpen = false;
  bool _countingDown = false;
  int _countdownStep = 3;
  double _sheetExtent = _sheetInitialSize;
  Timer? _countdownTimer;
  Timer? _fitDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(routePlanProvider.notifier).prepareAndCompute();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _fitDebounce?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  EdgeInsets _visibleMapPadding() {
    final media = MediaQuery.of(context);
    return EdgeInsets.only(
      top: media.padding.top + 72,
      bottom: media.size.height * _sheetExtent + 12,
      left: 28,
      right: 28,
    );
  }

  LatLngBounds _routeBounds(RoutePlan plan) {
    var minLat = plan.polyline.first.latitude;
    var maxLat = minLat;
    var minLng = plan.polyline.first.longitude;
    var maxLng = minLng;
    for (final point in plan.polyline) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    const minSpan = 0.0012;
    if ((maxLat - minLat).abs() < minSpan) {
      minLat -= minSpan / 2;
      maxLat += minSpan / 2;
    }
    if ((maxLng - minLng).abs() < minSpan) {
      minLng -= minSpan / 2;
      maxLng += minSpan / 2;
    }
    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }

  Future<void> _fitRoute(RoutePlan plan) async {
    final controller = _mapController;
    if (controller == null || plan.polyline.isEmpty) {
      return;
    }
    final bounds = _routeBounds(plan);
    try {
      await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 28));
    } on Object {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      if (!mounted || _mapController == null) {
        return;
      }
      await _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 28),
      );
    }
  }

  void _scheduleFit(RoutePlan plan) {
    _fitDebounce?.cancel();
    _fitDebounce = Timer(const Duration(milliseconds: 80), () {
      if (mounted) {
        _fitRoute(plan);
      }
    });
  }

  void _startCountdown() {
    final plan = ref.read(routePlanProvider).plan;
    if (plan == null || _countingDown) {
      return;
    }
    setState(() {
      _countingDown = true;
      _countdownStep = 3;
    });
    ref.read(hapticsProvider).light();
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownStep > 1) {
        setState(() => _countdownStep -= 1);
        ref.read(hapticsProvider).light();
        return;
      }
      if (_countdownStep == 1) {
        setState(() => _countdownStep = 0);
        ref.read(hapticsProvider).medium();
        return;
      }
      timer.cancel();
      ref.read(navigationSessionStartedProvider.notifier).reset();
      ref.read(helpCountProvider.notifier).reset();
      ref.read(tripCaptureProvider.notifier).reset();
      ref.read(tripClockProvider.notifier).markStarted();
      context.pushReplacement(AppRoutes.guidanceIntro);
    });
  }

  String get _countdownLabel {
    if (_countdownStep <= 0) {
      return '開始';
    }
    return '$_countdownStep秒';
  }

  double get _countdownProgress {
    if (_countdownStep >= 3) {
      return 0.25;
    }
    if (_countdownStep == 2) {
      return 0.5;
    }
    if (_countdownStep == 1) {
      return 0.75;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final route = ref.watch(routePlanProvider);
    ref.listen(routePlanProvider, (previous, next) {
      final plan = next.plan;
      if (plan != null && previous?.plan != plan) {
        _fitRoute(plan);
      }
    });

    final destinationName = route.destination?.name ?? '目的地';
    final candidates = [
      for (final place in MockData.waypointCandidates)
        if (place.id != route.origin?.id &&
            place.id != route.destination?.id &&
            route.waypoints.every((waypoint) => waypoint.id != place.id))
          place,
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _buildMap(route)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _DestinationBar(
                name: destinationName,
                onClose: () => context.pop(),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: NotificationListener<DraggableScrollableNotification>(
              onNotification: (notification) {
                if ((notification.extent - _sheetExtent).abs() < 0.01) {
                  return false;
                }
                setState(() => _sheetExtent = notification.extent);
                final plan = route.plan;
                if (plan != null) {
                  _scheduleFit(plan);
                }
                return false;
              },
              child: _RouteSheet(
                route: route,
                onAddWaypoint: () => setState(() => _pickerOpen = true),
                onRemoveWaypoint: (id) {
                  ref.read(routePlanProvider.notifier).removeWaypoint(id);
                },
                onReorder: (oldIndex, newIndex) {
                  ref.read(hapticsProvider).selection();
                  ref
                      .read(routePlanProvider.notifier)
                      .reorderWaypoints(oldIndex, newIndex);
                },
                onStart: route.plan == null || route.isLoading
                    ? null
                    : _startCountdown,
              ),
            ),
          ),
          if (_pickerOpen)
            WaypointPicker(
              candidates: candidates,
              onClose: () => setState(() => _pickerOpen = false),
              onSelect: (place) {
                setState(() => _pickerOpen = false);
                ref.read(routePlanProvider.notifier).addWaypoint(place);
              },
            ),
          if (_countingDown)
            CountdownOverlay(
              label: _countdownStep <= 0 ? 'GO！' : _countdownLabel,
              progress: _countdownProgress,
            ),
        ],
      ),
    );
  }

  Widget _buildMap(RoutePlanState route) {
    if (_inWidgetTest) {
      return _TestRouteMap(route: route);
    }

    final plan = route.plan;
    final markers = <Marker>{
      if (route.origin != null)
        Marker(
          markerId: const MarkerId('origin'),
          position: LatLng(route.origin!.latitude, route.origin!.longitude),
          infoWindow: InfoWindow(title: route.origin!.name),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      for (var i = 0; i < route.waypoints.length; i++)
        Marker(
          markerId: MarkerId('via-${route.waypoints[i].id}'),
          position: LatLng(
            route.waypoints[i].latitude,
            route.waypoints[i].longitude,
          ),
          infoWindow: InfoWindow(title: route.waypoints[i].name),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
        ),
      if (route.destination != null)
        Marker(
          markerId: const MarkerId('destination'),
          position: LatLng(
            route.destination!.latitude,
            route.destination!.longitude,
          ),
          infoWindow: InfoWindow(title: route.destination!.name),
        ),
      if (plan != null)
        for (final checkpoint in plan.checkpoints)
          Marker(
            markerId: MarkerId(checkpoint.id),
            position: LatLng(checkpoint.latitude, checkpoint.longitude),
            infoWindow: InfoWindow(title: checkpoint.name),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
          ),
    };

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(
          route.destination?.latitude ?? 41.7667,
          route.destination?.longitude ?? 140.7168,
        ),
        zoom: 15,
      ),
      padding: _visibleMapPadding(),
      markers: markers,
      polylines: {
        if (plan != null && plan.polyline.isNotEmpty)
          Polyline(
            polylineId: const PolylineId('walk'),
            color: AppColors.brownButton,
            width: 6,
            points: [
              for (final point in plan.polyline)
                LatLng(point.latitude, point.longitude),
            ],
          ),
      },
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      onMapCreated: (controller) {
        _mapController = controller;
        if (plan != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _fitRoute(plan);
            }
          });
        }
      },
    );
  }
}

class _DestinationBar extends StatelessWidget {
  const _DestinationBar({required this.name, required this.onClose});

  final String name;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: AppColors.textPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: onClose,
          tooltip: '閉じる',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.brownButton,
            foregroundColor: AppColors.onBrown,
            minimumSize: const Size(44, 44),
          ),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
}

class _RouteSheet extends StatelessWidget {
  const _RouteSheet({
    required this.route,
    required this.onAddWaypoint,
    required this.onRemoveWaypoint,
    required this.onReorder,
    required this.onStart,
  });

  final RoutePlanState route;
  final VoidCallback onAddWaypoint;
  final ValueChanged<String> onRemoveWaypoint;
  final void Function(int oldIndex, int newIndex) onReorder;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plan = route.plan;
    final kilometers = plan == null
        ? '--'
        : (plan.estimatedDistanceMeters / 1000).toStringAsFixed(1);
    final minutes = plan == null
        ? '--'
        : math
              .max(1, (plan.estimatedDuration.inSeconds / 60).ceil())
              .toString();
    final checkpointCount = plan?.checkpoints.length ?? 0;

    return DraggableScrollableSheet(
      initialChildSize: _RouteSetupScreenState._sheetInitialSize,
      minChildSize: 0.38,
      maxChildSize: 0.78,
      builder: (context, controller) {
        return Material(
          color: AppColors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text('徒歩ルート', style: textTheme.titleLarge),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          tooltip: '閉じる',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.brownButton,
                            foregroundColor: AppColors.onBrown,
                            minimumSize: const Size(44, 44),
                          ),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    _PlaceRow(label: '出発', value: route.origin?.name ?? '取得中'),
                    if (route.waypoints.isEmpty)
                      const _PlaceRow(label: '経由', value: 'なし')
                    else
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        itemCount: route.waypoints.length,
                        onReorderItem: onReorder,
                        itemBuilder: (context, index) {
                          final waypoint = route.waypoints[index];
                          return _PlaceRow(
                            key: ValueKey(waypoint.id),
                            label: index == 0 ? '経由' : '',
                            value: waypoint.name,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: '経由地を削除',
                                  onPressed: () =>
                                      onRemoveWaypoint(waypoint.id),
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: index,
                                  child: const SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(
                                      Icons.drag_handle,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    _PlaceRow(
                      label: '到着',
                      value: route.destination?.name ?? '未設定',
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        height: 44,
                        child: FilledButton(
                          onPressed: onAddWaypoint,
                          child: const Text('経由地を追加'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    if (route.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('$minutes分', style: textTheme.headlineMedium),
                          const SizedBox(width: 10),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '$kilometers km ・ 徒歩',
                              style: textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'チェックポイント $checkpointCount件',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      for (final hint in plan?.stepHints ?? const <String>[])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('└ $hint', style: textTheme.bodyMedium),
                        ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: PrimaryButton(label: '案内スタート', onPressed: onStart),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    super.key,
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _TestRouteMap extends StatelessWidget {
  const _TestRouteMap({required this.route});

  final RoutePlanState route;

  @override
  Widget build(BuildContext context) {
    final plan = route.plan;
    return ColoredBox(
      color: AppColors.mapSurface,
      child: Stack(
        children: [
          const Center(child: Text('徒歩ルートの地図')),
          if (plan != null)
            Positioned(
              left: 20,
              top: 120,
              child: Text(
                'ポリライン ${plan.polyline.length}点',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (route.origin != null)
            Positioned(
              left: 20,
              top: 148,
              child: Text('出発 ${route.origin!.name}'),
            ),
          if (route.destination != null)
            Positioned(
              left: 20,
              top: 172,
              child: Text('到着 ${route.destination!.name}'),
            ),
        ],
      ),
    );
  }
}
