import 'dart:typed_data';

import 'geo_point.dart';

/// チェックポイント通過と撮影の記録。
class TripCheckpointVisit {
  const TripCheckpointVisit({
    required this.checkpointId,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.passedAt,
    this.photoPath,
    this.photoBytes,
  });

  final String checkpointId;
  final String name;
  final double latitude;
  final double longitude;
  final DateTime passedAt;
  final String? photoPath;
  final Uint8List? photoBytes;

  TripCheckpointVisit copyWith({
    String? name,
    String? photoPath,
    Uint8List? photoBytes,
  }) {
    return TripCheckpointVisit(
      checkpointId: checkpointId,
      name: name ?? this.name,
      latitude: latitude,
      longitude: longitude,
      passedAt: passedAt,
      photoPath: photoPath ?? this.photoPath,
      photoBytes: photoBytes ?? this.photoBytes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'checkpointId': checkpointId,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'passedAt': passedAt.toIso8601String(),
      'photoPath': photoPath,
    };
  }

  factory TripCheckpointVisit.fromJson(Map<String, Object?> json) {
    return TripCheckpointVisit(
      checkpointId: json['checkpointId']! as String,
      name: json['name']! as String,
      latitude: (json['latitude']! as num).toDouble(),
      longitude: (json['longitude']! as num).toDouble(),
      passedAt: DateTime.parse(json['passedAt']! as String),
      photoPath: json['photoPath'] as String?,
    );
  }
}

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
    this.areaName = '',
    this.destinationName = '',
    this.routePoints = const [],
    this.visits = const [],
    this.startedAt,
    this.endedAt,
    this.endedEarly = false,
    this.endedLocationName = '',
  });

  final String id;
  final DateTime date;
  final String title;
  final Duration duration;
  final int distanceMeters;
  final int helpCount;
  final String styleLabel;
  final String areaName;
  final String destinationName;
  final List<GeoPoint> routePoints;
  final List<TripCheckpointVisit> visits;
  final DateTime? startedAt;
  final DateTime? endedAt;

  /// 目的地に着く前に、ルートを記録して案内を終了したか。
  final bool endedEarly;

  /// 途中で終了した地点の名称。
  final String endedLocationName;

  String get displayArea => areaName.isEmpty ? title : areaName;

  String get displayDestination {
    if (destinationName.isNotEmpty) {
      return destinationName;
    }
    if (visits.isNotEmpty) {
      return visits.last.name;
    }
    return title;
  }

  Uint8List? get coverPhotoBytes {
    for (final visit in visits) {
      if (visit.photoBytes != null && visit.photoBytes!.isNotEmpty) {
        return visit.photoBytes;
      }
    }
    return null;
  }

  TripRecord copyWith({
    List<TripCheckpointVisit>? visits,
  }) {
    return TripRecord(
      id: id,
      date: date,
      title: title,
      duration: duration,
      distanceMeters: distanceMeters,
      helpCount: helpCount,
      styleLabel: styleLabel,
      areaName: areaName,
      destinationName: destinationName,
      routePoints: routePoints,
      visits: visits ?? this.visits,
      startedAt: startedAt,
      endedAt: endedAt,
      endedEarly: endedEarly,
      endedLocationName: endedLocationName,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'title': title,
      'durationMinutes': duration.inMinutes,
      'durationSeconds': duration.inSeconds,
      'distanceMeters': distanceMeters,
      'helpCount': helpCount,
      'styleLabel': styleLabel,
      'areaName': areaName,
      'destinationName': destinationName,
      'routePoints': [
        for (final point in routePoints)
          {'lat': point.latitude, 'lng': point.longitude},
      ],
      'visits': [for (final visit in visits) visit.toJson()],
      'startedAt': startedAt?.toIso8601String(),
      'endedAt': endedAt?.toIso8601String(),
      'endedEarly': endedEarly,
      'endedLocationName': endedLocationName,
    };
  }

  factory TripRecord.fromJson(Map<String, Object?> json) {
    final points = <GeoPoint>[];
    final rawPoints = json['routePoints'];
    if (rawPoints is List) {
      for (final item in rawPoints) {
        if (item is Map) {
          points.add(
            GeoPoint(
              (item['lat']! as num).toDouble(),
              (item['lng']! as num).toDouble(),
            ),
          );
        }
      }
    }
    final visits = <TripCheckpointVisit>[];
    final rawVisits = json['visits'];
    if (rawVisits is List) {
      for (final item in rawVisits) {
        if (item is Map) {
          visits.add(
            TripCheckpointVisit.fromJson(Map<String, Object?>.from(item)),
          );
        }
      }
    }
    return TripRecord(
      id: json['id']! as String,
      date: DateTime.parse(json['date']! as String),
      title: json['title']! as String,
      duration: json['durationSeconds'] is num
          ? Duration(seconds: (json['durationSeconds']! as num).toInt())
          : Duration(minutes: (json['durationMinutes']! as num).toInt()),
      distanceMeters: (json['distanceMeters']! as num).toInt(),
      helpCount: (json['helpCount']! as num).toInt(),
      styleLabel: json['styleLabel']! as String,
      areaName: (json['areaName'] as String?) ?? '',
      destinationName: (json['destinationName'] as String?) ?? '',
      routePoints: points,
      visits: visits,
      startedAt: json['startedAt'] == null
          ? null
          : DateTime.parse(json['startedAt']! as String),
      endedAt: json['endedAt'] == null
          ? null
          : DateTime.parse(json['endedAt']! as String),
      endedEarly: json['endedEarly'] == true,
      endedLocationName: (json['endedLocationName'] as String?) ?? '',
    );
  }
}
