import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// 権限が拒否されたときに、設定アプリへ案内する。
Future<void> showPermissionSettingsDialog({
  required BuildContext context,
  required String title,
  required String message,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('閉じる'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await Geolocator.openAppSettings();
            },
            child: const Text('設定を開く'),
          ),
        ],
      );
    },
  );
}
