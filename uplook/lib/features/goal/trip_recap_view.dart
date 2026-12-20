import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/trip_record.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/square_photo_card.dart';
import 'trip_photo_dialog.dart';
import 'trip_route_map.dart';

/// ゴール画面と履歴詳細で共通の振り返りレイアウト。
class TripRecapView extends ConsumerStatefulWidget {
  const TripRecapView({
    super.key,
    required this.record,
    this.footer,
    this.onRecordChanged,
    this.onEnsureSaved,
  });

  final TripRecord record;
  final Widget? footer;
  final ValueChanged<TripRecord>? onRecordChanged;
  final Future<void> Function()? onEnsureSaved;

  @override
  ConsumerState<TripRecapView> createState() => _TripRecapViewState();
}

class _TripRecapViewState extends ConsumerState<TripRecapView> {
  late TripRecord _record;
  bool _timelineOpen = true;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
  }

  @override
  void didUpdateWidget(covariant TripRecapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.id != widget.record.id ||
        oldWidget.record.visits != widget.record.visits) {
      _record = widget.record;
    }
  }

  void _updateRecord(TripRecord record) {
    setState(() => _record = record);
    widget.onRecordChanged?.call(record);
  }

  Future<void> _openVisit(TripCheckpointVisit visit) {
    return showTripPhotoDialog(
      context: context,
      record: _record,
      visit: visit,
      onRecordChanged: _updateRecord,
      onEnsureSaved: widget.onEnsureSaved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Text(formatTripDate(_record.date), style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('GOAL! 目的地に到着', style: textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(
                _record.displayDestination,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  color: AppColors.textPrimary.withValues(alpha: 0.62),
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _StatChip(label: '時間', value: _formatDuration(_record.duration)),
                  const SizedBox(width: 8),
                  _StatChip(
                    label: '距離',
                    value: '${(_record.distanceMeters / 1000).toStringAsFixed(1)}km',
                  ),
                  const SizedBox(width: 8),
                  _StatChip(label: 'ヘルプ', value: '${_record.helpCount}回'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 280,
          child: TripRouteMap(
            record: _record,
            onVisitTap: _openVisit,
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _Timeline(
            record: _record,
            expanded: _timelineOpen,
            onToggle: () => setState(() => _timelineOpen = !_timelineOpen),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surfaceBanner,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_outlined,
                    color: AppColors.brownButton,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('旅スタイル診断', style: textTheme.bodySmall),
                        Text(
                          '「${_record.styleLabel}」タイプ',
                          style: textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 236,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: _record.visits.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final visit = _record.visits[index];
              return SizedBox(
                width: 148,
                child: GestureDetector(
                  onTap: () => _openVisit(visit),
                  child: SquarePhotoCard(
                    caption: visit.name,
                    subtitle: formatVisitDate(visit.passedAt),
                    image: visit.photoBytes == null
                        ? null
                        : MemoryImage(visit.photoBytes!),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.footer != null) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: widget.footer,
          ),
        ],
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.record,
    required this.expanded,
    required this.onToggle,
  });

  final TripRecord record;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final end = record.endedAt ?? record.date;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('撮影時間', style: textTheme.titleMedium),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: AppColors.textPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text('スタート', style: textTheme.titleMedium),
                  for (var i = 0; i < record.visits.length; i++) ...[
                    Text('→', style: textTheme.titleMedium),
                    Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brown,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            _formatTime(record.visits[i].passedAt),
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.onBrown,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('CP${i + 1}', style: textTheme.bodySmall),
                      ],
                    ),
                  ],
                  Text('→', style: textTheme.titleMedium),
                  Column(
                    children: [
                      Text('ゴール', style: textTheme.titleMedium),
                      Text(_formatTime(end), style: textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(label, style: textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(value, style: textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

String formatTripDate(DateTime date) => _formatDate(date);

String _formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}.$month.$day';
}

String _formatTime(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours <= 0) {
    return '$minutes分';
  }
  return '$hours時間$minutes分';
}
