import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/geo_point.dart';
import '../../core/models/trip_record.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/trip_style.dart';
import '../../core/widgets/primary_button.dart';
import '../camera/trip_capture_provider.dart';
import '../history/trip_history_provider.dart';
import '../navigation/navigation_providers.dart';
import 'trip_recap_view.dart';

/// ゴール画面。旅の記録を振り返り、履歴へ保存する。
class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key});

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  late TripRecord _record;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _record = _buildRecord();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(hapticsProvider).celebrate();
      ref.read(notificationControllerProvider).cancelGuidance();
      ref.read(navigationSessionStartedProvider.notifier).reset();
    });
  }

  TripRecord _buildRecord() {
    final progress = ref.read(navigationProgressProvider);
    final captures = ref.read(tripCaptureProvider);
    final helpCount = ref.read(helpCountProvider);
    final started = ref.read(tripClockProvider) ?? DateTime.now();
    final ended = DateTime.now();
    final visits = <TripCheckpointVisit>[];
    for (final checkpoint in progress.checkpoints) {
      CapturedCheckpointPhoto? photo;
      for (final capture in captures) {
        if (capture.checkpointId == checkpoint.id) {
          photo = capture;
        }
      }
      visits.add(
        TripCheckpointVisit(
          checkpointId: checkpoint.id,
          name: checkpoint.name,
          latitude: checkpoint.latitude,
          longitude: checkpoint.longitude,
          passedAt: photo?.capturedAt ?? ended,
          photoBytes: photo?.bytes,
        ),
      );
    }
    final duration = ended.difference(started);
    return TripRecord(
      id: 'trip-${ended.millisecondsSinceEpoch}',
      date: ended,
      title: progress.plan.title,
      duration: duration.isNegative ? Duration.zero : duration,
      distanceMeters: progress.plan.estimatedDistanceMeters,
      helpCount: helpCount,
      styleLabel: diagnoseTripStyle(helpCount),
      areaName: progress.plan.destination?.area ?? progress.plan.title,
      destinationName:
          progress.plan.destination?.name ?? progress.plan.title,
      routePoints: progress.plan.polyline.isNotEmpty
          ? progress.plan.polyline
          : [
              for (final checkpoint in progress.checkpoints)
                GeoPoint(checkpoint.latitude, checkpoint.longitude),
            ],
      visits: visits,
      startedAt: started,
      endedAt: ended,
    );
  }

  Future<void> _persistRecord() {
    return ref.read(tripHistoryProvider.notifier).save(_record);
  }

  Future<void> _saveAndOpenHistory() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    await _persistRecord();
    ref.read(navigationSessionStartedProvider.notifier).reset();
    ref.read(tripClockProvider.notifier).reset();
    if (mounted) {
      context.go(AppRoutes.history);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('旅の記録'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: TripRecapView(
          record: _record,
          onRecordChanged: (record) => setState(() => _record = record),
          onEnsureSaved: _persistRecord,
          footer: PrimaryButton(
            label: _saving ? '保存しています' : '記録を保存して履歴へ',
            onPressed: _saving ? null : _saveAndOpenHistory,
          ),
        ),
      ),
    );
  }
}
