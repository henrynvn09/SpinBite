import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/theme/app_theme.dart';

import 'package:app/config/app_config.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/sound_service.dart';

import 'package:app/providers/theme_provider.dart';

export 'package:app/config/app_config.dart';
export 'package:app/providers/theme_provider.dart';
export 'package:app/providers/wheel_provider.dart';
export 'package:app/screens/home_screen.dart';
export 'package:app/services/api_client.dart';
export 'package:app/services/log_service.dart';
export 'package:app/services/shake_detector.dart';
export 'package:app/services/sound_service.dart';
export 'package:app/widgets/dietary_settings_sheet.dart';
export 'package:app/widgets/report_problem_modal.dart';
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.validate();
  final logService = LogService.instance;
  logService.setupGlobalErrorHooks();
  await logService.init();
  await SoundService.instance.init();
  final apiClient = HttpSpinBiteApiClient();
  logService.setTelemetryDispatcher((payload) => apiClient.sendTelemetry(payload));
  logService.info('APP', 'SpinBite application launched.');
  runApp(const ProviderScope(child: SpinBiteApp()));
}

class SpinBiteApp extends ConsumerWidget {
  const SpinBiteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'SpinBite',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

