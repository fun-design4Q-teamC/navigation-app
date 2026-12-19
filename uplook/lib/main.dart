import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadEnv();
  runApp(const ProviderScope(child: UplookApp()));
}

Future<void> _loadEnv() async {
  // 未作成でも起動する。プレースホルダーのキーは EnvConfig が空文字として扱う。
  await dotenv.load(fileName: '.env', isOptional: true);
}

class UplookApp extends ConsumerWidget {
  const UplookApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'uplook',
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
