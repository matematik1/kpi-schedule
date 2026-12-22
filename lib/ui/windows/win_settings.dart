import 'package:fluent_ui/fluent_ui.dart';

import '../../app/app_controller.dart';
import '../../core/kyiv_time.dart';
import '../../core/strings.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../services/notifications.dart';
import '../common.dart';

/// Налаштування (Fluent): картки налаштувань як у Параметрах Windows 11.
class WinSettingsPage extends StatelessWidget {
  const WinSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final st = c.settings;
    final s = S.of(context);
    final theme = FluentTheme.of(context);
    final sec = theme.resources.textFillColorSecondary;
    final diff = KyivTime.deviceMinusKyivMinutes();
    final updated = c.updatedAt == null ? '' : ' ${s.updatedAt(KyivTime.hhmm(c.updatedAt!.toLocal()))}.';

    Widget header(String t) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 6),
          child: Text(t, style: theme.typography.bodyStrong),
        );

    return ScaffoldPage.scrollable(
      header: PageHeader(title: Text(s.settings)),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---------- Група ----------
              header(s.group),
              _SettingCard(
                icon: FluentIcons.people,
                title: '${st.groupName}, ${st.groupFaculty}',
                subtitle: '${s.savedOffline}$updated',
                trailing: Button(onPressed: () => _pickGroup(context), child: Text(s.changeGroup)),
              ),

              // ---------- Нагадування ----------
              header(s.reminders),
              _SettingCard(
                icon: FluentIcons.ringer,
                title: s.beforeTitle,
                subtitle: s.beforeDesc,
                trailing: _Toggle(value: st.beforeOn, onChanged: (v) => st.beforeOn = v),
              ),
              if (st.beforeOn)
                _SettingCard(
                  indent: true,
                  title: s.howMany,
                  subtitle: s.howManyDesc,
                  trailing: ComboBox<int>(
                    value: st.remindMinutes,
                    items: [for (final m in const [5, 10, 15, 30]) ComboBoxItem(value: m, child: Text(s.minutes(m)))],
                    onChanged: (v) => st.remindMinutes = v ?? st.remindMinutes,
                  ),
                ),
              _SettingCard(
                icon: FluentIcons.play,
                title: s.startTitle,
                subtitle: s.startDesc,
                trailing: _Toggle(value: st.startOn, onChanged: (v) => st.startOn = v),
              ),
              _SettingCard(
                icon: FluentIcons.ringer_off,
                title: s.pauseTitle,
                subtitle: s.pauseDesc,
                trailing: _Toggle(value: st.pauseOnBreaks, onChanged: (v) => st.pauseOnBreaks = v),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      HyperlinkButton(onPressed: () => NotificationService.showTest(c), child: Text(s.testNotification)),
                      Tooltip(
                        message: s.testScheduledHint,
                        child: HyperlinkButton(onPressed: () => NotificationService.scheduleTest(c), child: Text(s.testScheduled)),
                      ),
                    ],
                  ),
                ),
              ),

              // ---------- Запуск ----------
              header(s.startupSection),
              _SettingCard(
                icon: FluentIcons.power_button,
                title: s.startupTitle,
                subtitle: s.startupDesc,
                trailing: _Toggle(value: c.launchAtStartup, onChanged: c.setLaunchAtStartup),
              ),

              // ---------- Час ----------
              header(s.timeSection),
              _SettingCard(
                icon: FluentIcons.globe,
                title: s.tzTitle,
                subtitle: s.tzDesc,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: theme.resources.subtleFillColorSecondary, borderRadius: BorderRadius.circular(4)),
                  child: Text('${s.tr('Київ', 'Kyiv')}, ${KyivTime.kyivUtcLabel()}', style: theme.typography.bodyStrong),
                ),
              ),
              _SettingCard(
                icon: FluentIcons.clock,
                title: s.localTitle,
                subtitle: s.localDesc(KyivTime.deviceUtcLabel(), diff),
                trailing: _Toggle(value: st.showLocal, onChanged: (v) => st.showLocal = v),
              ),
              _SettingCard(
                icon: FluentIcons.calendar,
                title: s.currentWeekTitle,
                subtitle: s.currentWeekDesc,
                trailing: ComboBox<int>(
                  value: c.currentWeek,
                  items: [for (final w in const [1, 2]) ComboBoxItem(value: w, child: Text(s.weekN(w)))],
                  onChanged: (v) {
                    if (v != null) c.setCurrentWeek(v);
                  },
                ),
              ),

              // ---------- Посилання ----------
              header(s.linksTitle),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(s.linksDesc, style: theme.typography.caption?.copyWith(color: sec)),
              ),
              if (c.subjects.isEmpty)
                _SettingCard(icon: FluentIcons.link, title: s.noSubjects)
              else
                for (final e in c.subjects.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Expander(
                      key: PageStorageKey('links-${e.key}'),
                      leading: const Icon(FluentIcons.link),
                      header: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.key),
                            Text(_types(s, e.value), style: theme.typography.caption?.copyWith(color: sec)),
                          ],
                        ),
                      ),
                      trailing: Text(
                        s.subjectStatus(st.linksFor(e.key)),
                        style: theme.typography.caption?.copyWith(
                          color: st.linksFor(e.key).isEmpty ? sec : theme.accentColor.defaultBrushFor(theme.brightness),
                        ),
                      ),
                      content: SubjectLinksEditorWin(subject: e.key),
                    ),
                  ),

              // ---------- Вигляд ----------
              header(s.appearance),
              _SettingCard(
                icon: FluentIcons.locale_language,
                title: s.language,
                subtitle: s.languageDesc,
                trailing: ComboBox<String>(
                  value: st.lang,
                  items: const [
                    ComboBoxItem(value: 'uk', child: Text('Українська')),
                    ComboBoxItem(value: 'en', child: Text('English')),
                  ],
                  onChanged: (v) => st.lang = v ?? st.lang,
                ),
              ),
              _SettingCard(
                icon: FluentIcons.color,
                title: s.theme,
                trailing: ComboBox<AppThemeMode>(
                  value: st.themeMode,
                  items: [
                    ComboBoxItem(value: AppThemeMode.system, child: Text(s.themeSystem)),
                    ComboBoxItem(value: AppThemeMode.light, child: Text(s.themeLight)),
                    ComboBoxItem(value: AppThemeMode.dark, child: Text(s.themeDark)),
                  ],
                  onChanged: (v) => st.themeMode = v ?? st.themeMode,
                ),
              ),
              _SettingCard(
                icon: FluentIcons.snowflake,
                title: s.festiveTitle,
                subtitle: s.festiveDesc,
                trailing: ComboBox<FestiveMode>(
                  value: st.festiveMode,
                  items: [
                    ComboBoxItem(value: FestiveMode.auto, child: Text(s.festiveAuto)),
                    ComboBoxItem(value: FestiveMode.on, child: Text(s.on)),
                    ComboBoxItem(value: FestiveMode.off, child: Text(s.off)),
                  ],
                  onChanged: (v) => st.festiveMode = v ?? st.festiveMode,
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ],
    );
  }

  static String _types(S s, Set<LessonType> t) {
    final list = LessonType.values.where(t.contains).map(s.typePlural).join(', ');
    return list.isEmpty ? '' : list[0].toUpperCase() + list.substring(1);
  }

  Future<void> _pickGroup(BuildContext context) => showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => const _GroupDialog(),
      );
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({this.icon, required this.title, this.subtitle, this.trailing, this.indent = false});

  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool indent;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Card(
        padding: EdgeInsets.fromLTRB(indent ? 52 : 16, 12, 16, 12),
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 16)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title),
                    if (subtitle != null)
                      Text(subtitle!, style: theme.typography.caption?.copyWith(color: theme.resources.textFillColorSecondary)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 16), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(value ? s.on : s.off),
      const SizedBox(width: 12),
      ToggleSwitch(checked: value, onChanged: onChanged),
    ]);
  }
}

