/// 徒歩ルート上の撮影チェックポイント。
class Checkpoint {
  const Checkpoint({
    required this.id,
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.targetViewLabel,
    required this.order,
  });

  final String id;
  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final String targetViewLabel;
  final int order;
}
