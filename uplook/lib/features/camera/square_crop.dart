import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../core/theme/app_colors.dart';

/// 撮影画像を中央の 1:1 正方形へ切り出す。
Future<Uint8List> cropCenterSquare(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final size = image.width < image.height ? image.width : image.height;
  final left = ((image.width - size) / 2).round();
  final top = ((image.height - size) / 2).round();

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(
      left.toDouble(),
      top.toDouble(),
      size.toDouble(),
      size.toDouble(),
    ),
    ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    ui.Paint(),
  );
  final cropped = await recorder.endRecording().toImage(size, size);
  final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  cropped.dispose();
  if (data == null) {
    return bytes;
  }
  return data.buffer.asUint8List();
}

/// カメラが使えないときのダミー正方形画像。
Future<Uint8List> dummySquarePhoto() async {
  const size = 600;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 600, 600),
    ui.Paint()..color = AppColors.mapSurface,
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 360, 600, 240),
    ui.Paint()..color = AppColors.border,
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(80, 180, 200, 220),
    ui.Paint()..color = AppColors.brown,
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(320, 140, 180, 260),
    ui.Paint()..color = AppColors.brownButton,
  );
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
