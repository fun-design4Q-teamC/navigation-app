/// 端末内に残す最近の検索。
class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.placeId,
    required this.name,
    required this.address,
  });

  final String placeId;
  final String name;
  final String address;

  Map<String, Object?> toJson() {
    return {
      'placeId': placeId,
      'name': name,
      'address': address,
    };
  }

  factory SearchHistoryEntry.fromJson(Map<String, Object?> json) {
    return SearchHistoryEntry(
      placeId: json['placeId']! as String,
      name: json['name']! as String,
      address: json['address'] as String? ?? '',
    );
  }
}
