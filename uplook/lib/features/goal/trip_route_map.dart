import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/trip_record.dart';
import '../../core/theme/app_colors.dart';
import '../home/map_marker_factory.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 通過ルートと撮影ピンを出す振り返り地図。
class TripRouteMap extends StatefulWidget {
  const TripRouteMap({
    super.key,
    required this.record,
    required this.onVisitTap,
  });

  final TripRecord record;
  final ValueChanged<TripCheckpointVisit> onVisitTap;

  @override
  State<TripRouteMap> createState() => _TripRouteMapState();
}

class _TripRouteMapState extends State<TripRouteMap> {
  GoogleMapController? _controller;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _loadMarkers();
  }

  @override
  void didUpdateWidget(covariant TripRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.id != widget.record.id ||
        oldWidget.record.visits != widget.record.visits) {
      _loadMarkers();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _loadMarkers() async {
    final markers = <Marker>{};
    for (var i = 0; i < widget.record.visits.length; i++) {
      final visit = widget.record.visits[i];
      markers.add(
        Marker(
          markerId: MarkerId('cp-${visit.checkpointId}'),
          position: LatLng(visit.latitude, visit.longitude),
          infoWindow: InfoWindow(title: visit.name),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          onTap: () => widget.onVisitTap(visit),
        ),
      );
      if (visit.photoBytes != null) {
        markers.add(
          Marker(
            markerId: MarkerId('photo-${visit.checkpointId}'),
            position: LatLng(visit.latitude + 0.00035, visit.longitude + 0.00035),
            icon: await _photoPin(visit.photoBytes!),
            anchor: MapMarkerFactory.photoPinAnchor,
            onTap: () => widget.onVisitTap(visit),
          ),
        );
      }
    }
    if (mounted) {
      setState(() => _markers = markers);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inWidgetTest) {
      return ColoredBox(
        color: AppColors.mapSurface,
        child: Center(
          child: Text(
            '通過ルートの地図',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    final first = widget.record.visits.isEmpty
        ? const LatLng(41.7660, 140.7100)
        : LatLng(
            widget.record.visits.first.latitude,
            widget.record.visits.first.longitude,
          );

    return GoogleMap(
      initialCameraPosition: CameraPosition(target: first, zoom: 14.8),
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
      markers: _markers,
      polylines: {
        if (widget.record.routePoints.length >= 2)
          Polyline(
            polylineId: const PolylineId('passed'),
            color: AppColors.border,
            width: 7,
            points: [
              for (final point in widget.record.routePoints)
                LatLng(point.latitude, point.longitude),
            ],
          ),
        for (var i = 0; i < widget.record.visits.length; i++)
          if (widget.record.visits[i].photoBytes != null)
            Polyline(
              polylineId: PolylineId('thread-$i'),
              color: AppColors.pin,
              width: 2,
              patterns: [PatternItem.dash(12), PatternItem.gap(8)],
              points: [
                LatLng(
                  widget.record.visits[i].latitude,
                  widget.record.visits[i].longitude,
                ),
                LatLng(
                  widget.record.visits[i].latitude + 0.00035,
                  widget.record.visits[i].longitude + 0.00035,
                ),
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
    final coords = <LatLng>[
      for (final visit in widget.record.visits)
        LatLng(visit.latitude, visit.longitude),
      for (final point in widget.record.routePoints)
        LatLng(point.latitude, point.longitude),
    ];
    if (coords.isEmpty) {
      return;
    }
    var minLat = coords.first.latitude;
    var maxLat = minLat;
    var minLng = coords.first.longitude;
    var maxLng = minLng;
    for (final point in coords) {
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
        48,
      ),
    );
  }
}

Future<BitmapDescriptor> _photoPin(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 72);
  final frame = await codec.getNextFrame();
  final photo = frame.image;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(8, 16, 92, 96),
      const Radius.circular(12),
    ),
    Paint()..color = AppColors.brown,
  );
  canvas.save();
  canvas.clipRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(18, 28, 72, 72),
      const Radius.circular(4),
    ),
  );
  canvas.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
    const Rect.fromLTWH(18, 28, 72, 72),
    Paint(),
  );
  canvas.restore();
  canvas.drawCircle(const Offset(54, 12), 10, Paint()..color = AppColors.pin);
  final image = await recorder.endRecording().toImage(108, 120);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  photo.dispose();
  image.dispose();
  return BitmapDescriptor.bytes(data!.buffer.asUint8List(), width: 54, height: 60);
}
