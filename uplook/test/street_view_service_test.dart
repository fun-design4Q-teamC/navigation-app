import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uplook/core/models/mock_data.dart';
import 'package:uplook/core/services/street_view_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('キーが無いときは URL を作らない', () {
    dotenv.loadFromString(envString: 'GOOGLE_MAPS_API_KEY=');
    const service = StreetViewService();
    expect(service.imageUrl(MockData.featuredCheckpoint), isNull);
  });

  test('Street View Static API の必須パラメータを付ける', () {
    dotenv.loadFromString(envString: 'GOOGLE_MAPS_API_KEY=test-maps-key');
    const service = StreetViewService();
    final url = service.imageUrl(MockData.featuredCheckpoint);
    expect(url, isNotNull);
    final uri = Uri.parse(url!);
    expect(uri.host, 'maps.googleapis.com');
    expect(uri.path, '/maps/api/streetview');
    expect(uri.queryParameters['location'], '41.7656,140.7184');
    expect(uri.queryParameters['heading'], '0.0');
    expect(uri.queryParameters['size'], '600x600');
    expect(uri.queryParameters['fov'], '90');
    expect(uri.queryParameters['pitch'], '0');
    expect(uri.queryParameters['key'], 'test-maps-key');
  });

  test('同じ座標のまま向きだけ変えた URL を作れる', () {
    dotenv.loadFromString(envString: 'GOOGLE_MAPS_API_KEY=test-maps-key');
    const service = StreetViewService();
    final url = service.imageUrl(MockData.featuredCheckpoint, heading: 90);
    expect(url, isNotNull);
    final uri = Uri.parse(url!);
    expect(uri.queryParameters['location'], '41.7656,140.7184');
    expect(uri.queryParameters['heading'], '90.0');
  });
}
