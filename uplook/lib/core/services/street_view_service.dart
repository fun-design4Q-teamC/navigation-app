import '../config/env_config.dart';
import '../models/checkpoint.dart';

/// Street View Static API の見本写真 URL を組み立てる。
class StreetViewService {
  const StreetViewService();

  static const defaultSize = '600x600';
  static const defaultFov = 90;
  static const defaultPitch = 0;

  /// キーが無いときは null。呼び出し側でフォールバック表示する。
  String? imageUrl(
    Checkpoint checkpoint, {
    String size = defaultSize,
    int fov = defaultFov,
    int pitch = defaultPitch,
  }) {
    final apiKey = EnvConfig.googleMapsApiKey;
    if (apiKey.isEmpty) {
      return null;
    }
    return Uri.https('maps.googleapis.com', '/maps/api/streetview', {
      'size': size,
      'location': '${checkpoint.latitude},${checkpoint.longitude}',
      'heading': checkpoint.heading.toStringAsFixed(1),
      'fov': '$fov',
      'pitch': '$pitch',
      'key': apiKey,
    }).toString();
  }
}
