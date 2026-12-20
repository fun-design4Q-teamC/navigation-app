import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/mock_data.dart';
import '../../core/models/spot.dart';
import '../../core/services/places_service.dart';

final placesServiceProvider = Provider<PlacesService>((ref) {
  return const MockPlacesService();
});

class HomeState {
  const HomeState({
    required this.query,
    required this.results,
    required this.favoritePhotoIds,
    this.selectedSpot,
    this.selectedPhoto,
    this.highlightedPhotoId,
    this.searchOpen = false,
    this.favoritesExpanded = false,
  });

  factory HomeState.initial() {
    return HomeState(
      query: '',
      results: MockData.spots,
      favoritePhotoIds: {
        for (final photo in MockData.favoritePhotos) photo.id,
      },
    );
  }

  final String query;
  final List<Spot> results;
  final Set<String> favoritePhotoIds;
  final Spot? selectedSpot;
  final FavoritePhoto? selectedPhoto;
  final String? highlightedPhotoId;
  final bool searchOpen;
  final bool favoritesExpanded;

  List<FavoritePhoto> get favoritePhotos {
    return MockData.favoritePhotos
        .where((photo) => favoritePhotoIds.contains(photo.id))
        .toList();
  }

  HomeState copyWith({
    String? query,
    List<Spot>? results,
    Set<String>? favoritePhotoIds,
    Spot? selectedSpot,
    FavoritePhoto? selectedPhoto,
    String? highlightedPhotoId,
    bool? searchOpen,
    bool? favoritesExpanded,
    bool clearSelectedSpot = false,
    bool clearSelectedPhoto = false,
    bool clearHighlightedPhoto = false,
  }) {
    return HomeState(
      query: query ?? this.query,
      results: results ?? this.results,
      favoritePhotoIds: favoritePhotoIds ?? this.favoritePhotoIds,
      selectedSpot: clearSelectedSpot ? null : selectedSpot ?? this.selectedSpot,
      selectedPhoto:
          clearSelectedPhoto ? null : selectedPhoto ?? this.selectedPhoto,
      highlightedPhotoId: clearHighlightedPhoto
          ? null
          : highlightedPhotoId ?? this.highlightedPhotoId,
      searchOpen: searchOpen ?? this.searchOpen,
      favoritesExpanded: favoritesExpanded ?? this.favoritesExpanded,
    );
  }
}

class HomeController extends Notifier<HomeState> {
  @override
  HomeState build() => HomeState.initial();

  Future<void> openSearch() async {
    state = state.copyWith(searchOpen: true, clearSelectedSpot: true);
    await search(state.query);
  }

  void closeSearch() {
    state = state.copyWith(searchOpen: false);
  }

  Future<void> search(String query) async {
    final results = await ref.read(placesServiceProvider).search(query);
    state = state.copyWith(query: query, results: results, searchOpen: true);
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