/// Діалог з полями посилань одного предмета (з кнопки «Додати посилання» в картці пари).
Future<void> showLinksDialogWin(BuildContext context, String subject) {
  final s = S.of(context);
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => ContentDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(subject),
      content: SubjectLinksEditorWin(subject: subject),
      actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s.linkSaved))],
    ),
  );
}

/// Поля посилань одного предмета; зберігаються одразу під час введення.
class SubjectLinksEditorWin extends StatefulWidget {
  const SubjectLinksEditorWin({super.key, required this.subject});

  final String subject;

  @override
  State<SubjectLinksEditorWin> createState() => _SubjectLinksEditorWinState();
}

class _SubjectLinksEditorWinState extends State<SubjectLinksEditorWin> {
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

    return Padding(
      padding: const EdgeInsets.only(left: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text(s.splitLabel)),
            ToggleSwitch(checked: links.split, onChanged: (v) => save((l) => l.copyWith(split: v))),
          ]),
          const SizedBox(height: 14),
          if (!links.split)
            InfoLabel(
              label: s.allLinks,
              child: TextBox(controller: _all, placeholder: 'https://zoom.us/j/…', onChanged: (v) => save((l) => l.copyWith(all: v))),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: InfoLabel(
                    label: s.lectures,
                    child: TextBox(controller: _lec, placeholder: 'https://zoom.us/j/…', onChanged: (v) => save((l) => l.copyWith(lec: v))),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InfoLabel(
                    label: s.pracLabs,
                    child: TextBox(controller: _prac, placeholder: 'https://meet.google.com/…', onChanged: (v) => save((l) => l.copyWith(prac: v))),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GroupDialog extends StatefulWidget {
  const _GroupDialog();

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  late final Future<List<Group>> _future = AppScope.read(context).groups();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = AppScope.read(context);
    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
      title: Text(s.changeGroup),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextBox(
            autofocus: true,
            placeholder: s.searchGroup,
            prefix: const Padding(padding: EdgeInsets.only(left: 8), child: Icon(FluentIcons.search, size: 14)),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 380,
            child: FutureBuilder<List<Group>>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(s.groupsLoadFailed));
                if (!snap.hasData) return const Center(child: ProgressRing());
                final list = filterGroups(snap.data!, _query);
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final g = list[i];
                    return ListTile(
                      trailing: g.id == c.settings.groupId ? const Icon(FluentIcons.check_mark) : null,
                      title: Text(g.name),
                      subtitle: Text(g.faculty),
                      onPressed: () {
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
      actions: [Button(onPressed: () => Navigator.of(context).pop(), child: Text(s.cancel))],
    );
  }
}
