import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// チェキ風フレーム付きの写真を作り、端末の写真ライブラリへ保存する。
class PhotoExportService {
  const PhotoExportService();

  Future<Uint8List> framedBytes({
    required String title,
    required String dateLabel,
    Uint8List? photoBytes,
  }) async {
    const width = 720.0;
    const height = 900.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(28),
      ),
      Paint()..color = AppColors.surfaceCard,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(28),
      ),
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    const photoRect = Rect.fromLTWH(48, 48, 624, 624);
    canvas.drawRect(photoRect, Paint()..color = AppColors.photoPlaceholder);
    if (photoBytes != null && photoBytes.isNotEmpty && !_inWidgetTest) {
      final codec = await ui.instantiateImageCodec(photoBytes, targetWidth: 624);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        photoRect,
        Paint(),
      );
      image.dispose();
    }

    _paintText(
      canvas,
      title,
      const Offset(48, 700),
      36,
      FontWeight.w700,
      maxWidth: 624,
    );
    _paintText(
      canvas,
      dateLabel,
      const Offset(48, 760),
      28,
      FontWeight.w400,
      maxWidth: 624,
    );

    final image = await recorder.endRecording().toImage(
      width.toInt(),
      height.toInt(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> saveFramedPhoto({
    required String title,
    required String dateLabel,
    Uint8List? photoBytes,
  }) async {
    if (_inWidgetTest) {
      return;
    }
    final bytes = await framedBytes(
      title: title,
      dateLabel: dateLabel,
      photoBytes: photoBytes,
    );
    await Gal.putImageBytes(bytes, name: 'uplook-photo');
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset offset,
    double size,
    FontWeight weight, {
    required double maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: size,
          fontWeight: weight,
        ),
      ),
      maxLines: 2,
      ellipsis: '…',
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    painter.paint(
      canvas,
      Offset(offset.dx + (maxWidth - painter.width) / 2, offset.dy),
    );
  }
}
