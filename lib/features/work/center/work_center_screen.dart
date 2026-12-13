import 'package:prism_plurality/shared/widgets/tab_scroll_reset.dart';
import 'package:prism_plurality/features/settings/views/feature_data_screen.dart';
import 'package:prism_plurality/features/work/center/work_data.dart';
import 'package:prism_plurality/features/work/center/work_earnings.dart';
import 'package:prism_plurality/features/work/center/work_goals.dart';
import 'package:prism_plurality/features/work/center/work_overview.dart';
import 'package:prism_plurality/features/work/center/work_pages.dart';
import 'package:prism_plurality/features/work/center/work_schedule.dart';
import 'package:prism_plurality/features/work/center/work_settings.dart';
import 'package:prism_plurality/features/work/center/work_sheets.dart';
import 'package:prism_plurality/features/work/center/work_shifts.dart';
import 'package:prism_plurality/features/work/center/work_widgets.dart';
import 'package:prism_plurality/features/work/providers/work_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Every Work page. The first five are the primary tabs.
enum WorkPage {
  overview(Icons.grid_view_rounded, 'Overview', 'Resumen'),
  shifts(Icons.schedule_rounded, 'Shifts', 'Turnos'),
  earnings(Icons.attach_money_rounded, 'Earnings', 'Ganancias'),
  schedule(Icons.calendar_month_outlined, 'Schedule', 'Horario'),
  goals(Icons.flag_outlined, 'Goals', 'Metas'),
  paychecks(Icons.receipt_long_outlined, 'Paychecks', 'Nóminas'),
  timesheets(Icons.table_chart_outlined, 'Timesheets', 'Hojas de horas'),
  jobs(Icons.badge_outlined, 'Jobs', 'Trabajos'),
  availability(Icons.event_available_outlined, 'Availability', 'Disponibilidad'),
  timeoff(Icons.beach_access_outlined, 'Time Off', 'Ausencias'),
  notes(Icons.sticky_note_2_outlined, 'Workplace Notes', 'Notas del trabajo'),
  insights(Icons.insights_outlined, 'Work Insights', 'Patrones de trabajo'),
  settings(Icons.settings_outlined, 'Work Settings', 'Ajustes de trabajo');

  const WorkPage(this.icon, this.en, this.es);
  final IconData icon;
  final String en;
  final String es;

  bool get isTab => index < 5;
  String label(BuildContext context) => tr(context, en, es);
  static WorkPage? named(String n) => WorkPage.values.where((p) => p.name == n).firstOrNull;
}

/// Shift & earnings tracker.
class WorkCenterScreen extends ConsumerStatefulWidget {
  const WorkCenterScreen({super.key, this.showBackButton = false, this.page});
  final bool showBackButton;
  final WorkPage? page;

  @override
  ConsumerState<WorkCenterScreen> createState() => _WorkCenterScreenState();
}

class _WorkCenterScreenState extends ConsumerState<WorkCenterScreen> {
  WorkPage? _page;

  WorkPage _current(WorkSettings s) =>
      _page ?? widget.page ?? WorkPage.named(s.defaultTab) ?? WorkPage.overview;

  void go(WorkPage p) => setState(() => _page = p);
  void open(String name) {
    final p = WorkPage.named(name);
    if (p != null) go(p);
  }

