import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/mock_data.dart';
import '../../core/router/app_router.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/square_photo_card.dart';

/// 撮影・照合フェーズの仮画面。カメラは未接続。
class CameraScreen extends StatelessWidget {
  const CameraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final target = MockData.featuredCheckpoint;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('撮影')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Text(
                '見本の景色と重ねて撮ります',
                style: textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 240,
                child: SquarePhotoCard(caption: target.name),
              ),
              const Spacer(),
              PrimaryButton(
                label: 'ゴールへ進む',
                onPressed: () => context.push(AppRoutes.goal),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
