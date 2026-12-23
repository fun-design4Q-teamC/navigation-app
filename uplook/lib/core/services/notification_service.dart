import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'settings_service.dart';

bool get _inWidgetTest {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return name.contains('TestWidgetsFlutterBinding') ||
      name.contains('IntegrationTestWidgetsFlutterBinding');
}

/// ローカル通知。設定の通知がオンのときだけ送る。
class NotificationService {
  NotificationService();

  static const checkpointId = 1001;
  static const reminderId = 1002;
  static const goalId = 1003;
  static const guidanceId = 1004;
  static const testId = 1005;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> initialize() async {
    if (_ready || _inWidgetTest) {
      _ready = true;
      return;
    }
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      defaultPresentAlert: true,
      defaultPresentBanner: true,
      defaultPresentSound: true,
      defaultPresentList: true,
    );
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(iOS: darwin, macOS: darwin),
      );
      _ready = true;
    } on Object {
      _ready = false;
    }
  }

  Future<bool> requestPermission() async {
    if (_inWidgetTest) {
      return true;
    }
    await initialize();
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? true;
    } on Object {
      return false;
    }
  }

  Future<void> showTest() async {
    if (_inWidgetTest) {
      return;
    }
    await initialize();
    try {
      await _plugin.cancel(id: testId);
      await _plugin.zonedSchedule(
        id: testId,
        title: 'uplook',
        body: '通知のテストです。案内中の接近や再開のお知らせが届きます。',
        scheduledDate: tz.TZDateTime.now(tz.UTC).add(const Duration(seconds: 5)),
        notificationDetails: const NotificationDetails(
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
            presentList: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on Object {
      // 権限拒否や未初期化でもクラッシュさせない。
    }
  }

  Future<void> showCheckpointApproach() {
    return _show(
      id: checkpointId,
      title: 'まもなくチェックポイントです',
      body: 'まもなくチェックポイントです！見本の景色を探して撮影しましょう',
    );
  }

  Future<void> showGentleReminder() {
    return _show(
      id: reminderId,
      title: 'ルート案内',
      body: '少し周りを見渡して、見本の景色がある方向へ進んでみましょう。',
    );
  }

  Future<void> showGoalNearby() {
    return _show(
      id: goalId,
      title: 'ゴールまであと少しです！',
      body: 'ゴールまであと少しです！最後の景色を探して撮影しましょう。',
    );
  }

  Future<void> showGuidanceInProgress() {
    return _show(
      id: guidanceId,
      title: 'uplookでルート案内中です',
      body: 'uplookでルート案内中です。次の景色を探しましょう',
    );
  }

  Future<void> cancelGuidance() async {
    if (_inWidgetTest) {
      return;
    }
    try {
      await _plugin.cancel(id: guidanceId);
    } on Object {
      // 通知の取り消しに失敗しても案内は続ける。
    }
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
  }) async {
    if (_inWidgetTest) {
      return;
    }
    await initialize();
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
            presentList: true,
          ),
        ),
      );
    } on Object {
      // 権限拒否や未初期化でもクラッシュさせない。
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// 設定がオンのときだけ通知を送る入口。
class NotificationController {
  const NotificationController(this._ref);

  final Ref _ref;

  bool get _enabled => _ref.read(settingsProvider).notificationsEnabled;

  NotificationService get _service => _ref.read(notificationServiceProvider);

  Future<bool> requestPermission() => _service.requestPermission();

  Future<void> showTest() async {
    if (!_enabled) {
      return;
    }
    await _service.showTest();
  }

  Future<void> showCheckpointApproach() async {
    if (!_enabled) {
      return;
    }
    await _service.showCheckpointApproach();
  }

  Future<void> showGentleReminder() async {
    if (!_enabled) {
      return;
    }
    await _service.showGentleReminder();
  }

  Future<void> showGoalNearby() async {
    if (!_enabled) {
      return;
    }
    await _service.showGoalNearby();
  }

  Future<void> showGuidanceInProgress() async {
    if (!_enabled) {
      return;
    }
    await _service.showGuidanceInProgress();
  }

  Future<void> cancelGuidance() => _service.cancelGuidance();
}

final notificationControllerProvider = Provider<NotificationController>(
  NotificationController.new,
);

/// 案内中にアプリを閉じた通知を、次に開くまで一度だけにする。
class GuidanceCloseNoticeController extends Notifier<bool> {
  @override
  bool build() => false;

  bool get alreadySent => state;

  void markSent() => state = true;

  void reset() => state = false;
}

final guidanceCloseNoticeProvider =
    NotifierProvider<GuidanceCloseNoticeController, bool>(
      GuidanceCloseNoticeController.new,
    );
