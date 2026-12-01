import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart' as iaw;
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart' as iaw_win;
import 'package:webview_flutter/webview_flutter.dart' as wv;

/// Завантажує сторінку у прихованому вбудованому браузері і повертає її HTML,
/// щойно в ньому з'явиться [readyMarker].
///
/// schedule.kpi.ua віддає сторінку лише справжнім браузерам, тому запит робить
/// браузерний рушій, а не звичайний HTTP-клієнт:
///  * Windows — WebView2 через `flutter_inappwebview_windows`;
///  * Android — системний WebView через офіційний `webview_flutter`.
class WebPageLoader {
  const WebPageLoader({this.timeout = const Duration(seconds: 30)});

  final Duration timeout;

  Future<String> load(Uri url, {required String readyMarker}) {
    if (Platform.isWindows) return _loadWindows(url, readyMarker);
    if (Platform.isAndroid) return _loadAndroid(url, readyMarker);
    throw const WebPageException('Вбудований браузер недоступний на цій платформі');
  }

  static String _hasMarkerJs(String marker) =>
      'document.documentElement.outerHTML.indexOf(${jsonEncode(marker)}) >= 0';
  static const String _htmlJs = 'document.documentElement.outerHTML';

  /// Чекає, поки сторінка (можливо, після перевірки браузера) міститиме дані.
  Future<String> _poll(Future<Object?> Function(String js) eval, String marker, Future<String?> failed) async {
    final deadline = DateTime.now().add(timeout);
    String? error;
    unawaited(failed.then((e) => error = e));
    while (DateTime.now().isBefore(deadline)) {
      if (error != null) throw WebPageException(error!);
      final has = await eval(_hasMarkerJs(marker));
      if (has == true || has == 'true') {
        final html = await eval(_htmlJs);
        if (html is String && html.isNotEmpty) return html;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    throw const WebPageException('Сторінка розкладу не завантажилась вчасно');
  }

  // ---------------- Windows ----------------

  Future<String> _loadWindows(Uri url, String marker) async {
    final created = Completer<iaw.PlatformInAppWebViewController>();
    final failed = Completer<String?>();

    final view = iaw_win.WindowsHeadlessInAppWebView(
      iaw_win.WindowsHeadlessInAppWebViewCreationParams(
        initialUrlRequest: iaw.URLRequest(url: iaw.WebUri(url.toString())),
        initialSettings: iaw.InAppWebViewSettings(javaScriptEnabled: true, blockNetworkImage: true),
        onWebViewCreated: (c) {
          if (!created.isCompleted) created.complete(c);
        },
        onReceivedError: (c, request, error) {
          if (request.isForMainFrame == true && !failed.isCompleted) failed.complete(error.description);
        },
      ),
    );

    try {
      await view.run();
      final controller = await created.future.timeout(timeout);
      return await _poll((js) => controller.evaluateJavascript(source: js), marker, failed.future);
    } finally {
      await view.dispose();
    }
  }

  // ---------------- Android ----------------

  Future<String> _loadAndroid(Uri url, String marker) async {
    final failed = Completer<String?>();
    final controller = wv.WebViewController()
      ..setJavaScriptMode(wv.JavaScriptMode.unrestricted)
      ..setNavigationDelegate(wv.NavigationDelegate(
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && !failed.isCompleted) failed.complete(e.description);
        },
      ));
    await controller.loadRequest(url);

    // Android повертає рядки з evaluateJavascript у вигляді JSON ("\"...\"").
    Future<Object?> eval(String js) async {
      final r = await controller.runJavaScriptReturningResult(js);
      if (r is String && r.startsWith('"')) {
        try {
          return jsonDecode(r);
        } catch (_) {
          return r;
        }
      }
      return r;
    }

    try {
      return await _poll(eval, marker, failed.future);
    } finally {
      await controller.loadRequest(Uri.parse('about:blank'));
    }
  }
}

class WebPageException implements Exception {
  const WebPageException(this.message);
  final String message;
  @override
  String toString() => message;
}
