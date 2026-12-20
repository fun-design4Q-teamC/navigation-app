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
    this.heading = 0,
  });

  final String id;
  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final String targetViewLabel;
  final int order;

  /// 次の地点へ向かう方角。北を 0 とした時計回りの角度。
  final double heading;
}
