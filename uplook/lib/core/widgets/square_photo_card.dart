import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// チェキ風の 1:1 写真フレーム。画像が無いときはダミーの面を出す。
class SquarePhotoCard extends StatelessWidget {
  const SquarePhotoCard({
    super.key,
    required this.caption,
    this.image,
    this.subtitle,
  });

  final String caption;
  final ImageProvider? image;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 4,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bounded = constraints.hasBoundedHeight;
            final photo = DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.photoPlaceholder,
                borderRadius: BorderRadius.circular(2),
                image: image == null
                    ? null
                    : DecorationImage(image: image!, fit: BoxFit.cover),
              ),
              child: image == null
                  ? const Icon(
                      Icons.landscape_outlined,
                      size: 36,
                      color: AppColors.textSecondary,
                    )
                  : null,
            );

            return Column(
              mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (bounded)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, photoConstraints) {
                        final side = math.min(
                          photoConstraints.maxWidth,
                          photoConstraints.maxHeight,
                        );
                        return Center(
                          child: SizedBox(
                            width: side,
                            height: side,
                            child: photo,
                          ),
                        );
                      },
                    ),
                  )
                else
                  AspectRatio(aspectRatio: 1, child: photo),
                const SizedBox(height: 8),
                Text(
                  caption,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
