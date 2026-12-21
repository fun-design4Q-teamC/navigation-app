import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/mock_data.dart';
import '../../core/models/place_suggestion.dart';
import '../../core/models/search_history_entry.dart';
import '../../core/models/spot.dart';
import '../../core/services/places_service.dart';
import '../../core/services/search_history_service.dart';

final placesServiceProvider = Provider<PlacesService>((ref) {
  return createPlacesService();
});

final searchHistoryServiceProvider = Provider<SearchHistoryService>((ref) {
  return const SearchHistoryService();
});

class HomeState {
  const HomeState({
    required this.query,
    required this.suggestions,
    required this.searchHistory,
    required this.favoritePhotoIds,
    this.selectedSpot,
    this.selectedPhoto,
    this.highlightedPhotoId,
    this.searchOpen = false,
    this.favoritesExpanded = false,
    this.searchLoading = false,
    this.spotLoading = false,
    this.searchError,
  });

  factory HomeState.initial() {
    return HomeState(
      query: '',
      suggestions: const [],
      searchHistory: const [],
      favoritePhotoIds: {
        for (final photo in MockData.favoritePhotos) photo.id,
      },
    );
  }

  final String query;
  final List<PlaceSuggestion> suggestions;
  final List<SearchHistoryEntry> searchHistory;
  final Set<String> favoritePhotoIds;
  final Spot? selectedSpot;
  final FavoritePhoto? selectedPhoto;
  final String? highlightedPhotoId;
  final bool searchOpen;
  final bool favoritesExpanded;
  final bool searchLoading;
  final bool spotLoading;
  final String? searchError;

  List<FavoritePhoto> get favoritePhotos {
    return MockData.favoritePhotos
        .where((photo) => favoritePhotoIds.contains(photo.id))
        .toList();
  }

  HomeState copyWith({
    String? query,
    List<PlaceSuggestion>? suggestions,
    List<SearchHistoryEntry>? searchHistory,
    Set<String>? favoritePhotoIds,
    Spot? selectedSpot,
    FavoritePhoto? selectedPhoto,
    String? highlightedPhotoId,
    bool? searchOpen,
    bool? favoritesExpanded,
    bool? searchLoading,
    bool? spotLoading,
    String? searchError,
    bool clearSelectedSpot = false,
    bool clearSelectedPhoto = false,
    bool clearHighlightedPhoto = false,
    bool clearSearchError = false,
  }) {
    return HomeState(
      query: query ?? this.query,
      suggestions: suggestions ?? this.suggestions,
      searchHistory: searchHistory ?? this.searchHistory,
      favoritePhotoIds: favoritePhotoIds ?? this.favoritePhotoIds,
      selectedSpot: clearSelectedSpot ? null : selectedSpot ?? this.selectedSpot,
      selectedPhoto:
          clearSelectedPhoto ? null : selectedPhoto ?? this.selectedPhoto,
      highlightedPhotoId: clearHighlightedPhoto
          ? null
          : highlightedPhotoId ?? this.highlightedPhotoId,
      searchOpen: searchOpen ?? this.searchOpen,
      favoritesExpanded: favoritesExpanded ?? this.favoritesExpanded,
      searchLoading: searchLoading ?? this.searchLoading,
      spotLoading: spotLoading ?? this.spotLoading,
      searchError: clearSearchError ? null : searchError ?? this.searchError,
    );
  }
}

class HomeController extends Notifier<HomeState> {
  Timer? _debounce;
  int _autocompleteToken = 0;

  @override
  HomeState build() {
    ref.onDispose(() => _debounce?.cancel());
    return HomeState.initial();
  }

  Future<void> openSearch() async {
    state = state.copyWith(
      searchOpen: true,
      query: '',
      suggestions: const [],
      searchLoading: false,
      clearSelectedSpot: true,
      clearSearchError: true,
    );
    await loadHistory();
  }

  void closeSearch() {
    _debounce?.cancel();
    state = state.copyWith(searchOpen: false, searchLoading: false);
  }

  Future<void> loadHistory() async {
    final history = await ref.read(searchHistoryServiceProvider).load();
    state = state.copyWith(searchHistory: history);
  }

