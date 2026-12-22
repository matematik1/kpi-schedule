import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:system_theme/system_theme.dart';

import '../../app/app_controller.dart';
import '../../core/strings.dart';
import '../../data/settings.dart';
import '../common.dart';
import '../festive.dart';
import 'win_pages.dart';
import 'win_settings.dart';

/// Windows 11: Fluent Design, фон Mica, системний акцентний колір.
class WindowsApp extends StatefulWidget {
  const WindowsApp({super.key});

  /// Mica з'явилась у Windows 11 (збірка 22000+); на Windows 10 фон суцільний.
  static final bool supportsMica = () {
    final m = RegExp(r'Build (\d+)').firstMatch(Platform.operatingSystemVersion);
    return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 22000;
  }();

  @override
  State<WindowsApp> createState() => _WindowsAppState();
}

class _WindowsAppState extends State<WindowsApp> {
  bool? _appliedDark;

  void _applyMica(bool dark) {
    if (!WindowsApp.supportsMica || _appliedDark == dark) return;
    _appliedDark = dark;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await acrylic.Window.setEffect(effect: acrylic.WindowEffect.mica, dark: dark);
      } catch (_) {
        // Ефект недоступний — лишається звичайний фон
      }
    });
  }

  FluentThemeData _theme(Brightness b, {required bool festive}) {
    final accent = (festive ? kFestiveGreen : SystemTheme.accentColor.accent).toAccentColor();
    final mica = WindowsApp.supportsMica;
    return FluentThemeData(
      brightness: b,
      accentColor: accent,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: mica ? Colors.transparent : null,
      navigationPaneTheme: NavigationPaneThemeData(backgroundColor: mica ? Colors.transparent : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final mode = c.settings.themeMode;
    final platformDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final dark = mode == AppThemeMode.dark || (mode == AppThemeMode.system && platformDark);
    _applyMica(dark);

    return FluentApp(
      title: s.appName,
      debugShowCheckedModeBanner: false,
      themeMode: switch (mode) {
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.system => ThemeMode.system,
      },
      theme: _theme(Brightness.light, festive: c.festive),
      darkTheme: _theme(Brightness.dark, festive: c.festive),
      locale: s.locale,
      supportedLocales: const [Locale('uk'), Locale('en')],
      localizationsDelegates: const [
        FluentLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      home: const WindowsShell(),
    );
  }
}

class WindowsShell extends StatefulWidget {
  const WindowsShell({super.key});

  @override
  State<WindowsShell> createState() => _WindowsShellState();
}

class _WindowsShellState extends State<WindowsShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final local = localNowLabel(c);

    final view = NavigationView(
      titleBar: TitleBar(
        isBackButtonVisible: false,
        title: Text(s.appName),
        endHeader: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(FluentIcons.clock, size: 14, color: theme.resources.textFillColorSecondary),
              const SizedBox(width: 8),
              Text(s.clock(kyivNowLabel(), local), style: theme.typography.body),
            ],
          ),
        ),
      ),
      pane: NavigationPane(
        selected: _index,
        onChanged: (i) {
          if (i == 1 && _index != 1) c.resetSelectionToToday();
          setState(() => _index = i);
        },
        displayMode: PaneDisplayMode.auto,
        header: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.group, style: theme.typography.caption?.copyWith(color: theme.resources.textFillColorSecondary)),
              Text(c.settings.groupName, style: theme.typography.bodyStrong?.copyWith(fontSize: 16)),
            ],
          ),
        ),
        items: [
          PaneItem(icon: const Icon(FluentIcons.clock), title: Text(s.today), body: const WinTodayPage()),
          PaneItem(icon: const Icon(FluentIcons.calendar), title: Text(s.weekSchedule), body: const WinWeekPage()),
        ],
        footerItems: [
          PaneItemSeparator(),
          PaneItem(icon: const Icon(FluentIcons.settings), title: Text(s.settings), body: const WinSettingsPage()),
        ],
      ),
    );
    if (!c.festive) return view;
    final dark = theme.brightness == Brightness.dark;
    final behind = WindowsApp.supportsMica;
    return Stack(
      children: [
        // З Mica вікно прозоре, тож сніг іде за вмістом і не заважає читати.
        if (behind) Positioned.fill(child: FestiveOverlay(dark: dark, garland: false)),
        Padding(padding: const EdgeInsets.only(top: kGarlandHeight), child: view),
        Positioned.fill(child: FestiveOverlay(dark: dark, snow: !behind)),
      ],
    );
  }
}
