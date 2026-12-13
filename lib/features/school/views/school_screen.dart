import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/school/hub/school_activities.dart';
import 'package:prism_plurality/features/school/hub/school_assignments.dart';
import 'package:prism_plurality/features/school/hub/school_classes.dart';
import 'package:prism_plurality/features/school/hub/school_customize.dart';
import 'package:prism_plurality/features/school/hub/school_items.dart';
import 'package:prism_plurality/features/school/hub/school_life.dart';
import 'package:prism_plurality/features/school/hub/school_links.dart';
import 'package:prism_plurality/features/school/hub/school_model.dart';
import 'package:prism_plurality/features/school/hub/school_progress.dart';
import 'package:prism_plurality/features/school/hub/school_study.dart';
import 'package:prism_plurality/features/school/hub/school_widgets.dart';
import 'package:prism_plurality/features/school/views/school_editors.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

enum SchoolTab { overview, classes, assignments, study, progress, activities, more }

Color classColor(TrackerRecord? c) => recordColor(c);

class SchoolScreen extends ConsumerStatefulWidget {
  const SchoolScreen({super.key, this.showBackButton = false});
  final bool showBackButton;

  @override
  ConsumerState<SchoolScreen> createState() => _SchoolScreenState();
}

class _SchoolScreenState extends ConsumerState<SchoolScreen> {
  SchoolTab _tab = SchoolTab.overview;

  Future<void> _addMenu() async {
    final s = ref.read(schoolSettingsProvider);
    final items = <(IconData, String, VoidCallback)>[
      (PhosphorIcons.clipboardText(), tr(context, 'Assignment or deadline', 'Tarea o entrega'), () => showAssignmentEditor(context)),
      if (s.moduleOn('academics')) (PhosphorIcons.bookOpen(), tr(context, 'Class', 'Clase'), () => showClassEditor(context)),
      (PhosphorIcons.medal(), tr(context, 'Activity', 'Actividad'), () => showAddActivity(context, ref)),
      (PhosphorIcons.megaphone(), tr(context, 'School event or reminder', 'Evento o aviso escolar'), () => showLogEditor(context)),
      (AppIcons.timer, tr(context, 'Study session', 'Sesión de estudio'), () => startStudySession(context, ref)),
      (PhosphorIcons.notebook(), tr(context, 'Reflection', 'Reflexión'), () => showReflectionEditor(context)),
    ];
    VoidCallback? run;
    await PrismSheet.show(
      context: context,
      title: tr(context, 'Add', 'Añadir'),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, go) in items)
              PrismListRow(
                leading: Icon(icon),
                title: Text(label),
                onTap: () {
                  run = go;
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
    run?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(schoolSettingsProvider);
    final academics = s.moduleOn('academics');
    final extras = schoolModules.any((m) => m.id != 'academics' && s.moduleOn(m.id));
    final tabs = <SchoolTabDef<SchoolTab>>[
      SchoolTabDef(SchoolTab.overview, PhosphorIcons.house(), tr(context, 'Overview', 'Resumen')),
      if (academics) SchoolTabDef(SchoolTab.classes, PhosphorIcons.bookOpen(), s.term(context, 'classes')),
      SchoolTabDef(SchoolTab.assignments, PhosphorIcons.clipboardText(), s.term(context, 'assignments')),
      SchoolTabDef(SchoolTab.study, PhosphorIcons.brain(), tr(context, 'Study', 'Estudio')),
      if (academics) SchoolTabDef(SchoolTab.progress, PhosphorIcons.chartLineUp(), tr(context, 'Progress', 'Progreso')),
      if (extras || ref.watch(schoolDataProvider).activities.isNotEmpty) SchoolTabDef(SchoolTab.activities, PhosphorIcons.medal(), s.term(context, 'activities')),
      SchoolTabDef(SchoolTab.more, PhosphorIcons.dotsThreeCircle(), tr(context, 'More', 'Más')),
    ];
    final tab = tabs.any((t) => t.value == _tab) ? _tab : SchoolTab.overview;
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'School Life', 'Vida escolar'),
        subtitle: tr(context, 'Your academic hub', 'Tu centro académico'),
        showBackButton: widget.showBackButton,
        actions: [
          if (ref.watch(featureEnabledProvider('calendar')))
            PrismTopBarAction(icon: AppIcons.navCalendar, tooltip: tr(context, 'Calendar', 'Calendario'), onPressed: () => context.push(AppRoutePaths.calendar)),
          PrismTopBarAction(icon: AppIcons.add, tooltip: tr(context, 'Add', 'Añadir'), onPressed: _addMenu),
          PrismTopBarAction(icon: PhosphorIcons.slidersHorizontal(), tooltip: tr(context, 'Customize School Life', 'Personalizar vida escolar'), onPressed: () => showSchoolCustomize(context)),
          const FeatureDataAction(featureId: 'school'),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _tab,
        child: ClampedBody(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SchoolTabBar<SchoolTab>(tabs: tabs, selected: tab, onChanged: (t) => setState(() => _tab = t)),
            ),
            Expanded(
              child: SectionSwitcher(
 id: tab,
 child: switch (tab) {
                SchoolTab.overview => _Overview(onTab: (t) => setState(() => _tab = t)),
                SchoolTab.classes => const ClassesTab(),
                SchoolTab.assignments => const AssignmentsView(),
                SchoolTab.study => const StudyTab(),
                SchoolTab.progress => const ProgressTab(),
                SchoolTab.activities => const ActivitiesTab(),
                SchoolTab.more => LifeTab(
                  header: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PrismButton(label: tr(context, 'Customize School Life', 'Personalizar'), icon: PhosphorIcons.slidersHorizontal(), onPressed: () => showSchoolCustomize(context)),
                        PrismButton(
                          label: tr(context, 'School profile', 'Perfil escolar'),
                          icon: PhosphorIcons.buildings(),
                          onPressed: () => showSchoolProfileEditor(context, editing: ref.read(activeSchoolProfileProvider)),
                        ),
                      ],
                    ),
                  ),
                ),
              },
),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

// ───────────────────────────── Overview ─────────────────────────────

class _Overview extends ConsumerStatefulWidget {
  const _Overview({required this.onTab});
  final ValueChanged<SchoolTab> onTab;
  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  DateTime _day = dayOnly(DateTime.now());
  int _deadlineTab = 0;

