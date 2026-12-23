import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/trip_record.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/square_photo_card.dart';
import '../goal/trip_recap_view.dart';
import 'trip_history_provider.dart';

enum HistorySort { newest, oldest, longest }

/// タブ「履歴」。検索・並べ替えと記録カードを扱う。
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _query = TextEditingController();
  HistorySort _sort = HistorySort.newest;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String get _sortLabel => switch (_sort) {
    HistorySort.newest => '新しい順',
    HistorySort.oldest => '古い順',
    HistorySort.longest => '距離が長い順',
  };

  List<TripRecord> _visible(List<TripRecord> records) {
    final keyword = _query.text.trim();
    final filtered = [
      for (final record in records)
        if (keyword.isEmpty || _matches(record, keyword)) record,
    ];
    filtered.sort((a, b) {
      return switch (_sort) {
        HistorySort.newest => b.date.compareTo(a.date),
        HistorySort.oldest => a.date.compareTo(b.date),
        HistorySort.longest => b.distanceMeters.compareTo(a.distanceMeters),
      };
    });
    return filtered;
  }

  bool _matches(TripRecord record, String keyword) {
    if (record.title.contains(keyword) || record.displayArea.contains(keyword)) {
      return true;
    }
    for (final visit in record.visits) {
      if (visit.name.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _pickSort() async {
    final selected = await showModalBottomSheet<HistorySort>(
      context: context,
      backgroundColor: AppColors.surfaceCard,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in HistorySort.values)
                ListTile(
                  minTileHeight: 48,
                  title: Text(switch (option) {
                    HistorySort.newest => '新しい順',
                    HistorySort.oldest => '古い順',
                    HistorySort.longest => '距離が長い順',
                  }),
                  onTap: () => Navigator.of(sheetContext).pop(option),
                ),
            ],
          ),
        );
      },
    );
    if (selected != null) {
      setState(() => _sort = selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final history = ref.watch(tripHistoryProvider);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Text('旅の履歴', style: textTheme.titleLarge)),
            const SizedBox(height: 16),
            TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '履歴を検索',
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.textPrimary,
                ),
                filled: true,
                fillColor: AppColors.surfaceMuted,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _pickSort,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: const Icon(Icons.swap_vert, color: AppColors.textPrimary),
                label: Text(_sortLabel, style: textTheme.bodyMedium),
              ),
            ),
            Expanded(
              child: history.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) =>
                    const Center(child: Text('履歴を読み込めませんでした')),
                data: (records) {
                  final visible = _visible(records);
                  if (visible.isEmpty) {
                    return const Center(child: Text('該当する旅の記録はありません'));
                  }
                  return GridView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: visible.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.70,
                        ),
                    itemBuilder: (context, index) {
                      final record = visible[index];
                      return GestureDetector(
                        onTap: () => context.push(
                          '${AppRoutes.history}/${record.id}',
                        ),
                        child: SquarePhotoCard(
                          caption: formatTripDate(record.date),
                          subtitle: record.title,
                          image: record.coverPhotoBytes == null
                              ? null
                              : MemoryImage(record.coverPhotoBytes!),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
