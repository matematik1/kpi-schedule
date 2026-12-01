import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'web_page_loader.dart';

/// Джерела розкладу КПІ.
///
/// Сайт schedule.kpi.ua отримує розклад на своєму сервері і вбудовує його
/// в HTML сторінки групи (дані Next.js у `self.__next_f.push(...)`) разом
/// з номером поточного тижня. Прямий `api.campus.kpi.ua` відповідає 403
/// стороннім клієнтам, тому він лишається лише запасним шляхом.
class KpiApi {
  KpiApi({http.Client? client, this.pageLoader}) : _client = client ?? http.Client();

  /// Прихований браузер для сторінок, які не віддаються звичайному HTTP-клієнту.
  /// null — лише HTTP (наприклад, у тестах).
  final WebPageLoader? pageLoader;

  static const String site = 'https://schedule.kpi.ua';
  static const String campusApi = 'https://api.campus.kpi.ua';
  static const String groupsCdn = 'https://cdn.cloud.kpi.ua/schedule-groups-ukrainian.json';
  static const Duration _timeout = Duration(seconds: 20);
  static const String userAgent = 'KpiScheduleApp/1.0 (Flutter; personal timetable)';

  final http.Client _client;

  /// Поточний тиждень, знайдений під час останнього завантаження сторінки групи.
  int? _weekFromPage;

  // ---------------- Групи ----------------

  Future<List<Group>> groups() async {
    for (final url in const [groupsCdn, '$campusApi/group/all', '$campusApi/schedule/groups']) {
      try {
        final r = await _client.get(Uri.parse(url), headers: const {'Accept': 'application/json', 'User-Agent': userAgent}).timeout(_timeout);
        if (r.statusCode == 200) {
          final list = Group.parseList(utf8.decode(r.bodyBytes));
          if (list.isNotEmpty) return list;
        }
      } catch (_) {
        // пробуємо наступне джерело
      }
    }
    throw const ApiException('Не вдалося завантажити список груп');
  }

  // ---------------- Розклад ----------------

  /// JSON розкладу групи у форматі {groupCode, scheduleFirstWeek, scheduleSecondWeek}.
  Future<String> lessonsRaw(int groupId) async {
    Object siteError;
    try {
      return await _lessonsFromSite(groupId);
    } catch (e) {
      siteError = e;
    }
    // Запасний шлях: старий API кампусу.
    try {
      final uri = Uri.parse('$campusApi/schedule/lessons').replace(queryParameters: {'groupId': '$groupId'});
      final r = await _client.get(uri, headers: const {'Accept': 'application/json', 'User-Agent': userAgent}).timeout(_timeout);
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        Schedule.parse(body);
        return body;
      }
    } catch (_) {}
    throw siteError is ApiException ? siteError : ApiException('$siteError');
  }

  Future<String> _lessonsFromSite(int groupId) async {
    final uri = Uri.parse(site).replace(queryParameters: {'groupId': '$groupId'});
    final String html;
    final loader = pageLoader;
    if (loader != null) {
      try {
        html = await loader.load(uri, readyMarker: 'scheduleFirstWeek');
      } on WebPageException catch (e) {
        throw ApiException(e.message);
      }
    } else {
      final r = await _client.get(uri, headers: const {'Accept': 'text/html', 'User-Agent': userAgent}).timeout(_timeout);
      if (r.statusCode != 200) throw ApiException('schedule.kpi.ua відповів кодом ${r.statusCode}');
      html = utf8.decode(r.bodyBytes);
    }
    final page = SchedulePage.parse(html);
    _weekFromPage = page.currentWeek;
    return page.scheduleJson;
  }

  // ---------------- Поточний тиждень ----------------

  /// Номер поточного тижня (1 або 2) або null, якщо його не вдалося дізнатися.
  Future<int?> currentWeek() async {
    if (_weekFromPage != null) return _weekFromPage;
    try {
      final r = await _client.get(Uri.parse('$campusApi/time/current'), headers: const {'User-Agent': userAgent}).timeout(_timeout);
      if (r.statusCode == 200) return findWeek(jsonDecode(utf8.decode(r.bodyBytes)));
    } catch (_) {}
    return null;
  }

  /// Шукає поле на кшталт currentWeek зі значенням 1 або 2 у будь-якій вкладеності.
  static int? findWeek(dynamic j) {
    if (j is Map) {
      for (final e in j.entries) {
        if ('${e.key}'.toLowerCase().contains('week')) {
          final v = int.tryParse('${e.value}');
          if (v == 1 || v == 2) return v;
        }
      }
      for (final v in j.values) {
        final w = findWeek(v);
        if (w != null) return w;
      }
    }
    return null;
  }
}

/// Дані, вбудовані в HTML сторінки групи на schedule.kpi.ua.
class SchedulePage {
  SchedulePage(this.scheduleJson, this.currentWeek);

  final String scheduleJson;
  final int? currentWeek;

  static final _chunk = RegExp(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)');

  static SchedulePage parse(String html) {
    final flight = StringBuffer();
    for (final m in _chunk.allMatches(html)) {
      flight.write(jsonDecode(m.group(1)!) as String);
    }
    final text = flight.isEmpty ? html : flight.toString();

    final i = text.indexOf('"scheduleFirstWeek"');
    if (i < 0) throw const ApiException('На сторінці немає розкладу групи');
    // Об'єкт розкладу починається з найближчої відкритої дужки перед полями.
    final start = text.lastIndexOf('{"groupCode"', i);
    final from = start >= 0 ? start : text.lastIndexOf('{', i);
    final json = _balanced(text, from);
    if (json == null) throw const ApiException('Не вдалося прочитати розклад зі сторінки');
    Schedule.parse(json); // перевірка

    final w = RegExp(r'"currentWeek"\s*:\s*([12])\b').firstMatch(text);
    return SchedulePage(json, w == null ? null : int.parse(w.group(1)!));
  }

  /// Вирізає збалансований JSON-об'єкт, що починається з `{` у позиції [start].
  static String? _balanced(String s, int start) {
    if (start < 0 || start >= s.length || s[start] != '{') return null;
    var depth = 0;
    var inString = false;
    for (var i = start; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (inString) {
        if (c == 0x5C) {
          i++; // пропустити екранований символ
        } else if (c == 0x22) {
          inString = false;
        }
        continue;
      }
      if (c == 0x22) {
        inString = true;
      } else if (c == 0x7B) {
        depth++;
      } else if (c == 0x7D) {
        depth--;
        if (depth == 0) return s.substring(start, i + 1);
      }
    }
    return null;
  }
}

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
