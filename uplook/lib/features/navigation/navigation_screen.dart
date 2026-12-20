import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/checkpoint.dart';
import '../../core/models/geo_point.dart';
import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../route_setup/route_plan_provider.dart';
import 'help_sheet.dart';
import 'navigation_providers.dart';
import 'tools_sheet.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 探索フェーズ。見本写真・方角・距離・ヘルプを扱う。
class NavigationScreen extends ConsumerStatefulWidget {
  const NavigationScreen({super.key});

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  StreamSubscription<LocationFix>? _fixSub;
  StreamSubscription<double?>? _headingSub;
  LocationFix _fix = const LocationFix(latitude: 41.7660, longitude: 140.7100);
  double? _compassHeading;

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
      ref
          .read(navigationProgressProvider.notifier)
          .startFromPlan(plan, from: fallback);
      ref.read(helpCountProvider.notifier).reset();
      _startSensors(fallback);
    });
  }

  @override
  void dispose() {
    _fixSub?.cancel();
    _headingSub?.cancel();
    super.dispose();
  }

  void _startSensors(GeoPoint fallback) {
    if (_inWidgetTest) {
      setState(() {
        _fix = LocationFix(
          latitude: fallback.latitude,
          longitude: fallback.longitude,
          heading: 0,
        );
        _compassHeading = 0;
      });
      return;
    }

    final location = ref.read(locationServiceProvider);
    _fixSub = location.watchFixes(fallback: fallback).listen((fix) {
      if (!mounted) {
        return;
      }
      setState(() => _fix = fix);
    });
    _headingSub = location.watchHeading().listen((heading) {
      if (!mounted) {
        return;
      }
      setState(() => _compassHeading = heading);
    });
  }

  Future<void> _openTools() async {
    final progress = ref.read(navigationProgressProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return ToolsSheet(
          progress: progress,
          helpCount: ref.read(helpCountProvider),
          onEndGuidance: () async {
            final confirmed = await showDialog<bool>(
              context: sheetContext,
              builder: (dialogContext) {
                return AlertDialog(
                  backgroundColor: AppColors.surfaceCard,
                  title: const Text('案内を終了しますか？'),
                  content: const Text('探索をやめて地図に戻ります。'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('続ける'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: const Text('終了する'),
                    ),
                  ],
                );
              },
            );
            if (confirmed == true && sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
              if (mounted) {
                context.go(AppRoutes.map);
              }
            }
          },
        );
      },
    );
  }

  Future<void> _openHelp() async {
    ref.read(helpCountProvider.notifier).increment();
    final progress = ref.read(navigationProgressProvider);
    final guidance = ref
        .read(locationServiceProvider)
        .guidanceTo(
          from: _fix,
          target: progress.current,
          compassHeading: _compassHeading,
        );
    final hint = progress.plan.stepHints.isNotEmpty
        ? progress.plan.stepHints.first
        : '${guidance.directionLabel}の方向へ進んでみてください。';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return HelpSheet(
          plan: progress.plan,
          currentIndex: progress.currentIndex,
          fix: _fix,
          hint: hint,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(navigationProgressProvider);
    final target = progress.current;
    final guidance = ref
        .read(locationServiceProvider)
        .guidanceTo(
          from: _fix,
          target: target,
          compassHeading: _compassHeading,
        );
    final textTheme = Theme.of(context).textTheme;
    final photoUrl = _inWidgetTest
        ? null
        : ref.read(streetViewServiceProvider).imageUrl(target);

    return Scaffold(
      appBar: AppBar(
        title: const Text('探索フェーズ'),
        leading: IconButton(
          tooltip: '戻る',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.map);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  progress.isLast ? '最終チェックポイントです' : '次のチェックポイントを目指そう',
                  style: textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  progress.progressLabel,
                  style: textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.rotate(
                    angle: guidance.arrowTurns * 2 * math.pi,
                    child: Icon(
                      Icons.navigation,
                      size: 36,
                      color: AppColors.brownButton,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    guidance.summary,
                    style: textTheme.headlineMedium?.copyWith(fontSize: 30),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _SamplePhotoCard(
                      key: ValueKey(target.id),
                      checkpoint: target,
                      imageUrl: photoUrl,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'この景色が見える方向へ進んでください',
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              _ActionBar(
                onTools: _openTools,
                onCamera: () => context.push(AppRoutes.camera),
                onHelp: _openHelp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SamplePhotoCard extends StatefulWidget {
  const _SamplePhotoCard({
    super.key,
    required this.checkpoint,
    required this.imageUrl,
  });

  final Checkpoint checkpoint;
  final String? imageUrl;

  @override
  State<_SamplePhotoCard> createState() => _SamplePhotoCardState();
}

class _SamplePhotoCardState extends State<_SamplePhotoCard> {
  bool _failed = false;

  @override
  void didUpdateWidget(covariant _SamplePhotoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _failed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 4,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ColoredBox(
                  color: AppColors.photoPlaceholder,
                  child: _photo(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.checkpoint.targetViewLabel,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photo() {
    if (widget.imageUrl == null || _failed) {
      return const _PhotoFallback();
    }
    return Image.network(
      widget.imageUrl!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (context, child, frame, sync) {
        if (sync || frame != null) {
          return child;
        }
        return const Center(
          child: CircularProgressIndicator(color: AppColors.brownButton),
        );
      },
      loadingBuilder: (context, child, progress) {
        if (progress == null) {
          return child;
        }
        return const Center(
          child: CircularProgressIndicator(color: AppColors.brownButton),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_failed) {
            setState(() => _failed = true);
          }
        });
        return const _PhotoFallback();
      },
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.landscape_outlined,
            size: 56,
            color: AppColors.textSecondary,
          ),
          SizedBox(height: 8),
          Text('見本写真を表示できません'),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.onTools,
    required this.onCamera,
    required this.onHelp,
  });

  final VoidCallback onTools;
  final VoidCallback onCamera;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _RoundAction(
          icon: Icons.work_outline,
          label: 'ツール',
          size: 56,
          onTap: onTools,
        ),
        _RoundAction(
          icon: Icons.photo_camera_outlined,
          label: 'カメラ起動',
          size: 84,
          filled: true,
          onTap: onCamera,
        ),
        _RoundAction(
          icon: Icons.help_outline,
          label: '迷った？',
          size: 56,
          onTap: onHelp,
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.size,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: filled ? AppColors.brownButton : AppColors.surfaceButton,
              shape: const CircleBorder(),
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  color: AppColors.onBrown,
                  size: filled ? 36 : 26,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
