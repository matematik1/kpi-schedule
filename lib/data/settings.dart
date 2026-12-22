import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/kyiv_time.dart';
import 'models.dart';

enum AppThemeMode { system, light, dark }

/// Новорічна тема: auto вмикає її сама з 1 грудня до 14 січня.
enum FestiveMode { auto, on, off }

/// Налаштування користувача, збережені локально.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._p);

  final SharedPreferences _p;

  static Future<AppSettings> load() async => AppSettings._(await SharedPreferences.getInstance());

  // ---------- Мова і вигляд ----------
  String get lang => _p.getString('lang') ?? 'uk';
  set lang(String v) => _setString('lang', v);

  AppThemeMode get themeMode => AppThemeMode.values.byName(_p.getString('theme') ?? 'system');
  set themeMode(AppThemeMode v) => _setString('theme', v.name);

  FestiveMode get festiveMode => FestiveMode.values.byName(_p.getString('festive') ?? 'auto');
  set festiveMode(FestiveMode v) => _setString('festive', v.name);

  // ---------- Група (за замовчуванням ІП-о51, groupId=5835) ----------
  int get groupId => _p.getInt('groupId') ?? 5835;
  String get groupName => _p.getString('groupName') ?? 'ІП-о51';
  String get groupFaculty => _p.getString('groupFaculty') ?? 'ФІОТ';

  Future<void> setGroup(Group g) async {
    await _p.setInt('groupId', g.id);
    await _p.setString('groupName', g.name);
    await _p.setString('groupFaculty', g.faculty);
    notifyListeners();
  }

  // ---------- Нагадування ----------
  bool get beforeOn => _p.getBool('beforeOn') ?? true;
  set beforeOn(bool v) => _setBool('beforeOn', v);

  int get remindMinutes => _p.getInt('remindMinutes') ?? 10;
  set remindMinutes(int v) => _setInt('remindMinutes', v);

  bool get startOn => _p.getBool('startOn') ?? true;
  set startOn(bool v) => _setBool('startOn', v);

  /// Не сповіщати про пари під час сесії та канікул.
  bool get pauseOnBreaks => _p.getBool('pauseOnBreaks') ?? true;
  set pauseOnBreaks(bool v) => _setBool('pauseOnBreaks', v);

  /// Чи вже просили дозвіл на точні будильники (Android 12+), щоб не питати щоразу.
  bool get askedExactAlarm => _p.getBool('askedExactAlarm') ?? false;
  Future<void> markAskedExactAlarm() => _p.setBool('askedExactAlarm', true);

  // ---------- Час ----------
  /// Показувати місцевий час поруч із київським. Якщо не задано —
  /// вмикається автоматично, коли пояс пристрою відрізняється від Києва.
  bool get showLocal => _p.getBool('showLocal') ?? !KyivTime.deviceIsKyiv;
  set showLocal(bool v) => _setBool('showLocal', v);

  /// Опорний понеділок і номер тижня в ньому; від них рахується чергування 1/2.
  DateTime get weekAnchorMonday {
    final s = _p.getString('weekAnchorMonday');
    if (s != null) return DateTime.parse(s);
    // Типово: тиждень, що містить 1 вересня поточного навчального року, — перший.
    final today = KyivTime.todayDate();
    final year = today.month >= 9 ? today.year : today.year - 1;
    return KyivTime.mondayOf(DateTime.utc(year, 9, 1));
  }

  int get weekAnchorNumber => _p.getInt('weekAnchorNumber') ?? 1;

  Future<void> setWeekAnchor(DateTime monday, int week, {bool notify = true}) async {
    await _p.setString('weekAnchorMonday', KyivTime.mondayOf(monday).toIso8601String());
    await _p.setInt('weekAnchorNumber', week);
    if (notify) notifyListeners();
  }

  // ---------- Посилання на пари (ключ — назва предмета) ----------
  Map<String, SubjectLinks> get links {
    final raw = _p.getString('links');
    if (raw == null) return {};
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(k, SubjectLinks.fromJson(Map<String, dynamic>.from(v as Map))));
  }

  SubjectLinks linksFor(String subject) => links[subject] ?? const SubjectLinks();

  Future<void> setLinks(String subject, SubjectLinks value) async {
    final all = links..[subject] = value;
    await _p.setString('links', jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))));
    notifyListeners();
  }

  // ---------- Кеш розкладу ----------
  String? cachedSchedule(int groupId) => _p.getString('schedule_$groupId');
  DateTime? cachedAt(int groupId) {
    final s = _p.getString('scheduleAt_$groupId');
    return s == null ? null : DateTime.parse(s);
  }

  Future<void> saveSchedule(int groupId, String raw) async {
    await _p.setString('schedule_$groupId', raw);
    await _p.setString('scheduleAt_$groupId', DateTime.now().toUtc().toIso8601String());
  }

  void _setString(String k, String v) {
    _p.setString(k, v);
    notifyListeners();
  }

  void _setBool(String k, bool v) {
    _p.setBool(k, v);
    notifyListeners();
  }

  void _setInt(String k, int v) {
    _p.setInt(k, v);
    notifyListeners();
  }
}
