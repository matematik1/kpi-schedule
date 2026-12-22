import 'dart:ui' show Brightness, Color;

import '../app/app_controller.dart';
import '../core/kyiv_time.dart';
import '../data/models.dart';

/// Кольори типів пар. Лекція синя, практика помаранчева, лабораторна фіолетова;
/// тип завжди ще й підписаний текстом, тож колір — не єдина ознака.
class TypeColors {
  const TypeColors(this.bg, this.fg, this.strong);
  final Color bg;
  final Color fg;
  final Color strong;
}

TypeColors typeColors(LessonType t, Brightness b) {
  final dark = b == Brightness.dark;
  return switch (t) {
    LessonType.lecture => dark
        ? const TypeColors(Color(0xFF24345C), Color(0xFFB5C8FF), Color(0xFF2F4478))
        : const TypeColors(Color(0xFFE3EAFD), Color(0xFF1F47B8), Color(0xFFC9D7FB)),
    LessonType.practice => dark
        ? const TypeColors(Color(0xFF46301A), Color(0xFFFFC58A), Color(0xFF5C3F22))
        : const TypeColors(Color(0xFFFCEBD5), Color(0xFF8A4300), Color(0xFFF7D5A8)),
    LessonType.lab => dark
        ? const TypeColors(Color(0xFF3B2752), Color(0xFFDCC0FF), Color(0xFF4D346A))
        : const TypeColors(Color(0xFFEFE4FB), Color(0xFF6A2FA8), Color(0xFFDECAF6)),
  };
}

/// Час пари на пристрої, якщо він відрізняється від київського і користувач цього хоче.
String? localTimeOf(AppController c, DateTime kyivInstant) {
  if (!c.settings.showLocal || KyivTime.deviceIsKyiv) return null;
  return KyivTime.hhmm(KyivTime.toDevice(kyivInstant));
}

/// Сторінка з розкладом сесії групи на сайті КПІ.
String examScheduleUrl(AppController c) => 'https://schedule.kpi.ua/sessions?groupId=${c.settings.groupId}';

String kyivNowLabel() => KyivTime.hhmm(KyivTime.now());

String? localNowLabel(AppController c) =>
    (!c.settings.showLocal || KyivTime.deviceIsKyiv) ? null : KyivTime.hhmm(DateTime.now());

/// Пошук групи: без урахування регістру, з латиницею замість кирилиці
/// (наприклад, "ip-o51" знайде "ІП-о51").
List<Group> filterGroups(List<Group> all, String query) {
  final q = _translit(query.trim().toLowerCase());
  if (q.isEmpty) return all.take(200).toList();
  return all.where((g) => _translit(g.name.toLowerCase()).contains(q) || g.faculty.toLowerCase().contains(q)).take(200).toList();
}

String _translit(String s) {
  const map = {
    'a': 'а', 'b': 'б', 'v': 'в', 'h': 'г', 'g': 'г', 'd': 'д', 'e': 'е', 'z': 'з', 'y': 'и', 'i': 'і',
    'k': 'к', 'l': 'л', 'm': 'м', 'n': 'н', 'o': 'о', 'p': 'п', 'r': 'р', 's': 'с', 't': 'т', 'u': 'у',
    'f': 'ф', 'c': 'ц', 'x': 'х',
  };
  final b = StringBuffer();
  for (final ch in s.split('')) {
    b.write(map[ch] ?? ch);
  }
  // "і" та "и" у назвах груп часто плутають при наборі
  return b.toString().replaceAll('и', 'і');
}
