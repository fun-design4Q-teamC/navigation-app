import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/route_plan.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../home/map_marker_factory.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 迷ったときのヒントと、正解ルートの地図。
class HelpSheet extends StatelessWidget {
  const HelpSheet({
    super.key,
    required this.plan,
    required this.currentIndex,
    required this.fix,
    required this.hint,
  });

  final RoutePlan plan;
  final int currentIndex;
  final LocationFix fix;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.70;
    return SizedBox(
      height: sheetHeight,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('迷ったときのヒント', style: textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: '閉じる',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: AppColors.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(hint, style: textTheme.bodyLarge),
              const SizedBox(height: 6),
              Text('直前の写真を見ながら、目印を探しましょう。', style: textTheme.bodyMedium),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _HelpMap(
                    plan: plan,
                    currentIndex: currentIndex,
                    fix: fix,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text('灰色は通過済み、ブラウンがこれからのルートです。', style: textTheme.bodySmall),
              const SizedBox(height: 16),
              PrimaryButton(
                label: '戻る',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HelpMap extends StatefulWidget {
  const _HelpMap({
    required this.plan,
    required this.currentIndex,
    required this.fix,
  });

  final RoutePlan plan;
  final int currentIndex;
  final LocationFix fix;

  @override
  State<_HelpMap> createState() => _HelpMapState();
}

class _HelpMapState extends State<_HelpMap> {
  GoogleMapController? _controller;
  BitmapDescriptor? _currentIcon;

  @override
  void initState() {
    super.initState();
    _loadCurrentIcon();
  }

  @override
  void dispose() {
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

  @override
  Widget build(BuildContext context) {
    if (_inWidgetTest) {
      return ColoredBox(
        color: AppColors.mapSurface,
        child: Center(
          child: Text(
            '正解ルートの地図',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    final split = _splitPolyline(widget.plan, widget.currentIndex);
    final target = widget.plan.checkpoints.isEmpty
        ? GeoPoint(widget.fix.latitude, widget.fix.longitude)
        : GeoPoint(
            widget
                .plan
                .checkpoints[widget.currentIndex.clamp(
                  0,
                  widget.plan.checkpoints.length - 1,
                )]
                .latitude,
            widget
                .plan
                .checkpoints[widget.currentIndex.clamp(
                  0,
                  widget.plan.checkpoints.length - 1,
                )]
                .longitude,
          );

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(widget.fix.latitude, widget.fix.longitude),
        zoom: 15.4,
      ),
      myLocationEnabled: true,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      scrollGesturesEnabled: true,
      zoomGesturesEnabled: true,
      rotateGesturesEnabled: true,
      tiltGesturesEnabled: true,
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      markers: {
        if (!widget.fix.fromDevice)
          Marker(
            markerId: const MarkerId('current'),
            position: LatLng(widget.fix.latitude, widget.fix.longitude),
            anchor: const Offset(0.5, 0.5),
            infoWindow: const InfoWindow(title: '現在地'),
            icon: _currentIcon ?? BitmapDescriptor.defaultMarker,
          ),
        for (var i = 0; i < widget.plan.checkpoints.length; i++)
          Marker(
            markerId: MarkerId(widget.plan.checkpoints[i].id),
            position: LatLng(
              widget.plan.checkpoints[i].latitude,
              widget.plan.checkpoints[i].longitude,
            ),
            infoWindow: InfoWindow(title: widget.plan.checkpoints[i].name),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              i < widget.currentIndex
                  ? BitmapDescriptor.hueRose
                  : BitmapDescriptor.hueOrange,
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
          _fit(controller, widget.fix, target, widget.plan.polyline);
        });
      },
    );
  }

  Future<void> _fit(
    GoogleMapController controller,
    LocationFix fix,
    GeoPoint target,
    List<GeoPoint> polyline,
  ) async {
    final points = <GeoPoint>[
      GeoPoint(fix.latitude, fix.longitude),
      target,
      ...polyline,
    ];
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

_PolylineSplit _splitPolyline(RoutePlan plan, int currentIndex) {
  final polyline = plan.polyline;
  if (polyline.isEmpty) {
    return const _PolylineSplit(passed: [], remaining: []);
  }
  if (currentIndex <= 0 || plan.checkpoints.isEmpty) {
    return _PolylineSplit(passed: const [], remaining: polyline);
  }
  final passedCheckpoint = plan
      .checkpoints[(currentIndex - 1).clamp(0, plan.checkpoints.length - 1)];
  final splitAt = _nearestIndex(polyline, passedCheckpoint);
  return _PolylineSplit(
    passed: polyline.sublist(0, splitAt + 1),
    remaining: polyline.sublist(splitAt),
  );
}

int _nearestIndex(List<GeoPoint> polyline, Checkpoint checkpoint) {
  var best = 0;
  var bestDistance = double.infinity;
  for (var i = 0; i < polyline.length; i++) {
    final distance = LocationService.distanceMeters(
      polyline[i],
      GeoPoint(checkpoint.latitude, checkpoint.longitude),
    );
    if (distance < bestDistance) {
      bestDistance = distance;
      best = i;
    }
  }
  return best;
}
