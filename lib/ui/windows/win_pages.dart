import 'package:fluent_ui/fluent_ui.dart';

import '../../app/app_controller.dart';
import '../../core/academic_calendar.dart';
import '../../core/kyiv_time.dart';
import '../../core/strings.dart';
import '../../data/models.dart';
import '../../services/notifications.dart';
import '../common.dart';
import 'win_settings.dart';

// ======================= Спільне =======================

Future<void> openLessonWin(BuildContext context, LessonView v) async {
  final s = S.of(context);
  final ok = await NotificationService.openUrl(v.url);
  if (!context.mounted) return;
  await displayInfoBar(
    context,
    builder: (context, close) => InfoBar(
      title: Text(ok ? s.opening(v.service) : s.cantOpen(v.url)),
      severity: ok ? InfoBarSeverity.success : InfoBarSeverity.error,
      onClose: close,
    ),
  );
}

Widget _refreshButton(BuildContext context) {
  final c = AppScope.of(context);
  final s = S.of(context);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (c.updatedAt != null)
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Text(
            s.updatedAt(KyivTime.hhmm(c.updatedAt!.toLocal())),
            style: FluentTheme.of(context).typography.caption?.copyWith(color: FluentTheme.of(context).resources.textFillColorSecondary),
          ),
        ),
      Button(
        onPressed: c.loading ? null : c.refresh,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            c.loading
                ? const SizedBox(width: 14, height: 14, child: ProgressRing(strokeWidth: 2))
                : const Icon(FluentIcons.refresh, size: 14),
            const SizedBox(width: 8),
            Text(s.refresh),
          ],
        ),
      ),
    ],
  );
}

Widget _typeBadge(BuildContext context, LessonView v, {bool short = false, bool strong = false}) {
  final s = S.of(context);
  final tc = typeColors(v.lesson.type, FluentTheme.of(context).brightness);
  return Container(
    padding: EdgeInsets.symmetric(horizontal: short ? 6 : 8, vertical: short ? 1 : 2),
    decoration: BoxDecoration(color: strong ? tc.strong : tc.bg, borderRadius: BorderRadius.circular(4)),
    child: Text(
      short ? s.typeShort(v.lesson.type) : s.type(v.lesson.type),
      style: TextStyle(fontSize: short ? 11 : 12, fontWeight: FontWeight.w600, color: tc.fg),
    ),
  );
}

/// Сесія або канікули: до якого числа і коли повернуться пари.
class _BreakBar extends StatelessWidget {
  const _BreakBar();

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final b = c.currentBreak;
    if (b == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InfoBar(
        title: Text(s.breakTitle(b.kind)),
        content: Text(s.breakText(b, AcademicCalendar.classesResume(b))),
        action: b.kind == BreakKind.session
            ? Button(onPressed: () => NotificationService.openUrl(examScheduleUrl(c)), child: Text(s.examSchedule))
            : null,
        isLong: true,
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    if (c.schedule == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBar(
          title: Text(c.loading ? s.loading : s.noSchedule),
          content: c.loading ? null : Text(s.noScheduleHint),
          severity: c.loading ? InfoBarSeverity.info : InfoBarSeverity.warning,
          isLong: true,
        ),
      );
    }
    if (c.lastRefreshFailed) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBar(title: Text(s.offlineBanner), severity: InfoBarSeverity.warning),
      );
    }
    return const SizedBox.shrink();
  }
}

// ======================= Сьогодні =======================

class WinTodayPage extends StatelessWidget {
  const WinTodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final lessons = c.todayLessons;
    final local = localNowLabel(c);

