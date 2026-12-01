import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

import '../app/app_controller.dart';
import '../core/kyiv_time.dart';
import '../core/strings.dart';

/// Обробник дій зі сповіщення, коли застосунок не відкритий (Android).
/// «Нагадати за 5 хв» спрацьовує тут, не відкриваючи застосунок.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  if (response.actionId == NotificationService.actionSnooze) {
    WidgetsFlutterBinding.ensureInitialized();
    KyivTime.init();
    NotificationService.snooze(response.payload);
  }
}

/// Планування системних сповіщень (Android Notification / Windows Toast).
///
/// Кожна пара дає до двох сповіщень: за N хвилин до початку і в момент
/// початку. Час рахується в Europe/Kyiv і передається системі як абсолютний
/// момент, тому сповіщення приходять вчасно в будь-якому часовому поясі.
class NotificationService {
  NotificationService._();

  static const actionJoin = 'join';
  static const actionSnooze = 'snooze';
  static const actionDismiss = 'dismiss';

  /// На скільки днів уперед планувати. Розклад переплановується при кожному
  /// запуску, оновленні та зміні налаштувань.
  static const int horizonDays = 28;

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static String _lang = 'uk';

  static bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isWindows);

  static Future<void> init() async {
    if (_ready || !supported) return;
    final settings = InitializationSettings(
      android: const AndroidInitializationSettings('ic_stat_kpi'),
      windows: WindowsInitializationSettings(
        appName: 'Розклад КПІ',
        appUserModelId: 'UA.Kpi.Schedule',
        guid: 'c4b1f6d2-7e0a-4c58-9d3e-5a2f8b9e1d47',
      ),
    );
    try {
      final ok = await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _onResponse,
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      debugPrint('[notif] initialize -> $ok');
      _ready = ok ?? true;
    } catch (e, st) {
      debugPrint('[notif] initialize failed: $e | $st');
    }
  }

  /// Якщо застосунок запустили натисканням на кнопку в сповіщенні.
  /// Повертає true, коли дію оброблено (відкрито посилання або відкладено сповіщення):
  /// тоді вікно застосунку не потрібне.
  static Future<bool> handleLaunch() async {
    if (!_ready) return false;
    final details = await _plugin.getNotificationAppLaunchDetails();
    final r = details?.notificationResponse;
    if (details?.didNotificationLaunchApp == true && r != null) return _handle(r);
    return false;
  }

  /// Дозволи Android 13+: показ сповіщень і точні будильники.
  static Future<void> requestPermissions({required bool askExactAlarm}) async {
    if (!_ready || !Platform.isAndroid) return;
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    if (askExactAlarm && (await a?.canScheduleExactNotifications() ?? true) == false) {
      await a?.requestExactAlarmsPermission();
    }
  }

  static void _onResponse(NotificationResponse r) {
    unawaited(_handle(r));
  }

  static Future<bool> _handle(NotificationResponse r) async {
    final action = r.actionId ?? '';
    if (action.contains(actionSnooze)) {
      await snooze(r.payload);
      return true;
    }
    if (action.contains(actionJoin)) {
      final p = _Payload.decode(r.payload);
      if (p != null && p.url.isNotEmpty) {
        await openUrl(p.url);
        return true;
      }
    }
    // Натискання на саме сповіщення просто відкриває застосунок.
    return false;
  }

  /// Відкрити посилання на пару в браузері або застосунку (Zoom, Telegram…).
  static Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Повторити сповіщення через 5 хвилин.
  static Future<void> snooze(String? payload) async {
    final p = _Payload.decode(payload);
    if (p == null) return;
    if (!_ready) await init();
    final s = S(p.lang);
    final at = KyivTime.now().add(const Duration(minutes: 5));
    await _schedule(
      id: _hash('snooze#${p.title}#${at.millisecondsSinceEpoch ~/ 60000}'),
      title: p.title,
      body: p.body,
      at: at,
      payload: payload!,
      details: _details(s, hasLink: p.url.isNotEmpty, withSnooze: true),
      mode: await _androidMode(),
    );
  }

  /// Скасувати всі заплановані сповіщення і запланувати заново за поточним розкладом.
  static Future<void> reschedule(AppController c) async {
    if (!_ready) return;
    final st = c.settings;
    _lang = st.lang;
    try {
      await _plugin.cancelAll();
      if (c.schedule == null || (!st.beforeOn && !st.startOn)) return;

      final s = S(st.lang);
      final now = KyivTime.now();
      final mode = await _androidMode();
      final showLocal = st.showLocal && !KyivTime.deviceIsKyiv;

      for (final v in c.upcoming(horizonDays)) {
        final local = showLocal ? KyivTime.hhmm(KyivTime.toDevice(v.start)) : null;
        final body = s.notifBody(v.lesson.type, KyivTime.minutesToHhmm(v.lesson.startMin), local, v.lesson.place);

        if (st.beforeOn) {
          final at = v.start.subtract(Duration(minutes: st.remindMinutes));
          if (at.isAfter(now)) {
            final title = s.notifBeforeTitle(v.lesson.name, st.remindMinutes);
            await _schedule(
              id: _hash('${v.key}#before'),
              title: title,
              body: body,
              at: at,
              payload: _Payload(url: v.url, title: title, body: body, lang: st.lang).encode(),
              details: _details(s, hasLink: v.hasLink, withSnooze: true),
              mode: mode,
            );
          }
        }
        if (st.startOn && v.start.isAfter(now)) {
          final title = s.notifStartTitle(v.lesson.name);
          await _schedule(
            id: _hash('${v.key}#start'),
            title: title,
            body: body,
            at: v.start,
            payload: _Payload(url: v.url, title: title, body: body, lang: st.lang).encode(),
            details: _details(s, hasLink: v.hasLink, withSnooze: false),
            mode: mode,
          );
        }
      }
      debugPrint('[notif] rescheduled');
    } catch (e, st) {
      debugPrint('[notif] reschedule failed: $e | $st');
    }
  }

  /// Показати приклад нагадування зараз (кнопка «Перевірити сповіщення»).
  static Future<void> showTest(AppController c) async {
    debugPrint('[notif] showTest, ready=$_ready');
    if (!_ready) return;
    try {
      await _showTest(c);
      debugPrint('[notif] showTest done');
    } catch (e, st) {
      debugPrint('[notif] showTest failed: $e | $st');
    }
  }

  static Future<void> _showTest(AppController c) async {
    final s = S(c.settings.lang);
    final v = c.nextLesson ?? c.currentLesson;
    if (v == null) {
      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000 & 0x7fffffff,
        title: s.appName,
        body: s.noUpcoming,
        notificationDetails: _details(s, hasLink: false, withSnooze: false),
      );
      return;
    }
    final local = c.settings.showLocal && !KyivTime.deviceIsKyiv ? KyivTime.hhmm(KyivTime.toDevice(v.start)) : null;
    final title = s.notifBeforeTitle(v.lesson.name, c.settings.remindMinutes);
    final body = s.notifBody(v.lesson.type, KyivTime.minutesToHhmm(v.lesson.startMin), local, v.lesson.place);
    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000 & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: _details(s, hasLink: v.hasLink, withSnooze: true),
      payload: _Payload(url: v.url, title: title, body: body, lang: c.settings.lang).encode(),
    );
  }

  /// Запланувати тестове сповіщення через [delay] тим самим шляхом, що й справжні нагадування.
  /// Дає змогу закрити застосунок і переконатися, що система показує його сама.
  static Future<void> scheduleTest(AppController c, {Duration delay = const Duration(minutes: 1)}) async {
    if (!_ready) return;
    try {
      final s = S(c.settings.lang);
      final v = c.nextLesson ?? c.currentLesson;
      final title = v == null ? s.appName : s.notifBeforeTitle(v.lesson.name, c.settings.remindMinutes);
      final body = v == null
          ? s.noUpcoming
          : s.notifBody(v.lesson.type, KyivTime.minutesToHhmm(v.lesson.startMin), null, v.lesson.place);
      final url = v?.url ?? '';
      await _schedule(
        id: 2,
        title: title,
        body: body,
        at: KyivTime.now().add(delay),
        payload: _Payload(url: url, title: title, body: body, lang: c.settings.lang).encode(),
        details: _details(s, hasLink: url.isNotEmpty, withSnooze: true),
        mode: await _androidMode(),
      );
      debugPrint('[notif] test scheduled in ${delay.inSeconds}s');
    } catch (e, st) {
      debugPrint('[notif] scheduleTest failed: $e | $st');
    }
  }

  static NotificationDetails _details(S s, {required bool hasLink, required bool withSnooze}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'lessons',
        s.channelName,
        channelDescription: s.channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        actions: [
          if (hasLink) AndroidNotificationAction(actionJoin, s.goToClass, showsUserInterface: true, cancelNotification: true),
          if (withSnooze)
            AndroidNotificationAction(actionSnooze, s.snooze, cancelNotification: true)
          else
            AndroidNotificationAction(actionDismiss, s.dismiss, cancelNotification: true),
        ],
      ),
      windows: WindowsNotificationDetails(
        actions: [
          if (hasLink) WindowsAction(content: s.goToClass, arguments: actionJoin),
          if (withSnooze) WindowsAction(content: s.snooze, arguments: actionSnooze),
        ],
      ),
    );
  }

  static Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime at,
    required String payload,
    required NotificationDetails details,
    required AndroidScheduleMode mode,
  }) {
    return _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: details,
      androidScheduleMode: mode,
      payload: payload,
    );
  }

  static Future<AndroidScheduleMode> _androidMode() async {
    if (!Platform.isAndroid) return AndroidScheduleMode.exactAllowWhileIdle;
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final exact = await a?.canScheduleExactNotifications() ?? true;
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Стабільний id сповіщення (FNV-1a), щоб однакова пара не дублювалась.
  static int _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in utf8.encode(s)) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h & 0x7fffffff;
  }

  static String get currentLang => _lang;
}

class _Payload {
  const _Payload({required this.url, required this.title, required this.body, required this.lang});

  final String url;
  final String title;
  final String body;
  final String lang;

  String encode() => jsonEncode({'url': url, 'title': title, 'body': body, 'lang': lang});

  static _Payload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return _Payload(
        url: '${j['url'] ?? ''}',
        title: '${j['title'] ?? ''}',
        body: '${j['body'] ?? ''}',
        lang: '${j['lang'] ?? 'uk'}',
      );
    } catch (_) {
      return null;
    }
  }
}
