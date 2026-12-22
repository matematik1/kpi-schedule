import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/academic_calendar.dart';
import '../core/kyiv_time.dart';
import '../data/kpi_api.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../services/notifications.dart';
import '../services/windows_system.dart';

enum LessonStatus { none, past, now, next }

/// Пара в конкретний день з усім, що потрібно для показу.
class LessonView {
  LessonView({
    required this.lesson,
    required this.week,
    required this.date,
    required this.start,
    required this.end,
    required this.url,
    this.status = LessonStatus.none,
  });

  final Lesson lesson;
  final int week;
  final DateTime date;
  final tz.TZDateTime start;
  final tz.TZDateTime end;
  final String url;
  LessonStatus status;

  bool get hasLink => url.isNotEmpty;
  String get service => serviceName(url);

  double progressAt(DateTime now) {
    final total = end.difference(start).inSeconds;
    final done = now.difference(start).inSeconds;
    return (done / total).clamp(0.0, 1.0);
  }

  /// Ключ для стабільного id сповіщення.
  String get key => '${date.toIso8601String().substring(0, 10)}#${lesson.startMin}#${lesson.name}';
}

/// Стан застосунку: розклад, поточний тиждень, київський годинник.
class AppController extends ChangeNotifier {
  AppController(this.settings, {KpiApi? api}) : api = api ?? KpiApi() {
    _groupId = settings.groupId;
    settings.addListener(_onSettings);
  }

  final AppSettings settings;
  final KpiApi api;

  Schedule? schedule;
  DateTime? updatedAt;
  bool loading = false;
  bool lastRefreshFailed = false;

  /// Вибір на екрані тижня.
  int selectedWeek = 1;
  int selectedDay = 0;

  /// Чи запускати застосунок разом із Windows (стан береться з реєстру).
  bool launchAtStartup = false;

  late int _groupId;
  Timer? _tick;
  Timer? _reschedule;
  List<Group>? _groups;

  /// Читає стан системи, який не лежить у налаштуваннях застосунку (автозапуск Windows).
  Future<void> loadSystemState() async {
    launchAtStartup = await WindowsSystem.isAutostartEnabled();
  }

  Future<void> setLaunchAtStartup(bool enabled) async {
    final ok = await WindowsSystem.setAutostart(enabled);
    if (ok) launchAtStartup = enabled;
    notifyListeners();
  }

