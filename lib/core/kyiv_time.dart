import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Пари в КПІ йдуть за київським часом, тому весь розрахунок
/// (поточна пара, тиждень, момент сповіщення) ведеться в Europe/Kyiv,
/// незалежно від часового поясу пристрою.
class KyivTime {
  KyivTime._();

  static late final tz.Location kyiv;
  static bool _ready = false;

  static void init() {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      kyiv = tz.getLocation('Europe/Kyiv');
    } catch (_) {
      // Старіші бази часових поясів знають лише стару назву
      kyiv = tz.getLocation('Europe/Kiev');
    }
    _ready = true;
  }

  /// Поточний момент у Києві.
  static tz.TZDateTime now() => tz.TZDateTime.now(kyiv);

  /// Календарна дата (без часу) у Києві, як UTC-північ для безпечної арифметики днів.
  static DateTime todayDate() {
    final n = now();
    return DateTime.utc(n.year, n.month, n.day);
  }

  /// Момент [minutesOfDay] (хвилини від півночі за Києвом) у день [date].
  static tz.TZDateTime at(DateTime date, int minutesOfDay) => tz.TZDateTime(
        kyiv,
        date.year,
        date.month,
        date.day,
        minutesOfDay ~/ 60,
        minutesOfDay % 60,
      );

  /// Той самий момент у часовому поясі пристрою.
  static DateTime toDevice(DateTime instant) =>
      DateTime.fromMillisecondsSinceEpoch(instant.millisecondsSinceEpoch);

  /// На скільки хвилин час пристрою відрізняється від київського (зараз).
  static int deviceMinusKyivMinutes() =>
      DateTime.now().timeZoneOffset.inMinutes - now().timeZoneOffset.inMinutes;

  static bool get deviceIsKyiv => deviceMinusKyivMinutes() == 0;

  /// "UTC+2", "UTC+5:30", "UTC−1".
  static String utcLabel(Duration offset) {
    final m = offset.inMinutes;
    final sign = m < 0 ? '−' : '+';
    final a = m.abs();
    final h = a ~/ 60, r = a % 60;
    return 'UTC$sign$h${r == 0 ? '' : ':${r.toString().padLeft(2, '0')}'}';
  }

  static String kyivUtcLabel() => utcLabel(now().timeZoneOffset);
  static String deviceUtcLabel() => utcLabel(DateTime.now().timeZoneOffset);

  static String hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String minutesToHhmm(int m) {
    final x = ((m % 1440) + 1440) % 1440;
    return '${(x ~/ 60).toString().padLeft(2, '0')}:${(x % 60).toString().padLeft(2, '0')}';
  }

  /// Понеділок тижня, що містить [date] (дата як UTC-північ).
  static DateTime mondayOf(DateTime date) {
    final d = DateTime.utc(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }
}
