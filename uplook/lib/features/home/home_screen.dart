import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/square_photo_card.dart';

/// タブ「地図」。地図本体は Phase 1 以降。
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final checkpoint = MockData.featuredCheckpoint;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      bottom: false,
      child: Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.mapSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 36,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 8),
                    Text('函館の地図', style: textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      '元町・末広町・函館湾',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            children: [
              const SizedBox(
                width: 200,
                child: SquarePhotoCard(
                  caption: '金森赤レンガ倉庫',
                  subtitle: '末広町',
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'この景色を目指す',
                onPressed: () => context.push(AppRoutes.routeSetup),
              ),
              const SizedBox(height: 8),
              Text(
                checkpoint.targetViewLabel,
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
      ),
    );
  }
}