  Future<void> _logAttendance() async {
    final d = ref.read(schoolDataProvider);
    final today = classesOn(d, DateTime.now()).map((x) => x.$1).toList();
    final options = today.isEmpty ? d.classes.where((c) => !c.flag('finished')).toList() : today;
    if (options.isEmpty) {
      PrismToast.show(context, message: tr(context, 'Add a class first.', 'Añade una clase primero.'));
      return;
    }
    final picked = await pickMany(context, title: tr(context, 'Which class?', '¿Qué clase?'), options: [for (final c in options) (c.id, c.title)], selected: const [], single: true);
    final c = options.where((x) => x.id == picked?.firstOrNull).firstOrNull;
    if (c == null || !mounted) return;
    final st = await pickMany(
      context,
      title: c.title,
      options: [for (final (k, e, en, es) in attendanceStatuses) (k, '$e ${tr(context, en, es)}')],
      selected: const ['present'],
      single: true,
    );
    final k = st?.firstOrNull;
    if (k == null) return;
    await ref.read(schoolActionsProvider).logAttendance(c, k);
    if (mounted) PrismToast.success(context, message: tr(context, 'Attendance saved', 'Asistencia guardada'));
  }

  Future<void> _recordPractice() async {
    final d = ref.read(schoolDataProvider);
    final acts = d.activities.where((a) => !a.flag('archived')).toList();
    if (acts.isEmpty) {
      await showAddActivity(context, ref);
      return;
    }
    final picked = acts.length == 1
        ? [acts.first.id]
        : await pickMany(context, title: tr(context, 'Which activity?', '¿Qué actividad?'), options: [for (final a in acts) (a.id, '${activityEmoji(a)} ${a.title}')], selected: const [], single: true);
    final a = acts.where((x) => x.id == picked?.firstOrNull).firstOrNull;
    if (a != null && mounted) await showLogEditor(context, activity: a);
  }

