import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/geo_point.dart';
import '../models/trip_record.dart';
import '../theme/app_colors.dart';
import 'trip_style.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('AutomatedTestWidgetsFlutterBinding');
}

/// 1x1 の生成りPNG。ウィジェットテストで dart:ui の画像化を避ける。
final _fallbackPhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// 完了した旅記録を端末内へ保存・読み込みする。
class TripStorageService {
  const TripStorageService();

  static const _prefsKey = 'trip_records_v1';
  static final _memoryPhotos = <String, Uint8List>{};
  static const _dummyIds = {
    'trip-20261014',
    'trip-20260928',
    'trip-20260815',
  };

  Future<List<TripRecord>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return await _seed();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return await dummyRecords();
      }
      final records = <TripRecord>[];
      for (final item in decoded) {
        if (item is Map) {
          records.add(
            await _hydrate(
              TripRecord.fromJson(Map<String, Object?>.from(item)),
            ),
          );
        }
      }
      return records;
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
    return seeded;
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
  }

  Future<void> deleteAll() async {
    final current = await loadAll();
    for (final record in current) {
      await _deletePhotos(record);
    }
    await _writeAll(const []);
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
      final path = await _writePhoto(record.id, visit.checkpointId, bytes);
      if (path != null) {
        _memoryPhotos[path] = bytes;
      }
      visits.add(visit.copyWith(photoPath: path, photoBytes: bytes));
    }
    return record.copyWith(visits: visits);
  }

  Future<TripRecord> _hydrate(TripRecord record) async {
    final visits = <TripCheckpointVisit>[];
    for (final visit in record.visits) {
      final path = visit.photoPath;
      if (path == null || path.isEmpty) {
        if (_dummyIds.contains(record.id)) {
          visits.add(visit.copyWith(photoBytes: await _dummyPhoto()));
        } else {
          visits.add(visit);
        }
        continue;
      }
      final bytes = await _readPhoto(path);
      if (bytes != null) {
        visits.add(visit.copyWith(photoBytes: bytes));
      } else if (_dummyIds.contains(record.id)) {
        visits.add(visit.copyWith(photoBytes: await _dummyPhoto()));
      } else {
        visits.add(visit);
      }
    }
    return record.copyWith(visits: visits);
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
    Uint8List bytes,
  ) async {
    if (_inWidgetTest) {
      return 'memory:$tripId:$checkpointId';
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/trips/$tripId');
      await folder.create(recursive: true);
      final file = File('${folder.path}/$checkpointId.png');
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

  /// 初回起動でも履歴が空にならない函館のダミー記録。
  Future<List<TripRecord>> dummyRecords() async {
    final photo = await _dummyPhoto();
    return [
      _dummyTrip(
        id: 'trip-20261014',
        date: DateTime(2026, 10, 14, 12, 25),
        title: '函館元町・ベイエリア',
        areaName: '函館元町',
        duration: const Duration(minutes: 75),
        distanceMeters: 2800,
        helpCount: 0,
        start: DateTime(2026, 10, 14, 11, 10),
        photo: photo,
        points: const [
          GeoPoint(41.7660, 140.7100),
          GeoPoint(41.7628, 140.7122),
          GeoPoint(41.7656, 140.7184),
        ],
        visits: [
          ('motomachi', '元町公園', 41.7660, 140.7100, DateTime(2026, 10, 14, 11, 10)),
          ('orthodox', '函館ハリストス正教会', 41.7628, 140.7122, DateTime(2026, 10, 14, 11, 35)),
          ('kanemori', '金森赤レンガ倉庫', 41.7656, 140.7184, DateTime(2026, 10, 14, 12, 25)),
        ],
      ),
      _dummyTrip(
        id: 'trip-20260928',
        date: DateTime(2026, 9, 28, 16, 40),
        title: '函館山・教会群',
        areaName: '元町',
        duration: const Duration(minutes: 110),
        distanceMeters: 4200,
        helpCount: 1,
        start: DateTime(2026, 9, 28, 14, 50),
        photo: photo,
        points: const [
          GeoPoint(41.7590, 140.7040),
          GeoPoint(41.7628, 140.7122),
          GeoPoint(41.7660, 140.7100),
        ],
        visits: [
          ('mt-hakodate', '函館山ロープウェイ', 41.7590, 140.7040, DateTime(2026, 9, 28, 14, 50)),
          ('orthodox', '函館ハリストス正教会', 41.7628, 140.7122, DateTime(2026, 9, 28, 15, 40)),
          ('motomachi', '元町公園', 41.7660, 140.7100, DateTime(2026, 9, 28, 16, 40)),
        ],
      ),
      _dummyTrip(
        id: 'trip-20260815',
        date: DateTime(2026, 8, 15, 15, 10),
        title: '五稜郭・散策',
        areaName: '五稜郭',
        duration: const Duration(minutes: 90),
        distanceMeters: 3500,
        helpCount: 3,
        start: DateTime(2026, 8, 15, 13, 40),
        photo: photo,
        points: const [
          GeoPoint(41.7968, 140.7567),
          GeoPoint(41.7945, 140.7530),
          GeoPoint(41.7980, 140.7575),
        ],
        visits: [
          ('goryokaku-tower', '五稜郭タワー', 41.7968, 140.7567, DateTime(2026, 8, 15, 13, 40)),
          ('goryokaku-park', '五稜郭公園', 41.7945, 140.7530, DateTime(2026, 8, 15, 14, 20)),
          ('goryokaku-goal', '五稜郭', 41.7980, 140.7575, DateTime(2026, 8, 15, 15, 10)),
        ],
      ),
    ];
  }

  TripRecord _dummyTrip({
    required String id,
    required DateTime date,
    required String title,
    required String areaName,
    required Duration duration,
    required int distanceMeters,
    required int helpCount,
    required DateTime start,
    required Uint8List photo,
    required List<GeoPoint> points,
    required List<(String, String, double, double, DateTime)> visits,
  }) {
    return TripRecord(
      id: id,
      date: date,
      title: title,
      duration: duration,
      distanceMeters: distanceMeters,
      helpCount: helpCount,
      styleLabel: diagnoseTripStyle(helpCount),
      areaName: areaName,
      destinationName: visits.isEmpty ? title : visits.last.$2,
      routePoints: points,
      startedAt: start,
      endedAt: date,
      visits: [
        for (final visit in visits)
          TripCheckpointVisit(
            checkpointId: visit.$1,
            name: visit.$2,
            latitude: visit.$3,
            longitude: visit.$4,
            passedAt: visit.$5,
            photoBytes: photo,
          ),
      ],
    );
  }

  Future<Uint8List> _dummyPhoto() async {
    if (_inWidgetTest) {
      return Uint8List.fromList(_fallbackPhoto);
    }
    const size = 240;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 240, 240),
      ui.Paint()..color = AppColors.mapSurface,
    );
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 150, 240, 90),
      ui.Paint()..color = AppColors.border,
    );
    canvas.drawRect(
      const ui.Rect.fromLTWH(28, 70, 80, 90),
      ui.Paint()..color = AppColors.brown,
    );
    canvas.drawRect(
      const ui.Rect.fromLTWH(128, 50, 72, 110),
      ui.Paint()..color = AppColors.brownButton,
    );
    final image = await recorder.endRecording().toImage(size, size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }
}
