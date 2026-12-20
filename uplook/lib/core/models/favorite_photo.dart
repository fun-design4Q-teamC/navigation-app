/// ホーム地図に残すお気に入り写真。
class FavoritePhoto {
  const FavoritePhoto({
    required this.id,
    required this.title,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
    required this.distanceMeters,
    this.spotId,
  });

  final String id;
  final String title;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final int distanceMeters;
  final String? spotId;
}
