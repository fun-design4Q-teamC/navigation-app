import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../config/env_config.dart';
import '../models/mock_data.dart';
import '../models/place_suggestion.dart';
import '../models/spot.dart';

/// Places API 呼び出しの失敗。画面には [message] を出す。
class PlacesException implements Exception {
  const PlacesException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 場所検索の入口。
abstract class PlacesService {
  Future<List<PlaceSuggestion>> autocomplete(String query);

  Future<Spot> getPlaceDetails(String placeId);
}

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('TestWidgetsFlutterBinding');
}

/// 実行環境に合わせて本番 API かテスト用モックを返す。
PlacesService createPlacesService() {
  if (_inWidgetTest) {
    return const MockPlacesService();
  }
  return const GooglePlacesService();
}

/// Places API (New) で予測変換と詳細を取る。
class GooglePlacesService implements PlacesService {
  const GooglePlacesService();

  static const _hakodateLat = 41.7667;
  static const _hakodateLng = 140.7168;
  static const _biasRadiusMeters = 20000.0;
  static const _detailsFields =
      'id,displayName,formattedAddress,shortFormattedAddress,location,'
      'nationalPhoneNumber,internationalPhoneNumber,regularOpeningHours,'
      'currentOpeningHours,photos,primaryTypeDisplayName,addressComponents';

  @override
  Future<List<PlaceSuggestion>> autocomplete(String query) async {
    final input = query.trim();
    if (input.isEmpty) {
      return const [];
    }
    final decoded = await _postJson(
      Uri.https('places.googleapis.com', '/v1/places:autocomplete'),
      {
        'input': input,
        'languageCode': 'ja',
        'regionCode': 'jp',
        'locationBias': {
          'circle': {
            'center': {
              'latitude': _hakodateLat,
              'longitude': _hakodateLng,
            },
            'radius': _biasRadiusMeters,
          },
        },
      },
    );
    final suggestions = decoded['suggestions'] as List<dynamic>? ?? const [];
    final results = <PlaceSuggestion>[];
    for (final item in suggestions) {
      if (item is! Map) {
        continue;
      }
      final prediction = item['placePrediction'];
      if (prediction is! Map) {
        continue;
      }
      final placeId = _normalizePlaceId(
        prediction['placeId'] as String? ?? prediction['place'] as String? ?? '',
      );
      if (placeId.isEmpty) {
        continue;
      }
      final structured = prediction['structuredFormat'];
      final mainText = structured is Map
          ? ((structured['mainText'] as Map?)?['text'] as String?)
          : null;
      final secondary = structured is Map
          ? ((structured['secondaryText'] as Map?)?['text'] as String?)
          : null;
      final fallback = (prediction['text'] as Map?)?['text'] as String?;
      results.add(
        PlaceSuggestion(
          placeId: placeId,
          name: (mainText ?? fallback ?? '').trim(),
          secondaryText: (secondary ?? '').trim(),
        ),
      );
    }
    return results;
  }

