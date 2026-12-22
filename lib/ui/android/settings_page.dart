import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../core/kyiv_time.dart';
import '../../core/strings.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../services/notifications.dart';
import '../common.dart';
import 'schedule_pages.dart';

/// Налаштування (Material 3).
class SettingsPageM3 extends StatelessWidget {
  const SettingsPageM3({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final st = c.settings;
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final subjects = c.subjects;
    final diff = KyivTime.deviceMinusKyivMinutes();

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
          child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: scheme.primary)),
        );

    Widget group(List<Widget> children) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        );

    final updated = c.updatedAt == null ? '' : ' ${s.updatedAt(KyivTime.hhmm(c.updatedAt!.toLocal()))}.';

    return CustomScrollView(
      slivers: [
        SliverAppBar.large(title: Text(s.settings)),
        SliverList.list(children: [
          // ---------- Група ----------
          section(s.group),
          group([
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text('${st.groupName}, ${st.groupFaculty}'),
              subtitle: Text('${s.savedOffline}$updated'),
              trailing: OutlinedButton(onPressed: () => _pickGroup(context), child: Text(s.change)),
            ),
          ]),

          // ---------- Нагадування ----------
          section(s.reminders),
          group([
            SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: Text(s.beforeTitle),
              subtitle: Text(s.beforeDesc),
              value: st.beforeOn,
              onChanged: (v) => st.beforeOn = v,
            ),
            if (st.beforeOn)
              Padding(
                padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in const [5, 10, 15, 30])
                        FilterChip(
                          label: Text(s.minutes(m)),
                          selected: st.remindMinutes == m,
                          onSelected: (_) => st.remindMinutes = m,
                        ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            SwitchListTile(
              secondary: const Icon(Icons.play_circle_outline),
              title: Text(s.startTitle),
              subtitle: Text(s.startDesc),
              value: st.startOn,
              onChanged: (v) => st.startOn = v,
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_paused_outlined),
              title: Text(s.pauseTitle),
              subtitle: Text(s.pauseDesc),
              value: st.pauseOnBreaks,
              onChanged: (v) => st.pauseOnBreaks = v,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(onPressed: () => NotificationService.showTest(c), child: Text(s.testNotification)),
                    TextButton(onPressed: () => NotificationService.scheduleTest(c), child: Text(s.testScheduled)),
                  ],
                ),
              ),
            ),
          ]),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Material(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.battery_alert_outlined, color: scheme.onSecondaryContainer),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.reliabilityTitle,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: scheme.onSecondaryContainer)),
                          const SizedBox(height: 4),
                          Text(s.reliabilityDesc, style: TextStyle(fontSize: 13, height: 1.4, color: scheme.onSecondaryContainer)),
                          const SizedBox(height: 8),
                          FilledButton.tonal(
                            onPressed: () => const AndroidIntent(
                              action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
                              data: 'package:ua.kpi.schedule.kpi_schedule',
                            ).launch(),
                            child: Text(s.openAppSettings),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ---------- Час ----------
          section(s.timeSection),
          group([
            ListTile(
              leading: const Icon(Icons.public),
              title: Text(s.tzTitle),
              subtitle: Text(s.tzDesc),
              trailing: Chip(label: Text('${s.tr('Київ', 'Kyiv')}, ${KyivTime.kyivUtcLabel()}'), visualDensity: VisualDensity.compact),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.schedule),
              title: Text(s.localTitle),
              subtitle: Text(s.localDesc(KyivTime.deviceUtcLabel(), diff)),
              value: st.showLocal,
              onChanged: (v) => st.showLocal = v,
            ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: Text(s.currentWeekTitle),
              subtitle: Text(s.currentWeekDesc),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(72, 0, 16, 16),
              child: SegmentedButton<int>(
                segments: [for (final w in const [1, 2]) ButtonSegment(value: w, label: Text(s.weekN(w)))],
                selected: {c.currentWeek},
                onSelectionChanged: (v) => c.setCurrentWeek(v.first),
              ),
            ),
          ]),

          // ---------- Посилання ----------
          section(s.linksTitle),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(s.linksDesc, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
          ),
          if (subjects.isEmpty)
            group([ListTile(title: Text(s.noSubjects))])
          else
            group([
              for (final e in subjects.entries) ...[
                if (e.key != subjects.keys.first) const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  // Редагування — у нижньому аркуші (Material 3), а не полями прямо в списку:
                  // текстові поля всередині ExpansionTile у прокручуваному списку ламали дерево віджетів.
                  minVerticalPadding: 12,
                  title: Text(e.key),
                  subtitle: Text(
                    [_types(s, e.value), s.subjectStatus(st.linksFor(e.key))].join('\n'),
                    style: TextStyle(color: st.linksFor(e.key).isEmpty ? scheme.onSurfaceVariant : scheme.primary),
                  ),
                  isThreeLine: true,
                  trailing: Icon(st.linksFor(e.key).isEmpty ? Icons.add_link : Icons.edit_outlined),
                  onTap: () => openLinksEditorM3(context, e.key),
                ),
              ],
            ]),

          // ---------- Вигляд ----------
          section(s.appearance),
          group([
            ListTile(leading: const Icon(Icons.translate), title: Text(s.language), subtitle: Text(s.languageDesc)),
            Padding(
              padding: const EdgeInsets.fromLTRB(72, 0, 16, 16),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'uk', label: Text('Українська')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {st.lang},
                onSelectionChanged: (v) => st.lang = v.first,
              ),
            ),
            ListTile(leading: const Icon(Icons.dark_mode_outlined), title: Text(s.theme)),
            Padding(
              padding: const EdgeInsets.fromLTRB(72, 0, 16, 16),
              child: SegmentedButton<AppThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: AppThemeMode.system, label: Text(s.themeSystem)),
                  ButtonSegment(value: AppThemeMode.light, label: Text(s.themeLight)),
                  ButtonSegment(value: AppThemeMode.dark, label: Text(s.themeDark)),
                ],
                selected: {st.themeMode},
                onSelectionChanged: (v) => st.themeMode = v.first,
              ),
            ),
            ListTile(leading: const Icon(Icons.ac_unit), title: Text(s.festiveTitle), subtitle: Text(s.festiveDesc)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SegmentedButton<FestiveMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: FestiveMode.auto, label: Text(s.festiveAuto)),
                  ButtonSegment(value: FestiveMode.on, label: Text(s.on)),
                  ButtonSegment(value: FestiveMode.off, label: Text(s.off)),
                ],
                selected: {st.festiveMode},
                onSelectionChanged: (v) => st.festiveMode = v.first,
              ),
            ),
          ]),
          const SizedBox(height: 32),
        ]),
      ],
    );
  }

  static String _types(S s, Set<LessonType> t) {
    final list = LessonType.values.where(t.contains).map(s.typePlural).join(', ');
    return list.isEmpty ? '' : list[0].toUpperCase() + list.substring(1);
  }

  Future<void> _pickGroup(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: _GroupPicker()),
    );
  }
}

class _GroupPicker extends StatefulWidget {
  const _GroupPicker();

  @override
  State<_GroupPicker> createState() => _GroupPickerState();
}

class _GroupPickerState extends State<_GroupPicker> {
  late final Future<List<Group>> _future = AppScope.read(context).groups();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = AppScope.read(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchBar(
              autoFocus: true,
              hintText: s.searchGroup,
              leading: const Icon(Icons.search),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Group>>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(s.groupsLoadFailed));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = filterGroups(snap.data!, _query);
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final g = list[i];
                    final selected = g.id == c.settings.groupId;
                    return ListTile(
                      title: Text(g.name),
                      subtitle: Text(g.faculty),
                      trailing: selected ? const Icon(Icons.check) : null,
                      onTap: () {
                        c.changeGroup(g);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
