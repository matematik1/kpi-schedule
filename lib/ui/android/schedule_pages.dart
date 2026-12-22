import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../core/academic_calendar.dart';
import '../../core/kyiv_time.dart';
import '../../core/strings.dart';
import '../../data/models.dart';
import '../../services/notifications.dart';
import '../common.dart';

/// Екран «Сьогодні».
class TodayPageM3 extends StatelessWidget {
  const TodayPageM3({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    return _ScheduleScaffold(
      title: s.today,
      subtitle: '${s.longDate(c.today)}. ${s.weekN(c.currentWeek)}',
      lessons: c.todayLessons,
      isToday: true,
      header: const SizedBox(height: 8),
    );
  }
}

/// Екран «Тиждень»: перемикач 1/2 тижня і вибір дня.
class WeekPageM3 extends StatelessWidget {
  const WeekPageM3({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final date = c.dateFor(c.selectedWeek, c.selectedDay);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            segments: [
              for (final w in const [1, 2])
                ButtonSegment(value: w, label: Text(w == c.currentWeek ? '${s.weekN(w)} · ${s.nowTag}' : s.weekN(w))),
            ],
            selected: {c.selectedWeek},
            onSelectionChanged: (v) => c.selectWeek(v.first),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var d = 0; d < 6; d++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _DayChip(
                      label: s.dayShort[d],
                      day: c.dateFor(c.selectedWeek, d).day,
                      selected: c.selectedDay == d,
                      isToday: c.selectedWeek == c.currentWeek && d == c.todayIndex,
                      onTap: () => c.selectDay(d),
                      scheme: scheme,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return _ScheduleScaffold(
      title: s.schedule,
      subtitle: '${s.longDate(date)}. ${s.weekN(c.selectedWeek)}',
      lessons: c.selectedLessons,
      header: header,
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.day,
    required this.selected,
    required this.isToday,
    required this.onTap,
    required this.scheme,
  });

  final String label;
  final int day;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    return Material(
      color: selected ? scheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 72,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
              Text('$day', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: fg)),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday ? (selected ? scheme.onPrimary : scheme.primary) : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleScaffold extends StatelessWidget {
  const _ScheduleScaffold({required this.title, required this.subtitle, required this.lessons, required this.header, this.isToday = false});

  final String title;
  final String subtitle;
  final List<LessonView> lessons;
  final Widget header;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: c.refresh,
      child: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(title),
            actions: [
              IconButton(
                tooltip: s.refresh,
                onPressed: c.loading ? null : c.refresh,
                icon: c.loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subtitle, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  Chip(
                    avatar: const Icon(Icons.schedule, size: 18),
                    label: Text(s.clock(kyivNowLabel(), localNowLabel(c))),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (c.lastRefreshFailed && c.schedule != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(s.offlineBanner, style: text.bodySmall?.copyWith(color: scheme.error)),
                    ),
                ],
              ),
            ),
          ),
          if (c.currentBreak case final b?) SliverToBoxAdapter(child: _BreakCard(pause: b)),
          SliverToBoxAdapter(child: header),
          if (c.schedule == null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyState(
                title: c.loading ? s.loading : s.noSchedule,
                hint: c.loading ? null : s.noScheduleHint,
              ),
            )
          else if (isToday && c.currentBreak != null)
            const SliverToBoxAdapter() // усе сказано в картці перерви
          else if (lessons.isEmpty)
            SliverToBoxAdapter(child: _EmptyState(title: s.emptyDay, hint: s.emptyDayHint))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              sliver: SliverList.separated(
                itemCount: lessons.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => LessonCardM3(view: lessons[i]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Сесія або канікули: до якого числа і коли повернуться пари.
class _BreakCard extends StatelessWidget {
  const _BreakCard({required this.pause});

  final StudyBreak pause;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onTertiaryContainer;
    final session = pause.kind == BreakKind.session;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Material(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(session ? Icons.school_outlined : Icons.ac_unit, color: fg),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.breakTitle(pause.kind), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: fg)),
                    const SizedBox(height: 4),
                    Text(s.breakText(pause, AcademicCalendar.classesResume(pause)), style: TextStyle(height: 1.4, color: fg)),
                    if (session)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: () => NotificationService.openUrl(examScheduleUrl(c)),
                          child: Text(s.examSchedule),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(24)),
        child: Column(
          children: [
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Картка пари (Material 3).
class LessonCardM3 extends StatelessWidget {
  const LessonCardM3({super.key, required this.view});

  final LessonView view;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l = view.lesson;
    final tc = typeColors(l.type, theme.brightness);
    final now = KyivTime.now();
    final isNow = view.status == LessonStatus.now;
    final strong = isNow || view.status == LessonStatus.next;
    final fg = isNow ? scheme.onPrimaryContainer : scheme.onSurface;
    final localStart = localTimeOf(c, view.start);

    String? status;
    switch (view.status) {
      case LessonStatus.now:
        status = s.inProgress(view.end.difference(now));
      case LessonStatus.next:
        status = s.nextIn(view.start.difference(now));
      case LessonStatus.past:
        status = s.finished;
      case LessonStatus.none:
        status = null;
    }

    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isNow ? scheme.primaryContainer : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${KyivTime.minutesToHhmm(l.startMin)} – ${KyivTime.minutesToHhmm(l.endMin)}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 8),
                Text(s.pairN(l.pairNumber), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.8))),
                const Spacer(),
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tc.bg, borderRadius: BorderRadius.circular(8)),
                  child: Text(s.type(l.type), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: tc.fg)),
                ),
              ],
            ),
            if (localStart != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${s.yourTime} $localStart – ${localTimeOf(c, view.end)}',
                  style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.8)),
                ),
              ),
            if (status != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: isNow ? fg : scheme.primary)),
              ),
            const SizedBox(height: 6),
            Text(l.name, style: const TextStyle(fontSize: 18, height: 1.33, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(
              [s.room(l.place), if (l.teacher.isNotEmpty) l.teacher].join(' · '),
              style: TextStyle(fontSize: 14, color: fg.withValues(alpha: 0.8)),
            ),
            if (isNow)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(value: view.progressAt(now), borderRadius: BorderRadius.circular(2)),
              ),
            if (view.hasLink)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: strong
                      ? FilledButton.icon(
                          onPressed: () => openLessonM3(context, view),
                          icon: const Icon(Icons.videocam_outlined),
                          label: Text(s.join),
                        )
                      : FilledButton.tonalIcon(
                          onPressed: () => openLessonM3(context, view),
                          icon: const Icon(Icons.videocam_outlined),
                          label: Text(s.join),
                        ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48), padding: EdgeInsets.zero),
                  onPressed: () => openLinksEditorM3(context, l.name),
                  icon: const Icon(Icons.add),
                  label: Text(s.addLink),
                ),
              ),
          ],
        ),
      ),
    );

    return Opacity(opacity: view.status == LessonStatus.past ? 0.6 : 1, child: card);
  }
}

