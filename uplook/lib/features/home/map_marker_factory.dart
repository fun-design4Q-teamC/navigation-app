import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// 地図ピン用の小さなビットマップを作る。
abstract final class MapMarkerFactory {
  /// 写真マーカー画像に対する、上辺の赤い点の位置。
  static const photoPinSize = Size(108, 120);
  static const photoPinDot = Offset(54, 12);
  static final photoPinAnchor = Offset(
    photoPinDot.dx / photoPinSize.width,
    photoPinDot.dy / photoPinSize.height,
  );

  static Future<BitmapDescriptor> photoPin({
    required bool highlighted,
    Uint8List? photoBytes,
  }) async {
    final bytes = await _paintPhotoPin(
      highlighted: highlighted,
      photoBytes: photoBytes,
    );
    return BitmapDescriptor.bytes(bytes, width: highlighted ? 60 : 54, height: highlighted ? 66 : 60);
  }

  static Future<BitmapDescriptor> spotChip(String label, {required bool selected}) async {
    final bytes = await _paintSpotChip(label, selected: selected);
    return BitmapDescriptor.bytes(bytes, width: 168, height: 40);
  }

  /// Google マップの現在地表示に近い、青い丸のアイコン。
  static Future<BitmapDescriptor> currentLocation() async {
    final bytes = await _paintCurrentLocation();
    return BitmapDescriptor.bytes(bytes, width: 28, height: 28);
  }

  static Future<Uint8List> _paintPhotoPin({
    required bool highlighted,
    Uint8List? photoBytes,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = photoPinSize;
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 16, size.width - 16, size.height - 24),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      frame,
      Paint()..color = highlighted ? AppColors.brownButton : AppColors.brown,
    );
    const photoRect = Rect.fromLTWH(18, 28, 72, 72);
    canvas.drawRRect(
      RRect.fromRectAndRadius(photoRect, const Radius.circular(4)),
      Paint()..color = AppColors.photoPlaceholder,
    );
    if (photoBytes != null && photoBytes.isNotEmpty) {
      final codec = await ui.instantiateImageCodec(photoBytes, targetWidth: 72);
      final frameImage = await codec.getNextFrame();
      final image = frameImage.image;
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(photoRect, const Radius.circular(4)),
      );
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        photoRect,
        Paint(),
      );
      canvas.restore();
      image.dispose();
    }
    canvas.drawCircle(
      photoPinDot,
      10,
      Paint()..color = AppColors.pin,
    );
    return _toPng(recorder, size);
  }

  static Future<Uint8List> _paintSpotChip(String label, {required bool selected}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = Size(336, 80);
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 8, 336, 64),
      const Radius.circular(32),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = selected ? AppColors.brownButton : AppColors.brown,
    );
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: AppColors.onBrown,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 280);
    painter.paint(canvas, Offset(28, 24));
    return _toPng(recorder, size);
  }

  static Future<Uint8List> _paintCurrentLocation() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = Size(84, 84);
    const center = Offset(42, 42);
    canvas.drawCircle(
      center,
      40,
      Paint()..color = const Color(0x334285F4),
    );
    canvas.drawCircle(center, 22, Paint()..color = AppColors.white);
    canvas.drawCircle(center, 16, Paint()..color = const Color(0xFF4285F4));
    return _toPng(recorder, size);
  }

  static Future<Uint8List> _toPng(ui.PictureRecorder recorder, Size size) async {
    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }
}
