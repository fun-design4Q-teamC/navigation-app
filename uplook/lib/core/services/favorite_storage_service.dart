import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/favorite_photo.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 旅の記録から付けたお気に入り写真を端末内へ保存する。
class FavoriteStorageService {
  const FavoriteStorageService();

  static const _prefsKey = 'trip_favorite_photos_v1';
  static const _seedKey = 'trip_favorite_photos_dummy_20261222';
  static const dummyTripId = 'trip-20261222';
  static final _memoryPhotos = <String, Uint8List>{};

  Future<List<FavoritePhoto>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var photos = _decode(prefs.getString(_prefsKey));
      if (!(prefs.getBool(_seedKey) ?? false)) {
        photos = await _seedCheckpointFavorites(photos);
        await _writeList(prefs, photos);
        await prefs.setBool(_seedKey, true);
      }
      final hydrated = <FavoritePhoto>[];
      for (final photo in photos) {
        var bytes = await _readPhoto(photo.id);
        if ((bytes == null || bytes.isEmpty) &&
            photo.tripId == dummyTripId &&
            photo.checkpointId != null) {
          bytes = await _assetPhoto(photo.checkpointId!);
          if (bytes != null && bytes.isNotEmpty) {
            await _writePhoto(photo.id, bytes);
          }
        }
        hydrated.add(photo.copyWith(photoBytes: bytes));
      }
      return hydrated;
    } on Object {
      return const [];
    }
  }

  List<FavoritePhoto> _decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return [];
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      return [];
    }
    return [
      for (final item in decoded)
        if (item is Map)
          FavoritePhoto.fromJson(Map<String, Object?>.from(item)),
    ];
  }

  Future<void> _writeList(
    SharedPreferences prefs,
    List<FavoritePhoto> photos,
  ) async {
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final photo in photos) photo.toJson()]),
    );
  }

  /// 函館駅から赤レンガ倉庫への記録のうち、チェックポイント1と9をお気に入りにする。
  Future<List<FavoritePhoto>> _seedCheckpointFavorites(
    List<FavoritePhoto> current,
  ) async {
    final seeded = <FavoritePhoto>[
      FavoritePhoto(
        id: 'trip-$dummyTripId-cp-01',
        title: 'チェックポイント 1',
        address: '豊川町',
        latitude: 41.77349,
        longitude: 140.72653,
        capturedAt: DateTime(2026, 12, 22, 15, 30),
        distanceMeters: 1182,
        tripId: dummyTripId,
        checkpointId: 'cp-01',
        photoBytes: await _assetPhoto('cp-01'),
      ),
      FavoritePhoto(
        id: 'trip-$dummyTripId-cp-09',
        title: 'チェックポイント 9',
        address: '豊川町',
        latitude: 41.76678,
        longitude: 140.71823,
        capturedAt: DateTime(2026, 12, 22, 15, 54),
        distanceMeters: 1182,
        tripId: dummyTripId,
        checkpointId: 'cp-09',
        photoBytes: await _assetPhoto('cp-09'),
      ),
    ];
    final next = [...current];
    for (final photo in seeded) {
      final exists = next.any(
        (item) =>
            item.id == photo.id ||
            (item.tripId == photo.tripId &&
                item.checkpointId == photo.checkpointId),
      );
      if (!exists) {
        next.add(photo);
      }
      final bytes = photo.photoBytes;
      if (bytes != null && bytes.isNotEmpty) {
        await _writePhoto(photo.id, bytes);
      }
    }
    return next;
  }

  Future<void> saveAll(List<FavoritePhoto> photos) async {
    for (final photo in photos) {
      final bytes = photo.photoBytes;
      if (bytes != null && bytes.isNotEmpty) {
        await _writePhoto(photo.id, bytes);
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final photo in photos) photo.toJson()]),
      );
      await prefs.setBool(_seedKey, true);
    } on Object {
      // テスト環境など保存できない場合も画面表示は続ける。
    }
  }

  Future<void> _writePhoto(String id, Uint8List bytes) async {
    _memoryPhotos[id] = bytes;
    if (_inWidgetTest) {
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/favorites');
      await folder.create(recursive: true);
      final file = File('${folder.path}/$id.png');
      await file.writeAsBytes(bytes, flush: true);
    } on Object {
      // ファイルへ書けない場合もメモリ上の写真で表示する。
    }
  }

  Future<Uint8List?> _readPhoto(String id) async {
    final cached = _memoryPhotos[id];
    if (cached != null) {
      return cached;
    }
    if (_inWidgetTest) {
      return null;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/favorites/$id.png');
      if (!file.existsSync()) {
        return null;
      }
      return await file.readAsBytes();
    } on Object {
      return null;
    }
  }

  Future<Uint8List?> _assetPhoto(String checkpointId) async {
    try {
      final data = await rootBundle.load(
        'assets/dummy_trips/$dummyTripId/$checkpointId.jpg',
      );
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } on Object {
      return null;
    }
  }
}
