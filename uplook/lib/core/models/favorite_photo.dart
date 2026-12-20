import 'dart:typed_data';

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
    this.tripId,
    this.checkpointId,
    this.photoBytes,
  });

  final String id;
  final String title;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final int distanceMeters;
  final String? spotId;
  final String? tripId;
  final String? checkpointId;
  final Uint8List? photoBytes;

  bool get fromTrip => tripId != null && tripId!.isNotEmpty;

  FavoritePhoto copyWith({
    String? title,
    Uint8List? photoBytes,
  }) {
    return FavoritePhoto(
      id: id,
      title: title ?? this.title,
      address: address,
      latitude: latitude,
      longitude: longitude,
      capturedAt: capturedAt,
      distanceMeters: distanceMeters,
      spotId: spotId,
      tripId: tripId,
      checkpointId: checkpointId,
      photoBytes: photoBytes ?? this.photoBytes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'title': title,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'capturedAt': capturedAt.toIso8601String(),
      'distanceMeters': distanceMeters,
      'spotId': spotId,
      'tripId': tripId,
      'checkpointId': checkpointId,
    };
  }

  factory FavoritePhoto.fromJson(Map<String, Object?> json) {
    return FavoritePhoto(
      id: json['id']! as String,
      title: json['title']! as String,
      address: json['address']! as String,
      latitude: (json['latitude']! as num).toDouble(),
      longitude: (json['longitude']! as num).toDouble(),
      capturedAt: DateTime.parse(json['capturedAt']! as String),
      distanceMeters: (json['distanceMeters']! as num).toInt(),
      spotId: json['spotId'] as String?,
      tripId: json['tripId'] as String?,
      checkpointId: json['checkpointId'] as String?,
    );
  }
}