  Future<void> start() async {
    _loadCache();
    resetSelectionToToday();
    // Оновлюємо «зараз / наступна» щохвилини (з запасом).
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => notifyListeners());
    unawaited(refreshIfStale());
    _queueReschedule();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _reschedule?.cancel();
    settings.removeListener(_onSettings);
    super.dispose();
  }

  void _loadCache() {
    final raw = settings.cachedSchedule(settings.groupId);
    schedule = null;
    updatedAt = settings.cachedAt(settings.groupId);
    if (raw != null) {
      try {
        schedule = Schedule.parse(raw);
      } catch (_) {
        schedule = null;
      }
    }
  }

  /// Оновлює розклад, лише якщо кеш старший за [maxAge]: так при кожному відкритті
  /// застосунку не запускається прихований браузер, що економить пам'ять і трафік.
  Future<void> refreshIfStale([Duration maxAge = const Duration(hours: 6)]) async {
    final at = updatedAt;
    final fresh = schedule != null && at != null && DateTime.now().toUtc().difference(at) < maxAge;
    if (fresh && !lastRefreshFailed) return;
    await refresh();
  }

  /// Тихий запуск без вікна (автозапуск Windows): оновити розклад, перепланувати
  /// сповіщення і дати завершити процес.
  Future<void> runBackgroundTask() async {
    _loadCache();
    await refreshIfStale(const Duration(hours: 3));
    await NotificationService.reschedule(this);
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    final gid = settings.groupId;
    try {
      final raw = await api.lessonsRaw(gid);
      await settings.saveSchedule(gid, raw);
      if (gid == settings.groupId) {
        schedule = Schedule.parse(raw);
        updatedAt = settings.cachedAt(gid);
      }
      final w = await api.currentWeek();
      if (w != null) await settings.setWeekAnchor(KyivTime.todayDate(), w, notify: false);
      lastRefreshFailed = false;
      debugPrint('Розклад оновлено: ${schedule?.subjects().length ?? 0} предметів, поточний тиждень $w');
    } catch (e) {
      lastRefreshFailed = true; // лишаємо кешований розклад
      debugPrint('Не вдалося оновити розклад: $e');
    }
    loading = false;
    resetSelectionToToday();
    notifyListeners();
    _queueReschedule();
  }

  void _onSettings() {
    if (settings.groupId != _groupId) {
      _groupId = settings.groupId;
      _loadCache();
      unawaited(refresh());
    }
    notifyListeners();
    _queueReschedule();
  }

  /// Перепланувати сповіщення (з невеликою затримкою, щоб не робити це на кожну літеру в полі посилання).
  void _queueReschedule() {
    _reschedule?.cancel();
    _reschedule = Timer(const Duration(milliseconds: 800), () {
      unawaited(NotificationService.reschedule(this));
    });
  }

  // ---------------- Тижні та дні (усе за Києвом) ----------------

  DateTime get today => KyivTime.todayDate();

  /// 0 = понеділок … 6 = неділя.
  int get todayIndex => KyivTime.now().weekday - 1;

  int weekOf(DateTime date) {
    final monday = KyivTime.mondayOf(date);
    final weeks = (monday.difference(settings.weekAnchorMonday).inDays / 7).round();
    final same = weeks % 2 == 0;
    return same ? settings.weekAnchorNumber : 3 - settings.weekAnchorNumber;
  }

  int get currentWeek => weekOf(today);

  /// Користувач виправляє номер поточного тижня вручну.
  Future<void> setCurrentWeek(int week) => settings.setWeekAnchor(today, week);

  /// Дата дня [day] (0–5) у тижні [week], найближчому до сьогодні.
  DateTime dateFor(int week, int day) {
    final monday = KyivTime.mondayOf(today);
    final shift = week == currentWeek ? 0 : 7;
    return monday.add(Duration(days: shift + day));
  }

  void resetSelectionToToday() {
    selectedWeek = currentWeek;
    selectedDay = todayIndex.clamp(0, 5);
  }

  void selectWeek(int w) {
    selectedWeek = w;
    notifyListeners();
  }

  void selectDay(int d) {
    selectedDay = d;
    notifyListeners();
  }

  bool get selectionIsToday => selectedWeek == currentWeek && selectedDay == todayIndex;

  String urlFor(Lesson l) => normalizeUrl(settings.linksFor(l.name).urlFor(l.type));

  List<LessonView> lessonsOn(DateTime date) {
    final s = schedule;
    final dayIdx = date.weekday - 1;
    if (s == null || dayIdx > 5) return [];
    final week = weekOf(date);
    final list = s.lessons(week, dayIdx).map((l) {
      final start = KyivTime.at(date, l.startMin);
      return LessonView(
        lesson: l,
        week: week,
        date: date,
        start: start,
        end: start.add(const Duration(minutes: kPairLength)),
        url: urlFor(l),
      );
    }).toList();

    if (date == today && breakOn(date) == null) {
      final now = KyivTime.now();
      var nextMarked = false;
      for (final v in list) {
        if (!now.isBefore(v.end)) {
          v.status = LessonStatus.past;
        } else if (!now.isBefore(v.start)) {
          v.status = LessonStatus.now;
        } else if (!nextMarked) {
          v.status = LessonStatus.next;
          nextMarked = true;
        }
      }
    }
    return list;
  }

  /// Сесія чи канікули в день [date]. null, якщо йдуть пари або паузу вимкнено в налаштуваннях.
  StudyBreak? breakOn(DateTime date) => settings.pauseOnBreaks ? AcademicCalendar.on(date) : null;

  StudyBreak? get currentBreak => breakOn(today);

  /// Чи показувати новорічну тему зараз.
  bool get festive => switch (settings.festiveMode) {
        FestiveMode.on => true,
        FestiveMode.off => false,
        FestiveMode.auto => AcademicCalendar.isFestive(today),
      };

  /// Пари, які справді відбудуться в день [date]: під час сесії та канікул їх немає.
  List<LessonView> heldOn(DateTime date) => breakOn(date) == null ? lessonsOn(date) : [];

  List<LessonView> get todayLessons => heldOn(today);

  List<LessonView> get selectedLessons => lessonsOn(dateFor(selectedWeek, selectedDay));

  /// Пари на [days] днів уперед, починаючи з сьогодні, без сесії та канікул.
  List<LessonView> upcoming(int days) {
    final out = <LessonView>[];
    for (var i = 0; i < days; i++) {
      out.addAll(heldOn(today.add(Duration(days: i))));
    }
    return out;
  }

  /// Найближча пара, що ще не почалась: до двох тижнів уперед, а якщо на них
  /// припадає сесія чи канікули, то до двох тижнів після перерви.
  LessonView? get nextLesson {
    final now = KyivTime.now();
    const span = Duration(days: 13);
    final pause = currentBreak ?? breakOn(today.add(span));
    final last = (pause == null ? today : AcademicCalendar.classesResume(pause)).add(span);
    for (var d = today; !d.isAfter(last); d = d.add(const Duration(days: 1))) {
      for (final v in heldOn(d)) {
        if (v.start.isAfter(now)) return v;
      }
    }
    return null;
  }

  LessonView? get currentLesson {
    for (final v in todayLessons) {
      if (v.status == LessonStatus.now) return v;
    }
    return null;
  }

  /// Предмети групи з типами занять.
  Map<String, Set<LessonType>> get subjects => schedule?.subjects() ?? {};

  // ---------------- Групи ----------------

  Future<List<Group>> groups() async => _groups ??= await api.groups();

  Future<void> changeGroup(Group g) => settings.setGroup(g);
}

/// Доступ до [AppController] з будь-якого віджета.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child})
      : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
