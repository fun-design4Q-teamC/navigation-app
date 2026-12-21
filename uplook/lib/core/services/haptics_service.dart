import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_service.dart';

/// 設定のバイブレーションがオンのときだけ触覚フィードバックを返す。
class HapticsService {
  const HapticsService(this._ref);

  final Ref _ref;

  bool get _enabled => _ref.read(settingsProvider).vibrationEnabled;

  Future<void> light() => _run(HapticFeedback.lightImpact);

  Future<void> medium() => _run(HapticFeedback.mediumImpact);

  Future<void> heavy() => _run(HapticFeedback.heavyImpact);

  Future<void> selection() => _run(HapticFeedback.selectionClick);

  /// 判定NGなど、短い振動を2回返してやり直しを伝える。
  Future<void> error() async {
    if (!_enabled) {
      return;
    }
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (!_enabled) {
      return;
    }
    await HapticFeedback.mediumImpact();
  }

  /// ゴール到達の達成感。
  Future<void> celebrate() async {
    if (!_enabled) {
      return;
    }
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!_enabled) {
      return;
    }
    await HapticFeedback.heavyImpact();
  }

  Future<void> _run(Future<void> Function() feedback) async {
    if (!_enabled) {
      return;
    }
    try {
      await feedback();
    } on Object {
      // シミュレータや非対応端末では振動できなくても続行する。
    }
  }
}

final hapticsProvider = Provider<HapticsService>(HapticsService.new);
