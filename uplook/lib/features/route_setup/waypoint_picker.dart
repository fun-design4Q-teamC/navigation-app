import 'package:material_ui/material_ui.dart';

import '../../core/models/route_place.dart';
import '../../core/theme/app_colors.dart';

/// 函館の観光スポットから経由地を選ぶシート。
class WaypointPicker extends StatelessWidget {
  const WaypointPicker({
    super.key,
    required this.candidates,
    required this.onSelect,
    required this.onClose,
  });

  final List<RoutePlace> candidates;
  final ValueChanged<RoutePlace> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.textPrimary.withValues(alpha: 0.28),
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: AppColors.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('経由地を追加', style: textTheme.titleLarge),
                      ),
                      IconButton(
                        onPressed: onClose,
                        tooltip: '閉じる',
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.brownButton,
                          foregroundColor: AppColors.onBrown,
                          minimumSize: const Size(44, 44),
                        ),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('経由地候補', style: textTheme.labelMedium),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: candidates.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              '追加できるスポットがありません',
                              style: textTheme.bodyLarge,
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: candidates.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final place = candidates[index];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                minVerticalPadding: 12,
                                title: Text(place.name),
                                subtitle: Text(place.area),
                                trailing: const Icon(
                                  Icons.add,
                                  color: AppColors.textPrimary,
                                ),
                                onTap: () => onSelect(place),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: onClose,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        minimumSize: const Size(44, 48),
                      ),
                      child: const Text('戻る'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
