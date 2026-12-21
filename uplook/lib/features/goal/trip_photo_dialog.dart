import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/trip_record.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics_service.dart';
import '../../core/services/photo_export_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/square_photo_card.dart';
import '../history/trip_favorite_provider.dart';
import '../history/trip_history_provider.dart';

String formatVisitDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}年$month月$day日';
}

/// 旅の記録の撮影写真ポップ。保存・お気に入り・タイトル編集を扱う。
Future<void> showTripPhotoDialog({
  required BuildContext context,
  required TripRecord record,
  required TripCheckpointVisit visit,
  required ValueChanged<TripRecord> onRecordChanged,
  Future<void> Function()? onEnsureSaved,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '閉じる',
    barrierColor: AppColors.textPrimary.withValues(alpha: 0.28),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return TripPhotoDialog(
        record: record,
        visit: visit,
        onRecordChanged: onRecordChanged,
        onEnsureSaved: onEnsureSaved,
      );
    },
  );
}

class TripPhotoDialog extends ConsumerStatefulWidget {
  const TripPhotoDialog({
    super.key,
    required this.record,
    required this.visit,
    required this.onRecordChanged,
    this.onEnsureSaved,
  });

  final TripRecord record;
  final TripCheckpointVisit visit;
  final ValueChanged<TripRecord> onRecordChanged;
  final Future<void> Function()? onEnsureSaved;

  @override
  ConsumerState<TripPhotoDialog> createState() => _TripPhotoDialogState();
}

class _TripPhotoDialogState extends ConsumerState<TripPhotoDialog> {
  late TripRecord _record;
  late TripCheckpointVisit _visit;
  late final TextEditingController _title;
  bool _editing = false;
  bool _savingPhoto = false;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
    _visit = widget.visit;
    _title = TextEditingController(text: widget.visit.name);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _saveTitle() async {
    final nextTitle = _title.text.trim();
    if (nextTitle.isEmpty) {
      return;
    }
    final visits = [
      for (final visit in _record.visits)
        if (visit.checkpointId == _visit.checkpointId)
          visit.copyWith(name: nextTitle)
        else
          visit,
    ];
    final next = _record.copyWith(visits: visits);
    setState(() {
      _record = next;
      _visit = visits.firstWhere(
        (visit) => visit.checkpointId == _visit.checkpointId,
      );
      _editing = false;
    });
    widget.onRecordChanged(next);
    await widget.onEnsureSaved?.call();
    await ref.read(tripHistoryProvider.notifier).save(next);
    await ref.read(tripFavoritePhotosProvider.notifier).rename(
      tripId: next.id,
      checkpointId: _visit.checkpointId,
      title: nextTitle,
    );
  }

  Future<void> _toggleFavorite() async {
    await ref.read(hapticsProvider).selection();
    await widget.onEnsureSaved?.call();
    final wasFavorite = ref.read(tripFavoritePhotosProvider.notifier).contains(
      _record.id,
      _visit.checkpointId,
    );
    await ref.read(tripFavoritePhotosProvider.notifier).toggle(
      record: _record,
      visit: _visit,
    );
    if (!mounted) {
      return;
    }
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            wasFavorite ? 'お気に入りを解除しました' : 'お気に入りに登録しました',
          ),
        ),
      );
  }

  Future<void> _saveToDevice() async {
    if (_savingPhoto) {
      return;
    }
    setState(() => _savingPhoto = true);
    try {
      await const PhotoExportService().saveFramedPhoto(
        title: _visit.name,
        dateLabel: formatVisitDate(_visit.passedAt),
        photoBytes: _visit.photoBytes,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('フレーム付きで保存しました')),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('写真を保存できませんでした')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingPhoto = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final favorites = ref.watch(tripFavoritePhotosProvider).value ?? const [];
    final isFavorite = favorites.any(
      (photo) =>
          photo.tripId == _record.id &&
          photo.checkpointId == _visit.checkpointId,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Material(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SquarePhotoCard(
                  caption: _visit.name,
                  subtitle: formatVisitDate(_visit.passedAt),
                  image: _visit.photoBytes == null
                      ? null
                      : MemoryImage(_visit.photoBytes!),
                ),
                const SizedBox(height: 12),
                if (_editing)
                  TextField(
                    controller: _title,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'タイトル',
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Text(_visit.name, style: textTheme.titleMedium),
                      ),
                      IconButton(
                        tooltip: 'タイトルを編集',
                        onPressed: () => setState(() => _editing = true),
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                if (_editing) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _saveTitle,
                      child: const Text('保存'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _toggleFavorite,
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: Text(isFavorite ? 'お気に入りを解除' : 'お気に入り'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _savingPhoto ? null : _saveToDevice,
                    icon: const Icon(Icons.save_alt),
                    label: Text(_savingPhoto ? '保存しています' : 'デバイスに保存'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('閉じる'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ホーム地図のお気に入り写真ポップ。旅の記録へ移動する。
Future<void> showFavoriteTripDialog({
  required BuildContext context,
  required FavoritePhoto photo,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '閉じる',
    barrierColor: AppColors.textPrimary.withValues(alpha: 0.28),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return _FavoriteTripDialog(photo: photo);
    },
  );
}

class _FavoriteTripDialog extends ConsumerWidget {
  const _FavoriteTripDialog({required this.photo});

  final FavoritePhoto photo;

  Future<void> _toggleFavorite(BuildContext context, WidgetRef ref) async {
    final tripId = photo.tripId;
    final checkpointId = photo.checkpointId;
    if (tripId == null || checkpointId == null) {
      return;
    }
    final records = ref.read(tripHistoryProvider).value ?? const <TripRecord>[];
    TripRecord? record;
    for (final item in records) {
      if (item.id == tripId) {
        record = item;
        break;
      }
    }
    if (record == null) {
      return;
    }
    TripCheckpointVisit? visit;
    for (final item in record.visits) {
      if (item.checkpointId == checkpointId) {
        visit = item;
        break;
      }
    }
    if (visit == null) {
      return;
    }
    await ref.read(hapticsProvider).selection();
    final wasFavorite = ref
        .read(tripFavoritePhotosProvider.notifier)
        .contains(tripId, checkpointId);
    await ref.read(tripFavoritePhotosProvider.notifier).toggle(
      record: record,
      visit: visit,
    );
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            wasFavorite ? 'お気に入りを解除しました' : 'お気に入りに登録しました',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(tripFavoritePhotosProvider).value ?? const [];
    final isFavorite = favorites.any((item) => item.id == photo.id);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Material(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SquarePhotoCard(
                  caption: photo.title,
                  subtitle: formatVisitDate(photo.capturedAt),
                  image: photo.photoBytes == null
                      ? null
                      : MemoryImage(photo.photoBytes!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isFavorite ? 'お気に入りに登録済み' : 'お気に入りから外れています',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isFavorite
                              ? AppColors.brownButton
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _toggleFavorite(context, ref),
                      tooltip: isFavorite ? 'お気に入りを解除' : 'お気に入りに登録',
                      style: IconButton.styleFrom(
                        backgroundColor: isFavorite
                            ? AppColors.brownButton
                            : AppColors.surfaceMuted,
                        foregroundColor: isFavorite
                            ? AppColors.onBrown
                            : AppColors.brownButton,
                        side: const BorderSide(color: AppColors.brownButton),
                        minimumSize: const Size(44, 44),
                      ),
                      icon: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      final tripId = photo.tripId;
                      if (tripId != null && tripId.isNotEmpty) {
                        context.go('${AppRoutes.history}/$tripId');
                      }
                    },
                    child: const Text('旅の記録を見る'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('閉じる'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
