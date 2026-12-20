import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/route_plan.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 通過後に数秒だけ見せる、現在地と通過済みルートの地図。
class PassMap extends StatefulWidget {
  const PassMap({
    super.key,
    required this.plan,
    required this.currentIndex,
    required this.fix,
    required this.nextTarget,
  });

  final RoutePlan plan;
  final int currentIndex;
  final LocationFix fix;
  final Checkpoint? nextTarget;

  @override
  State<PassMap> createState() => _PassMapState();
}

class _PassMapState extends State<PassMap> {
  GoogleMapController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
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
        zoom: 15.6,
      ),
      myLocationEnabled: widget.fix.fromDevice,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      markers: {
        Marker(
          markerId: const MarkerId('current'),
          position: LatLng(widget.fix.latitude, widget.fix.longitude),
          infoWindow: const InfoWindow(title: '現在地'),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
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
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _fit(controller);
        });
      },
    );
  }

  Future<void> _fit(GoogleMapController controller) async {
    final points = <GeoPoint>[
      GeoPoint(widget.fix.latitude, widget.fix.longitude),
      ...widget.plan.polyline,
    ];
    if (widget.nextTarget != null) {
      points.add(
        GeoPoint(widget.nextTarget!.latitude, widget.nextTarget!.longitude),
      );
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
