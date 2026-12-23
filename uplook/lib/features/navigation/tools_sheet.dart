import 'package:material_ui/material_ui.dart';

import '../../core/models/route_plan.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import 'navigation_providers.dart';

/// ルート全体・進捗・案内終了を確認するシート。
class ToolsSheet extends StatelessWidget {
  const ToolsSheet({
    super.key,
    required this.progress,
    required this.helpCount,
    required this.onEndGuidance,
  });

  final NavigationProgress progress;
  final int helpCount;
  final VoidCallback onEndGuidance;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plan = progress.plan;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('案内の詳細', style: textTheme.titleLarge),
                          ),
                          IconButton(
                            tooltip: '閉じる',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('まっすぐ進む方向を確認', style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '案内画面で次の目印を確認できます。',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      _InfoRow(label: '進捗', value: progress.progressLabel),
                      _InfoRow(
                        label: '目的地',
                        value: plan.destination?.name ?? plan.title,
                      ),
                      _InfoRow(
                        label: '経由地',
                        value: plan.waypoints.isEmpty
                            ? 'なし'
                            : plan.waypoints.map((item) => item.name).join(' → '),
                      ),
                      _InfoRow(label: 'ヘルプ', value: '$helpCount回'),
                      const SizedBox(height: 8),
                      Text('チェックポイント', style: textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (
                        var index = 0;
                        index < progress.checkpoints.length;
                        index++
                      )
                        _CheckpointRow(
                          plan: plan,
                          index: index,
                          currentIndex: progress.currentIndex,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: '戻る',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 49,
                child: OutlinedButton(
                  onPressed: onEndGuidance,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size(44, 49),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('案内を終了'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 72, child: Text(label, style: textTheme.bodySmall)),
          Expanded(child: Text(value, style: textTheme.bodyLarge)),
        ],
      ),
    );
  }
}

class _CheckpointRow extends StatelessWidget {
  const _CheckpointRow({
    required this.plan,
    required this.index,
    required this.currentIndex,
  });

  final RoutePlan plan;
  final int index;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final checkpoint = plan.checkpoints[index];
    final textTheme = Theme.of(context).textTheme;
    final status = index < currentIndex
        ? '通過済み'
        : index == currentIndex
        ? 'いま向かう'
        : 'このあと';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${index + 1}. ${checkpoint.name}',
              style: textTheme.bodyLarge,
            ),
          ),
          Text(status, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}
