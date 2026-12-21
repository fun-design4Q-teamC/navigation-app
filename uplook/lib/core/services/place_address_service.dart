import 'dart:convert';
import 'dart:io';

import '../config/env_config.dart';

/// 座標から、その場所の住所を取る。
class PlaceAddressService {
  const PlaceAddressService();

  Future<String?> lookup({
    required double latitude,
    required double longitude,
  }) async {
    final apiKey = EnvConfig.googleMapsApiKey;
    if (apiKey.isEmpty) {
      return null;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(
        Uri.https('places.googleapis.com', '/v1/places:searchNearby'),
      );
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('X-Goog-Api-Key', apiKey);
      request.headers.set(
        'X-Goog-FieldMask',
        'places.formattedAddress,places.shortFormattedAddress',
      );
      request.add(
        utf8.encode(
          jsonEncode({
            'languageCode': 'ja',
            'regionCode': 'jp',
            'maxResultCount': 1,
            'rankPreference': 'DISTANCE',
            'locationRestriction': {
              'circle': {
                'center': {
                  'latitude': latitude,
                  'longitude': longitude,
                },
                'radius': 80.0,
              },
            },
          }),
        ),
      );
      final response = await request.close().timeout(const Duration(seconds: 8));
      final body = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final places = decoded['places'] as List<dynamic>? ?? const [];
      if (places.isEmpty || places.first is! Map) {
        return null;
      }
      final place = places.first as Map;
      final address = (place['formattedAddress'] as String?) ??
          (place['shortFormattedAddress'] as String?);
      if (address == null || address.trim().isEmpty) {
        return null;
      }
      return address.trim();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
