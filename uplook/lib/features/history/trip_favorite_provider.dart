import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/trip_record.dart';
import '../../core/services/favorite_storage_service.dart';

final favoriteStorageServiceProvider = Provider<FavoriteStorageService>((ref) {
  return const FavoriteStorageService();
});

class TripFavoriteController extends AsyncNotifier<List<FavoritePhoto>> {
  @override
  Future<List<FavoritePhoto>> build() {
    return ref.read(favoriteStorageServiceProvider).loadAll();
  }

  bool contains(String tripId, String checkpointId) {
    final photos = state.value ?? const <FavoritePhoto>[];
    return photos.any(
      (photo) => photo.tripId == tripId && photo.checkpointId == checkpointId,
    );
  }

  Future<void> toggle({
    required TripRecord record,
    required TripCheckpointVisit visit,
  }) async {
    final current = [...(state.value ?? await future)];
    final index = current.indexWhere(
      (photo) =>
          photo.tripId == record.id && photo.checkpointId == visit.checkpointId,
    );
    if (index >= 0) {
      current.removeAt(index);
    } else {
      current.add(
        FavoritePhoto(
          id: 'trip-${record.id}-${visit.checkpointId}',
          title: visit.name,
          address: record.displayArea,
          latitude: visit.latitude,
          longitude: visit.longitude,
          capturedAt: visit.passedAt,
          distanceMeters: record.distanceMeters,
          tripId: record.id,
          checkpointId: visit.checkpointId,
          photoBytes: visit.photoBytes,
        ),
      );
    }
    await ref.read(favoriteStorageServiceProvider).saveAll(current);
    state = AsyncData(current);
  }

  Future<void> togglePhoto(FavoritePhoto photo) async {
    final current = [...(state.value ?? await future)];
    final index = current.indexWhere((item) => item.id == photo.id);
    if (index >= 0) {
      current.removeAt(index);
    } else {
      current.add(photo);
    }
    await ref.read(favoriteStorageServiceProvider).saveAll(current);
    state = AsyncData(current);
  }

  Future<void> rename({
    required String tripId,
    required String checkpointId,
    required String title,
  }) async {
    final current = [...(state.value ?? await future)];
    final next = [
      for (final photo in current)
        if (photo.tripId == tripId && photo.checkpointId == checkpointId)
          photo.copyWith(title: title)
        else
          photo,
    ];
    await ref.read(favoriteStorageServiceProvider).saveAll(next);
    state = AsyncData(next);
  }

  Future<void> removeForTrips(Set<String> tripIds) async {
    if (tripIds.isEmpty) {
      return;
    }
    final current = [...(state.value ?? await future)];
    final next = [
      for (final photo in current)
        if (photo.tripId == null || !tripIds.contains(photo.tripId)) photo,
    ];
    await ref.read(favoriteStorageServiceProvider).saveAll(next);
    state = AsyncData(next);
  }
}

final tripFavoritePhotosProvider =
    AsyncNotifierProvider<TripFavoriteController, List<FavoritePhoto>>(
      TripFavoriteController.new,
    );