  Future<void> _morePages() async {
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'More', 'Más'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in WorkPage.values.where((p) => !p.isTab))
            PrismListRow(
              leading: Icon(p.icon),
              title: Text(p.label(ctx)),
              showChevron: true,
              onTap: () {
                Navigator.of(ctx).pop();
                go(p);
              },
            ),
          PrismListRow(
            leading: const Icon(Icons.storage_outlined),
            title: Text(tr(ctx, 'Backup & data', 'Copia y datos')),
            showChevron: true,
            onTap: () {
              Navigator.of(ctx).pop();
              openFeatureData(context, 'work');
            },
          ),
        ],
      ),
    );
  }

  Future<void> _addMenu() async {
    await PrismSheet.show<void>(
      context: context,
      title: tr(context, 'Add', 'Añadir'),
      builder: (ctx) {
        void run(VoidCallback f) {
          Navigator.of(ctx).pop();
          f();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrismListRow(
              leading: const Icon(Icons.more_time),
              title: Text(tr(ctx, 'Past shift', 'Turno pasado')),
              onTap: () => run(() => showWorkShiftEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.event_note_outlined),
              title: Text(tr(ctx, 'Scheduled shift', 'Turno programado')),
              onTap: () => run(() => showScheduleEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(tr(ctx, 'Paycheck', 'Nómina')),
              onTap: () => run(() => showPaycheckEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr(ctx, 'Goal', 'Meta')),
              onTap: () => run(() => showWorkGoalEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.beach_access_outlined),
              title: Text(tr(ctx, 'Time off', 'Ausencia')),
              onTap: () => run(() => showTimeOffEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: Text(tr(ctx, 'Workplace note', 'Nota del trabajo')),
              onTap: () => run(() => showWorkNoteEditor(context)),
            ),
            PrismListRow(
              leading: const Icon(Icons.badge_outlined),
              title: Text(tr(ctx, 'Job', 'Trabajo')),
              onTap: () => run(() => showWorkJobEditor(context)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(workSettingsProvider);
    final jobs = ref.watch(jobsProvider);
    final sessions = ref.watch(workSessionsProvider);
    final page = _current(settings);
    final tabs = [
      for (final t in settings.tabOrder)
        if (!settings.hiddenTabs.contains(t) || t == 'overview') WorkPage.named(t)!,
    ];
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Work', 'Trabajo'),
        subtitle: tr(context, 'Shift & Earnings Tracker', 'Turnos y ganancias'),
        centerTitle: false,
        showBackButton: widget.showBackButton,
        backBeforeLeading: true,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: theme.colorScheme.primary.withValues(alpha: 0.22),
            border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.35)),
          ),
          child: Icon(Icons.work_outline_rounded, color: theme.colorScheme.primary),
        ),
        actions: [
          PrismTopBarAction(
            icon: Icons.calendar_month_outlined,
            tooltip: tr(context, 'Schedule', 'Horario'),
            onPressed: () => go(WorkPage.schedule),
          ),
          PrismTopBarAction(
            icon: Icons.bar_chart_rounded,
            tooltip: tr(context, 'Earnings', 'Ganancias'),
            onPressed: () => go(WorkPage.earnings),
          ),
          PrismTopBarAction(icon: Icons.add, tooltip: tr(context, 'Add', 'Añadir'), onPressed: _addMenu),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: TabScrollReset(
        id: _page,
        child: (jobs.hasError || sessions.hasError)
          ? Center(child: Text('${jobs.error ?? sessions.error}'))
          : (!jobs.hasValue || !sessions.hasValue)
          ? const PrismLoadingState()
          : ClampedBody(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(
                      children: [
                        for (final t in tabs) ...[
                          WorkTabPill(
                            icon: t.icon,
                            label: t.label(context),
                            selected: page == t,
                            onTap: () => go(t),
                          ),
                          const SizedBox(width: 8),
                        ],
                        WorkTabPill(
                          icon: page.isTab ? Icons.more_horiz : page.icon,
                          label: page.isTab ? tr(context, 'More', 'Más') : page.label(context),
                          selected: !page.isTab,
                          onTap: _morePages,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionSwitcher(
                    id: page,
                    child: switch (page) {
                      WorkPage.overview => WorkOverview(open: open),
                      WorkPage.shifts => const WorkShiftsPage(),
                      WorkPage.earnings => const WorkEarningsPage(),
                      WorkPage.schedule => const WorkSchedulePage(),
                      WorkPage.goals => const WorkGoalsPage(),
                      WorkPage.paychecks => const WorkPaychecksPage(),
                      WorkPage.timesheets => const WorkTimesheetsPage(),
                      WorkPage.jobs => const WorkJobsList(shrinkWrap: true),
                      WorkPage.availability => const WorkAvailabilityPage(),
                      WorkPage.timeoff => const WorkTimeOffPage(),
                      WorkPage.notes => const WorkNotesPage(),
                      WorkPage.insights => const WorkInsightsPage(),
                      WorkPage.settings => const WorkSettingsPage(),
                    },
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
