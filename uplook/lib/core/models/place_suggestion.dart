/// Places Autocomplete の候補。
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.placeId,
    required this.name,
    this.secondaryText = '',
  });

  final String placeId;
  final String name;
  final String secondaryText;
}
