import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// タブ「設定」。スイッチや遷移先は未接続。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text('設定', style: textTheme.headlineMedium),
          const SizedBox(height: 24),
          Text('アプリの動作', style: textTheme.labelMedium),
          const SizedBox(height: 8),
          const _SettingsGroup(
            children: [
              _SettingsRow(label: '通知'),
              _SettingsRow(label: 'バイブレーション'),
            ],
          ),
          const SizedBox(height: 24),
          Text('アプリ情報', style: textTheme.labelMedium),
          const SizedBox(height: 8),
          const _SettingsGroup(
            children: [
              _SettingsRow(label: 'ライセンス'),
              _SettingsRow(label: 'お知らせ'),
              _SettingsRow(label: 'アプリの使い方'),
              _SettingsRow(label: '利用規約'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1)
              const Divider(height: 1, indent: 16, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
