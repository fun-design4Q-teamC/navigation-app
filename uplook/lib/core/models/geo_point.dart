/// 緯度経度の単純な点。地図 SDK に依存しない。
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}
