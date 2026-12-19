import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/widgets/primary_button.dart';

/// 探索フェーズの仮画面。方位とカメラは未接続。
class NavigationScreen extends StatelessWidget {
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final next = MockData.hakodateBayRoute.checkpoints.first;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('探索フェーズ')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('次のチェックポイントを目指そう', style: textTheme.titleLarge),
              const SizedBox(height: 12),
              Text(next.name, style: textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(next.targetViewLabel, style: textTheme.bodyLarge),
              const Spacer(),
              Text(
                'この景色が見える方向へ進んでください',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'カメラを起動',
                onPressed: () => context.push(AppRoutes.camera),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
