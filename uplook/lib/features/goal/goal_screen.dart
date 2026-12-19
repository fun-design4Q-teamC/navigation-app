import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';

/// ゴールの仮画面。記録の保存はしない。
class GoalScreen extends StatelessWidget {
  const GoalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final record = MockData.tripRecords.first;
    final textTheme = Theme.of(context).textTheme;
    final kilometers = (record.distanceMeters / 1000).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(title: const Text('旅の記録')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _formatDate(record.date),
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              Text('GOAL! 目的地に到着', style: textTheme.headlineMedium),
              const SizedBox(height: 20),
              Row(
                children: [
                  _StatChip(label: '時間', value: '${record.duration.inMinutes}分'),
                  const SizedBox(width: 8),
                  _StatChip(label: '距離', value: '$kilometers km'),
                  const SizedBox(width: 8),
                  _StatChip(label: 'ヘルプ', value: '${record.helpCount}回'),
                ],
              ),
              const SizedBox(height: 20),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surfaceBanner,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '「${record.styleLabel}」タイプ',
                    style: textTheme.titleMedium,
                  ),
                ),
              ),
              const Spacer(),
              PrimaryButton(
                label: '地図へ戻る',
                onPressed: () => context.go(AppRoutes.map),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}.$month.$day';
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
