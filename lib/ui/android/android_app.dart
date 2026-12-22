import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../app/app_controller.dart';
import '../../core/strings.dart';
import '../../data/settings.dart';
import '../../services/notifications.dart';
import '../festive.dart';
import 'schedule_pages.dart';
import 'settings_page.dart';

/// Android: Material Design 3 / Material You.
class AndroidApp extends StatelessWidget {
  const AndroidApp({super.key});

  static const _seed = Color(0xFF3E5BA9);

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    return DynamicColorBuilder(
      builder: (ColorScheme? light, ColorScheme? dark) {
        // Новорічна тема тимчасово замінює кольори зі шпалер.
        final festive = c.festive;
        final seed = festive ? kFestiveGreen : _seed;
        final lightScheme = (festive ? null : light) ?? ColorScheme.fromSeed(seedColor: seed);
        final darkScheme = (festive ? null : dark) ?? ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
        return MaterialApp(
          title: s.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorScheme: lightScheme, useMaterial3: true),
          darkTheme: ThemeData(colorScheme: darkScheme, useMaterial3: true),
          themeMode: switch (c.settings.themeMode) {
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.system => ThemeMode.system,
          },
          locale: s.locale,
          supportedLocales: const [Locale('uk'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AndroidShell(),
        );
      },
    );
  }
}

class AndroidShell extends StatefulWidget {
  const AndroidShell({super.key});

  @override
  State<AndroidShell> createState() => _AndroidShellState();
}

class _AndroidShellState extends State<AndroidShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final settings = AppScope.read(context).settings;
      await NotificationService.requestPermissions(askExactAlarm: !settings.askedExactAlarm);
      await settings.markAskedExactAlarm();
    });
  }

  void _go(int i) {
    final c = AppScope.read(context);
    if (i == 0 || (i == 1 && _index != 1)) c.resetSelectionToToday();
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = AppScope.of(context);
    final scaffold = Scaffold(
      body: switch (_index) {
        0 => const TodayPageM3(),
        1 => const WeekPageM3(),
        _ => const SettingsPageM3(),
      },
      floatingActionButton: _index == 1 && !c.selectionIsToday
          ? FloatingActionButton.extended(
              onPressed: () => c
                ..resetSelectionToToday()
                ..selectDay(c.selectedDay),
              icon: const Icon(Icons.today_outlined),
              label: Text(s.today),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.schedule_outlined), selectedIcon: const Icon(Icons.schedule), label: s.today),
          NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month), label: s.week),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: s.settings),
        ],
      ),
    );
    if (!c.festive) return scaffold;
    final mq = MediaQuery.of(context);
    return Stack(
      children: [
        // Збільшений верхній відступ залишає місце для гірлянди над заголовком.
        MediaQuery(
          data: mq.copyWith(padding: mq.padding.copyWith(top: mq.padding.top + kGarlandHeight)),
          child: scaffold,
        ),
        Positioned.fill(
          child: FestiveOverlay(
            dark: Theme.of(context).brightness == Brightness.dark,
            garlandTop: mq.padding.top,
            bottomInset: mq.padding.bottom + 80, // висота NavigationBar
          ),
        ),
      ],
    );
  }
}
