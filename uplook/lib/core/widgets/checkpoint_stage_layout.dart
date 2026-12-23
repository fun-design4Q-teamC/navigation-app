import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// ルート案内とチェックポイント照合で、見本写真と操作ボタンの位置を揃える。
class CheckpointStageLayout extends StatelessWidget {
  const CheckpointStageLayout({
    super.key,
    required this.header,
    required this.stage,
    required this.footer,
    required this.actions,
  });

  static const headerHeight = 136.0;
  static const footerHeight = 52.0;
  static const actionHeight = 120.0;

  final Widget header;
  final Widget stage;
  final Widget footer;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        children: [
          SizedBox(
            height: headerHeight,
            width: double.infinity,
            child: header,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: stage,
              ),
            ),
          ),
          SizedBox(
            height: footerHeight,
            width: double.infinity,
            child: footer,
          ),
          SizedBox(
            height: actionHeight,
            width: double.infinity,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: actions,
            ),
          ),
        ],
      ),
    );
  }
}

/// 案内と照合で、左右 56・中央 84 の操作ボタン位置を揃える。
class CheckpointActionBar extends StatelessWidget {
  const CheckpointActionBar({
    super.key,
    required this.left,
    required this.center,
    required this.right,
  });

  final Widget left;
  final Widget center;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [left, center, right],
    );
  }
}

class CheckpointRoundAction extends StatelessWidget {
  const CheckpointRoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.size,
    required this.onTap,
    this.filled = false,
    this.buttonKey,
  });

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onTap;
  final bool filled;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      key: buttonKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: filled ? AppColors.brownButton : AppColors.surfaceButton,
              shape: const CircleBorder(),
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  color: AppColors.onBrown,
                  size: filled ? 36 : 26,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