Future<void> openLessonM3(BuildContext context, LessonView v) async {
  final s = S.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(SnackBar(content: Text(s.opening(v.service)), duration: const Duration(seconds: 2)));
  final ok = await NotificationService.openUrl(v.url);
  if (!ok) messenger.showSnackBar(SnackBar(content: Text(s.cantOpen(v.url))));
}

/// Відкрити редактор посилань для предмета (нижній аркуш).
Future<void> openLinksEditorM3(BuildContext context, String subject) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subject, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 16),
            SubjectLinksEditorM3(subject: subject),
          ],
        ),
      ),
    ),
  );
}

/// Поля посилань одного предмета; зберігаються одразу під час введення.
class SubjectLinksEditorM3 extends StatefulWidget {
  const SubjectLinksEditorM3({super.key, required this.subject});

  final String subject;

  @override
  State<SubjectLinksEditorM3> createState() => _SubjectLinksEditorM3State();
}

class _SubjectLinksEditorM3State extends State<SubjectLinksEditorM3> {
  late final TextEditingController _all, _lec, _prac;

  @override
  void initState() {
    super.initState();
    final l = AppScope.read(context).settings.linksFor(widget.subject);
    _all = TextEditingController(text: l.all);
    _lec = TextEditingController(text: l.lec);
    _prac = TextEditingController(text: l.prac);
  }

  @override
  void dispose() {
    _all.dispose();
    _lec.dispose();
    _prac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = S.of(context);
    final links = c.settings.linksFor(widget.subject);
    void save(SubjectLinks Function(SubjectLinks) f) => c.settings.setLinks(widget.subject, f(c.settings.linksFor(widget.subject)));

    InputDecoration deco(String label, String hint) => InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.link),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.splitLabel),
          value: links.split,
          onChanged: (v) => save((l) => l.copyWith(split: v)),
        ),
        const SizedBox(height: 8),
        if (!links.split)
          TextField(
            controller: _all,
            keyboardType: TextInputType.url,
            decoration: deco(s.allLinks, 'https://zoom.us/j/…'),
            onChanged: (v) => save((l) => l.copyWith(all: v)),
          )
        else ...[
          TextField(
            controller: _lec,
            keyboardType: TextInputType.url,
            decoration: deco(s.lectures, 'https://zoom.us/j/…'),
            onChanged: (v) => save((l) => l.copyWith(lec: v)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _prac,
            keyboardType: TextInputType.url,
            decoration: deco(s.pracLabs, 'https://meet.google.com/…'),
            onChanged: (v) => save((l) => l.copyWith(prac: v)),
          ),
        ],
      ],
    );
  }
}
