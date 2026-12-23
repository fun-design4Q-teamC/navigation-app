import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/mock_data.dart';
import '../../core/models/route_plan.dart';
import '../../core/router/app_router.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../home/map_marker_factory.dart';
import '../route_setup/route_plan_provider.dart';
import 'navigation_providers.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 全体ルートから、現在地〜次チェックポイントへ寄る案内開始アニメーション。
class GuidanceIntroScreen extends ConsumerStatefulWidget {
  const GuidanceIntroScreen({super.key});

  @override
  ConsumerState<GuidanceIntroScreen> createState() =>
      _GuidanceIntroScreenState();
}

class _GuidanceIntroScreenState extends ConsumerState<GuidanceIntroScreen> {
  GoogleMapController? _controller;
  StreamSubscription<LocationFix>? _fixSub;
  Timer? _zoomTimer;
  Timer? _finishTimer;
  BitmapDescriptor? _currentIcon;
  bool _zoomRequested = false;
  LocationFix _fix = const LocationFix(latitude: 41.7660, longitude: 140.7100);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final plan =
          ref.read(routePlanProvider).plan ?? MockData.hakodateBayRoute;
      final fallback = plan.origin == null
          ? LocationService.dummyHakodate
          : GeoPoint(plan.origin!.latitude, plan.origin!.longitude);
      setState(() {
        _fix = LocationFix(
          latitude: fallback.latitude,
          longitude: fallback.longitude,
        );
      });
      if (!_inWidgetTest) {
        _fixSub = ref
            .read(locationServiceProvider)
            .watchFixes(fallback: fallback)
            .listen((fix) {
              if (mounted) {
                setState(() => _fix = fix);
              }
            });
      }
      _loadCurrentIcon();
      if (_inWidgetTest) {
        _startIntroTimers();
      }
    });
  }

  void _startIntroTimers() {
    _zoomTimer?.cancel();
    _finishTimer?.cancel();
    _zoomTimer = Timer(const Duration(seconds: 1), _zoomToNextLeg);
    _finishTimer = Timer(const Duration(seconds: 4), _goNavigation);
  }

  Future<void> _loadCurrentIcon() async {
    if (_inWidgetTest) {
      return;
    }
    final icon = await MapMarkerFactory.currentLocation();
    if (mounted) {
      setState(() => _currentIcon = icon);
    }
  }

  Future<void> _zoomToNextLeg() async {
    _zoomRequested = true;
    final controller = _controller;
    if (!mounted || controller == null) {
      return;
    }
    await _fitPoints(controller, _legPoints());
  }

  @override
  void dispose() {
    _zoomTimer?.cancel();
    _finishTimer?.cancel();
    _fixSub?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _goNavigation() {
    if (!mounted) {
      return;
    }
    context.pushReplacement(AppRoutes.navigation);
  }

  RoutePlan get _plan =>
      ref.read(routePlanProvider).plan ?? MockData.hakodateBayRoute;

  Checkpoint? get _nextCheckpoint {
    final checkpoints = _plan.checkpoints;
    if (checkpoints.isEmpty) {
      return null;
    }
    return checkpoints.first;
  }

  Future<void> _fitPoints(
    GoogleMapController controller,
    List<GeoPoint> points,
  ) async {
    if (points.isEmpty) {
      return;
    }
    var minLat = points.first.latitude;
    var maxLat = minLat;
    var minLng = points.first.longitude;
    var maxLng = minLng;
    for (final point in points) {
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
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        48,
      ),
    );
  }

  List<GeoPoint> _legPoints() {
    final next = _nextCheckpoint;
    final points = <GeoPoint>[GeoPoint(_fix.latitude, _fix.longitude)];
    if (next != null) {
      points.add(GeoPoint(next.latitude, next.longitude));
    }
    final polyline = _plan.polyline;
    if (polyline.isNotEmpty && next != null) {
      var best = 0;
      var bestDistance = double.infinity;
      for (var i = 0; i < polyline.length; i++) {
        final distance = LocationService.distanceMeters(
          polyline[i],
          GeoPoint(next.latitude, next.longitude),
        );
        if (distance < bestDistance) {
          bestDistance = distance;
          best = i;
        }
      }
      points.addAll(polyline.sublist(0, best + 1));
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(routePlanProvider).plan ?? MockData.hakodateBayRoute;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_inWidgetTest)
            const ColoredBox(
              color: AppColors.mapSurface,
              child: Center(child: Text('ルート案内の開始マップ')),
            )
          else
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: LatLng(_fix.latitude, _fix.longitude),
                zoom: 14.2,
              ),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              compassEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              scrollGesturesEnabled: false,
              zoomGesturesEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              markers: {
                if (!_fix.fromDevice)
                  Marker(
                    markerId: const MarkerId('current'),
                    position: LatLng(_fix.latitude, _fix.longitude),
                    anchor: const Offset(0.5, 0.5),
                    infoWindow: const InfoWindow(title: '現在地'),
                    icon: _currentIcon ?? BitmapDescriptor.defaultMarker,
                  ),
                for (final checkpoint in plan.checkpoints)
                  Marker(
                    markerId: MarkerId(checkpoint.id),
                    position: LatLng(checkpoint.latitude, checkpoint.longitude),
                    infoWindow: InfoWindow(title: checkpoint.name),
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueOrange,
                    ),
                  ),
              },
              polylines: {
                if (plan.polyline.isNotEmpty)
                  Polyline(
                    polylineId: const PolylineId('full-route'),
                    color: AppColors.brownButton,
                    width: 6,
                    points: [
                      for (final point in plan.polyline)
                        LatLng(point.latitude, point.longitude),
                    ],
                  ),
              },
              onMapCreated: (controller) {
                _controller = controller;
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!mounted) {
                    return;
                  }
                  final overview = <GeoPoint>[
                    GeoPoint(_fix.latitude, _fix.longitude),
                    ...plan.polyline,
                  ];
                  await _fitPoints(controller, overview);
                  if (!mounted) {
                    return;
                  }
                  _startIntroTimers();
                  if (_zoomRequested) {
                    await _fitPoints(controller, _legPoints());
                  }
                });
              },
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Text(
                      '次のチェックポイントへ向かいます',
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
