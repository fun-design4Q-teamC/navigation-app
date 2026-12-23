import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';

/// バージョン15の設定サブ画面。中央カードと閉じる／戻るで開閉する。
Future<void> showSettingsOverlay({
  required BuildContext context,
  required String title,
  required Widget child,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '閉じる',
    barrierColor: AppColors.textPrimary.withValues(alpha: 0.28),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return SettingsOverlayCard(
        title: title,
        onClose: () => Navigator.of(dialogContext).pop(),
        child: child,
      );
    },
  );
}

class SettingsOverlayCard extends StatelessWidget {
  const SettingsOverlayCard({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
  });

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350, maxHeight: 640),
            child: Material(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(title, style: textTheme.titleLarge),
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
                    const SizedBox(height: 12),
                    Flexible(child: child),
                    const SizedBox(height: 16),
                    PrimaryButton(label: '戻る', onPressed: onClose),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
