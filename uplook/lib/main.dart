import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/navigation/navigation_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadEnv();
  runApp(const ProviderScope(child: UplookApp()));
}

Future<void> _loadEnv() async {
  // 未作成でも起動する。プレースホルダーのキーは EnvConfig が空文字として扱う。
  await dotenv.load(fileName: '.env', isOptional: true);
}

class UplookApp extends ConsumerStatefulWidget {
  const UplookApp({super.key});

  @override
  ConsumerState<UplookApp> createState() => _UplookAppState();
}

class _UplookAppState extends ConsumerState<UplookApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationServiceProvider).initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final guiding = ref.read(navigationSessionStartedProvider);
    final notifications = ref.read(notificationControllerProvider);
    if (!guiding) {
      return;
    }
    if (state == AppLifecycleState.paused) {
      final notice = ref.read(guidanceCloseNoticeProvider.notifier);
      if (notice.alreadySent) {
        return;
      }
      notice.markSent();
      notifications.showGuidanceInProgress();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(guidanceCloseNoticeProvider.notifier).reset();
      notifications.cancelGuidance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'uplook',
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
