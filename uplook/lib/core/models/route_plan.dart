import 'checkpoint.dart';

/// 出発前に確認する経路。経由地は [checkpoints] の並び順。
class RoutePlan {
  const RoutePlan({
    required this.id,
    required this.title,
    required this.checkpoints,
    required this.estimatedDistanceMeters,
    required this.estimatedDuration,
  });

  final String id;
  final String title;
  final List<Checkpoint> checkpoints;
  final int estimatedDistanceMeters;
  final Duration estimatedDuration;
}
