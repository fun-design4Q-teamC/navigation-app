import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// チェックポイントで残した正方形写真。
class CapturedCheckpointPhoto {
  const CapturedCheckpointPhoto({
    required this.checkpointId,
    required this.checkpointName,
    required this.bytes,
    required this.capturedAt,
    required this.matchPercent,
  });

  final String checkpointId;
  final String checkpointName;
  final Uint8List bytes;
  final DateTime capturedAt;
  final int matchPercent;
}

class TripCaptureController extends Notifier<List<CapturedCheckpointPhoto>> {
  @override
  List<CapturedCheckpointPhoto> build() => const [];

  void add(CapturedCheckpointPhoto photo) {
    state = [...state, photo];
  }

  void reset() => state = const [];
}

/// いまの旅で撮影したチェックポイント写真。
final tripCaptureProvider =
    NotifierProvider<TripCaptureController, List<CapturedCheckpointPhoto>>(
      TripCaptureController.new,
    );
