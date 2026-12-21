import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/notification_service.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/permission_dialog.dart';
import 'settings_info.dart';
import 'settings_overlay.dart';

/// タブ「設定」。通知・バイブレーションとアプリ情報を扱う。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text('設定', style: textTheme.headlineMedium),
          const SizedBox(height: 24),
          Text('アプリの動作', style: textTheme.labelMedium),
          const SizedBox(height: 8),
          _SettingsGroup(
            children: [
              _ToggleRow(
                label: '通知',
                value: settings.notificationsEnabled,
                onChanged: (value) => _onNotificationsChanged(
                  context,
                  ref,
                  value,
                ),
              ),
              _ToggleRow(
                label: 'バイブレーション',
                value: settings.vibrationEnabled,
                onChanged: (value) {
                  ref.read(settingsProvider.notifier).setVibrationEnabled(value);
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('アプリ情報', style: textTheme.labelMedium),
          const SizedBox(height: 8),
          _SettingsGroup(
            children: [
              _SettingsRow(
                label: 'ライセンス',
                onTap: () => _openLicenses(context),
              ),
              _SettingsRow(
                label: 'お知らせ',
                onTap: () => _openNews(context),
              ),
              _SettingsRow(
                label: 'アプリの使い方',
                onTap: () => _openHowTo(context),
              ),
              _SettingsRow(
                label: '利用規約',
                onTap: () => _openTerms(context),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _sendTestNotification(context, ref),
              child: Text(
                '通知をテスト送信',
                style: textTheme.bodySmall,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              SettingsInfo.appVersionLabel,
              style: textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onNotificationsChanged(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    await ref.read(settingsProvider.notifier).setNotificationsEnabled(enabled);
    if (!enabled) {
      return;
    }
    final granted = await ref
        .read(notificationControllerProvider)
        .requestPermission();
    if (!granted && context.mounted) {
      await showPermissionSettingsDialog(
        context: context,
        title: '通知が許可されていません',
        message: '案内中のお知らせを受け取るには、設定アプリで通知を許可してください。',
      );
    }
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final settings = ref.read(settingsProvider);
    if (!settings.notificationsEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('通知がオフのため送信しません')),
      );
      return;
    }
    final granted = await ref
        .read(notificationControllerProvider)
        .requestPermission();
    if (!granted) {
      if (context.mounted) {
        await showPermissionSettingsDialog(
          context: context,
          title: '通知が許可されていません',
          message: 'テスト通知を送るには、設定アプリで通知を許可してください。',
        );
      }
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('5秒後にテスト通知を送ります')),
      );
    }
    await ref.read(notificationControllerProvider).showTest();
  }

  void _openLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: 'uplook',
      applicationVersion: '1.0.0',
      applicationLegalese: '景色の見本を手がかりに函館を歩く撮影×徒歩ナビ',
    );
  }

  Future<void> _openNews(BuildContext context) {
    return showSettingsOverlay(
      context: context,
      title: 'お知らせ',
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: SettingsInfo.announcements.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = SettingsInfo.announcements[index];
          return DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.date, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(item.title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(item.body, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openHowTo(BuildContext context) {
    return showSettingsOverlay(
      context: context,
      title: 'アプリの使い方',
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: SettingsInfo.howToSteps.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final step = SettingsInfo.howToSteps[index];
          return DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.brownButton,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      step.number,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          step.body,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openTerms(BuildContext context) {
    return showSettingsOverlay(
      context: context,
      title: '利用規約',
      child: SingleChildScrollView(
        child: Text(
          SettingsInfo.terms.trim(),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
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

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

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
            Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.background,
              activeTrackColor: AppColors.brown,
              inactiveThumbColor: AppColors.brown,
              inactiveTrackColor: AppColors.surfaceCard,
              trackOutlineColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.brown;
                }
                return AppColors.border;
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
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
      ),
    );
  }
}
