/// ゴール後に残す旅の記録。
class TripRecord {
  const TripRecord({
    required this.id,
    required this.date,
    required this.title,
    required this.duration,
    required this.distanceMeters,
    required this.helpCount,
    required this.styleLabel,
  });

  final String id;
  final DateTime date;
  final String title;
  final Duration duration;
  final int distanceMeters;
  final int helpCount;
  final String styleLabel;
}
