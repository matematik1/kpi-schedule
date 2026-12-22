import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kpi_schedule/app/app_controller.dart';
import 'package:kpi_schedule/core/academic_calendar.dart';
import 'package:kpi_schedule/core/kyiv_time.dart';
import 'package:kpi_schedule/data/kpi_api.dart';
import 'package:kpi_schedule/data/models.dart';
import 'package:kpi_schedule/data/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(KyivTime.init);

  group('Розбір відповіді API', () {
    const body = '''
{
  "groupCode": "ІП-о51",
  "scheduleFirstWeek": [
    {"day": "Пн", "pairs": [
      {"lecturer": {"id": "1", "name": "Іваненко І. І."}, "type": "Лек on-line", "time": "08:30:00",
       "name": "Математичний аналіз", "location": null, "tag": "lec", "dates": []},
      {"lecturer": {"id": "2", "name": ""}, "type": "Лаб", "time": "10:25:00",
       "name": "Основи програмування", "location": {"uri": "", "title": "15-213-"}, "tag": "lab", "dates": []}
    ]},
    {"day": "Вв", "pairs": [
      {"lecturer": {"id": "3", "name": ""}, "type": "Прак", "time": "12:20:00",
       "name": "Фізика", "location": {"uri": "", "title": "7-405"}, "tag": "prac", "dates": []}
    ]}
  ],
  "scheduleSecondWeek": []
}''';

    test('пари потрапляють у правильні дні з правильним типом', () {
      final s = Schedule.parse(body);
      final mon = s.lessons(1, 0);
      expect(mon.length, 2);
      expect(mon[0].type, LessonType.lecture);
      expect(mon[0].startMin, 510);
      expect(mon[0].pairNumber, 1);
      expect(mon[0].isOnline, isTrue);
      expect(mon[1].type, LessonType.lab);
      expect(mon[1].place, '15-213');
      expect(s.lessons(1, 1).single.type, LessonType.practice);
      expect(s.lessons(2, 0), isEmpty);
    });

    test('також розуміє відповідь, загорнуту в data', () {
      final s = Schedule.parse('{"data": $body}');
      expect(s.lessons(1, 0).length, 2);
    });
  });

  group('Київський час', () {
    test('момент пари не залежить від часового поясу пристрою', () {
      // 1 грудня 2026, 10:25 у Києві (UTC+2) = 08:25 UTC
      final t = KyivTime.at(DateTime.utc(2026, 12, 1), 625);
      expect(t.toUtc().hour, 8);
      expect(t.toUtc().minute, 25);
    });

    test('влітку Київ у UTC+3', () {
      final t = KyivTime.at(DateTime.utc(2026, 7, 1), 510);
      expect(t.toUtc().hour, 5);
    });

    test('понеділок тижня', () {
      expect(KyivTime.mondayOf(DateTime.utc(2026, 12, 3)), DateTime.utc(2026, 11, 30));
      expect(KyivTime.mondayOf(DateTime.utc(2026, 12, 6)), DateTime.utc(2026, 11, 30));
    });
  });

  group('Сесія та канікули', () {
    test('межі за графіком КПІ 2026/2027', () {
      expect(AcademicCalendar.on(DateTime.utc(2026, 12, 13)), isNull);
      expect(AcademicCalendar.on(DateTime.utc(2026, 12, 14))!.kind, BreakKind.session);
      expect(AcademicCalendar.on(DateTime.utc(2027, 1, 3))!.kind, BreakKind.session);
      expect(AcademicCalendar.on(DateTime.utc(2027, 1, 4))!.kind, BreakKind.holidays);
      expect(AcademicCalendar.on(DateTime.utc(2027, 1, 31))!.kind, BreakKind.holidays);
      expect(AcademicCalendar.on(DateTime.utc(2027, 2, 1)), isNull);
    });

    test('після сесії йдуть канікули, пари з 1 лютого', () {
      final b = AcademicCalendar.on(DateTime.utc(2026, 12, 22))!;
      expect(AcademicCalendar.classesResume(b), DateTime.utc(2027, 2, 1));
    });

    test('у перерву пар для сповіщень немає, доки паузу не вимкнено', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();
      final c = AppController(settings);
      const week = '[{"day":"Пн","pairs":[{"name":"Фізика","type":"Лек","time":"08:30:00","tag":"lec"}]}]';
      c.schedule = Schedule.parse('{"scheduleFirstWeek":$week,"scheduleSecondWeek":$week}');
      expect(c.heldOn(DateTime.utc(2026, 12, 7)), hasLength(1));
      expect(c.heldOn(DateTime.utc(2026, 12, 21)), isEmpty);
      expect(c.heldOn(DateTime.utc(2027, 1, 11)), isEmpty);
      expect(c.heldOn(DateTime.utc(2027, 2, 1)), hasLength(1));
      settings.pauseOnBreaks = false;
      expect(c.heldOn(DateTime.utc(2026, 12, 21)), hasLength(1));
      c.dispose();
    });
  });

  group('Посилання', () {
    test('окремо для лекцій і практик', () {
      const l = SubjectLinks(split: true, lec: 'zoom.us/j/1', prac: 'https://meet.google.com/x');
      expect(l.urlFor(LessonType.lecture), 'zoom.us/j/1');
      expect(l.urlFor(LessonType.lab), 'https://meet.google.com/x');
      expect(normalizeUrl(l.urlFor(LessonType.lecture)), 'https://zoom.us/j/1');
      expect(serviceName('https://t.me/+abc'), 'Telegram');
    });
  });

  group('Сторінка schedule.kpi.ua', () {
    test('витягує розклад і поточний тиждень з даних Next.js', () {
      const inner = '1c:["\$","\$L37",null,{"currentDay":2,"children":[["\$","\$L39",null,{"schedule":'
          '{"groupCode":"5835","scheduleFirstWeek":[{"day":"Пн","pairs":[{"lecturer":{"id":"x","name":"Вовк Є. А."},'
          '"type":"Лаб","time":"08:30:00","name":"Основи програмування","location":null,"tag":"lab","dates":[]}]}],'
          '"scheduleSecondWeek":[]},"note":"a } b"}]]}]\n2:{"currentWeek":2,"currentLesson":6}';
      final html = '<html><script>self.__next_f.push([1,${jsonEncode(inner)}])</script></html>';
      final page = SchedulePage.parse(html);
      expect(page.currentWeek, 2);
      final s = Schedule.parse(page.scheduleJson);
      expect(s.lessons(1, 0).single.type, LessonType.lab);
      expect(s.lessons(1, 0).single.teacher, 'Вовк Є. А.');
    });
  });
}
