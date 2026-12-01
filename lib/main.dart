import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;
import 'package:system_theme/system_theme.dart';

import 'app/app_controller.dart';
import 'core/kyiv_time.dart';
import 'data/kpi_api.dart';
import 'data/settings.dart';
import 'data/web_page_loader.dart';
import 'services/notifications.dart';
import 'services/windows_system.dart';
import 'ui/android/android_app.dart';
import 'ui/splash.dart';
import 'ui/windows/windows_app.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final headless = Platform.isWindows && args.contains(WindowsSystem.autostartArg);
  // Одразу показуємо екран завантаження, поки йде підготовка (без вікна лише в тихому автозапуску).
  if (!headless) runApp(const SplashApp());
  KyivTime.init();

  final settings = await AppSettings.load();
  final controller = AppController(
    settings,
    api: KpiApi(pageLoader: (Platform.isWindows || Platform.isAndroid) ? const WebPageLoader() : null),
  );
  await NotificationService.init();

  // Тихий запуск при вході в Windows: без вікна оновлюємо розклад, плануємо
  // сповіщення (їх потім показує сама система) і одразу закриваємось.
  if (headless) {
    await controller.runBackgroundTask();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    WindowsSystem.terminateNow();
    return;
  }

  // Застосунок запустили кнопкою зі сповіщення («Перейти на пару» / «Нагадати»):
  // дію виконано, вікно на Windows не потрібне.
  if (await NotificationService.handleLaunch() && Platform.isWindows) {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    WindowsSystem.terminateNow();
    return;
  }

  if (Platform.isWindows) {
    await SystemTheme.accentColor.load();
    await acrylic.Window.initialize();
    await controller.loadSystemState();
  } else if (Platform.isAndroid) {
    // Edge-to-edge: прозорі статус-бар і навігаційна панель
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  await controller.start();

  runApp(AppScope(
    controller: controller,
    child: Platform.isWindows ? const WindowsApp() : const AndroidApp(),
  ));
}
