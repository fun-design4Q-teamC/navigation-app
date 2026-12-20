import '../models/mock_data.dart';
import '../models/spot.dart';

/// 場所検索の入口。Places API (New) への実通信は後から差し替える。
abstract class PlacesService {
  Future<List<Spot>> search(String query);

  Future<Spot?> findById(String id);
}

/// ダミーの函館スポットを返すモック実装。
class MockPlacesService implements PlacesService {
  const MockPlacesService();

  @override
  Future<List<Spot>> search(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return MockData.spots;
    }
    return MockData.spots.where((spot) {
      return spot.name.toLowerCase().contains(normalized) ||
          spot.area.toLowerCase().contains(normalized) ||
          spot.address.toLowerCase().contains(normalized) ||
          spot.category.toLowerCase().contains(normalized);
    }).toList();
  }

  @override
  Future<Spot?> findById(String id) async {
    for (final spot in MockData.spots) {
      if (spot.id == id) {
        return spot;
      }
    }
    return null;
  }
}