    final list = lessons.isEmpty
        ? Text(c.schedule == null ? '' : s.emptyDay, style: theme.typography.bodyLarge)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final v in lessons) Padding(padding: const EdgeInsets.only(bottom: 8), child: _LessonRow(view: v))],
          );

    return ScaffoldPage.scrollable(
      header: PageHeader(title: Text(s.today), commandBar: _refreshButton(context)),
      children: [
        Text(
          '${s.longDate(c.today)}. ${s.weekN(c.currentWeek)}. ${s.clock(kyivNowLabel(), local)}.',
          style: theme.typography.body?.copyWith(color: theme.resources.textFillColorSecondary),
        ),
        const SizedBox(height: 20),
        const _Notice(),
        const _BreakBar(),
        // У перерву наступна пара ще зі старого семестру, тож її не показуємо.
        if (c.currentBreak == null) LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 900) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [list, const SizedBox(height: 16), const _NextPanel()]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: list),
                const SizedBox(width: 28),
                const SizedBox(width: 340, child: _NextPanel()),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.view});

  final LessonView view;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final res = theme.resources;
    final accent = theme.accentColor.defaultBrushFor(theme.brightness);
    final l = view.lesson;
    final now = KyivTime.now();
    final isNow = view.status == LessonStatus.now;
    final strong = isNow || view.status == LessonStatus.next;
    final localStart = localTimeOf(c, view.start);

    final status = switch (view.status) {
      LessonStatus.now => s.inProgress(view.end.difference(now)),
      LessonStatus.next => s.nextIn(view.start.difference(now)),
      LessonStatus.past => s.finished,
      LessonStatus.none => null,
    };

    final joinLabel = Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(FluentIcons.video, size: 14),
      const SizedBox(width: 8),
      Text(s.join),
    ]);

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(KyivTime.minutesToHhmm(l.startMin), style: theme.typography.bodyStrong),
                Text(KyivTime.minutesToHhmm(l.endMin), style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
                if (localStart != null) ...[
                  const SizedBox(height: 6),
                  Text('${s.yourTime}\n$localStart',
                      textAlign: TextAlign.end, style: theme.typography.caption?.copyWith(fontSize: 11, color: res.textFillColorSecondary)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: res.cardBackgroundFillColorDefault,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isNow ? accent : res.cardStrokeColorDefault, width: isNow ? 2 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (status != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(status,
                              style: theme.typography.caption?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: view.status == LessonStatus.past ? res.textFillColorSecondary : accent,
                              )),
                        ),
                      Text(l.name, style: theme.typography.bodyStrong?.copyWith(fontSize: 15)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _typeBadge(context, view),
                          Text(s.pairN(l.pairNumber), style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
                          Text(s.room(l.place), style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
                          if (l.teacher.isNotEmpty)
                            Text(l.teacher, style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
                        ],
                      ),
                      if (isNow)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: ProgressBar(value: view.progressAt(now) * 100),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                if (view.hasLink && strong)
                  FilledButton(onPressed: () => openLessonWin(context, view), child: joinLabel)
                else if (view.hasLink)
                  Button(onPressed: () => openLessonWin(context, view), child: joinLabel)
                else
                  HyperlinkButton(
                    onPressed: () => showLinksDialogWin(context, l.name),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(FluentIcons.add, size: 12),
                      const SizedBox(width: 6),
                      Text(s.addLink),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    return Opacity(opacity: view.status == LessonStatus.past ? 0.6 : 1, child: row);
  }
}

class _NextPanel extends StatelessWidget {
  const _NextPanel();

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final res = theme.resources;
    final st = c.settings;
    final v = c.nextLesson;

    if (v == null) {
      return Card(child: Text(s.noUpcoming, style: theme.typography.body));
    }

    final now = KyivTime.now();
    final isToday = v.date == c.today;
    final startLabel = KyivTime.minutesToHhmm(v.lesson.startMin);
    final beforeAt = v.start.subtract(Duration(minutes: st.remindMinutes));
    final plan = s.reminderPlan(
      st.beforeOn ? KyivTime.hhmm(beforeAt) : null,
      st.beforeOn ? localTimeOf(c, beforeAt) : null,
      st.remindMinutes,
      st.startOn ? startLabel : null,
      st.startOn ? localTimeOf(c, v.start) : null,
    );

    return Card(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isToday ? s.nextAt(startLabel) : s.nextOn(s.longDate(v.date), startLabel),
            style: theme.typography.caption?.copyWith(fontWeight: FontWeight.w600, color: res.textFillColorSecondary),
          ),
          const SizedBox(height: 8),
          Text(v.lesson.name, style: theme.typography.subtitle?.copyWith(fontSize: 20)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _typeBadge(context, v),
            Text(s.room(v.lesson.place), style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
            Text(s.inDuration(v.start.difference(now)), style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
          ]),
          if (v.hasLink) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => openLessonWin(context, v),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(FluentIcons.video, size: 14),
                const SizedBox(width: 8),
                Text(s.joinVia(v.service)),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(FluentIcons.ringer, size: 14, color: res.textFillColorSecondary),
            const SizedBox(width: 10),
            Expanded(child: Text(plan, style: theme.typography.caption?.copyWith(fontSize: 13, color: res.textFillColorSecondary))),
          ]),
          const SizedBox(height: 14),
          Button(onPressed: () => NotificationService.showTest(c), child: Text(s.testNotification)),
        ],
      ),
    );
  }
}

// ======================= Розклад тижня =======================

