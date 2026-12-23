import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../goal/trip_recap_view.dart';
import 'trip_favorite_provider.dart';
import 'trip_history_provider.dart';

/// 保存済みの旅を、ゴール画面と同じ振り返りで見返す。
class HistoryDetailScreen extends ConsumerWidget {
  const HistoryDetailScreen({super.key, required this.tripId});

  final String tripId;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          title: const Text('記録を削除'),
          content: const Text('この旅の記録を削除しますか？削除した記録は元に戻せません。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('削除する'),
            ),
          ],
        );
      },
    );
    if (shouldDelete != true || !context.mounted) {
      return;
    }
    await ref.read(tripHistoryProvider.notifier).delete(tripId);
    await ref.read(tripFavoritePhotosProvider.notifier).removeForTrips({tripId});
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('旅の記録を削除しました')),
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.history);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(tripHistoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ルート記録'),
        leading: IconButton(
          tooltip: '戻る',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.history);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
      ),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            const Center(child: Text('記録を読み込めませんでした')),
        data: (records) {
          for (final record in records) {
            if (record.id == tripId) {
              return SafeArea(
                bottom: false,
                child: TripRecapView(
                  record: record,
                  bottomInset: 32,
                  onRecordChanged: (updated) {
                    ref.read(tripHistoryProvider.notifier).save(updated);
                  },
                  footer: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => _confirmDelete(context, ref),
                      child: const Text('記録を削除'),
                    ),
                  ),
                ),
              );
            }
          }
          return const Center(child: Text('記録が見つかりません'));
        },
      ),
    );
  }
}
