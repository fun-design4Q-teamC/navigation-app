import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 通知とバイブレーションの端末内設定。
class AppSettings {
  const AppSettings({
    this.notificationsEnabled = true,
    this.vibrationEnabled = true,
  });

  final bool notificationsEnabled;
  final bool vibrationEnabled;

  AppSettings copyWith({
    bool? notificationsEnabled,
    bool? vibrationEnabled,
  }) {
    return AppSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    );
  }
}

/// SharedPreferences へ設定を保存・読み込みする。
class SettingsService {
  const SettingsService();

  static const notificationsKey = 'settings_notifications_enabled';
  static const vibrationKey = 'settings_vibration_enabled';

  Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppSettings(
        notificationsEnabled: prefs.getBool(notificationsKey) ?? true,
        vibrationEnabled: prefs.getBool(vibrationKey) ?? true,
      );
    } on Object {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(notificationsKey, settings.notificationsEnabled);
      await prefs.setBool(vibrationKey, settings.vibrationEnabled);
    } on Object {
      // 保存に失敗しても画面操作は続ける。
    }
  }
}

class SettingsController extends Notifier<AppSettings> {
  final _service = const SettingsService();

  @override
  AppSettings build() {
    _restore();
    return const AppSettings();
  }

  Future<void> _restore() async {
    state = await _service.load();
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    state = state.copyWith(notificationsEnabled: enabled);
    await _service.save(state);
  }

  Future<void> setVibrationEnabled(bool enabled) async {
    state = state.copyWith(vibrationEnabled: enabled);
    await _service.save(state);
  }
}

/// 通知・バイブレーション設定。再起動後も維持する。
final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
