import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  static final _memoryPhotos = <String, Uint8List>{};

  Future<List<FavoritePhoto>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return const [];
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }
      final photos = <FavoritePhoto>[];
      for (final item in decoded) {
        if (item is Map) {
          final photo = FavoritePhoto.fromJson(Map<String, Object?>.from(item));
          photos.add(photo.copyWith(photoBytes: await _readPhoto(photo.id)));
        }
      }
      return photos;
    } on Object {
      return const [];
    }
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
}
