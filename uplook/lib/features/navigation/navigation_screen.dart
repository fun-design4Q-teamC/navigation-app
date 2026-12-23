import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/geo_point.dart';
import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/services/guidance_alert_service.dart';
import '../../core/services/haptics_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/place_address_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/checkpoint_stage_layout.dart';
import '../camera/trip_capture_provider.dart';
import '../history/trip_history_provider.dart';
import '../route_setup/route_plan_provider.dart';
import 'help_sheet.dart';
import 'navigation_providers.dart';
import 'tools_sheet.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

enum _StopGuidanceChoice { recordAndEnd, endWithoutRecord, returnToGuidance }

/// ルート案内。見本写真・方角・距離・ヘルプを扱う。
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
  final _alerts = GuidanceAlertTracker();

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
      if (!ref.read(navigationSessionStartedProvider)) {
        ref
            .read(navigationProgressProvider.notifier)
            .startFromPlan(plan, from: fallback);
        ref.read(helpCountProvider.notifier).reset();
        ref.read(navigationSessionStartedProvider.notifier).markStarted();
        ref.read(tripClockProvider.notifier).markStarted();
        ref.read(earlyEndProvider.notifier).reset();
      }
      _startSensors(fallback);
      ref.read(notificationControllerProvider).requestPermission();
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
    _fixSub = location.watchFixes(fallback: fallback, background: true).listen((
      fix,
    ) {
      if (!mounted) {
        return;
      }
      setState(() => _fix = fix);
      _handleGuidanceAlerts(fix);
    });
    _headingSub = location.watchHeading().listen((heading) {
      if (!mounted) {
        return;
      }
      setState(() => _compassHeading = heading);
    });
  }

  Future<_StopGuidanceChoice?> _confirmStopGuidance() {
    return showDialog<_StopGuidanceChoice>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          title: const Text(
            '案内を中止しますか？',
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 49,
                child: FilledButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop(_StopGuidanceChoice.recordAndEnd),
                  child: const Text('ルートを記録して終了'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 49,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop(_StopGuidanceChoice.endWithoutRecord),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('記録せずに終了'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 49,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop(_StopGuidanceChoice.returnToGuidance),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('案内に戻る'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleStopChoice(_StopGuidanceChoice? choice) async {
    if (choice == null || choice == _StopGuidanceChoice.returnToGuidance) {
      return;
    }
    if (choice == _StopGuidanceChoice.endWithoutRecord) {
      _stopGuidance();
      return;
    }
    await _recordAndEnd();
  }

  Future<void> _recordAndEnd() async {
    final progress = ref.read(navigationProgressProvider);
    var name = progress.current.name;
    final address = await const PlaceAddressService().lookup(
      latitude: _fix.latitude,
      longitude: _fix.longitude,
    );
    if (address != null && address.isNotEmpty) {
      name = address;
    }
    if (!mounted) {
      return;
    }
    ref.read(earlyEndProvider.notifier).mark(
      EarlyEndLocation(
        latitude: _fix.latitude,
        longitude: _fix.longitude,
        name: name,
      ),
    );
    ref.read(navigationSessionStartedProvider.notifier).reset();
    ref.read(notificationControllerProvider).cancelGuidance();
    context.go(AppRoutes.goal);
  }

  void _handleGuidanceAlerts(LocationFix fix) {
    if (!fix.fromDevice) {
      return;
    }
    final progress = ref.read(navigationProgressProvider);
    final destination = progress.checkpoints.isEmpty
        ? progress.current
        : progress.checkpoints.last;
    final decision = _alerts.evaluate(
      fix: fix,
      current: progress.current,
      destination: destination,
      isLast: progress.isLast,
    );
    if (decision.approached) {
      ref.read(hapticsProvider).medium();
      ref.read(notificationControllerProvider).showCheckpointApproach();
    }
    if (decision.goalNearby) {
      ref.read(notificationControllerProvider).showGoalNearby();
    }
    if (decision.reminder) {
      ref.read(notificationControllerProvider).showGentleReminder();
    }
  }

  void _stopGuidance() {
    ref.read(navigationSessionStartedProvider.notifier).reset();
    ref.read(notificationControllerProvider).cancelGuidance();
    ref.read(tripCaptureProvider.notifier).reset();
    ref.read(tripClockProvider.notifier).reset();
    ref.read(earlyEndProvider.notifier).reset();
    context.go(AppRoutes.map);
  }

  Future<void> _openDetails() async {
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
            final choice = await _confirmStopGuidance();
            if (choice == null ||
                choice == _StopGuidanceChoice.returnToGuidance) {
              return;
            }
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
            if (mounted) {
              await _handleStopChoice(choice);
            }
          },
        );
      },
    );
  }

  Future<void> _openHelp() async {
    ref.read(hapticsProvider).light();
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
      enableDrag: false,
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
        : ref
              .read(streetViewServiceProvider)
              .imageUrl(
                target,
                heading: progress.viewHeading,
              );

    return Scaffold(
      appBar: AppBar(
        title: const Text('ルート案内'),
        leading: IconButton(
          tooltip: '案内を中止',
          onPressed: () async {
            final choice = await _confirmStopGuidance();
            if (mounted) {
              await _handleStopChoice(choice);
            }
          },
          icon: const Icon(Icons.close),
        ),
      ),
      body: SafeArea(
        child: CheckpointStageLayout(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                progress.isLast ? '最終チェックポイントです' : '次のチェックポイントを目指そう',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                progress.progressLabel,
                style: textTheme.bodyMedium,
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.rotate(
                    angle: guidance.arrowTurns * 2 * math.pi,
                    child: Icon(
                      Icons.navigation,
                      size: 56,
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
            ],
          ),
          stage: _SamplePhotoCard(
            key: ValueKey('${target.id}-${progress.viewHeading}'),
            imageUrl: photoUrl,
            onChangeViewpoint: () {
              ref.read(navigationProgressProvider.notifier).rotateViewpoint();
            },
          ),
          footer: Column(
            children: [
              Text(
                target.targetViewLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'この景色が見える方向へ進んでください',
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: _ActionBar(
            onDetails: _openDetails,
            onCamera: () => context.push(AppRoutes.camera),
            onHelp: _openHelp,
          ),
        ),
      ),
    );
  }
}

class _SamplePhotoCard extends StatefulWidget {
  const _SamplePhotoCard({
    super.key,
    required this.imageUrl,
    required this.onChangeViewpoint,
  });

  final String? imageUrl;
  final VoidCallback onChangeViewpoint;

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
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: AppColors.photoPlaceholder,
            child: _photo(),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Material(
              color: AppColors.brownButton,
              shape: const CircleBorder(),
              child: IconButton(
                key: const Key('change-viewpoint'),
                tooltip: '視点の変更',
                onPressed: widget.onChangeViewpoint,
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                icon: const Icon(
                  Icons.threesixty,
                  color: AppColors.onBrown,
                ),
              ),
            ),
          ),
        ],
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
    required this.onDetails,
    required this.onCamera,
    required this.onHelp,
  });

  final VoidCallback onDetails;
  final VoidCallback onCamera;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return CheckpointActionBar(
      left: CheckpointRoundAction(
        icon: Icons.info_outline,
        label: '詳細',
        size: 56,
        onTap: onDetails,
      ),
      center: CheckpointRoundAction(
        icon: Icons.photo_camera_outlined,
        label: 'カメラ起動',
        size: 84,
        filled: true,
        onTap: onCamera,
      ),
      right: CheckpointRoundAction(
        icon: Icons.help_outline,
        label: '迷った？',
        size: 56,
        onTap: onHelp,
      ),
    );
  }
}
