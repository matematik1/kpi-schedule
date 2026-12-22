import 'package:flutter/widgets.dart';

import '../app/app_controller.dart';
import '../data/models.dart';
import 'academic_calendar.dart';

/// Тексти інтерфейсу. Українська за замовчуванням, англійська — у налаштуваннях.
/// Назви предметів приходять з API українською і не перекладаються.
class S {
  const S(this.lang);

  final String lang;
  bool get en => lang == 'en';

  static S of(BuildContext context) => S(AppScope.of(context).settings.lang);

  String tr(String u, String e) => en ? e : u;

  Locale get locale => Locale(en ? 'en' : 'uk');

  // ---------- Загальне ----------
  String get appName => tr('Розклад КПІ', 'KPI Schedule');
  String get today => tr('Сьогодні', 'Today');
  String get weekSchedule => tr('Розклад тижня', 'Week schedule');
  String get week => tr('Тиждень', 'Week');
  String get schedule => tr('Розклад', 'Schedule');
  String get settings => tr('Налаштування', 'Settings');
  String get group => tr('Група', 'Group');
  String get refresh => tr('Оновити', 'Refresh');
  String get join => tr('Приєднатися до пари', 'Join class');
  String get joinShort => tr('Приєднатися', 'Join');
  String get addLink => tr('Додати посилання', 'Add link');
  String get nowTag => tr('зараз', 'current');
  String get online => tr('онлайн', 'online');
  String get yourTime => tr('у вас', 'your time');
  String get kyivTime => tr('Час за Києвом', 'Kyiv time');
  String get timesAreKyiv => tr('Час за Києвом', 'Times are Kyiv time');
  String get emptyDay => tr('У цей день пар немає', 'No classes this day');
  String get emptyDayHint => tr('Оберіть інший день або тиждень', 'Pick another day or week');
  String get noSchedule => tr('Розклад ще не завантажено', 'The schedule is not loaded yet');
  String get noScheduleHint =>
      tr('Перевірте з’єднання з інтернетом і натисніть «Оновити».', 'Check your internet connection and tap Refresh.');
  String get offlineBanner => tr('Немає з’єднання. Показуємо збережений розклад.', 'No connection. Showing the saved schedule.');
  String get loading => tr('Завантажуємо розклад…', 'Loading the schedule…');
  String get noMoreToday => tr('На сьогодні пари закінчились', 'No more classes today');
  String get noUpcoming => tr('Найближчих пар немає', 'No upcoming classes');
  String get testNotification => tr('Перевірити сповіщення', 'Test notification');

  String weekN(int w) => tr('$w-й тиждень', 'Week $w');
  String pairN(int n) => tr('$n пара', 'Class $n');
  String room(String place) => place.isEmpty ? online : tr('ауд. $place', 'room $place');
  String joinVia(String service) => service.isEmpty ? join : tr('Приєднатися через $service', 'Join via $service');
  String opening(String service) => tr('Відкриваємо ${service.isEmpty ? 'посилання' : service}', 'Opening ${service.isEmpty ? 'link' : service}');
  String cantOpen(String url) => tr('Не вдалося відкрити $url', 'Could not open $url');
  String updatedAt(String time) => tr('Оновлено о $time', 'Updated at $time');

  // ---------- Типи пар ----------
  String type(LessonType t) => switch (t) {
        LessonType.lecture => tr('Лекція', 'Lecture'),
        LessonType.practice => tr('Практика', 'Practice'),
        LessonType.lab => tr('Лабораторна', 'Lab'),
      };
  String typeShort(LessonType t) => switch (t) {
        LessonType.lecture => tr('Лек', 'Lec'),
        LessonType.practice => tr('Прак', 'Prac'),
        LessonType.lab => tr('Лаб', 'Lab'),
      };
  String typePlural(LessonType t) => switch (t) {
        LessonType.lecture => tr('лекції', 'lectures'),
        LessonType.practice => tr('практики', 'practices'),
        LessonType.lab => tr('лабораторні', 'labs'),
      };