  void _openEntry(AgendaEntry e) {
    final r = e.record;
    if (r == null) return;
    switch (e.kind) {
      case AgendaKind.classMeeting:
        openClass(context, r.id);
      case AgendaKind.activity:
        openActivity(context, r.id);
      case AgendaKind.assignment:
        showAssignmentEditor(context, editing: r);
      case AgendaKind.log || AgendaKind.event:
        showLogEditor(context, editing: r);
      case AgendaKind.lunch:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(schoolDataProvider);
    final s = ref.watch(schoolSettingsProvider);
    final me = currentFronterId(ref);
    final prefs = s.followFronter ? s.prefsFor(me) : null;
    final density = prefs?.density ?? s.density;
    final hidden = {...s.hidden, ...?prefs?.hiddenSections};
    final compact = density == SchoolDensity.compact;
    final detailed = density == SchoolDensity.detailed;
    final now = DateTime.now();

    Widget? sectionFor(String id) => switch (id) {
      'profile' => _profile(context, d, s, now),
      'week' => _week(context, d, s),
      'actions' => _actions(context, s, compact),
      'agenda' => _agenda(context, d, s, compact),
      'info' => s.moduleOn('academics') ? _info(context, d, s) : null,
      'deadlines' => _deadlines(context, d, s, compact ? 3 : (detailed ? 10 : 5)),
      'study' => _study(context, d),
      'activities' => _activities(context, d, s, compact),
      'reminders' => _reminders(context, d, now),
      'goals' => _goals(context),
      'progress' => s.moduleOn('academics') ? _progress(context, d, s) : null,
      'fronting' => s.associateFronting ? _fronting(context, d, now) : null,
      _ => null,
    };

    final widgets = <Widget>[];
    for (final id in s.sections) {
      if (hidden.contains(id)) continue;
      final w = sectionFor(id);
      if (w == null) continue;
      if (s.collapsed.contains(id)) {
        widgets.add(
          PrismExpandableSection(
            title: Text(schoolSectionLabel(context, id)),
            margin: const EdgeInsets.only(bottom: 12),
            children: [w],
          ),
        );
      } else {
        widgets.add(w);
      }
    }

    // Pair Today's schedule with Quick info on wide screens, as in the
    // mockup; they stack on phones.
    final ai = s.sections.indexOf('agenda'), ii = s.sections.indexOf('info');
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, NavBarInset.of(context) + 24),
      children: [
        if ((ii - ai).abs() == 1 && !hidden.contains('agenda') && !hidden.contains('info') && !s.collapsed.contains('agenda') && !s.collapsed.contains('info') && s.moduleOn('academics'))
          ..._paired(widgets, sectionFor('agenda')!, sectionFor('info')!)
        else
          ...widgets,
        if (widgets.isEmpty)
          SchoolEmpty(tr(context, 'Every section is hidden. Turn some back on in Customize.', 'Todas las secciones están ocultas. Actívalas en Personalizar.'), action: tr(context, 'Customize', 'Personalizar'), onAction: () => showSchoolCustomize(context)),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Center(
            child: PrismButton(
              label: tr(context, 'Customize this page', 'Personalizar esta página'),
              icon: PhosphorIcons.slidersHorizontal(),
              tone: PrismButtonTone.subtle,
              density: PrismControlDensity.compact,
              onPressed: () => showSchoolCustomize(context),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _paired(List<Widget> widgets, Widget agenda, Widget info) {
    // Replace the agenda/info widgets with one SchoolPair at the first spot.
    final out = <Widget>[];
    var placed = false;
    for (final w in widgets) {
      final isA = w.key == const ValueKey('agenda');
      final isI = w.key == const ValueKey('info');
      if (isA || isI) {
        if (!placed) {
          out.add(SchoolPair(left: agenda, right: info));
          placed = true;
        }
        continue;
      }
      out.add(w);
    }
    return out;
  }

  // ── Profile banner ──
  Widget _profile(BuildContext context, SchoolData d, SchoolSettings s, DateTime now) {
    final theme = Theme.of(context);
    final p = d.profile;
    if (p == null) {
      return SchoolPanel(
        key: const ValueKey('profile'),
        child: Row(
          children: [
            SchoolGlyph(icon: AppIcons.navSchool, color: theme.colorScheme.primary, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(context, 'Set up your school', 'Configura tu centro'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(tr(context, 'Name, banner, year, grade, schedule type and mascot.', 'Nombre, banner, curso, nivel, horario y mascota.'), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            PrismButton(label: tr(context, 'Set up', 'Configurar'), tone: PrismButtonTone.filled, density: PrismControlDensity.compact, onPressed: () => showSchoolProfileEditor(context)),
          ],
        ),
      );
    }
    final color = Color(p.color);
    final fronter = currentFronterId(ref);
    final name = fronter == null ? null : memberNameFor(ref, fronter);
    final hello = switch (now.hour) {
      < 12 => tr(context, 'Good morning', 'Buenos días'),
      < 18 => tr(context, 'Good afternoon', 'Buenas tardes'),
      _ => tr(context, 'Good evening', 'Buenas noches'),
    };
    final start = p.termStart;
    final week = start == null || now.isBefore(start) ? null : now.difference(start).inDays ~/ 7 + 1;
    final ab = p.scheduleType == ScheduleType.ab ? abLetter(d, now) : null;
    return Padding(
      key: const ValueKey('profile'),
      padding: const EdgeInsets.only(bottom: 12),
      child: PrismSurface(
        padding: EdgeInsets.zero,
        onTap: () => showSchoolProfileEditor(context, editing: p),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PrismTokens.radiusMedium),
          child: Stack(
            children: [
              Positioned.fill(
                child: p.banner != null
                    ? PrismMediaView(id: p.banner!)
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.10)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        ),
                      ),
              ),
              if (p.banner != null)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.black.withValues(alpha: 0.55), Colors.black.withValues(alpha: 0.15)], begin: Alignment.bottomLeft, end: Alignment.topRight),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: p.banner != null ? Colors.white : null),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name == null ? '$hello!' : '$hello, $name!', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: p.banner != null ? Colors.white : null)),
                            const SizedBox(height: 2),
                            Text(p.name, style: theme.textTheme.titleSmall?.copyWith(color: p.banner != null ? Colors.white : null)),
                            const SizedBox(height: 6),
                            Text(
                              [
                                DateFormat.MMMMEEEEd(Localizations.localeOf(context).toString()).format(now),
                                if (week != null) tr(context, 'Week $week', 'Semana $week'),
                                ?p.semester,
                                ?p.grade,
                                ?p.year,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(color: p.banner != null ? Colors.white70 : null),
                            ),
                            if (ab != null || isHoliday(d, now)) ...[
                              const SizedBox(height: 8),
                              SchoolPill(isHoliday(d, now) ? tr(context, 'Day off', 'Día libre') : tr(context, '$ab day', 'Día $ab'), color: p.banner != null ? Colors.white : color),
                            ],
                          ],
                        ),
                      ),
                      if (p.mascot != null || p.mascotImage != null)
                        SchoolGlyph(image: p.mascotImage, emoji: p.mascot?.characters.firstOrNull, color: color, size: 64),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Week strip ──
  Widget _week(BuildContext context, SchoolData d, SchoolSettings s) {
    final theme = Theme.of(context);
    final today = dayOnly(DateTime.now());
    final monday = _day.subtract(Duration(days: _day.weekday - 1));
    final loc = MaterialLocalizations.of(context);
    return SchoolPanel(
      key: const ValueKey('week'),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(tooltip: tr(context, 'Previous week', 'Semana anterior'), icon: Icon(PhosphorIcons.caretLeft(), size: 18), onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 7)))),
              Expanded(child: Text(DateFormat.yMMMM(Localizations.localeOf(context).toString()).format(monday), textAlign: TextAlign.center, style: theme.textTheme.labelLarge)),
              if (_day != today) PrismButton(label: tr(context, 'Today', 'Hoy'), tone: PrismButtonTone.subtle, density: PrismControlDensity.compact, onPressed: () => setState(() => _day = today)),
              IconButton(tooltip: tr(context, 'Next week', 'Semana siguiente'), icon: Icon(AppIcons.chevronRight, size: 18), onPressed: () => setState(() => _day = _day.add(const Duration(days: 7)))),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                () {
                  final day = monday.add(Duration(days: i));
                  final (classes, due, events) = dayCounts(d, s, day);
                  final sel = day == _day;
                  final isToday = day == today;
                  final off = !isSchoolDay(d, day);
                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _day = day),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: sel ? theme.colorScheme.primary.withValues(alpha: 0.16) : null,
                          borderRadius: BorderRadius.circular(14),
                          border: isToday ? Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.6)) : null,
                        ),
                        child: Column(
                          children: [
                            Text(loc.narrowWeekdays[day.weekday % 7], style: theme.textTheme.labelSmall?.copyWith(color: off ? theme.disabledColor : null)),
                            Text('${day.day}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: sel ? FontWeight.w800 : FontWeight.w500, color: off ? theme.disabledColor : null)),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (classes > 0) _dot(theme.colorScheme.primary),
                                if (due > 0) _dot(theme.colorScheme.error),
                                if (events > 0) _dot(theme.colorScheme.tertiary),
                                if (classes + due + events == 0) const SizedBox(height: 6),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            children: [
              _legend(context, theme.colorScheme.primary, s.term(context, 'classes')),
              _legend(context, theme.colorScheme.error, tr(context, 'Due', 'Entregas')),
              _legend(context, theme.colorScheme.tertiary, tr(context, 'Practices & events', 'Entrenos y eventos')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: c, shape: BoxShape.circle));

  Widget _legend(BuildContext context, Color c, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [_dot(c), const SizedBox(width: 4), Text(label, style: Theme.of(context).textTheme.labelSmall)],
  );

  // ── Quick actions ──
  Widget _actions(BuildContext context, SchoolSettings s, bool compact) {
    final acts = <(IconData, String, VoidCallback)>[
      (AppIcons.timer, tr(context, 'Start studying', 'Empezar a estudiar'), () => startStudySession(context, ref)),
      if (s.moduleOn('academics')) (PhosphorIcons.userCheck(), tr(context, 'Log attendance', 'Registrar asistencia'), _logAttendance),
      (PhosphorIcons.notePencil(), tr(context, 'Add homework', 'Añadir deberes'), () => showAssignmentEditor(context, type: 'homework')),
      if (s.moduleOn('academics')) (PhosphorIcons.calendarBlank(), tr(context, 'Class schedule', 'Horario'), () => widget.onTab(SchoolTab.classes)),
      (PhosphorIcons.medal(), tr(context, 'Record practice', 'Registrar entreno'), _recordPractice),
      (PhosphorIcons.target(), tr(context, 'Add a goal', 'Añadir meta'), () => showItemEditor(context, type: 'goal', title: tr(context, 'Goal', 'Meta'), withProgress: true, withDate: true)),
    ];
    return Padding(
      key: const ValueKey('actions'),
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (icon, label, go) in acts)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SchoolActionTile(icon: icon, label: label, onTap: go, width: compact ? 88 : 104),
              ),
          ],
        ),
      ),
    );
  }

  // ── Agenda ──
  Widget _agenda(BuildContext context, SchoolData d, SchoolSettings s, bool compact) {
    final theme = Theme.of(context);
    final entries = agendaFor(d, s, _day);
    final today = dayOnly(DateTime.now());
    final now = DateTime.now();
    final sleepOn = ref.watch(featureEnabledProvider('sleep'));
    final lastNight = sleepOn && _day == today
        ? (ref.watch(sleepNightsProvider).value ?? const []).where((n) => n.end != null && dayOnly(n.end!) == today).firstOrNull
        : null;
    final title = _day == today
        ? tr(context, 'Today’s schedule', 'Horario de hoy')
        : DateFormat.MMMEd(Localizations.localeOf(context).toString()).format(_day);
    return SchoolPanel(
      key: const ValueKey('agenda'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(title, icon: PhosphorIcons.clock(), action: tr(context, 'Week', 'Semana'), onAction: () => widget.onTab(s.moduleOn('academics') ? SchoolTab.classes : SchoolTab.assignments)),
          if (lastNight != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr(context, '😴 Slept ${lastNight.asleep.inHours} h ${lastNight.asleep.inMinutes % 60} min last night', '😴 Dormiste ${lastNight.asleep.inHours} h ${lastNight.asleep.inMinutes % 60} min anoche'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (entries.isEmpty)
            SchoolEmpty(
              isSchoolDay(d, _day) ? tr(context, 'Nothing scheduled.', 'Nada programado.') : tr(context, 'No school this day.', 'Este día no hay clase.'),
              action: d.classes.isEmpty && s.moduleOn('academics') ? tr(context, 'Add a class', 'Añadir clase') : null,
              onAction: d.classes.isEmpty && s.moduleOn('academics') ? () => showClassEditor(context) : null,
            ),
          for (final (i, e) in entries.take(compact ? 5 : 30).indexed)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: e.record == null ? null : () => _openEntry(e),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 58,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(e.kind == AgendaKind.assignment ? tr(context, 'Due', 'Entrega') : fmtTime(context, e.start), style: theme.textTheme.labelMedium),
                      ),
                    ),
                    Column(
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: e.color == null ? theme.colorScheme.primary : Color(e.color!),
                            shape: BoxShape.circle,
                            border: _day == today && !e.start.isAfter(now) && (e.end ?? e.start).isAfter(now) ? Border.all(width: 2, color: theme.colorScheme.onSurface) : null,
                          ),
                        ),
                        if (i < entries.length - 1) Expanded(child: Container(width: 2, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6))),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${e.emoji ?? ''} ${e.title}'.trim(), style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                            Text(
                              [
                                if (e.end != null && e.kind != AgendaKind.assignment) '${fmtTime(context, e.start)}–${fmtTime(context, e.end!)}',
                                if (e.kind == AgendaKind.assignment && e.record != null) typeLabel(context, e.record!.str('type')),
                                ?e.subtitle,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Quick info ──
  Widget _info(BuildContext context, SchoolData d, SchoolSettings s) {
    final theme = Theme.of(context);
    final (uw, w) = gpaPair(d, s);
    final allGrades = ref.watch(trackerKindProvider(TrackerKind.schoolGrade)).value ?? const <TrackerRecord>[];
    final (earned, inProgress) = creditTotals(d, allGrades: allGrades);
    final att = attendanceStats(d.attendance);
    final p = d.profile;
    final rows = <(IconData, String, String)>[
      if (uw != null) (PhosphorIcons.graduationCap(), tr(context, 'GPA', 'Promedio'), w != null && (w - uw).abs() > 0.004 ? '${uw.toStringAsFixed(2)} · ${tr(context, 'weighted', 'pond.')} ${w.toStringAsFixed(2)}' : uw.toStringAsFixed(2)),
      if (earned + inProgress > 0)
        (PhosphorIcons.stack(), tr(context, 'Credits', 'Créditos'), s.creditsRequired == null ? '${fmtNumber(earned)} + ${fmtNumber(inProgress)}' : '${fmtNumber(earned)} / ${fmtNumber(s.creditsRequired!)}'),
      if (att.rate != null) (PhosphorIcons.userCheck(), tr(context, 'Attendance', 'Asistencia'), '${(att.rate! * 100).round()}%${att.tardy > 0 ? ' · ${tr(context, '${att.tardy} tardy', '${att.tardy} tarde')}' : ''}'),
      if (p?.termEnd != null && p!.termEnd!.isAfter(DateTime.now()))
        (PhosphorIcons.calendarCheck(), tr(context, 'Term ends', 'Fin del periodo'), '${fmtDay(context, p.termEnd!)} · ${tr(context, '${p.termEnd!.difference(dayOnly(DateTime.now())).inDays} days', '${p.termEnd!.difference(dayOnly(DateTime.now())).inDays} días')}'),
      if (s.lunchStart != null) (PhosphorIcons.forkKnife(), tr(context, 'Lunch', 'Almuerzo'), '${minuteLabel(context, s.lunchStart!)}–${minuteLabel(context, s.lunchEnd ?? s.lunchStart! + 30)}'),
      if (d.classes.isNotEmpty) (PhosphorIcons.bookOpen(), s.term(context, 'classes'), '${d.classes.where((c) => !c.flag('finished')).length}'),
    ];
    return SchoolPanel(
      key: const ValueKey('info'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'Quick info', 'Datos rápidos'), icon: PhosphorIcons.info(), action: tr(context, 'Progress', 'Progreso'), onAction: () => widget.onTab(SchoolTab.progress)),
          if (rows.isEmpty) Text(tr(context, 'GPA, credits and attendance show up here as you add grades and log attendance.', 'El promedio, créditos y asistencia aparecen al añadir notas y asistencia.'), style: theme.textTheme.bodySmall),
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                  Text(value, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Deadlines ──
  Widget _deadlines(BuildContext context, SchoolData d, SchoolSettings s, int limit) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final open = openAssignments(d, s);
    final soon = open.where((a) => a.occurredAt == null || a.occurredAt!.isBefore(now.add(const Duration(days: 3)))).toList();
    final upcoming = open.where((a) => a.occurredAt != null && !a.occurredAt!.isBefore(now.add(const Duration(days: 3)))).toList();
    final done = [for (final a in d.assignments) if (assignmentDone(s, a)) a]
      ..sort((a, b) => (b.endedAt ?? b.modifiedAt).compareTo(a.endedAt ?? a.modifiedAt));
    final list = switch (_deadlineTab) {
      0 => soon,
      1 => upcoming,
      _ => done,
    };
    return SchoolPanel(
      key: const ValueKey('deadlines'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(s.term(context, 'assignments'), icon: PhosphorIcons.clipboardText(), action: tr(context, 'View all', 'Ver todo'), onAction: () => widget.onTab(SchoolTab.assignments)),
          PrismSegmentedControl<int>(
            segments: [
              PrismSegment(value: 0, label: tr(context, 'Due soon', 'Pronto'), badgeCount: soon.length),
              PrismSegment(value: 1, label: tr(context, 'Upcoming', 'Próximas')),
              PrismSegment(value: 2, label: tr(context, 'Completed', 'Hechas')),
            ],
            selected: _deadlineTab,
            onChanged: (v) => setState(() => _deadlineTab = v),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            SchoolEmpty(
              switch (_deadlineTab) {
                0 => tr(context, 'Nothing due in the next few days.', 'Nada para los próximos días.'),
                1 => tr(context, 'No later deadlines yet.', 'Aún no hay entregas más adelante.'),
                _ => tr(context, 'Finished work shows up here.', 'Lo terminado aparece aquí.'),
              },
              action: _deadlineTab == 2 ? null : tr(context, 'Add assignment', 'Añadir tarea'),
              onAction: _deadlineTab == 2 ? null : () => showAssignmentEditor(context),
            ),
          for (final a in list.take(limit)) AssignmentTile(a: a, compact: true),
          if (list.length > limit)
            Text(tr(context, '+${list.length - limit} more', '+${list.length - limit} más'), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  // ── Study tools ──
  Widget _study(BuildContext context, SchoolData d) {
    final now = DateTime.now();
    final live = d.study.where((x) => x.flag('live') && x.endedAt == null).toList();
    final due = d.cards.where((c) => cardDue(c, now)).length;
    final tools = <(IconData, String, VoidCallback)>[
      (AppIcons.timer, tr(context, 'Focus timer', 'Temporizador'), () => startStudySession(context, ref)),
      (PhosphorIcons.cards(), due > 0 ? tr(context, 'Flashcards · $due', 'Tarjetas · $due') : tr(context, 'Flashcards', 'Tarjetas'), () => widget.onTab(SchoolTab.study)),
      (PhosphorIcons.notebook(), tr(context, 'Notes', 'Notas'), () => widget.onTab(SchoolTab.study)),
      (PhosphorIcons.folderOpen(), tr(context, 'Resources', 'Recursos'), () => widget.onTab(SchoolTab.study)),
    ];
    return SchoolPanel(
      key: const ValueKey('study'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'Study tools', 'Herramientas de estudio'), icon: PhosphorIcons.brain()),
          for (final x in live) LiveStudyCard(session: x),
          LayoutBuilder(
            builder: (context, box) {
              final cols = box.maxWidth >= 520 ? 4 : 2;
              final w = (box.maxWidth - (cols - 1) * 8) / cols;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final (i, l, go) in tools) SchoolActionTile(icon: i, label: l, onTap: go, width: w)],
              );
            },
          ),
        ],
      ),
    );
  }

  // ── Activities ──
  Widget? _activities(BuildContext context, SchoolData d, SchoolSettings s, bool compact) {
    final visible = [
      for (final a in d.activities)
        if (!a.flag('archived') && s.moduleOn(templateFor(a.str('template')).module)) a,
    ];
    final anyModule = schoolModules.any((m) => m.id != 'academics' && s.moduleOn(m.id));
    if (visible.isEmpty && !anyModule) return null;
    return SchoolPanel(
      key: const ValueKey('activities'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'Extracurricular & sports', 'Extraescolares y deportes'), icon: PhosphorIcons.medal(), action: visible.isEmpty ? null : tr(context, 'View all', 'Ver todo'), onAction: () => widget.onTab(SchoolTab.activities)),
          if (visible.isEmpty)
            SchoolEmpty(tr(context, 'Add a team, band, club or anything else you do.', 'Añade un equipo, banda, club o lo que hagas.'), action: tr(context, 'Add activity', 'Añadir actividad'), onAction: () => showAddActivity(context, ref)),
          for (final a in visible.take(compact ? 2 : 4)) ActivityCard(a: a, compact: compact),
        ],
      ),
    );
  }

  // ── Reminders ──
  Widget _reminders(BuildContext context, SchoolData d, DateTime now) {
    final theme = Theme.of(context);
    final events = [
      for (final l in d.logs)
        if (l.parentId == null && !(l.occurredAt ?? l.createdAt).isBefore(dayOnly(now)) && (l.occurredAt ?? l.createdAt).isBefore(now.add(const Duration(days: 21)))) l,
    ]..sort((a, b) => (a.occurredAt ?? a.createdAt).compareTo(b.occurredAt ?? b.createdAt));
    final holidays = [
      for (final h in d.itemsOf(null, 'holiday'))
        if (h.occurredAt != null && !(h.endedAt ?? h.occurredAt!).isBefore(dayOnly(now)) && h.occurredAt!.isBefore(now.add(const Duration(days: 30)))) h,
    ];
    final permissions = [
      for (final a in openAssignments(d, ref.read(schoolSettingsProvider), types: const {'permission', 'form'}))
        if (a.occurredAt != null && a.occurredAt!.isBefore(now.add(const Duration(days: 14)))) a,
    ];
    return SchoolPanel(
      key: const ValueKey('reminders'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'School reminders', 'Avisos escolares'), icon: PhosphorIcons.megaphone(), action: tr(context, 'Add', 'Añadir'), onAction: () => showLogEditor(context)),
          if (events.isEmpty && holidays.isEmpty && permissions.isEmpty)
            Text(tr(context, 'Events, schedule changes, announcements and forms to return show up here.', 'Aquí aparecen eventos, cambios de horario, anuncios y formularios.'), style: theme.textTheme.bodySmall),
          for (final e in events.take(5)) LogTile(log: e),
          for (final a in permissions) AssignmentTile(a: a, compact: true),
          for (final h in holidays)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '🏖️ ${h.title} · ${fmtDay(context, h.occurredAt!)}${h.endedAt != null && dayOnly(h.endedAt!) != dayOnly(h.occurredAt!) ? ' – ${fmtDay(context, h.endedAt!)}' : ''}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }

  // ── Goals ──
  Widget _goals(BuildContext context) => SchoolPanel(
    key: const ValueKey('goals'),
    child: SchoolItemList(
      type: 'goal',
      title: tr(context, 'Goals & plans', 'Metas y planes'),
      style: ActListStyle.progress,
      withDate: true,
      emptyText: tr(context, 'Set a goal for the term, a skill, or a plan.', 'Fija una meta para el periodo, una habilidad o un plan.'),
    ),
  );

  // ── Academic progress ──
  Widget? _progress(BuildContext context, SchoolData d, SchoolSettings s) {
    final theme = Theme.of(context);
    final graded = [
      for (final c in d.classes)
        if (!c.flag('finished')) (c, classGrade(c, d.assignmentsOf(c.id))),
    ].where((x) => x.$2 != null).toList();
    if (graded.isEmpty) return null;
    return SchoolPanel(
      key: const ValueKey('progress'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'Academic progress', 'Progreso académico'), icon: PhosphorIcons.chartLineUp(), action: tr(context, 'Details', 'Detalles'), onAction: () => widget.onTab(SchoolTab.progress)),
          for (final (c, p) in graded)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(c.title, style: theme.textTheme.bodyMedium)),
                      Text('${s.letter(p!)} · ${p.toStringAsFixed(0)}%', style: theme.textTheme.labelLarge),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SchoolBar(value: (p / 100).clamp(0, 1), color: recordColor(c)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Who was at school ──
  Widget? _fronting(BuildContext context, SchoolData d, DateTime now) {
    final theme = Theme.of(context);
    final sessions = ref.watch(frontingHistoryProvider(600)).value ?? const [];
    final totals = <String, int>{};
    for (final c in d.classes.where((c) => !c.flag('finished'))) {
      frontingDuringClass(c, sessions, now: now, weeks: 1).forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    final weekStart = dayOnly(now).subtract(Duration(days: now.weekday - 1));
    final counts = <String, int>{};
    for (final r in [...d.attendance, ...d.logs, ...d.study, ...d.reflections]) {
      final id = r.memberId;
      if (id == null || (r.occurredAt ?? r.createdAt).isBefore(weekStart)) continue;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    if (totals.isEmpty && counts.isEmpty) return null;
    final ids = {...totals.keys, ...counts.keys}.toList()..sort((a, b) => (totals[b] ?? 0).compareTo(totals[a] ?? 0));
    return SchoolPanel(
      key: const ValueKey('fronting'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SchoolHeader(tr(context, 'Who was at school this week', 'Quién estuvo en clase esta semana'), icon: PhosphorIcons.usersFour()),
          for (final id in ids.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(memberNameFor(ref, id) ?? '?', style: theme.textTheme.bodyMedium)),
                  Text(
                    [
                      if ((totals[id] ?? 0) > 0) tr(context, '${((totals[id] ?? 0) / 60).toStringAsFixed(1)} h in class', '${((totals[id] ?? 0) / 60).toStringAsFixed(1)} h en clase'),
                      if ((counts[id] ?? 0) > 0) tr(context, '${counts[id]} entries', '${counts[id]} registros'),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