class WinWeekPage extends StatelessWidget {
  const WinWeekPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final res = theme.resources;
    final accent = theme.accentColor.defaultBrushFor(theme.brightness);
    final onAccent = res.textOnAccentFillColorPrimary;
    final week = c.selectedWeek;
    final days = [for (var d = 0; d < 6; d++) c.lessonsOn(c.dateFor(week, d))];

    Widget legend(String label, TypeColors tc) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: tc.strong, borderRadius: BorderRadius.circular(3), border: Border.all(color: tc.fg)),
          ),
          const SizedBox(width: 6),
          Text(label, style: theme.typography.caption),
        ]);

    return ScaffoldPage.scrollable(
      header: PageHeader(title: Text(s.weekSchedule), commandBar: _refreshButton(context)),
      children: [
        const _Notice(),
        const _BreakBar(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final w in const [1, 2])
              ToggleButton(
                checked: week == w,
                onChanged: (_) => c.selectWeek(w),
                child: Text(w == c.currentWeek ? '${s.weekN(w)} (${s.nowTag})' : s.weekN(w)),
              ),
            const SizedBox(width: 16),
            Text(s.timesAreKyiv, style: theme.typography.caption?.copyWith(color: res.textFillColorSecondary)),
            const SizedBox(width: 8),
            for (final t in LessonType.values) legend(s.type(t), typeColors(t, theme.brightness)),
          ],
        ),
        const SizedBox(height: 20),
        // Заголовок днів
        Row(children: [
          const SizedBox(width: 70),
          for (var d = 0; d < 6; d++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Builder(builder: (context) {
                  final isToday = week == c.currentWeek && d == c.todayIndex;
                  final date = c.dateFor(week, d);
                  return Container(
                    height: 44,
                    decoration: BoxDecoration(color: isToday ? accent : null, borderRadius: BorderRadius.circular(6)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(s.dayShort[d], style: TextStyle(fontWeight: FontWeight.w600, color: isToday ? onAccent : null)),
                      Text(s.shortDate(date), style: TextStyle(fontSize: 12, color: isToday ? onAccent : res.textFillColorSecondary)),
                    ]),
                  );
                }),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        for (var p = 1; p <= 6; p++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 70,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8, top: 8),
                      child: _PairLabel(pair: p),
                    ),
                  ),
                  for (var d = 0; d < 6; d++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _GridCell(view: days[d].where((v) => v.lesson.pairNumber == p).firstOrNull),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PairLabel extends StatelessWidget {
  const _PairLabel({required this.pair});

  final int pair;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final sec = theme.resources.textFillColorSecondary;
    final start = kPairStarts[pair - 1];
    final instant = KyivTime.at(c.today, start);
    final local = localTimeOf(c, instant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(s.pairN(pair), style: theme.typography.caption?.copyWith(color: sec)),
        Text(KyivTime.minutesToHhmm(start), style: theme.typography.bodyStrong?.copyWith(fontSize: 13)),
        Text(KyivTime.minutesToHhmm(start + kPairLength), style: theme.typography.caption?.copyWith(color: sec)),
        if (local != null) Text('${s.yourTime} $local', textAlign: TextAlign.end, style: theme.typography.caption?.copyWith(fontSize: 11, color: sec)),
      ],
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell({required this.view});

  final LessonView? view;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final res = theme.resources;
    final v = view;
    if (v == null) {
      return Container(
        constraints: const BoxConstraints(minHeight: 92),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: res.cardStrokeColorDefault),
        ),
      );
    }
    final s = S.of(context);
    final tc = typeColors(v.lesson.type, theme.brightness);
    final accent = theme.accentColor.defaultBrushFor(theme.brightness);
    final isNow = v.status == LessonStatus.now;

    return Opacity(
      opacity: v.status == LessonStatus.past ? 0.55 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: tc.bg,
          borderRadius: BorderRadius.circular(6),
          border: isNow ? Border.all(color: accent, width: 2) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: [v.lesson.name, if (v.lesson.teacher.isNotEmpty) v.lesson.teacher].join('\n'),
              child: Text(v.lesson.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.typography.bodyStrong?.copyWith(fontSize: 13, height: 1.3)),
            ),
            const SizedBox(height: 4),
            Row(children: [
              _typeBadge(context, v, short: true, strong: true),
              const SizedBox(width: 6),
              Flexible(child: Text(s.room(v.lesson.place), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
            ]),
            const Spacer(),
            if (v.hasLink)
              HyperlinkButton(
                onPressed: () => openLessonWin(context, v),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(FluentIcons.video, size: 12),
                  const SizedBox(width: 5),
                  Text(s.joinShort, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
