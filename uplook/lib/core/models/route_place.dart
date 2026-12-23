/// 出発地・経由地・目的地として扱う地点。
class RoutePlace {
  const RoutePlace({
    required this.id,
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String name;
  final String area;
  final double latitude;
  final double longitude;
}
