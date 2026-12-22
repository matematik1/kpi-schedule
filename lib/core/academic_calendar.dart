/// Сесія або канікули: у ці дні пар за розкладом немає.
enum BreakKind { session, holidays }

class StudyBreak {
  const StudyBreak(this.kind, this.first, this.last);

  final BreakKind kind;

  /// Перший і останній день включно (дати як UTC-північ, за Києвом).
  final DateTime first;
  final DateTime last;

  bool contains(DateTime date) => !date.isBefore(first) && !date.isAfter(last);
}

/// Графік освітнього процесу КПІ (очна форма).
///
/// Джерело: https://osvita.kpi.ua/grafik, «Графік освітнього процесу на 2026/2027
/// навчальний рік». Осінь однакова майже для всіх. Навесні дати відповідають
/// 1–3 курсам і 1 курсу магістрів; у 4 курсу і кількох спеціальностей графік
/// інший, тому паузу можна вимкнути в налаштуваннях.
/// Графік наступного навчального року треба додати сюди, коли його затвердять.
class AcademicCalendar {
  AcademicCalendar._();

  static final List<StudyBreak> breaks = [
    StudyBreak(BreakKind.session, DateTime.utc(2026, 12, 14), DateTime.utc(2027, 1, 3)),
    StudyBreak(BreakKind.holidays, DateTime.utc(2027, 1, 4), DateTime.utc(2027, 1, 31)),
    StudyBreak(BreakKind.session, DateTime.utc(2027, 5, 17), DateTime.utc(2027, 6, 6)),
    StudyBreak(BreakKind.holidays, DateTime.utc(2027, 6, 7), DateTime.utc(2027, 8, 31)),
  ];

  /// Сесія або канікули в день [date], або null, якщо йдуть звичайні пари.
  static StudyBreak? on(DateTime date) {
    final d = DateTime.utc(date.year, date.month, date.day);
    for (final b in breaks) {
      if (b.contains(d)) return b;
    }
    return null;
  }

  /// Перший навчальний день після перерви [b] (сесія і канікули йдуть поспіль).
  static DateTime classesResume(StudyBreak b) {
    var d = b.last.add(const Duration(days: 1));
    for (var next = on(d); next != null; next = on(d)) {
      d = next.last.add(const Duration(days: 1));
    }
    return d;
  }

  /// Новорічний період, коли режим «Авто» вмикає сніг і гірлянду.
  static bool isFestive(DateTime date) => date.month == 12 || (date.month == 1 && date.day <= 14);
}
