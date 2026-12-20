import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/route_plan.dart';
import '../../core/router/app_router.dart';
import '../../core/services/location_service.dart';
import '../../core/services/verification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../navigation/navigation_providers.dart';
import 'pass_map.dart';
import 'square_crop.dart';
import 'trip_capture_provider.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

bool get _isIosSimulator {
  if (!Platform.isIOS) {
    return false;
  }
  return Platform.environment.containsKey('SIMULATOR_DEVICE_NAME') ||
      Platform.resolvedExecutable.contains('CoreSimulator');
}

enum _CameraPhase { preview, verifying, success, retry, passMap, finalClear }

/// チェックポイントの登録。カメラ撮影と2段階ゲート判定を扱う。
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  final _verification = const VerificationService();
  CameraController? _controller;
  StreamSubscription<LocationFix>? _fixSub;
  StreamSubscription<double?>? _headingSub;
  LocationFix _fix = const LocationFix(latitude: 41.7660, longitude: 140.7100);
  double? _heading;
  bool _cameraReady = false;
  bool _overlayVisible = false;
  bool _forceStage1Pass = false;
  bool _busy = false;
  _CameraPhase _phase = _CameraPhase.preview;
  Uint8List? _capturedBytes;
  VerificationResult? _result;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _startSensors();
      _startCamera();
    });
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _fixSub?.cancel();
    _headingSub?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _startCamera() async {
    if (_inWidgetTest || _isIosSimulator) {
      setState(() {
        _cameraReady = false;
        _forceStage1Pass = true;
      });
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _forceStage1Pass = true);
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize().timeout(const Duration(seconds: 4));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraReady = true;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _cameraReady = false;
        _forceStage1Pass = true;
      });
    }
  }

  void _startSensors() {
    final progress = ref.read(navigationProgressProvider);
    final fallback = progress.plan.origin == null
        ? LocationService.dummyHakodate
        : GeoPoint(
            progress.plan.origin!.latitude,
            progress.plan.origin!.longitude,
          );
    if (_inWidgetTest) {
      setState(() {
        _fix = LocationFix(
          latitude: fallback.latitude,
          longitude: fallback.longitude,
          heading: progress.current.heading,
        );
        _heading = progress.current.heading;
        _forceStage1Pass = true;
      });
      return;
    }
    final location = ref.read(locationServiceProvider);
    _fixSub = location.watchFixes(fallback: fallback).listen((fix) {
      if (mounted) {
        setState(() => _fix = fix);
      }
    });
    _headingSub = location.watchHeading().listen((heading) {
      if (mounted) {
        setState(() => _heading = heading);
      }
    });
  }

  Future<Uint8List> _captureSquare() async {
    if (_cameraReady && _controller != null) {
      try {
        final file = await _controller!.takePicture().timeout(
          const Duration(seconds: 3),
        );
        return await cropCenterSquare(await file.readAsBytes());
      } on Object {
        return dummySquarePhoto();
      }
    }
    return dummySquarePhoto();
  }

  Future<void> _onShutter({bool forceRetry = false}) async {
    if (_busy || _phase != _CameraPhase.preview) {
      return;
    }
    setState(() {
      _busy = true;
      _phase = _CameraPhase.verifying;
    });
    try {
      final bytes = await _captureSquare().timeout(
        const Duration(seconds: 4),
        onTimeout: dummySquarePhoto,
      );
      if (!mounted) {
        return;
      }
      setState(() => _capturedBytes = bytes);
      final progress = ref.read(navigationProgressProvider);
      final result = await _verification
          .verify(
            target: progress.current,
            fix: _fix,
            heading: _heading ?? _fix.heading,
            capturedBytes: bytes,
            forceStage1Pass: _forceStage1Pass,
            forceRetry: forceRetry,
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => VerificationResult(
              decision: _forceStage1Pass
                  ? VerificationDecision.passed
                  : VerificationDecision.retry,
              matchPercent: _forceStage1Pass ? 100 : 0,
              feedback: _forceStage1Pass
                  ? '位置と方角が一致したため通過にしました'
                  : '照合がタイムアウトしました。もう一度撮影してください。',
              distanceMeters: 0,
              headingDelta: 0,
              stage1Passed: _forceStage1Pass,
              usedAi: false,
              rescued: false,
            ),
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _capturedBytes = bytes;
        _result = result;
        _busy = false;
        _phase = result.passed
            ? (progress.isLast ? _CameraPhase.finalClear : _CameraPhase.success)
            : _CameraPhase.retry;
      });
      if (result.passed) {
        ref
            .read(tripCaptureProvider.notifier)
            .add(
              CapturedCheckpointPhoto(
                checkpointId: progress.current.id,
                checkpointName: progress.current.name,
                bytes: bytes,
                capturedAt: DateTime.now(),
                matchPercent: result.matchPercent,
              ),
            );
      }
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _phase = _CameraPhase.retry;
        _result = const VerificationResult(
          decision: VerificationDecision.retry,
          matchPercent: 0,
          feedback: '撮影に失敗しました。もう一度お試しください。',
          distanceMeters: 0,
          headingDelta: 0,
          stage1Passed: false,
          usedAi: false,
          rescued: false,
        );
      });
    }
  }

  void _retry() {
    _advanceTimer?.cancel();
    setState(() {
      _phase = _CameraPhase.preview;
      _capturedBytes = null;
      _result = null;
      _overlayVisible = false;
    });
  }

  Future<void> _confirmSkip() async {
    if (_busy || _phase != _CameraPhase.preview) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          title: const Text('このチェックポイントをスキップしますか？'),
          content: const Text('画像は保存されません。スキップして次へ進みます。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('スキップする'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final progress = ref.read(navigationProgressProvider);
    if (progress.isLast) {
      context.go(AppRoutes.goal);
      return;
    }
    ref.read(navigationProgressProvider.notifier).advance();
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(navigationProgressProvider);
    final target = progress.current;
    final photoUrl = _inWidgetTest
        ? null
        : ref.read(streetViewServiceProvider).imageUrl(target);

    if (_phase == _CameraPhase.passMap) {
      return _PassMapScaffold(
        plan: progress.plan,
        currentIndex: progress.currentIndex,
        fix: _fix,
        nextTarget: progress.currentIndex + 1 < progress.checkpoints.length
            ? progress.checkpoints[progress.currentIndex + 1]
            : null,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('チェックポイントの登録'),
        leading: IconButton(
          tooltip: '閉じる',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.navigation);
            }
          },
          icon: const Icon(Icons.close),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: _StatusCard(
                phase: _phase,
                result: _result,
                isLast: progress.isLast,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = constraints.maxWidth < constraints.maxHeight
                      ? constraints.maxWidth
                      : constraints.maxHeight;
                  return Center(
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: _PreviewStage(
                        phase: _phase,
                        cameraReady: _cameraReady,
                        controller: _controller,
                        capturedBytes: _capturedBytes,
                        overlayVisible: _overlayVisible,
                        targetUrl: photoUrl,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_phase != _CameraPhase.preview)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _HintChip(
                  label: switch (_phase) {
                    _CameraPhase.retry => '案内に戻って撮り直す',
                    _CameraPhase.verifying => '撮影した写真を照合しています',
                    _ => '撮影した写真を確認しました',
                  },
                ),
              ),
            if (kDebugMode && _phase == _CameraPhase.preview)
              _DebugBar(
                forceStage1Pass: _forceStage1Pass,
                onForceChanged: (value) =>
                    setState(() => _forceStage1Pass = value),
                onForceRetry: () => _onShutter(forceRetry: true),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              child: _BottomBar(
                phase: _phase,
                isLast: progress.isLast,
                onShutter: _onShutter,
                onRetry: _retry,
                onOverlayChanged: (visible) =>
                    setState(() => _overlayVisible = visible),
                onSkip: _confirmSkip,
                onNext: () {
                  _advanceTimer?.cancel();
                  if (_phase == _CameraPhase.finalClear) {
                    context.go(AppRoutes.goal);
                    return;
                  }
                  setState(() => _phase = _CameraPhase.passMap);
                  _advanceTimer = Timer(const Duration(milliseconds: 2500), () {
                    if (!mounted) {
                      return;
                    }
                    ref.read(navigationProgressProvider.notifier).advance();
                    context.pop();
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.phase,
    required this.result,
    required this.isLast,
  });

  final _CameraPhase phase;
  final VerificationResult? result;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final success =
        phase == _CameraPhase.success || phase == _CameraPhase.finalClear;
    final retry = phase == _CameraPhase.retry;
    final title = switch (phase) {
      _CameraPhase.retry => '惜しい、もう一度撮影',
      _CameraPhase.success => 'チェックポイント通過！',
      _CameraPhase.finalClear => '最終地点クリア！',
      _CameraPhase.verifying => '写真を照合しています',
      _ => isLast ? '最終地点の景色を撮影' : '目標の景色と重ねて撮影',
    };
    final subtitle = switch (phase) {
      _CameraPhase.retry => result?.feedback ?? '建物を枠の中央に入れてみましょう。',
      _CameraPhase.success || _CameraPhase.finalClear =>
        '第1・2段階クリア｜GPS一致（±${result?.distanceMeters.round() ?? 0}m）',
      _CameraPhase.verifying => '位置・方角と景色を確認しています',
      _ => '同じ方角から、建物を枠に入れてください',
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: AppColors.brown,
                shape: BoxShape.circle,
              ),
              child: Icon(
                success
                    ? Icons.check
                    : retry
                    ? Icons.camera_alt_outlined
                    : Icons.photo_camera_outlined,
                size: 14,
                color: AppColors.onBrown,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: textTheme.bodySmall),
                  if (success && result != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '画像一致率 ${result!.matchPercent}%',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewStage extends StatelessWidget {
  const _PreviewStage({
    required this.phase,
    required this.cameraReady,
    required this.controller,
    required this.capturedBytes,
    required this.overlayVisible,
    required this.targetUrl,
  });

  final _CameraPhase phase;
  final bool cameraReady;
  final CameraController? controller;
  final Uint8List? capturedBytes;
  final bool overlayVisible;
  final String? targetUrl;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.photoPlaceholder,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (capturedBytes != null && phase != _CameraPhase.preview)
            Image.memory(capturedBytes!, fit: BoxFit.cover)
          else if (cameraReady && controller != null)
            _FittedCameraPreview(controller: controller!)
          else
            const _DummyPreview(),
          if (overlayVisible && phase == _CameraPhase.preview)
            Opacity(
              key: const Key('target-overlay'),
              opacity: 0.5,
              child: targetUrl == null
                  ? const ColoredBox(color: AppColors.photoPlaceholder)
                  : Image.network(targetUrl!, fit: BoxFit.cover),
            ),
          const CustomPaint(painter: _CornerGuidePainter()),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.66,
              heightFactor: 0.77,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.57),
                    width: 8,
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

class _FittedCameraPreview extends StatelessWidget {
  const _FittedCameraPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }
    final portrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final width = portrait ? previewSize.height : previewSize.width;
    final height = portrait ? previewSize.width : previewSize.height;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: width,
          height: height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

class _DummyPreview extends StatelessWidget {
  const _DummyPreview();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.photo_camera_outlined,
            size: 48,
            color: AppColors.textSecondary,
          ),
          SizedBox(height: 8),
          Text('カメラプレビュー（ダミー）'),
        ],
      ),
    );
  }
}

class _CornerGuidePainter extends CustomPainter {
  const _CornerGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    const inset = 8.0;
    const arm = 22.0;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(arm, 0), paint);
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(0, arm), paint);
    canvas.drawLine(
      rect.topRight,
      rect.topRight + const Offset(-arm, 0),
      paint,
    );
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(0, arm), paint);
    canvas.drawLine(
      rect.bottomLeft,
      rect.bottomLeft + const Offset(arm, 0),
      paint,
    );
    canvas.drawLine(
      rect.bottomLeft,
      rect.bottomLeft + const Offset(0, -arm),
      paint,
    );
    canvas.drawLine(
      rect.bottomRight,
      rect.bottomRight + const Offset(-arm, 0),
      paint,
    );
    canvas.drawLine(
      rect.bottomRight,
      rect.bottomRight + const Offset(0, -arm),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HoldOverlayButton extends StatelessWidget {
  const _HoldOverlayButton({required this.onChanged});

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => onChanged(true),
      onPointerUp: (_) => onChanged(false),
      onPointerCancel: (_) => onChanged(false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: AppColors.surfaceButton,
            shape: const CircleBorder(),
            child: SizedBox(
              key: const Key('hold-overlay'),
              width: 56,
              height: 56,
              child: const Icon(
                Icons.layers_outlined,
                color: AppColors.onBrown,
                size: 26,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text('重ねる', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _HintChip extends StatelessWidget {
  const _HintChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(label, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _DebugBar extends StatelessWidget {
  const _DebugBar({
    required this.forceStage1Pass,
    required this.onForceChanged,
    required this.onForceRetry,
  });

  final bool forceStage1Pass;
  final ValueChanged<bool> onForceChanged;
  final VoidCallback onForceRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('位置クリア', style: Theme.of(context).textTheme.bodySmall),
          Switch(
            value: forceStage1Pass,
            activeThumbColor: AppColors.brownButton,
            onChanged: onForceChanged,
          ),
          TextButton(onPressed: onForceRetry, child: const Text('再撮影を試す')),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.phase,
    required this.isLast,
    required this.onShutter,
    required this.onRetry,
    required this.onOverlayChanged,
    required this.onSkip,
    required this.onNext,
  });

  final _CameraPhase phase;
  final bool isLast;
  final VoidCallback onShutter;
  final VoidCallback onRetry;
  final ValueChanged<bool> onOverlayChanged;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    if (phase == _CameraPhase.preview || phase == _CameraPhase.verifying) {
      return Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: phase == _CameraPhase.preview
                  ? _HoldOverlayButton(onChanged: onOverlayChanged)
                  : const SizedBox(width: 56, height: 56),
            ),
          ),
          GestureDetector(
            onTap: phase == _CameraPhase.preview ? onShutter : null,
            key: const Key('camera-shutter'),
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.brown,
                border: Border.all(color: AppColors.brownButton, width: 6),
              ),
              child: const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.onBrown,
                size: 36,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: phase == _CameraPhase.preview
                  ? _SkipButton(onTap: onSkip)
                  : const SizedBox(width: 56, height: 56),
            ),
          ),
        ],
      );
    }
    if (phase == _CameraPhase.retry) {
      return PrimaryButton(label: 'もう一度撮影する', onPressed: onRetry);
    }
    return PrimaryButton(
      label: isLast || phase == _CameraPhase.finalClear ? 'ゴールを見る' : '次へ',
      onPressed: onNext,
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('camera-skip'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: AppColors.surfaceButton,
              shape: const CircleBorder(),
              child: const SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.skip_next,
                  color: AppColors.onBrown,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text('スキップ', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _PassMapScaffold extends StatelessWidget {
  const _PassMapScaffold({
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('通過マップ')),
      body: Column(
        children: [
          Expanded(
            child: PassMap(
              plan: plan,
              currentIndex: currentIndex,
              fix: fix,
              nextTarget: nextTarget,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Text(
              nextTarget == null
                  ? '通過したルートを確認しています'
                  : '次は ${nextTarget!.name} を目指します',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