  @override
  Future<Spot> getPlaceDetails(String placeId) async {
    final id = _normalizePlaceId(placeId);
    if (id.isEmpty) {
      throw const PlacesException('場所の情報を取得できませんでした');
    }
    final decoded = await _getJson(
      Uri.https('places.googleapis.com', '/v1/places/$id', {
        'languageCode': 'ja',
        'regionCode': 'jp',
      }),
      fieldMask: _detailsFields,
    );
    return _spotFromDetails(decoded, fallbackId: id);
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, Object?> body,
  ) async {
    final apiKey = _requireApiKey();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('X-Goog-Api-Key', apiKey);
      request.add(utf8.encode(jsonEncode(body)));
      return await _readJson(request);
    } on PlacesException {
      rethrow;
    } on SocketException {
      throw const PlacesException('通信できませんでした。接続を確認して再度お試しください。');
    } on HttpException {
      throw const PlacesException('場所の検索に失敗しました。しばらくしてから再度お試しください。');
    } catch (_) {
      throw const PlacesException('場所の検索に失敗しました。しばらくしてから再度お試しください。');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _getJson(
    Uri uri, {
    required String fieldMask,
  }) async {
    final apiKey = _requireApiKey();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri);
      request.headers.set('X-Goog-Api-Key', apiKey);
      request.headers.set('X-Goog-FieldMask', fieldMask);
      return await _readJson(request);
    } on PlacesException {
      rethrow;
    } on SocketException {
      throw const PlacesException('通信できませんでした。接続を確認して再度お試しください。');
    } on HttpException {
      throw const PlacesException('場所の情報を取得できませんでした。しばらくしてから再度お試しください。');
    } catch (_) {
      throw const PlacesException('場所の情報を取得できませんでした。しばらくしてから再度お試しください。');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _readJson(HttpClientRequest request) async {
    final response = await request.close().timeout(const Duration(seconds: 8));
    final body = await utf8.decodeStream(response);
    if (response.statusCode == 429) {
      throw const PlacesException('検索の利用上限に達しました。しばらくしてから再度お試しください。');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const PlacesException('場所の情報を取得できませんでした。しばらくしてから再度お試しください。');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const PlacesException('場所の情報を取得できませんでした');
    }
    return decoded;
  }

  String _requireApiKey() {
    final apiKey = EnvConfig.googleMapsApiKey;
    if (apiKey.isEmpty) {
      throw const PlacesException('地図の検索キーが設定されていません');
    }
    return apiKey;
  }

  Spot _spotFromDetails(Map<String, dynamic> json, {required String fallbackId}) {
    final location = json['location'] as Map<String, dynamic>? ?? const {};
    final displayName = json['displayName'] as Map<String, dynamic>?;
    final hours = json['regularOpeningHours'] as Map<String, dynamic>?;
    final current = json['currentOpeningHours'] as Map<String, dynamic>?;
    final weekday = hours?['weekdayDescriptions'] as List<dynamic>?;
    final photos = json['photos'] as List<dynamic>? ?? const [];
    final photoName = photos.isNotEmpty && photos.first is Map
        ? (photos.first as Map)['name'] as String?
        : null;
    final typeName = json['primaryTypeDisplayName'] as Map<String, dynamic>?;
    return Spot(
      id: _normalizePlaceId(json['id'] as String? ?? fallbackId),
      name: (displayName?['text'] as String?)?.trim().isNotEmpty == true
          ? displayName!['text'] as String
          : '名称不明の場所',
      area: _areaFromDetails(json),
      address: (json['formattedAddress'] as String?) ??
          (json['shortFormattedAddress'] as String?) ??
          '',
      latitude: (location['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (location['longitude'] as num?)?.toDouble() ?? 0,
      category: (typeName?['text'] as String?) ?? 'スポット',
      openingHours: weekday == null || weekday.isEmpty
          ? '営業時間の情報はありません'
          : weekday.map((item) => item.toString()).join('\n'),
      phoneNumber: (json['nationalPhoneNumber'] as String?) ??
          (json['internationalPhoneNumber'] as String?) ??
          '',
      walkMinutes: 0,
      isOpen: current?['openNow'] as bool? ?? hours?['openNow'] as bool? ?? false,
      photoUrl: _photoUrl(photoName),
    );
  }

  String _areaFromDetails(Map<String, dynamic> json) {
    final components = json['addressComponents'] as List<dynamic>? ?? const [];
    for (final item in components) {
      if (item is! Map) {
        continue;
      }
      final types = (item['types'] as List<dynamic>? ?? const [])
          .map((type) => type.toString())
          .toSet();
      if (types.contains('sublocality') ||
          types.contains('sublocality_level_1') ||
          types.contains('locality')) {
        return (item['longText'] as String?) ??
            (item['shortText'] as String?) ??
            '';
      }
    }
    return (json['shortFormattedAddress'] as String?) ?? '';
  }

  String? _photoUrl(String? photoName) {
    if (photoName == null || photoName.isEmpty) {
      return null;
    }
    final apiKey = EnvConfig.googleMapsApiKey;
    if (apiKey.isEmpty) {
      return null;
    }
    return Uri.https('places.googleapis.com', '/v1/$photoName/media', {
      'maxWidthPx': '800',
      'key': apiKey,
    }).toString();
  }

  String _normalizePlaceId(String raw) {
    final value = raw.trim();
    if (value.startsWith('places/')) {
      return value.substring('places/'.length);
    }
    return value;
  }
}

/// ウィジェットテスト向けの函館スポット。
class MockPlacesService implements PlacesService {
  const MockPlacesService();

  @override
  Future<List<PlaceSuggestion>> autocomplete(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return const [];
    }
    return MockData.spots
        .where((spot) {
          return spot.name.toLowerCase().contains(normalized) ||
              spot.area.toLowerCase().contains(normalized) ||
              spot.address.toLowerCase().contains(normalized) ||
              spot.category.toLowerCase().contains(normalized);
        })
        .map(
          (spot) => PlaceSuggestion(
            placeId: spot.id,
            name: spot.name,
            secondaryText: '${spot.area} ・ ${spot.address}',
          ),
        )
        .toList();
  }

  @override
  Future<Spot> getPlaceDetails(String placeId) async {
    for (final spot in MockData.spots) {
      if (spot.id == placeId) {
        return spot;
      }
    }
    throw const PlacesException('場所の情報を取得できませんでした');
  }
}