  void onQueryChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    state = state.copyWith(
      query: query,
      searchOpen: true,
      suggestions: trimmed.isEmpty ? const [] : state.suggestions,
      searchLoading: trimmed.isNotEmpty,
      clearSearchError: true,
    );
    if (trimmed.isEmpty) {
      state = state.copyWith(searchLoading: false, suggestions: const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      autocomplete(trimmed);
    });
  }

  Future<void> autocomplete(String query) async {
    final token = ++_autocompleteToken;
    state = state.copyWith(searchLoading: true, clearSearchError: true);
    try {
      final suggestions =
          await ref.read(placesServiceProvider).autocomplete(query);
      if (token != _autocompleteToken) {
        return;
      }
      state = state.copyWith(
        suggestions: suggestions,
        searchLoading: false,
        clearSearchError: true,
      );
    } on PlacesException catch (error) {
      if (token != _autocompleteToken) {
        return;
      }
      state = state.copyWith(
        searchLoading: false,
        searchError: error.message,
        suggestions: const [],
      );
    } catch (_) {
      if (token != _autocompleteToken) {
        return;
      }
      state = state.copyWith(
        searchLoading: false,
        searchError: '場所の検索に失敗しました。しばらくしてから再度お試しください。',
        suggestions: const [],
      );
    }
  }

  Future<void> retrySearch() async {
    final query = state.query.trim();
    if (query.isEmpty) {
      await loadHistory();
      return;
    }
    await autocomplete(query);
  }

  Future<Spot?> openPlace(String placeId, {bool saveHistory = true}) async {
    state = state.copyWith(spotLoading: true, clearSearchError: true);
    try {
      final spot = await ref.read(placesServiceProvider).getPlaceDetails(placeId);
      final history = saveHistory
          ? await ref.read(searchHistoryServiceProvider).add(
                SearchHistoryEntry(
                  placeId: spot.id,
                  name: spot.name,
                  address: spot.address,
                ),
              )
          : state.searchHistory;
      state = state.copyWith(
        selectedSpot: spot,
        searchHistory: history,
        searchOpen: false,
        favoritesExpanded: false,
        spotLoading: false,
        searchLoading: false,
        clearSelectedPhoto: true,
        clearSearchError: true,
      );
      return spot;
    } on PlacesException catch (error) {
      state = state.copyWith(
        spotLoading: false,
        searchError: error.message,
        searchOpen: state.searchOpen,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        spotLoading: false,
        searchError: '場所の情報を取得できませんでした。しばらくしてから再度お試しください。',
      );
      return null;
    }
  }

  void selectSpot(Spot spot) {
    state = state.copyWith(
      selectedSpot: spot,
      searchOpen: false,
      favoritesExpanded: false,
      clearSelectedPhoto: true,
    );
  }

  void clearSpot() {
    state = state.copyWith(clearSelectedSpot: true);
  }

  Future<void> removeHistory(String placeId) async {
    final history =
        await ref.read(searchHistoryServiceProvider).remove(placeId);
    state = state.copyWith(searchHistory: history);
  }

  Future<void> clearHistory() async {
    final history = await ref.read(searchHistoryServiceProvider).clear();
    state = state.copyWith(searchHistory: history);
  }

  void openPhoto(FavoritePhoto photo) {
    state = state.copyWith(selectedPhoto: photo);
  }

  void closePhoto() {
    state = state.copyWith(clearSelectedPhoto: true);
  }

  void toggleFavorite(String photoId) {
    final next = {...state.favoritePhotoIds};
    if (!next.add(photoId)) {
      next.remove(photoId);
    }
    state = state.copyWith(
      favoritePhotoIds: next,
      clearSelectedPhoto: !next.contains(photoId),
    );
  }

  void setFavoritesExpanded(bool expanded) {
    state = state.copyWith(
      favoritesExpanded: expanded,
      clearSelectedSpot: expanded,
    );
  }

  void highlightPhoto(String photoId) {
    state = state.copyWith(
      highlightedPhotoId: photoId,
      favoritesExpanded: false,
      clearSelectedPhoto: true,
      clearSelectedSpot: true,
    );
  }
}

final homeControllerProvider =
    NotifierProvider<HomeController, HomeState>(HomeController.new);
