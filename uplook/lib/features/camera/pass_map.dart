import 'dart:async';
import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/route_plan.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../home/map_marker_factory.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 通過後に、全体ルートから次チェックポイントへ寄って見せる地図。
class PassMap extends StatefulWidget {
  const PassMap({
    super.key,
    required this.plan,
    required this.currentIndex,
    required this.fix,
    required this.nextTarget,
    this.onOverviewReady,
  });

  final RoutePlan plan;
  final int currentIndex;
  final LocationFix fix;
  final Checkpoint? nextTarget;
  final VoidCallback? onOverviewReady;

  @override
  State<PassMap> createState() => _PassMapState();
}

class _PassMapState extends State<PassMap> {
  GoogleMapController? _controller;
  BitmapDescriptor? _currentIcon;
  Timer? _zoomTimer;
  bool _zoomRequested = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentIcon();
    if (_inWidgetTest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onOverviewReady?.call();
        _zoomTimer = Timer(const Duration(seconds: 1), _zoomToNextLeg);
      });
    }
  }

  @override
  void dispose() {
    _zoomTimer?.cancel();
    _controller?.dispose();
    super.dispose();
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
    await _fit(controller, _legPoints());
  }

  @override
  Widget build(BuildContext context) {
    if (_inWidgetTest) {
      return ColoredBox(
        color: AppColors.mapSurface,
        child: Center(
          child: Text('通過マップ', style: Theme.of(context).textTheme.bodyMedium),
        ),
      );
    }

    final split = _splitPolyline(widget.plan, widget.currentIndex + 1);
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(widget.fix.latitude, widget.fix.longitude),
        zoom: 14.2,
      ),
      myLocationEnabled: true,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      markers: {
        if (!widget.fix.fromDevice)
          Marker(
            markerId: const MarkerId('current'),
            position: LatLng(widget.fix.latitude, widget.fix.longitude),
            anchor: const Offset(0.5, 0.5),
            infoWindow: const InfoWindow(title: '現在地'),
            icon: _currentIcon ?? BitmapDescriptor.defaultMarker,
          ),
        for (
          var i = 0;
          i <= widget.currentIndex && i < widget.plan.checkpoints.length;
          i++
        )
          Marker(
            markerId: MarkerId('passed-${widget.plan.checkpoints[i].id}'),
            position: LatLng(
              widget.plan.checkpoints[i].latitude,
              widget.plan.checkpoints[i].longitude,
            ),
            infoWindow: InfoWindow(title: widget.plan.checkpoints[i].name),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRose,
            ),
          ),
        if (widget.nextTarget != null)
          Marker(
            markerId: const MarkerId('next'),
            position: LatLng(
              widget.nextTarget!.latitude,
              widget.nextTarget!.longitude,
            ),
            infoWindow: InfoWindow(title: widget.nextTarget!.name),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueOrange,
            ),
          ),
      },
      polylines: {
        if (split.remaining.length >= 2)
          Polyline(
            polylineId: const PolylineId('remaining'),
            color: AppColors.brownButton,
            width: 6,
            points: [
              for (final point in split.remaining)
                LatLng(point.latitude, point.longitude),
            ],
          ),
        if (split.passed.length >= 2)
          Polyline(
            polylineId: const PolylineId('passed'),
            color: AppColors.border,
            width: 7,
            points: [
              for (final point in split.passed)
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
          await _fit(controller, _overviewPoints());
          if (!mounted) {
            return;
          }
          widget.onOverviewReady?.call();
          _zoomTimer?.cancel();
          _zoomTimer = Timer(const Duration(seconds: 1), _zoomToNextLeg);
          if (_zoomRequested) {
            await _fit(controller, _legPoints());
          }
        });
      },
    );
  }

  List<GeoPoint> _overviewPoints() {
    return <GeoPoint>[
      GeoPoint(widget.fix.latitude, widget.fix.longitude),
      ...widget.plan.polyline,
      if (widget.nextTarget != null)
        GeoPoint(widget.nextTarget!.latitude, widget.nextTarget!.longitude),
    ];
  }

  List<GeoPoint> _legPoints() {
    final points = <GeoPoint>[
      GeoPoint(widget.fix.latitude, widget.fix.longitude),
    ];
    final next = widget.nextTarget;
    if (next != null) {
      points.add(GeoPoint(next.latitude, next.longitude));
    }
    final polyline = widget.plan.polyline;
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
      var start = 0;
      var startDistance = double.infinity;
      final current = GeoPoint(widget.fix.latitude, widget.fix.longitude);
      for (var i = 0; i <= best; i++) {
        final distance = LocationService.distanceMeters(polyline[i], current);
        if (distance < startDistance) {
          startDistance = distance;
          start = i;
        }
      }
      if (start <= best) {
        points.addAll(polyline.sublist(start, best + 1));
      }
    }
    return points;
  }

  Future<void> _fit(GoogleMapController controller, List<GeoPoint> points) async {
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
        36,
      ),
    );
  }
}

class _PolylineSplit {
  const _PolylineSplit({required this.passed, required this.remaining});

  final List<GeoPoint> passed;
  final List<GeoPoint> remaining;
}

_PolylineSplit _splitPolyline(RoutePlan plan, int nextIndex) {
  final polyline = plan.polyline;
  if (polyline.isEmpty) {
    return const _PolylineSplit(passed: [], remaining: []);
  }
  if (nextIndex <= 0 || plan.checkpoints.isEmpty) {
    return _PolylineSplit(passed: const [], remaining: polyline);
  }
  final passedCheckpoint =
      plan.checkpoints[(nextIndex - 1).clamp(0, plan.checkpoints.length - 1)];
  var best = 0;
  var bestDistance = double.infinity;
  for (var i = 0; i < polyline.length; i++) {
    final distance = LocationService.distanceMeters(
      polyline[i],
      GeoPoint(passedCheckpoint.latitude, passedCheckpoint.longitude),
    );
    if (distance < bestDistance) {
      bestDistance = distance;
      best = i;
    }
  }
  return _PolylineSplit(
    passed: polyline.sublist(0, best + 1),
    remaining: polyline.sublist(best),
  );
}
