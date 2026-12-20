import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../goal/trip_recap_view.dart';
import 'trip_history_provider.dart';

/// 保存済みの旅を、ゴール画面と同じ振り返りで見返す。
class HistoryDetailScreen extends ConsumerWidget {
  const HistoryDetailScreen({super.key, required this.tripId});

  final String tripId;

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
                child: TripRecapView(
                  record: record,
                  onRecordChanged: (updated) {
                    ref.read(tripHistoryProvider.notifier).save(updated);
                  },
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
