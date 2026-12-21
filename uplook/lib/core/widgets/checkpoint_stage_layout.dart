import 'package:material_ui/material_ui.dart';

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
