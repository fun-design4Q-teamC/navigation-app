import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/trip_record.dart';
import '../../core/services/trip_storage_service.dart';

final tripStorageServiceProvider = Provider<TripStorageService>((ref) {
  return const TripStorageService();
});

class TripHistoryController extends AsyncNotifier<List<TripRecord>> {
  @override
  Future<List<TripRecord>> build() {
    return ref.read(tripStorageServiceProvider).loadAll();
  }

  Future<void> save(TripRecord record) async {
    await ref.read(tripStorageServiceProvider).save(record);
    state = AsyncData(await ref.read(tripStorageServiceProvider).loadAll());
  }

  Future<void> delete(String tripId) async {
    await ref.read(tripStorageServiceProvider).delete(tripId);
    state = AsyncData(await ref.read(tripStorageServiceProvider).loadAll());
  }
}

final tripHistoryProvider =
    AsyncNotifierProvider<TripHistoryController, List<TripRecord>>(
      TripHistoryController.new,
    );

class TripClockController extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void markStarted([DateTime? at]) {
    state ??= at ?? DateTime.now();
  }

  void reset() => state = null;
}

/// 案内を始めた時刻。ゴール画面の所要時間に使う。
final tripClockProvider = NotifierProvider<TripClockController, DateTime?>(
  TripClockController.new,
);

class EarlyEndLocation {
  const EarlyEndLocation({
    required this.latitude,
    required this.longitude,
    required this.name,
  });

  final double latitude;
  final double longitude;
  final String name;
}

class EarlyEndController extends Notifier<EarlyEndLocation?> {
  @override
  EarlyEndLocation? build() => null;

  void mark(EarlyEndLocation location) => state = location;

  void reset() => state = null;
}

/// 途中で記録して終了したときの地点。通常のゴールでは null。
final earlyEndProvider = NotifierProvider<EarlyEndController, EarlyEndLocation?>(
  EarlyEndController.new,
);
