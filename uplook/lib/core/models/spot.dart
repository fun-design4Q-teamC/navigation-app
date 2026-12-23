/// 地図上の観光スポット・お店。
class Spot {
  const Spot({
    required this.id,
    required this.name,
    required this.area,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.category,
    required this.openingHours,
    required this.phoneNumber,
    required this.walkMinutes,
    this.isOpen = true,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String area;
  final String address;
  final double latitude;
  final double longitude;
  final String category;
  final String openingHours;
  final String phoneNumber;
  final int walkMinutes;
  final bool isOpen;
  final String? photoUrl;
}
