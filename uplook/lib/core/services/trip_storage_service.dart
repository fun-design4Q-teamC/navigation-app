import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/favorite_photo.dart';
import '../models/geo_point.dart';
import '../models/trip_record.dart';
import 'favorite_storage_service.dart';
import 'trip_style.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 完了した旅記録を端末内へ保存・読み込みする。
class TripStorageService {
  const TripStorageService();

  static const _prefsKey = 'trip_records_v1';
  static const _migrationKey = 'trip_records_dummy_20261222';
  static const dummyTripId = 'trip-20261222';
  static final _memoryPhotos = <String, Uint8List>{};
  static const _oldDummyIds = {
    'trip-20261014',
    'trip-20260928',
    'trip-20260815',
  };

  Future<List<TripRecord>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      final migrated = prefs.getBool(_migrationKey) ?? false;
      if (raw == null || raw.isEmpty) {
        if (migrated) {
          return const [];
        }
        return await _seed();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return await dummyRecords();
      }
      final records = <TripRecord>[];
      for (final item in decoded) {
        if (item is Map) {
          records.add(TripRecord.fromJson(Map<String, Object?>.from(item)));
        }
      }
      final current = migrated ? records : await _migrate(records, prefs);
      final hydrated = <TripRecord>[];
      for (final record in current) {
        hydrated.add(await _hydrate(record));
      }
      await _syncDummyFavorites(hydrated);
      return hydrated;
    } on Object {
      return await dummyRecords();
    }
  }

  Future<List<TripRecord>> _seed() async {
    final seeded = <TripRecord>[];
    for (final record in await dummyRecords()) {
      seeded.add(await _persistPhotos(record));
    }
    await _writeAll(seeded);
    await _markMigrated();
    return seeded;
  }

  /// 以前のダミー3件を外し、2026.12.22 の記録を一度だけ入れる。
  Future<List<TripRecord>> _migrate(
    List<TripRecord> records,
    SharedPreferences prefs,
  ) async {
    final removed = [
      for (final record in records)
        if (_oldDummyIds.contains(record.id)) record,
    ];
    for (final record in removed) {
      await _deletePhotos(record);
    }
    await _removeOldFavorites();

    final next = <TripRecord>[
      for (final record in records)
        if (!_oldDummyIds.contains(record.id)) record,
    ];
    if (!next.any((record) => record.id == dummyTripId)) {
      for (final record in await dummyRecords()) {
        next.add(await _persistPhotos(record));
      }
    }
    await _writeAll(next);
    await prefs.setBool(_migrationKey, true);
    return next;
  }

  Future<void> _markMigrated() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_migrationKey, true);
    } on Object {
      // 移行済みの印を残せなくても、読み込みは続ける。
    }
  }

  Future<void> _removeOldFavorites() async {
    try {
      const favorites = FavoriteStorageService();
      final current = await favorites.loadAll();
      final next = [
        for (final photo in current)
          if (photo.tripId == null || !_oldDummyIds.contains(photo.tripId))
            photo,
      ];
      if (next.length != current.length) {
        await favorites.saveAll(next);
      }
    } on Object {
      // お気に入りを整理できなくても、旅の記録の移行は続ける。
    }
  }

  Future<void> save(TripRecord record) async {
    final current = await loadAll();
    final stored = await _persistPhotos(record);
    final next = [
      stored,
      for (final item in current)
        if (item.id != stored.id) item,
    ];
    await _writeAll(next);
  }

  Future<void> delete(String tripId) async {
    final current = await loadAll();
    TripRecord? target;
    for (final record in current) {
      if (record.id == tripId) {
        target = record;
        break;
      }
    }
    if (target == null) {
      return;
    }
    await _deletePhotos(target);
    await _writeAll([
      for (final record in current)
        if (record.id != tripId) record,
    ]);
    await _markMigrated();
  }

  Future<void> deleteAll() async {
    final current = await loadAll();
    for (final record in current) {
      await _deletePhotos(record);
    }
    await _writeAll(const []);
    await _markMigrated();
  }

  Future<void> _deletePhotos(TripRecord record) async {
    for (final visit in record.visits) {
      final path = visit.photoPath;
      if (path == null || path.isEmpty) {
        continue;
      }
      _memoryPhotos.remove(path);
      if (path.startsWith('memory:') || _inWidgetTest) {
        continue;
      }
      try {
        final file = File(path);
        if (file.existsSync()) {
          await file.delete();
        }
      } on Object {
        // 写真ファイルを消せなくても履歴の削除は続ける。
      }
    }
    if (_inWidgetTest) {
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/trips/${record.id}');
      if (folder.existsSync()) {
        await folder.delete(recursive: true);
      }
    } on Object {
      // フォルダ削除に失敗しても履歴の削除は続ける。
    }
  }

  Future<TripRecord> _persistPhotos(TripRecord record) async {
    final visits = <TripCheckpointVisit>[];
    for (final visit in record.visits) {
      final bytes = visit.photoBytes;
      if (bytes == null || bytes.isEmpty) {
        visits.add(visit);
        continue;
      }
      final extension = record.id == dummyTripId ? 'jpg' : 'png';
      final path = await _writePhoto(
        record.id,
        visit.checkpointId,
        bytes,
        extension: extension,
      );
      if (path != null) {
        _memoryPhotos[path] = bytes;
      }
      visits.add(visit.copyWith(photoPath: path, photoBytes: bytes));
    }
    return record.copyWith(visits: visits);
  }

  Future<TripRecord> _hydrate(TripRecord record) async {
    final visits = <TripCheckpointVisit>[];
    var restored = false;
    for (final visit in record.visits) {
      final path = visit.photoPath;
      Uint8List? bytes;
      if (path != null && path.isNotEmpty) {
        bytes = await _readPhoto(path);
      }
      if (record.id == dummyTripId) {
        final bundled = await _assetPhoto(visit.checkpointId);
        if (bundled != null &&
            bundled.isNotEmpty &&
            !_sameBytes(bytes, bundled)) {
          final storedPath = await _writePhoto(
            record.id,
            visit.checkpointId,
            bundled,
            extension: 'jpg',
          );
          if (storedPath != null) {
            _memoryPhotos[storedPath] = bundled;
          }
          visits.add(
            visit.copyWith(photoPath: storedPath, photoBytes: bundled),
          );
          restored = true;
          continue;
        }
      }
      if (bytes != null) {
        visits.add(visit.copyWith(photoBytes: bytes));
      } else {
        visits.add(visit);
      }
    }
    final hydrated = record.copyWith(visits: visits);
    if (restored) {
      await _replaceStored(hydrated);
    }
    return hydrated;
  }

  Future<void> _replaceStored(TripRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return;
      }
      final next = <Map<String, Object?>>[];
      for (final item in decoded) {
        if (item is! Map) {
          continue;
        }
        final map = Map<String, Object?>.from(item);
        if (map['id'] == record.id) {
          next.add(record.toJson());
        } else {
          next.add(map);
        }
      }
      await prefs.setString(_prefsKey, jsonEncode(next));
    } on Object {
      // 保存先を更新できなくても、読み込んだ画像は表示する。
    }
  }

  Future<void> _writeAll(List<TripRecord> records) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final record in records) record.toJson()]),
      );
    } on Object {
      // テスト環境など保存できない場合も画面表示は続ける。
    }
  }

  Future<String?> _writePhoto(
    String tripId,
    String checkpointId,
    Uint8List bytes, {
    String extension = 'png',
  }) async {
    if (_inWidgetTest) {
      return 'memory:$tripId:$checkpointId';
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/trips/$tripId');
      await folder.create(recursive: true);
      final file = File('${folder.path}/$checkpointId.$extension');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on Object {
      return 'memory:$tripId:$checkpointId';
    }
  }

  Future<Uint8List?> _readPhoto(String path) async {
    final cached = _memoryPhotos[path];
    if (cached != null) {
      return cached;
    }
    if (path.startsWith('memory:')) {
      return null;
    }
    try {
      final file = File(path);
      if (!file.existsSync()) {
        return null;
      }
      return await file.readAsBytes();
    } on Object {
      return null;
    }
  }

  bool _sameBytes(Uint8List? left, Uint8List right) {
    if (left == null || left.length != right.length) {
      return false;
    }
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) {
        return false;
      }
    }
    return true;
  }

  Future<void> _syncDummyFavorites(List<TripRecord> records) async {
    TripRecord? dummy;
    for (final record in records) {
      if (record.id == dummyTripId) {
        dummy = record;
        break;
      }
    }
    if (dummy == null) {
      return;
    }
    try {
      const favorites = FavoriteStorageService();
      final current = await favorites.loadAll();
      var changed = false;
      final next = <FavoritePhoto>[];
      for (final photo in current) {
        Uint8List? replacement;
        if (photo.tripId == dummyTripId && photo.checkpointId != null) {
          for (final visit in dummy.visits) {
            if (visit.checkpointId == photo.checkpointId) {
              replacement = visit.photoBytes;
              break;
            }
          }
        }
        if (replacement != null &&
            replacement.isNotEmpty &&
            !_sameBytes(photo.photoBytes, replacement)) {
          next.add(photo.copyWith(photoBytes: replacement));
          changed = true;
        } else {
          next.add(photo);
        }
      }
      if (changed) {
        await favorites.saveAll(next);
      }
    } on Object {
      // お気に入り画像を更新できなくても、旅の記録の表示は続ける。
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

  /// 初回から入っている、函館駅から赤レンガ倉庫への旅の記録。
  Future<List<TripRecord>> dummyRecords() async {
    const checkpoints = <(String, String, double, double)>[
      ('cp-01', 'チェックポイント 1', 41.77349, 140.72653),
      ('cp-02', 'チェックポイント 2', 41.77203, 140.72549),
      ('cp-03', 'チェックポイント 3', 41.77078, 140.72450),
      ('cp-04', 'チェックポイント 4', 41.76860, 140.72212),
      ('cp-05', 'チェックポイント 5', 41.76697, 140.71997),
      ('cp-06', 'チェックポイント 6', 41.76672, 140.71953),
      ('cp-07', 'チェックポイント 7', 41.76623, 140.71887),
      ('cp-08', 'チェックポイント 8', 41.76677, 140.71831),
      ('cp-09', 'チェックポイント 9', 41.76678, 140.71823),
      ('cp-10', 'チェックポイント 10', 41.76667, 140.71800),
      ('cp-11', '赤レンガ倉庫', 41.76646, 140.71790),
    ];
    final start = DateTime(2026, 12, 22, 15, 30);
    final end = DateTime(2026, 12, 22, 16);
    final visits = <TripCheckpointVisit>[];
    for (var i = 0; i < checkpoints.length; i++) {
      final checkpoint = checkpoints[i];
      final minutes = (30 * i / (checkpoints.length - 1)).round();
      visits.add(
        TripCheckpointVisit(
          checkpointId: checkpoint.$1,
          name: checkpoint.$2,
          latitude: checkpoint.$3,
          longitude: checkpoint.$4,
          passedAt: start.add(Duration(minutes: minutes)),
          photoBytes: await _assetPhoto(checkpoint.$1),
        ),
      );
    }
    return [
      TripRecord(
        id: dummyTripId,
        date: end,
        title: '赤レンガ倉庫',
        duration: end.difference(start),
        distanceMeters: 1182,
        helpCount: 0,
        styleLabel: diagnoseTripStyle(0),
        areaName: '豊川町',
        destinationName: '赤レンガ倉庫',
        routePoints: const [
          GeoPoint(41.77349, 140.72653),
          GeoPoint(41.77338, 140.72640),
          GeoPoint(41.77318, 140.72626),
          GeoPoint(41.77308, 140.72621),
          GeoPoint(41.77298, 140.72620),
          GeoPoint(41.77273, 140.72600),
          GeoPoint(41.77253, 140.72589),
          GeoPoint(41.77203, 140.72549),
          GeoPoint(41.77172, 140.72530),
          GeoPoint(41.77168, 140.72525),
          GeoPoint(41.77101, 140.72475),
          GeoPoint(41.77078, 140.72450),
          GeoPoint(41.77066, 140.72442),
          GeoPoint(41.77018, 140.72393),
          GeoPoint(41.76860, 140.72212),
          GeoPoint(41.76793, 140.72138),
          GeoPoint(41.76697, 140.71997),
          GeoPoint(41.76692, 140.71985),
          GeoPoint(41.76677, 140.71967),
          GeoPoint(41.76672, 140.71953),
          GeoPoint(41.76663, 140.71947),
          GeoPoint(41.76623, 140.71887),
          GeoPoint(41.76677, 140.71831),
          GeoPoint(41.76678, 140.71823),
          GeoPoint(41.76667, 140.71800),
          GeoPoint(41.76659, 140.71799),
          GeoPoint(41.76654, 140.71802),
          GeoPoint(41.76646, 140.71790),
        ],
        visits: visits,
        startedAt: start,
        endedAt: end,
      ),
    ];
  }
}
