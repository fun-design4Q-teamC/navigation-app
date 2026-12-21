import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('TestWidgetsFlutterBinding');
}

/// 起動時に筆記体の「uplook」を書き順どおりに浮かび上がらせる。
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _drawController;
  late final AnimationController _lingerController;
  late final AnimationController _fadeController;
  late final Animation<double> _draw;
  late final Animation<double> _fade;
  _WordInk? _wordInk;
  late final Future<void> _inkReady;

  @override
  void initState() {
    super.initState();
    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _lingerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _draw = CurvedAnimation(parent: _drawController, curve: Curves.easeInOut);
    _fade = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _inkReady = _prepareWordInk();
    _run();
  }

  Future<void> _prepareWordInk() async {
    if (_inWidgetTest) {
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    try {
      final ink = await _WordInk.render().timeout(const Duration(seconds: 2));
      if (!mounted) {
        ink.dispose();
        return;
      }
      setState(() => _wordInk = ink);
    } catch (_) {}
  }

  Future<void> _run() async {
    try {
      await _inkReady.timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (!mounted) {
      return;
    }
    await _drawController.forward();
    await _lingerController.forward();
    if (!mounted) {
      return;
    }
    await _fadeController.forward();
    if (!mounted) {
      return;
    }
    context.go(AppRoutes.map);
  }

  @override
  void dispose() {
    _drawController.dispose();
    _lingerController.dispose();
    _fadeController.dispose();
    _wordInk?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.brown,
      child: FadeTransition(
        opacity: _fade,
        child: Scaffold(
          backgroundColor: AppColors.brown,
          body: Center(
            child: AnimatedBuilder(
              animation: _draw,
              builder: (context, child) {
                return CustomPaint(
                  size: const Size(300, 140),
                  painter: _UplookWriteOnPainter(
                    progress: _draw.value,
                    wordInk: _wordInk,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WordInk {
  _WordInk({
    required this.image,
    required this.pixels,
    required this.width,
    required this.height,
  });

  final ui.Image image;
  final ByteData pixels;
  final int width;
  final int height;

  static const _style = TextStyle(
    fontFamily: 'GreatVibes',
    fontSize: 72,
    height: 1.1,
    color: AppColors.background,
  );

  static Future<_WordInk> render() async {
    final textPainter = TextPainter(
      text: const TextSpan(text: 'uplook', style: _style),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = ui.PictureRecorder();
    textPainter.paint(Canvas(recorder), Offset.zero);
    final image = await recorder.endRecording().toImage(
      textPainter.width.ceil(),
      textPainter.height.ceil(),
    );
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return _WordInk(
      image: image,
      pixels: pixels!,
      width: image.width,
      height: image.height,
    );
  }

  bool _isInk(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) {
      return false;
    }
    final alpha = pixels.getUint8((y * width + x) * 4 + 3);
    return alpha > 80;
  }

  /// 近くの文字インクのうち、線の中心に近い位置へ寄せる。
  Offset snapToStroke(Offset local) {
    const searchRadius = 16;
    final nearest = _nearestInk(local, searchRadius);
    if (nearest == null) {
      return local;
    }

    const centerRadius = 7;
    var best = nearest;
    var bestScore = _strokeCenterScore(nearest.dx.round(), nearest.dy.round());
    final nx = nearest.dx.round();
    final ny = nearest.dy.round();
    for (var y = ny - centerRadius; y <= ny + centerRadius; y++) {
      for (var x = nx - centerRadius; x <= nx + centerRadius; x++) {
        if (!_isInk(x, y)) {
          continue;
        }
        final score = _strokeCenterScore(x, y);
        if (score > bestScore) {
          bestScore = score;
          best = Offset(x.toDouble(), y.toDouble());
        }
      }
    }
    return best;
  }

  Offset? _nearestInk(Offset local, int radius) {
    final cx = local.dx.round();
    final cy = local.dy.round();
    var bestDist = double.infinity;
    Offset? best;
    for (var y = cy - radius; y <= cy + radius; y++) {
      for (var x = cx - radius; x <= cx + radius; x++) {
        if (!_isInk(x, y)) {
          continue;
        }
        final dx = x - local.dx;
        final dy = y - local.dy;
        final dist = dx * dx + dy * dy;
        if (dist < bestDist) {
          bestDist = dist;
          best = Offset(x.toDouble(), y.toDouble());
        }
      }
    }
    return best;
  }

  /// 周囲の余白までの距離が大きいほど、線の中心に近い。
  double _strokeCenterScore(int x, int y) {
    const radius = 6;
    var minDist = radius.toDouble();
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        if (_isInk(x + dx, y + dy)) {
          continue;
        }
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist < minDist) {
          minDist = dist;
        }
      }
    }
    return minDist;
  }

  void dispose() {
    image.dispose();
  }
}

class _UplookWriteOnPainter extends CustomPainter {
  const _UplookWriteOnPainter({
    required this.progress,
    required this.wordInk,
  });

  final double progress;
  final _WordInk? wordInk;

  static const _textStyle = TextStyle(
    fontFamily: 'GreatVibes',
    fontSize: 72,
    height: 1.1,
    color: AppColors.background,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: const TextSpan(text: 'uplook', style: _textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final origin = Offset(
      (size.width - textPainter.width) / 2,
      (size.height - textPainter.height) / 2,
    );

    if (progress >= 1) {
      textPainter.paint(canvas, origin);
      return;
    }
    if (progress <= 0) {
      return;
    }

    final strokes = _writingStrokes(origin, textPainter.size);
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());
    textPainter.paint(canvas, origin);
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.dstIn);
    _revealAlongStrokes(
      canvas,
      strokes,
      progress,
      textPainter.height * 0.38,
    );
    canvas.restore();
    canvas.restore();

    _drawPenTip(canvas, strokes, progress, origin);
  }

  void _revealAlongStrokes(
    Canvas canvas,
    Path strokes,
    double progress,
    double strokeWidth,
  ) {
    final mask = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.white
      ..isAntiAlias = true
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8);
    final metrics = strokes.computeMetrics().toList();
    final total = metrics.fold<double>(0, (sum, metric) => sum + metric.length);
    var remaining = total * progress;
    for (final metric in metrics) {
      if (remaining <= 0) {
        break;
      }
      final take = remaining.clamp(0.0, metric.length).toDouble();
      canvas.drawPath(metric.extractPath(0, take), mask);
      remaining -= metric.length;
    }
  }

  void _drawPenTip(
    Canvas canvas,
    Path strokes,
    double progress,
    Offset origin,
  ) {
    final metrics = strokes.computeMetrics().toList();
    final total = metrics.fold<double>(0, (sum, metric) => sum + metric.length);
    var remaining = total * progress;
    for (final metric in metrics) {
      if (remaining <= metric.length) {
        final tangent = metric.getTangentForOffset(remaining);
        if (tangent == null) {
          return;
        }
        var tip = tangent.position;
        final ink = wordInk;
        if (ink != null) {
          tip = origin + ink.snapToStroke(tip - origin);
        }
        canvas.drawCircle(
          tip,
          7.5,
          Paint()
            ..color = AppColors.background.withValues(alpha: 0.28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawCircle(
          tip,
          2.4,
          Paint()..color = AppColors.background.withValues(alpha: 0.92),
        );
        return;
      }
      remaining -= metric.length;
    }
  }

  /// Great Vibes の「uplook」を、筆記体の書き順でなぞる中心線。
  Path _writingStrokes(Offset origin, Size textSize) {
    Offset p(double x, double y) => Offset(
      origin.dx + textSize.width * x,
      origin.dy + textSize.height * y,
    );

    final path = Path();

    // u: 左の入りから碗を描き、右肩へつなぐ
    path.moveTo(p(0.045, 0.43).dx, p(0.045, 0.43).dy);
    path.cubicTo(
      p(0.02, 0.52).dx,
      p(0.02, 0.52).dy,
      p(0.03, 0.64).dx,
      p(0.03, 0.64).dy,
      p(0.09, 0.67).dx,
      p(0.09, 0.67).dy,
    );
    path.cubicTo(
      p(0.15, 0.69).dx,
      p(0.15, 0.69).dy,
      p(0.175, 0.58).dx,
      p(0.175, 0.58).dy,
      p(0.175, 0.43).dx,
      p(0.175, 0.43).dy,
    );
    path.quadraticBezierTo(
      p(0.19, 0.50).dx,
      p(0.19, 0.50).dy,
      p(0.225, 0.52).dx,
      p(0.225, 0.52).dy,
    );

    // p: 縦画を下ろしてから碗を描く
    path.cubicTo(
      p(0.23, 0.68).dx,
      p(0.23, 0.68).dy,
      p(0.20, 0.84).dx,
      p(0.20, 0.84).dy,
      p(0.185, 0.92).dx,
      p(0.185, 0.92).dy,
    );
    path.quadraticBezierTo(
      p(0.21, 0.94).dx,
      p(0.21, 0.94).dy,
      p(0.235, 0.78).dx,
      p(0.235, 0.78).dy,
    );
    path.quadraticBezierTo(
      p(0.25, 0.60).dx,
      p(0.25, 0.60).dy,
      p(0.255, 0.48).dx,
      p(0.255, 0.48).dy,
    );
    path.cubicTo(
      p(0.30, 0.38).dx,
      p(0.30, 0.38).dy,
      p(0.37, 0.42).dx,
      p(0.37, 0.42).dy,
      p(0.355, 0.56).dx,
      p(0.355, 0.56).dy,
    );
    path.cubicTo(
      p(0.34, 0.66).dx,
      p(0.34, 0.66).dy,
      p(0.28, 0.66).dx,
      p(0.28, 0.66).dy,
      p(0.30, 0.56).dx,
      p(0.30, 0.56).dy,
    );
    path.quadraticBezierTo(
      p(0.34, 0.58).dx,
      p(0.34, 0.58).dy,
      p(0.40, 0.54).dx,
      p(0.40, 0.54).dy,
    );

    // l: 高いループを上がって戻る
    path.cubicTo(
      p(0.44, 0.42).dx,
      p(0.44, 0.42).dy,
      p(0.47, 0.22).dx,
      p(0.47, 0.22).dy,
      p(0.50, 0.13).dx,
      p(0.50, 0.13).dy,
    );
    path.cubicTo(
      p(0.53, 0.10).dx,
      p(0.53, 0.10).dy,
      p(0.545, 0.18).dx,
      p(0.545, 0.18).dy,
      p(0.52, 0.32).dx,
      p(0.52, 0.32).dy,
    );
    path.cubicTo(
      p(0.49, 0.50).dx,
      p(0.49, 0.50).dy,
      p(0.475, 0.64).dx,
      p(0.475, 0.64).dy,
      p(0.51, 0.66).dx,
      p(0.51, 0.66).dy,
    );
    path.quadraticBezierTo(
      p(0.545, 0.62).dx,
      p(0.545, 0.62).dy,
      p(0.575, 0.52).dx,
      p(0.575, 0.52).dy,
    );

    // o
    path.cubicTo(
      p(0.575, 0.40).dx,
      p(0.575, 0.40).dy,
      p(0.62, 0.38).dx,
      p(0.62, 0.38).dy,
      p(0.655, 0.46).dx,
      p(0.655, 0.46).dy,
    );
    path.cubicTo(
      p(0.685, 0.56).dx,
      p(0.685, 0.56).dy,
      p(0.66, 0.67).dx,
      p(0.66, 0.67).dy,
      p(0.615, 0.66).dx,
      p(0.615, 0.66).dy,
    );
    path.cubicTo(
      p(0.575, 0.65).dx,
      p(0.575, 0.65).dy,
      p(0.575, 0.50).dx,
      p(0.575, 0.50).dy,
      p(0.61, 0.46).dx,
      p(0.61, 0.46).dy,
    );
    path.quadraticBezierTo(
      p(0.65, 0.52).dx,
      p(0.65, 0.52).dy,
      p(0.70, 0.52).dx,
      p(0.70, 0.52).dy,
    );

    // o
    path.cubicTo(
      p(0.705, 0.40).dx,
      p(0.705, 0.40).dy,
      p(0.75, 0.38).dx,
      p(0.75, 0.38).dy,
      p(0.785, 0.46).dx,
      p(0.785, 0.46).dy,
    );
    path.cubicTo(
      p(0.815, 0.56).dx,
      p(0.815, 0.56).dy,
      p(0.79, 0.67).dx,
      p(0.79, 0.67).dy,
      p(0.745, 0.66).dx,
      p(0.745, 0.66).dy,
    );
    path.cubicTo(
      p(0.705, 0.65).dx,
      p(0.705, 0.65).dy,
      p(0.705, 0.50).dx,
      p(0.705, 0.50).dy,
      p(0.74, 0.46).dx,
      p(0.74, 0.46).dy,
    );
    path.quadraticBezierTo(
      p(0.78, 0.52).dx,
      p(0.78, 0.52).dy,
      p(0.84, 0.52).dx,
      p(0.84, 0.52).dy,
    );

    // k: 高い縦画のあと、腕を払う
    path.cubicTo(
      p(0.87, 0.40).dx,
      p(0.87, 0.40).dy,
      p(0.90, 0.20).dx,
      p(0.90, 0.20).dy,
      p(0.925, 0.13).dx,
      p(0.925, 0.13).dy,
    );
    path.cubicTo(
      p(0.95, 0.10).dx,
      p(0.95, 0.10).dy,
      p(0.955, 0.20).dx,
      p(0.955, 0.20).dy,
      p(0.93, 0.36).dx,
      p(0.93, 0.36).dy,
    );
    path.cubicTo(
      p(0.905, 0.52).dx,
      p(0.905, 0.52).dy,
      p(0.89, 0.64).dx,
      p(0.89, 0.64).dy,
      p(0.92, 0.66).dx,
      p(0.92, 0.66).dy,
    );
    path.moveTo(p(0.915, 0.48).dx, p(0.915, 0.48).dy);
    path.quadraticBezierTo(
      p(0.95, 0.46).dx,
      p(0.95, 0.46).dy,
      p(0.97, 0.56).dx,
      p(0.97, 0.56).dy,
    );
    path.quadraticBezierTo(
      p(0.99, 0.66).dx,
      p(0.99, 0.66).dy,
      p(1.02, 0.54).dx,
      p(1.02, 0.54).dy,
    );

    return path;
  }

  @override
  bool shouldRepaint(covariant _UplookWriteOnPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.wordInk != wordInk;
  }
}
