import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';

/// 経路・経由地・スタート前の仮画面。
class RouteSetupScreen extends StatelessWidget {
  const RouteSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plan = MockData.hakodateBayRoute;
    final textTheme = Theme.of(context).textTheme;
    final kilometers = (plan.estimatedDistanceMeters / 1000).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(title: const Text('経路')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plan.title, style: textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                '約 $kilometers km ・ ${plan.estimatedDuration.inMinutes}分',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              Text('経由地', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: plan.checkpoints.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final checkpoint = plan.checkpoints[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      minVerticalPadding: 12,
                      leading: CircleAvatar(
                        backgroundColor: AppColors.brownButton,
                        foregroundColor: AppColors.onBrown,
                        child: Text('${checkpoint.order}'),
                      ),
                      title: Text(checkpoint.name),
                      subtitle: Text(checkpoint.area),
                    );
                  },
                ),
              ),
              PrimaryButton(
                label: '案内を開始',
                onPressed: () => context.push(AppRoutes.navigation),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
