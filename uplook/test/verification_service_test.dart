import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:uplook/core/models/checkpoint.dart';
import 'package:uplook/core/services/location_service.dart';
import 'package:uplook/core/services/verification_service.dart';

void main() {
  const service = VerificationService();
  const target = Checkpoint(
    id: 'kanemori',
    name: '金森赤レンガ倉庫',
    area: '末広町',
    latitude: 41.7656,
    longitude: 140.7184,
    targetViewLabel: '目標景色: 金森赤レンガ倉庫周辺',
    order: 1,
    heading: 90,
  );

  test('遠い位置では第1段階で再撮影になる', () async {
    final result = await service.verify(
      target: target,
      fix: const LocationFix(latitude: 41.7660, longitude: 140.7100),
      heading: 90,
      capturedBytes: Uint8List(0),
    );
    expect(result.passed, isFalse);
    expect(result.stage1Passed, isFalse);
    expect(result.feedback, contains('近づいて'));
  });

  test('逆向きでは第1段階で再撮影になる', () async {
    final result = await service.verify(
      target: target,
      fix: const LocationFix(
        latitude: 41.7656,
        longitude: 140.7184,
        heading: 270,
      ),
      heading: 270,
      capturedBytes: Uint8List(0),
    );
    expect(result.passed, isFalse);
    expect(result.feedback, contains('同じ方角'));
  });

  test('位置クリア強制なら第1段階を通して判定を続けられる', () async {
    final result = await service.verify(
      target: target,
      fix: const LocationFix(latitude: 41.7660, longitude: 140.7100),
      heading: 0,
      capturedBytes: Uint8List(0),
      forceStage1Pass: true,
    );
    expect(result.stage1Passed, isTrue);
    expect(result.passed, isTrue);
    expect(result.usedAi, isFalse);
  });

  test('方位差は 180 度を超えても最短角で測る', () {
    expect(VerificationService.headingDifference(10, 350), 20);
    expect(VerificationService.headingDifference(90, 90), 0);
  });
}
