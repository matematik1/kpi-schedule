import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Екран завантаження: логотип і смуга прогресу. Показується одразу, поки
/// застосунок читає налаштування, кеш розкладу і готує сповіщення, щоб замість
/// чорного екрана користувач бачив, що все працює.
class SplashApp extends StatelessWidget {
  const SplashApp({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark;
    final bg = dark ? const Color(0xFF121318) : Colors.white;
    final fg = dark ? const Color(0xFFB1C5FF) : const Color(0xFF3E5BA9);
    final title = dark ? const Color(0xFFE3E2E9) : const Color(0xFF1A1B21);
    final lang = ui.PlatformDispatcher.instance.locale.languageCode;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: bg,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/icon/splash.png', width: 168, height: 168, filterQuality: FilterQuality.medium),
              const SizedBox(height: 20),
              DefaultTextStyle(
                style: TextStyle(color: title, fontSize: 22, fontWeight: FontWeight.w500, decoration: TextDecoration.none),
                child: Text(lang == 'en' ? 'KPI Schedule' : 'Розклад КПІ'),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 160,
                height: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(color: fg, backgroundColor: fg.withValues(alpha: 0.18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