  // ---------- Дати ----------
  List<String> get dayNames => en
      ? const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
      : const ['Понеділок', 'Вівторок', 'Середа', 'Четвер', 'Пʼятниця', 'Субота', 'Неділя'];
  List<String> get dayShort =>
      en ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] : const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'];
  List<String> get monthsGen => en
      ? const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
      : const ['січня', 'лютого', 'березня', 'квітня', 'травня', 'червня', 'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня'];

  String longDate(DateTime d) => '${dayNames[d.weekday - 1]}, ${d.day} ${monthsGen[d.month - 1]}';
  String shortDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

  String duration(Duration d) {
    final m = d.inMinutes < 1 ? 1 : d.inMinutes;
    final h = m ~/ 60, r = m % 60;
    if (h >= 48) return tr('${h ~/ 24} дн', '${h ~/ 24} days');
    if (h == 0) return tr('$r хв', '$r min');
    if (r == 0) return tr('$h год', '$h h');
    return tr('$h год $r хв', '$h h $r min');
  }

  // ---------- Статуси ----------
  String inProgress(Duration left) => tr('Йде зараз, ще ${duration(left)}', 'In progress, ${duration(left)} left');
  String nextIn(Duration d) => tr('Наступна, через ${duration(d)}', 'Next, in ${duration(d)}');
  String get finished => tr('Завершилась', 'Finished');
  String inDuration(Duration d) => tr('через ${duration(d)}', 'in ${duration(d)}');
  String nextAt(String time) => tr('Наступна пара о $time', 'Next class at $time');
  String nextOn(String date, String time) => tr('Наступна пара: $date, $time', 'Next class: $date, $time');

  String clock(String kyiv, String? local) =>
      local == null ? tr('Київ $kyiv', 'Kyiv $kyiv') : tr('Київ $kyiv, у вас $local', 'Kyiv $kyiv, your time $local');

  // ---------- Налаштування ----------
  String get groupSection => group;
  String get changeGroup => tr('Змінити групу', 'Change group');
  String get change => tr('Змінити', 'Change');
  String get searchGroup => tr('Пошук групи, наприклад ІП-о51', 'Search, e.g. ІП-о51');
  String get groupsLoadFailed => tr('Не вдалося завантажити список груп', 'Could not load the group list');
  String get savedOffline => tr('Розклад збережено для роботи офлайн.', 'Saved for offline use.');
  String get cancel => tr('Скасувати', 'Cancel');

  String get reminders => tr('Нагадування', 'Reminders');
  String get beforeTitle => tr('Нагадати перед парою', 'Remind before class');
  String get beforeDesc => tr('У сповіщенні буде кнопка «Перейти на пару»', 'The notification has a “Go to class” button');
  String get howMany => tr('За скільки хвилин', 'Minutes before');
  String get howManyDesc => tr('Відлік від початку пари за київським часом', 'Counted from class start, Kyiv time');
  String get startTitle => tr('Сповістити, коли пара почнеться', 'Notify when class starts');
  String get startDesc => tr('Окреме сповіщення рівно на початку пари', 'A separate notification at the exact start');
  String minutes(int m) => tr('$m хв', '$m min');
  String get on => tr('Увімкнено', 'On');
  String get off => tr('Вимкнено', 'Off');

  String get timeSection => tr('Час', 'Time');
  String get tzTitle => tr('Пари йдуть за київським часом', 'Classes follow Kyiv time');
  String get tzDesc => tr(
      'Розклад і сповіщення рахуються за часовим поясом Europe/Kyiv, навіть якщо ви в іншій країні.',
      'The schedule and notifications use the Europe/Kyiv time zone, even when you are abroad.');
  String get localTitle => tr('Показувати мій місцевий час', 'Show my local time');
  String localDesc(String deviceUtc, int diffMin) {
    if (diffMin == 0) return tr('Ваш пристрій теж у київському часі', 'Your device is on Kyiv time too');
    final d = duration(Duration(minutes: diffMin.abs()));
    return diffMin < 0
        ? tr('Ваш пристрій: $deviceUtc, на $d менше, ніж у Києві', 'Your device: $deviceUtc, $d behind Kyiv')
        : tr('Ваш пристрій: $deviceUtc, на $d більше, ніж у Києві', 'Your device: $deviceUtc, $d ahead of Kyiv');
  }

  String get currentWeekTitle => tr('Поточний тиждень', 'Current week');
  String get currentWeekDesc =>
      tr('Визначається автоматично. Якщо помилка, виправте вручну.', 'Detected automatically. Fix it here if it is wrong.');

  String get linksTitle => tr('Посилання на пари', 'Class links');
  String get linksDesc => tr(
      'Предмети взято з розкладу групи. Вставте посилання на Zoom, Google Meet або Telegram, і в картці пари з’явиться кнопка «Приєднатися до пари».',
      'Subjects come from your group’s schedule. Paste a Zoom, Google Meet or Telegram link and a “Join class” button appears on the class card.');
  String get splitLabel => tr('Окремі посилання для лекцій і для практик та лаб', 'Separate links for lectures and for practices and labs');
  String get allLinks => tr('Посилання на всі пари', 'Link for all classes');
  String get lectures => tr('Лекції', 'Lectures');
  String get pracLabs => tr('Практики та лабораторні', 'Practices and labs');
  String get noLink => tr('Посилання не додано', 'No link yet');
  String get none => tr('немає', 'none');
  String get practicesShort => tr('Практики', 'Practices');
  String get linkSaved => tr('Збережено', 'Saved');
  String get noSubjects => tr('Предмети з’являться після завантаження розкладу', 'Subjects appear once the schedule is loaded');

  String subjectStatus(SubjectLinks l) {
    if (l.split) {
      final a = serviceName(l.lec).isNotEmpty ? serviceName(l.lec) : (l.lec.trim().isEmpty ? none : tr('посилання', 'link'));
      final b = serviceName(l.prac).isNotEmpty ? serviceName(l.prac) : (l.prac.trim().isEmpty ? none : tr('посилання', 'link'));
      return '$lectures: $a. $practicesShort: $b';
    }
    if (l.all.trim().isEmpty) return noLink;
    final s = serviceName(l.all);
    return s.isEmpty ? tr('Посилання додано', 'Link added') : s;
  }

  String get appearance => tr('Вигляд', 'Appearance');
  String get language => tr('Мова', 'Language');
  String get languageDesc => tr('Українська за замовчуванням', 'Ukrainian by default');
  String get theme => tr('Тема', 'Theme');
  String get themeSystem => tr('Як у системі', 'System');
  String get themeLight => tr('Світла', 'Light');
  String get themeDark => tr('Темна', 'Dark');

  String get festiveTitle => tr('Новорічна тема', 'New Year theme');
  String get festiveDesc => tr('Сніг, гірлянда і святкові кольори. «Авто»: з 1 грудня до 14 січня',
      'Snow, a garland and festive colors. Auto: December 1 to January 14');
  String get festiveAuto => tr('Авто', 'Auto');

  // ---------- Сесія та канікули ----------
  String get pauseTitle => tr('Не турбувати під час сесії та канікул', 'Pause during exams and holidays');
  String get pauseDesc => tr('Дати за графіком освітнього процесу КПІ. Вимкніть, якщо у вас у цей час є пари',
      'Dates follow the KPI academic calendar. Turn off if you have classes then');
  String breakTitle(BreakKind k) => k == BreakKind.session ? tr('Зараз сесія', 'Exam session') : tr('Канікули', 'Holidays');
  String dayMonth(DateTime d) => tr('${d.day} ${monthsGen[d.month - 1]}', '${monthsGen[d.month - 1]} ${d.day}');
  String breakText(StudyBreak b, DateTime resume) => tr(
      'До ${dayMonth(b.last)} включно. Пари і сповіщення про них повернуться ${dayMonth(resume)}.',
      'Until ${dayMonth(b.last)}. Classes and their notifications resume on ${dayMonth(resume)}.');
  String get examSchedule => tr('Розклад сесії', 'Exam schedule');

  // ---------- Сповіщення ----------
  String get channelName => tr('Нагадування про пари', 'Class reminders');
  String get channelDesc => tr('Сповіщення перед парою і на її початку', 'Notifications before and at the start of class');
  String get goToClass => tr('Перейти на пару', 'Go to class');
  String get snooze => tr('Нагадати за 5 хв', 'Remind in 5 min');
  String get dismiss => tr('Закрити', 'Dismiss');

  String notifBeforeTitle(String name, int min) => tr('Через $min хв: $name', 'In $min min: $name');
  String notifStartTitle(String name) => tr('Пара почалась: $name', 'Class started: $name');
  String notifBody(LessonType t, String start, String? local, String place) {
    final loc = local == null ? '' : tr(' ($local у вас)', ' ($local your time)');
    return tr('${type(t)}, о $start за Києвом$loc. ${_cap(room(place))}.', '${type(t)} at $start Kyiv time$loc. ${_cap(room(place))}.');
  }

  String reminderPlan(String? beforeAt, String? beforeLocal, int min, String? startAt, String? startLocal) {
    final parts = <String>[];
    if (beforeAt != null) {
      final l = beforeLocal == null ? '' : tr(' ($beforeLocal у вас)', ' ($beforeLocal your time)');
      parts.add(tr('Нагадування о $beforeAt за Києвом$l, за $min хв до початку.', 'Reminder at $beforeAt Kyiv time$l, $min min before class.'));
    }
    if (startAt != null) {
      final l = startLocal == null ? '' : tr(' ($startLocal у вас)', ' ($startLocal your time)');
      parts.add(tr('Ще одне сповіщення о $startAt$l, коли пара почнеться.', 'Another one at $startAt$l when class starts.'));
    }
    if (parts.isEmpty) return tr('Нагадування вимкнено в налаштуваннях.', 'Reminders are turned off in Settings.');
    return parts.join(' ');
  }

  String get testScheduled => tr('Показати через 1 хв', 'Show in 1 min');
  String get testScheduledHint => tr(
      'Закрийте застосунок: сповіщення покаже сама система',
      'Close the app: the system will show the notification itself');
  String get startupSection => tr('Запуск', 'Startup');
  String get startupTitle => tr('Запускати разом із Windows', 'Start with Windows');
  String get startupDesc => tr(
      'Після входу застосунок без вікна оновить розклад і заплановані сповіщення та одразу закриється, тож у фоні пам’ять не займає',
      'After sign-in the app quietly refreshes the schedule and planned notifications, then closes at once, so it uses no memory in the background');
  String get reliabilityTitle => tr('Сповіщення не приходять?', 'Notifications not arriving?');
  String get reliabilityDesc => tr(
      'На телефонах Xiaomi, Samsung, Huawei та інших система може зупиняти застосунки у фоні. Відкрийте Налаштування → Застосунки → Розклад КПІ: увімкніть «Автозапуск» і поставте «Без обмежень» в економії заряду.',
      'On Xiaomi, Samsung, Huawei and other phones the system may stop background apps. Open Settings → Apps → KPI Schedule: turn on “Autostart” and set battery saver to “No restrictions”.');
  String get openAppSettings => tr('Відкрити налаштування застосунку', 'Open app settings');
  String get testNotifTitle => tr('Так виглядатиме нагадування', 'This is how a reminder looks');

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
