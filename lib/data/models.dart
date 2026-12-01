import 'dart:convert';

enum LessonType { lecture, practice, lab }

/// Початок пар КПІ (хвилини від півночі за Києвом). Пара триває 95 хвилин.
const List<int> kPairStarts = [510, 625, 740, 855, 970, 1110];
const int kPairLength = 95;

class Lesson {
  Lesson({
    required this.name,
    required this.type,
    required this.startMin,
    required this.teacher,
    required this.place,
  });

  final String name;
  final LessonType type;
  final int startMin;
  final String teacher;
  final String place;

  int get endMin => startMin + kPairLength;

  int get pairNumber {
    var best = 0;
    for (var i = 1; i < kPairStarts.length; i++) {
      if ((kPairStarts[i] - startMin).abs() < (kPairStarts[best] - startMin).abs()) best = i;
    }
    return best + 1;
  }

  bool get isOnline => place.isEmpty;
}

/// Розклад групи на обидва тижні: weeks[0] — перший, weeks[1] — другий;
/// у кожному 6 днів (Пн–Сб).
class Schedule {
  Schedule(this.weeks);

  final List<List<List<Lesson>>> weeks;

  List<Lesson> lessons(int week, int dayIndex) {
    if (week < 1 || week > 2 || dayIndex < 0 || dayIndex > 5) return const [];
    return weeks[week - 1][dayIndex];
  }

  /// Усі предмети з переліком типів занять, у порядку першої появи.
  Map<String, Set<LessonType>> subjects() {
    final out = <String, Set<LessonType>>{};
    for (final w in weeks) {
      for (final d in w) {
        for (final l in d) {
          out.putIfAbsent(l.name, () => <LessonType>{}).add(l.type);
        }
      }
    }
    return out;
  }

  bool get isEmpty => weeks.every((w) => w.every((d) => d.isEmpty));

  // ---------- Розбір відповіді api.campus.kpi.ua/schedule/lessons ----------

  static Schedule parse(String body) {
    dynamic json = jsonDecode(body);
    if (json is Map && json['data'] is Map) json = json['data'];
    if (json is! Map) throw const FormatException('Неочікувана відповідь API розкладу');
    return Schedule([
      _parseWeek(json['scheduleFirstWeek']),
      _parseWeek(json['scheduleSecondWeek']),
    ]);
  }

  static List<List<Lesson>> _parseWeek(dynamic raw) {
    final days = List.generate(6, (_) => <Lesson>[]);
    if (raw is! List) return days;
    for (final d in raw) {
      if (d is! Map) continue;
      final idx = _dayIndex('${d['day'] ?? ''}');
      if (idx < 0) continue;
      final pairs = d['pairs'];
      if (pairs is! List) continue;
      for (final p in pairs) {
        if (p is! Map) continue;
        final start = _parseTime('${p['time'] ?? ''}');
        final name = '${p['name'] ?? ''}'.trim();
        if (start == null || name.isEmpty) continue;
        final lecturer = p['lecturer'];
        final location = p['location'];
        days[idx].add(Lesson(
          name: name,
          type: parseType('${p['type'] ?? ''}', '${p['tag'] ?? ''}'),
          startMin: start,
          teacher: lecturer is Map ? '${lecturer['name'] ?? ''}'.trim() : '',
          place: _cleanPlace(location is Map ? '${location['title'] ?? ''}' : '${p['place'] ?? ''}'),
        ));
      }
      days[idx].sort((a, b) => a.startMin.compareTo(b.startMin));
    }
    return days;
  }

  static int _dayIndex(String day) {
    final s = day.trim().toLowerCase();
    if (s.startsWith('пн') || s.startsWith('mon')) return 0;
    if (s.startsWith('вт') || s.startsWith('вв') || s.startsWith('tue')) return 1;
    if (s.startsWith('ср') || s.startsWith('wed')) return 2;
    if (s.startsWith('чт') || s.startsWith('thu')) return 3;
    if (s.startsWith('пт') || s.startsWith('fri')) return 4;
    if (s.startsWith('сб') || s.startsWith('sat')) return 5;
    return -1;
  }

  /// "08:30:00", "8:30", "8.30" → хвилини від півночі.
  static int? _parseTime(String t) {
    final m = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(t);
    if (m == null) return null;
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static LessonType parseType(String type, String tag) {
    final s = '$tag $type'.toLowerCase();
    if (s.contains('lab') || s.contains('лаб')) return LessonType.lab;
    if (s.contains('lec') || s.contains('лек')) return LessonType.lecture;
    return LessonType.practice;
  }

  static String _cleanPlace(String p) {
    var s = p.trim();
    while (s.endsWith('-')) {
      s = s.substring(0, s.length - 1).trim();
    }
    return s;
  }
}

class Group {
  const Group({required this.id, required this.name, required this.faculty});

  final int id;
  final String name;
  final String faculty;

  static List<Group> parseList(String body) {
    dynamic json = jsonDecode(body);
    if (json is Map && json['data'] is List) json = json['data'];
    if (json is! List) return const [];
    final out = <Group>[];
    for (final g in json) {
      if (g is! Map) continue;
      final id = int.tryParse('${g['id']}');
      final name = '${g['name'] ?? ''}'.trim();
      if (id == null || name.isEmpty) continue;
      out.add(Group(id: id, name: name, faculty: '${g['faculty'] ?? ''}'.trim()));
    }
    return out;
  }
}

/// Посилання на пари одного предмета: одне спільне або окремо
/// для лекцій і для практик/лабораторних.
class SubjectLinks {
  const SubjectLinks({this.split = false, this.all = '', this.lec = '', this.prac = ''});

  final bool split;
  final String all;
  final String lec;
  final String prac;

  String urlFor(LessonType type) {
    final u = split ? (type == LessonType.lecture ? lec : prac) : all;
    return u.trim();
  }

  bool get isEmpty => split ? lec.trim().isEmpty && prac.trim().isEmpty : all.trim().isEmpty;

  SubjectLinks copyWith({bool? split, String? all, String? lec, String? prac}) => SubjectLinks(
        split: split ?? this.split,
        all: all ?? this.all,
        lec: lec ?? this.lec,
        prac: prac ?? this.prac,
      );

  Map<String, dynamic> toJson() => {'split': split, 'all': all, 'lec': lec, 'prac': prac};

  factory SubjectLinks.fromJson(Map<String, dynamic> j) => SubjectLinks(
        split: j['split'] == true,
        all: '${j['all'] ?? ''}',
        lec: '${j['lec'] ?? ''}',
        prac: '${j['prac'] ?? ''}',
      );
}

/// Назва сервісу за посиланням.
String serviceName(String url) {
  final u = url.toLowerCase();
  if (u.isEmpty) return '';
  if (u.contains('zoom.us')) return 'Zoom';
  if (u.contains('meet.google')) return 'Google Meet';
  if (u.contains('t.me') || u.contains('telegram')) return 'Telegram';
  if (u.contains('teams.')) return 'Teams';
  return '';
}

/// Додає https://, якщо користувач вставив посилання без схеми.
String normalizeUrl(String url) {
  final u = url.trim();
  if (u.isEmpty) return u;
  if (RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(u)) return u;
  return 'https://$u';
}
