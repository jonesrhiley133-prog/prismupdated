// Fronting Statistics: a fronting history explorer built from recorded
// fronting logs. Tabs: Overview, Headmates, Switches, Patterns, Co-fronting,
// Compare, History.
import 'package:prism_plurality/features/presences/presence_stats.dart' show PresenceStatsTab;
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_calendar.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/fronting_stats/fs_insights.dart';
import 'package:prism_plurality/features/fronting_stats/fs_settings.dart';
import 'package:prism_plurality/features/fronting_stats/fs_tabs.dart';
import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart' show JxTabPill;
import 'package:prism_plurality/features/settings/providers/terminology_provider.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

class FrontingStatsScreen extends ConsumerStatefulWidget {
  const FrontingStatsScreen({super.key, this.showBackButton = true, this.initialTab});
  final bool showBackButton;
  final String? initialTab;

  @override
  ConsumerState<FrontingStatsScreen> createState() => _FrontingStatsScreenState();
}

class _FrontingStatsScreenState extends ConsumerState<FrontingStatsScreen> {
  String? _tab;
  NestedScrollViewState? _scroll;

  void _goTab(String t) {
    setState(() => _tab = t);
    final c = _scroll?.outerController;
    if (c != null && c.hasClients) c.jumpTo(0);
    fsSave(ref, {'tab': t});
  }

  Future<void> _pickRange(String key) async {
    if (key != 'custom') {
      await fsSave(ref, {'range': key});
      return;
    }
    final s = ref.read(fsSettingsProvider);
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: s.customFrom != null && s.customTo != null
          ? DateTimeRange(start: s.customFrom!, end: s.customTo!)
          : DateTimeRange(start: now.subtract(const Duration(days: 29)), end: now),
    );
    if (picked == null) return;
    await fsSave(ref, {'range': 'custom', 'customFrom': picked.start.toIso8601String(), 'customTo': picked.end.toIso8601String()});
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(fsSettingsProvider);
    final tab = _tab ?? widget.initialTab ?? s.tab;
    final range = ref.watch(fsRangeProvider);
    final report = ref.watch(fsCurrentReportProvider);
    final t = Theme.of(context);
    final terms = watchTerminology(context, ref);

    final ranges = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (k, en) in fsRanges)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PrismChip(
                label: k == 'all'
                    ? tr(context, 'All', 'Todo')
                    : k == 'custom'
                    ? (s.range == 'custom' && s.customFrom != null
                          ? '${fsDate(context, range.from)} – ${fsDate(context, range.to.subtract(const Duration(days: 1)))}'
                          : tr(context, 'Custom', 'Personalizado'))
                    : en,
                selected: s.range == k,
                onTap: () => _pickRange(k),
              ),
            ),
        ],
      ),
    );
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (k, icon, en, es) in fsTabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: JxTabPill(icon: icon, label: k == 'headmates' ? terms.plural : tr(context, en, es), selected: tab == k, onTap: () => _goTab(k)),
            ),
        ],
      ),
    );
    final filters = _FilterSummary(settings: s);
    final body = report.when(
      loading: () => const Padding(padding: EdgeInsets.all(48), child: PrismLoadingState()),
      error: (e, _) => Padding(padding: const EdgeInsets.all(24), child: Text('$e')),
      data: (r) {
        if (tab == 'compare') return const FsCompareTab();
        if (tab == 'calendar') return const FsCalendarTab();
        if (tab == 'presences') return const PresenceStatsTab();
        if (r.members.isEmpty && r.elapsed == Duration.zero) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            child: Column(
              children: [
                Icon(Icons.query_stats, size: 40, color: t.colorScheme.onSurfaceVariant),
                const SizedBox(height: 12),
                Text(
                  tr(context, 'No fronting recorded in this period.', 'No hay frente registrado en este periodo.'),
                  textAlign: TextAlign.center,
                  style: t.textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    context,
                    'Statistics only use recorded fronting logs. Try a longer range or check the filters.',
                    'Las estadísticas solo usan registros de frente. Prueba un periodo más largo o revisa los filtros.',
                  ),
                  textAlign: TextAlign.center,
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          );
        }
        return switch (tab) {
          'headmates' => FsHeadmatesTab(report: r),
          'switches' => FsSwitchesTab(report: r),
          'patterns' => FsPatternsTab(report: r),
          'cofront' => FsCofrontTab(report: r),
          'history' => FsHistoryTab(report: r),
          _ => FsOverviewTab(report: r, goTab: _goTab),
        };
      },
    );
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Fronting statistics', 'Estadísticas de frente'),
        showBackButton: widget.showBackButton && Navigator.of(context).canPop(),
        actions: [
          PrismTopBarAction(icon: Icons.ios_share, tooltip: tr(context, 'Export and reports', 'Exportar e informes'), onPressed: () => showFsExport(context)),
          PrismTopBarAction(icon: Icons.tune, tooltip: tr(context, 'Statistics settings', 'Ajustes de estadísticas'), onPressed: () => showFsSettings(context)),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: ClampedBody(
        child: Builder(
          builder: (context) {
            _scroll = context.findAncestorStateOfType<NestedScrollViewState>();
            return ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + NavBarInset.of(context)),
              children: [
                // The calendar covers all history, so range and filters
                // don't apply there.
                if (tab != 'calendar') ...[ranges, const SizedBox(height: 8)],
                tabs,
                if (tab != 'calendar' && tab != 'presences') filters else const SizedBox(height: 12),
                SectionSwitcher(id: tab, child: body),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Shows active filters with a one-tap clear.
class _FilterSummary extends ConsumerWidget {
  const _FilterSummary({required this.settings});
  final FsSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = settings;
    final groups = ref.watch(fsGroupsProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final parts = <String>[
      if (s.excluded.isNotEmpty) tr(context, '${s.excluded.length} excluded', '${s.excluded.length} excluidos'),
      if (s.groupFilter != null && groups[s.groupFilter] != null) groups[s.groupFilter]!.name,
      if (s.statusFilter != null) s.statusFilter!.map((x) => fsStatusName(types, x)).join(', '),
      if (!s.includeOngoing) tr(context, 'no ongoing', 'sin sesiones abiertas'),
      if (s.includeArchived) tr(context, 'archived included', 'con archivados'),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.filter_alt_outlined, size: 16, color: t.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(parts.join(' · '), style: t.textTheme.labelMedium, maxLines: 2)),
          PrismButton(
            label: tr(context, 'Clear', 'Quitar'),
            onPressed: () => fsSave(ref, {'excluded': <String>[], 'group': null, 'statuses': <String>[], 'ongoing': true, 'archived': false}),
            density: PrismControlDensity.compact,
          ),
        ],
      ),
    );
  }
}

// ── Overview ────────────────────────────────────────────────────────────────

class FsOverviewTab extends ConsumerWidget {
  const FsOverviewTab({super.key, required this.report, required this.goTab});
  final FsReport report;
  final ValueChanged<String> goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final prev = ref.watch(fsPreviousReportProvider);
    final members = ref.watch(fsMembersProvider);
    final r = report;
    final children = <Widget>[];
    for (final k in s.overviewOrder) {
      if (s.hiddenSections.contains(k)) continue;
      final w = switch (k) {
        'stats' => _StatsSection(r: r, prev: prev, s: s, members: members),
        'coverage' => _CoverageSection(r: r, s: s),
        'ranking' => _RankingSection(r: r, s: s, members: members, onTap: () => goTab('headmates')),
        'insights' => _InsightsSection(r: r, prev: prev, s: s, members: members),
        'heatmap' => FsSection(
          title: tr(context, 'Switching activity', 'Actividad de cambios'),
          caption: tr(context, 'When front changes were recorded · tap a cell for its logs', 'Cuándo se registraron cambios · toca una celda'),
          exportName: 'switching-activity',
          trailing: PrismButton(label: tr(context, 'More', 'Más'), onPressed: () => goTab('patterns'), density: PrismControlDensity.compact),
          child: FsHeatmap(
            values: r.heatSwitches,
            color: Theme.of(context).colorScheme.primary,
            format: (v) => tr(context, '${v.round()} switches', '${v.round()} cambios'),
            onCell: (c) => fsShowRuns(
              context,
              title: '${fsWeekdayName(context, c ~/ 24 + 1)} ${(c % 24).toString().padLeft(2, '0')}:00',
              runs: r.runsInCell(c),
              switches: r.switchesInCell(c),
              members: members,
              unit: s.unit,
            ),
          ),
        ),
        'context' => _ContextSection(r: r, s: s, members: members),
        _ => const SizedBox.shrink(),
      };
      children.add(w);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.r, required this.prev, required this.s, required this.members});
  final FsReport r;
  final FsReport? prev;
  final FsSettings s;
  final Map<String, Member> members;

  @override
  Widget build(BuildContext context) {
    final u = s.unit == 'percent' ? 'auto' : s.unit;
    String d(num secs) => fsDur(Duration(seconds: secs.round()), u);
    Widget dur(Duration now, Duration? before) => FsDelta(now: now.inSeconds, before: before?.inSeconds, format: d);
    Widget count(num now, num? before, {int digits = 0}) => FsDelta(now: now, before: before, format: (v) => v.toStringAsFixed(digits));
    final cells = <String, Widget>{
      'elapsed': FsStatCell(
        label: tr(context, 'Total recorded front time', 'Tiempo de frente registrado'),
        value: d(r.elapsed.inSeconds),
        hint: tr(context, 'Elapsed time with at least one fronter', 'Tiempo con al menos una persona al frente'),
        delta: dur(r.elapsed, prev?.elapsed),
      ),
      'headmateHours': FsStatCell(
        label: tr(context, 'Combined headmate-hours', 'Horas combinadas'),
        value: d(r.headmateHours.inSeconds),
        hint: tr(context, 'Each fronter’s time added up', 'Suma del tiempo de cada persona'),
        delta: dur(r.headmateHours, prev?.headmateHours),
      ),
      'sessions': FsStatCell(label: tr(context, 'Total sessions', 'Sesiones'), value: '${r.sessions}', delta: count(r.sessions, prev?.sessions)),
      'switches': FsStatCell(
        label: tr(context, 'Total switches', 'Cambios'),
        value: '${r.switches.length}',
        delta: count(r.switches.length, prev?.switches.length),
      ),
      'average': FsStatCell(
        label: tr(context, 'Average session', 'Sesión media'),
        value: d(r.averageSession.inSeconds),
        delta: dur(r.averageSession, prev?.averageSession),
      ),
      'median': FsStatCell(
        label: tr(context, 'Median session', 'Sesión mediana'),
        value: d(r.medianSession.inSeconds),
        delta: dur(r.medianSession, prev?.medianSession),
      ),
      'longest': FsStatCell(
        label: tr(context, 'Longest session', 'Sesión más larga'),
        value: d(r.longestSession.inSeconds),
        delta: dur(r.longestSession, prev?.longestSession),
      ),
      'shortest': FsStatCell(
        label: tr(context, 'Shortest session', 'Sesión más corta'),
        value: d(r.shortestSession.inSeconds),
        delta: dur(r.shortestSession, prev?.shortestSession),
      ),
      'perDay': FsStatCell(
        label: tr(context, 'Switches per day', 'Cambios por día'),
        value: r.switchesPerDay.toStringAsFixed(1),
        delta: count(r.switchesPerDay, prev?.switchesPerDay, digits: 1),
      ),
      'unique': FsStatCell(
        label: tr(context, 'Unique fronters', 'Al frente distintos'),
        value: '${r.uniqueFronters}',
        delta: count(r.uniqueFronters, prev?.uniqueFronters),
      ),
      'gap': FsStatCell(
        label: tr(context, 'Unrecorded time', 'Tiempo sin registrar'),
        value: d(r.gap.inSeconds),
        hint: tr(context, 'No fronting or sleep records', 'Sin registros de frente ni sueño'),
        delta: dur(r.gap, prev?.gap),
      ),
      'shared': FsStatCell(label: tr(context, 'Co-fronting time', 'Tiempo de co-frente'), value: d(r.shared.inSeconds), delta: dur(r.shared, prev?.shared)),
      'solo': FsStatCell(label: tr(context, 'Solo fronting time', 'Tiempo en solitario'), value: d(r.solo.inSeconds), delta: dur(r.solo, prev?.solo)),
      'activeDay': FsStatCell(
        label: tr(context, 'Most switches in a day', 'Día con más cambios'),
        value: r.mostActiveDay == null ? '—' : fsDate(context, DateTime.parse(r.mostActiveDay!)),
        hint: r.mostActiveDay == null ? null : tr(context, '${r.switchesByDay[r.mostActiveDay]} switches', '${r.switchesByDay[r.mostActiveDay]} cambios'),
      ),
      'unchanged': FsStatCell(
        label: tr(context, 'Longest unchanged front', 'Frente sin cambios más largo'),
        value: d(r.longestUnchanged.inSeconds),
        hint: r.longestUnchangedAt == null
            ? null
            : tr(context, 'from ${fsDate(context, r.longestUnchangedAt!, time: true)}', 'desde ${fsDate(context, r.longestUnchangedAt!, time: true)}'),
        delta: dur(r.longestUnchanged, prev?.longestUnchanged),
      ),
      'coverage': FsStatCell(
        label: tr(context, 'Logging coverage', 'Cobertura de registros'),
        value: fsPct(r.coverage),
        delta: prev == null ? null : FsDelta(now: r.coverage, before: prev!.coverage, format: (v) => fsPct(v.toDouble())),
      ),
    };
    return FsSection(
      title: tr(context, 'Statistics', 'Estadísticas'),
      caption: prev == null
          ? null
          : tr(
              context,
              'Compared with the previous ${r.rangeLength.inDays.clamp(1, 100000)} days',
              'Comparado con los ${r.rangeLength.inDays.clamp(1, 100000)} días anteriores',
            ),
      child: FsStatGrid(
        children: [
          for (final k in s.statOrder)
            if (!s.hiddenStats.contains(k) && cells[k] != null) cells[k]!,
        ],
      ),
    );
  }
}

class _CoverageSection extends StatelessWidget {
  const _CoverageSection({required this.r, required this.s});
  final FsReport r;
  final FsSettings s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final total = r.rangeLength.inSeconds.clamp(1, 1 << 62);
    final parts = [
      (tr(context, 'Solo front', 'Frente en solitario'), r.solo, t.colorScheme.primary),
      (tr(context, 'Co-front', 'Co-frente'), r.shared, t.colorScheme.tertiary),
      (tr(context, 'Sleep', 'Sueño'), r.sleep, t.colorScheme.secondary.withValues(alpha: 0.6)),
      (tr(context, 'Unrecorded', 'Sin registrar'), r.gap, t.colorScheme.surfaceContainerHighest),
    ];
    return FsSection(
      plain: true,
      title: tr(context, 'How the period is covered', 'Cobertura del periodo'),
      caption: tr(
        context,
        '${fsDate(context, r.from)} – ${fsDate(context, r.to)} · ${fsPct(r.coverage)} has fronting or sleep records',
        '${fsDate(context, r.from)} – ${fsDate(context, r.to)} · ${fsPct(r.coverage)} con registros',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 18,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (_, d, c) in parts)
                    if (d.inSeconds > 0)
                      Expanded(
                        flex: (d.inSeconds * 1000 ~/ total).clamp(1, 1000),
                        child: ColoredBox(color: c),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final (label, d, c) in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(width: 5),
                    Text('$label ${fsDur(d, s.unit == 'percent' ? 'auto' : s.unit)}', style: t.textTheme.labelSmall),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              'Average ${r.averageSimultaneous.toStringAsFixed(2)} fronters at a time · largest recorded group ${r.largestGroup}. Unrecorded time is never counted as inactivity.',
              'Media de ${r.averageSimultaneous.toStringAsFixed(2)} personas al frente a la vez · grupo más grande ${r.largestGroup}. El tiempo sin registrar nunca se cuenta como inactividad.',
            ),
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _RankingSection extends StatelessWidget {
  const _RankingSection({required this.r, required this.s, required this.members, required this.onTap});
  final FsReport r;
  final FsSettings s;
  final Map<String, Member> members;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final list = fsSorted(r, s, members).where((m) => m.total > Duration.zero).toList();
    final colors = fsColors(context, s, members, r.members.keys);
    final peak = list.fold<int>(1, (a, m) => m.total.inSeconds > a ? m.total.inSeconds : a);
    return FsSection(
      title: tr(context, 'Front time by headmate', 'Tiempo de frente por integrante'),
      caption: tr(context, 'Percent ${fsBaseLabel(context, s.percentBase)}', 'Porcentaje ${fsBaseLabel(context, s.percentBase)}'),
      exportName: 'front-time-by-headmate',
      trailing: PrismButton(label: tr(context, 'Details', 'Detalles'), onPressed: onTap, density: PrismControlDensity.compact),
      child: SizedBox(
        height: 200,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final m in list)
              SizedBox(
                width: 64,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      s.unit == 'percent' ? fsPct(fsShare(r, m.memberId, s.percentBase)) : fsDur(m.total, s.unit),
                      style: t.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 26,
                      height: 110 * m.total.inSeconds / peak + 2,
                      decoration: BoxDecoration(color: colors[m.memberId], borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(height: 6),
                    FsAvatar(member: members[m.memberId], size: 24),
                    const SizedBox(height: 4),
                    Text(fsMemberName(members[m.memberId]), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.labelSmall),
                    Text(
                      fsPct(fsShare(r, m.memberId, s.percentBase)),
                      style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontSize: 10),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InsightsSection extends StatelessWidget {
  const _InsightsSection({required this.r, required this.prev, required this.s, required this.members});
  final FsReport r;
  final FsReport? prev;
  final FsSettings s;
  final Map<String, Member> members;

  @override
  Widget build(BuildContext context) {
    final list = fsInsights(context, r, prev, members, s);
    if (list.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    return FsSection(
      plain: true,
      title: tr(context, 'Insights', 'Observaciones'),
      caption: tr(context, 'Descriptions of recorded data, not interpretations', 'Descripciones de lo registrado, no interpretaciones'),
      child: Column(
        children: [
          for (final (i, x) in list.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: t.colorScheme.outlineVariant.withValues(alpha: 0.5))),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(x.icon, size: 20, color: t.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.title, style: t.textTheme.labelLarge),
                        const SizedBox(height: 2),
                        Text(x.body, style: t.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ContextSection extends ConsumerWidget {
  const _ContextSection({required this.r, required this.s, required this.members});
  final FsReport r;
  final FsSettings s;
  final Map<String, Member> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final list = ref.watch(fsContextProvider(ref.watch(fsRangeProvider)));
    return FsSection(
      title: tr(context, 'Across Prism', 'En todo Prism'),
      caption: tr(
        context,
        'Entries from other features made during recorded sessions. Happening together is not evidence that one causes the other.',
        'Entradas de otras funciones hechas durante sesiones registradas. Que coincidan no significa que una cause la otra.',
      ),
      trailing: IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tr(context, 'Choose features', 'Elegir funciones'),
        icon: const Icon(Icons.tune, size: 18),
        onPressed: () => showFsContextPicker(context),
      ),
      child: list.isEmpty
          ? Text(
              tr(
                context,
                'Off. Choose which features may add context — nothing is connected until you do.',
                'Desactivado. Elige qué funciones pueden aportar contexto; nada se conecta hasta entonces.',
              ),
              style: t.textTheme.bodySmall,
            )
          : Column(
              children: [
                for (final c in list)
                  Builder(
                    builder: (context) {
                      final f = fsContextFeatures.firstWhere((x) => x.$1 == c.featureId);
                      final top = (c.perMember.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3);
                      return PrismListRow(
                        dense: true,
                        leading: Icon(f.$2, size: 20, color: t.colorScheme.primary),
                        title: Text(tr(context, f.$3, f.$4)),
                        subtitle: Text(
                          c.total == 0
                              ? tr(context, 'Nothing recorded in this period', 'Nada registrado en este periodo')
                              : [
                                  tr(context, '${c.during} of ${c.total} during recorded fronting', '${c.during} de ${c.total} durante frente registrado'),
                                  for (final e in top) '${fsMemberName(members[e.key])} ${e.value}',
                                ].join(' · '),
                        ),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}

// ── Headmates ───────────────────────────────────────────────────────────────

class FsHeadmatesTab extends ConsumerWidget {
  const FsHeadmatesTab({super.key, required this.report});
  final FsReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final groups = ref.watch(fsGroupsProvider);
    final list = fsSorted(report, s, members);
    final colors = fsColors(context, s, members, report.members.keys);
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrismSelect<String>(
                value: s.sort,
                items: [
                  PrismSelectItem(value: 'duration', label: tr(context, 'By front time', 'Por tiempo')),
                  PrismSelectItem(value: 'frequency', label: tr(context, 'By sessions', 'Por sesiones')),
                  PrismSelectItem(value: 'name', label: tr(context, 'By name', 'Por nombre')),
                  PrismSelectItem(value: 'recent', label: tr(context, 'Most recent', 'Más recientes')),
                ],
                onChanged: (v) => fsSave(ref, {'sort': v}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismSelect<String>(
                value: s.percentBase,
                items: [
                  PrismSelectItem(value: 'headmateHours', label: tr(context, '% of headmate-hours', '% de horas combinadas')),
                  PrismSelectItem(value: 'elapsed', label: tr(context, '% of elapsed time', '% del tiempo transcurrido')),
                  PrismSelectItem(value: 'range', label: tr(context, '% of whole period', '% de todo el periodo')),
                ],
                onChanged: (v) => fsSave(ref, {'pctBase': v}),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr(context, 'Percent ${fsBaseLabel(context, s.percentBase)}.', 'Porcentaje ${fsBaseLabel(context, s.percentBase)}.'),
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ),
        for (final m in list)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FsHeadmateEntry(stats: m, report: report, color: colors[m.memberId] ?? t.colorScheme.primary),
          ),
        if (groups.isNotEmpty) _GroupsSection(report: report, groups: groups, s: s),
      ],
    );
  }
}

/// The expandable headmate entry with an individual report.
class FsHeadmateEntry extends ConsumerStatefulWidget {
  const FsHeadmateEntry({super.key, required this.stats, required this.report, required this.color});
  final FsMemberStats stats;
  final FsReport report;
  final Color color;

  @override
  ConsumerState<FsHeadmateEntry> createState() => _FsHeadmateEntryState();
}

class _FsHeadmateEntryState extends ConsumerState<FsHeadmateEntry> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final m = widget.stats;
    final member = members[m.memberId];
    final t = Theme.of(context);
    final u = s.unit == 'percent' ? 'auto' : s.unit;
    final share = fsShare(widget.report, m.memberId, s.percentBase);
    return PrismSurface(
      padding: EdgeInsets.zero,
      onTap: () => setState(() => _open = !_open),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                FsAvatar(member: member, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fsMemberName(member), style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        m.total == Duration.zero
                            ? tr(context, 'Co-conscious ${fsDur(m.awareness, u)} · no recorded front', 'Coconsciente ${fsDur(m.awareness, u)} · sin frente')
                            : tr(
                                context,
                                '${m.sessions} sessions · ${fsDur(m.total, u)} · avg ${fsDur(m.average, u)}',
                                '${m.sessions} sesiones · ${fsDur(m.total, u)} · media ${fsDur(m.average, u)}',
                              ),
                        style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: share.clamp(0, 1).toDouble(),
                          minHeight: 4,
                          backgroundColor: t.colorScheme.surfaceContainerHighest,
                          color: widget.color.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fsPct(share),
                      style: t.textTheme.titleSmall?.copyWith(color: widget.color, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.expand_more, size: 20, color: t.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PrismReveal(
  open: _open,
  child: FsHeadmateReport(stats: m, report: widget.report, color: widget.color),
),
        ],
      ),
    );
  }
}

/// The individual fronting report shown inside an expanded entry.
class FsHeadmateReport extends ConsumerWidget {
  const FsHeadmateReport({super.key, required this.stats, required this.report, required this.color});
  final FsMemberStats stats;
  final FsReport report;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final groups = ref.watch(fsGroupsProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final prev = ref.watch(fsPreviousReportProvider)?.members[stats.memberId];
    final roles = ref.watch(fsRolesProvider);
    final ctx = ref.watch(fsContextProvider(ref.watch(fsRangeProvider)));
    final t = Theme.of(context);
    final m = stats;
    final u = s.unit == 'percent' ? 'auto' : s.unit;
    String d(Duration x) => fsDur(x, u);
    String name(String? id) => id == null ? '—' : fsMemberName(members[id]);
    Widget delta(Duration now, Duration? b) => FsDelta(
      now: now.inSeconds,
      before: b?.inSeconds,
      format: (v) => d(Duration(seconds: v.round())),
    );
    Widget label(String x) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        x.toUpperCase(),
        style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant, letterSpacing: 0.6, fontWeight: FontWeight.w600),
      ),
    );
    final statusTotal = m.statusTime.values.fold(Duration.zero, (a, b) => a + b);
    final history = [
      for (final r in roles)
        if (r.memberId == m.memberId && !r.at.isBefore(report.from) && r.at.isBefore(report.to)) r,
    ]..sort((a, b) => b.at.compareTo(a.at));
    final memberGroups = [
      for (final g in groups.values)
        if (g.members.contains(m.memberId)) g,
    ];
    final months = fsMonthsBetween(report.from, report.to);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FsStatGrid(
            minCell: 130,
            children: [
              FsStatCell(label: tr(context, 'Total front time', 'Tiempo total'), value: d(m.total), delta: delta(m.total, prev?.total)),
              FsStatCell(
                label: tr(context, 'Sessions', 'Sesiones'),
                value: '${m.sessions}',
                delta: FsDelta(now: m.sessions, before: prev?.sessions, format: (v) => '${v.round()}'),
              ),
              FsStatCell(label: tr(context, 'Average session', 'Sesión media'), value: d(m.average), delta: delta(m.average, prev?.average)),
              FsStatCell(label: tr(context, 'Median session', 'Sesión mediana'), value: d(m.median)),
              FsStatCell(label: tr(context, 'Longest session', 'Sesión más larga'), value: d(m.longest)),
              FsStatCell(label: tr(context, 'Shortest session', 'Sesión más corta'), value: d(m.shortest)),
              FsStatCell(label: tr(context, 'Solo fronting', 'En solitario'), value: d(m.solo)),
              FsStatCell(label: tr(context, 'Co-fronting', 'Co-frente'), value: d(m.shared)),
              FsStatCell(
                label: tr(context, 'Co-conscious', 'Coconsciente'),
                value: d(m.awareness),
                hint: tr(context, 'Not counted as front', 'No cuenta como frente'),
              ),
              FsStatCell(label: tr(context, 'Days with fronting', 'Días con frente'), value: '${m.days.length}'),
              FsStatCell(label: tr(context, 'Average time between sessions', 'Tiempo medio entre sesiones'), value: m.sessions < 2 ? '—' : d(m.averageBetween)),
              FsStatCell(
                label: tr(context, 'Most active weekday', 'Día con más frente'),
                value: m.topWeekday == null ? '—' : fsWeekdayName(context, m.topWeekday!),
              ),
            ],
          ),
          label(tr(context, 'Recorded front', 'Frente registrado')),
          Text(
            [
              if (m.firstEver != null) tr(context, 'First recorded: ${fsDate(context, m.firstEver!)}', 'Primero: ${fsDate(context, m.firstEver!)}'),
              if (m.last != null)
                tr(context, 'Most recent in period: ${fsDate(context, m.last!, time: true)}', 'Más reciente: ${fsDate(context, m.last!, time: true)}'),
            ].join('\n'),
            style: t.textTheme.bodySmall,
          ),
          label(tr(context, 'Fronting activity by time of day', 'Actividad por momento del día')),
          for (var i = 0; i < 4; i++)
            FsBarRow(
              label: fsDayPartName(context, i),
              value: d(m.dayPartTime[i]),
              fraction: m.total.inSeconds == 0 ? 0 : m.dayPartTime[i].inSeconds / m.total.inSeconds,
              color: color,
            ),
          label(tr(context, 'By weekday', 'Por día de la semana')),
          _MiniBars(
            labels: [for (var i = 1; i <= 7; i++) fsWeekdayName(context, i, short: true)],
            values: [for (final x in m.weekdayTime) x.inSeconds / 3600],
            color: color,
            format: (v) => d(Duration(seconds: (v * 3600).round())),
          ),
          label(tr(context, 'Session length distribution', 'Distribución de duraciones')),
          _MiniBars(
            labels: [for (final b in fsDurationBuckets) b.$1],
            values: [for (final x in m.buckets) x.toDouble()],
            color: color,
            format: (v) => '${v.round()}',
          ),
          if (m.statusTime.isNotEmpty || m.awarenessStatusTime.isNotEmpty) ...[
            label(tr(context, 'Time in each status', 'Tiempo en cada estado')),
            for (final e in (m.statusTime.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
              FsBarRow(
                label: fsStatusName(types, e.key),
                value: '${d(e.value)} · ${fsPct(statusTotal.inSeconds == 0 ? 0 : e.value.inSeconds / statusTotal.inSeconds)}',
                fraction: statusTotal.inSeconds == 0 ? 0 : e.value.inSeconds / statusTotal.inSeconds,
                color: color,
              ),
            for (final e in m.awarenessStatusTime.entries)
              FsBarRow(
                label: tr(context, '${fsStatusName(types, e.key)} (not front)', '${fsStatusName(types, e.key)} (no es frente)'),
                value: d(e.value),
                fraction: 0,
                color: color,
              ),
          ],
          if (history.isNotEmpty) ...[
            label(tr(context, 'Status history', 'Historial de estados')),
            for (final r in history.take(6))
              Text(
                '${fsDate(context, r.at, time: true)} · ${r.statusId == kNoStatus ? tr(context, 'Cleared', 'Sin estado') : fsStatusName(types, r.statusId)}',
                style: t.textTheme.bodySmall,
              ),
          ],
          if (months.length > 1) ...[
            label(tr(context, 'Monthly front time', 'Tiempo por mes')),
            _MiniBars(
              labels: [for (final k in months) fsMonthLabel(context, k)],
              values: [for (final k in months) (m.monthTime[k] ?? Duration.zero).inSeconds / 3600],
              color: color,
              format: (v) => d(Duration(seconds: (v * 3600).round())),
            ),
          ],
          label(tr(context, 'Around this headmate', 'Alrededor de esta persona')),
          _KV(tr(context, 'Most frequent recorded co-fronter', 'Co-frente más frecuente'), name(m.topCoFronter)),
          _KV(tr(context, 'Most often recorded before', 'Registrado antes con más frecuencia'), name(m.topPreceding)),
          _KV(tr(context, 'Most often recorded after', 'Registrado después con más frecuencia'), name(m.topFollowing)),
          if (memberGroups.isNotEmpty) ...[
            label(tr(context, 'Groups and subsystems', 'Grupos y subsistemas')),
            for (final g in memberGroups)
              _KV(
                '${g.subsystem ? '◇ ' : ''}${g.name}',
                tr(
                  context,
                  '${fsDur(report.groups[g.id]?.elapsed ?? Duration.zero, u)} combined',
                  '${fsDur(report.groups[g.id]?.elapsed ?? Duration.zero, u)} en total',
                ),
              ),
          ],
          if (ctx.any((c) => (c.perMember[m.memberId] ?? 0) > 0 || (c.attributed[m.memberId] ?? 0) > 0)) ...[
            label(tr(context, 'Recorded during sessions', 'Registrado durante sesiones')),
            for (final c in ctx)
              if ((c.perMember[m.memberId] ?? 0) > 0 || (c.attributed[m.memberId] ?? 0) > 0)
                Builder(
                  builder: (context) {
                    final f = fsContextFeatures.firstWhere((x) => x.$1 == c.featureId);
                    final labels = (c.labels[m.memberId]?.entries.toList() ?? [])..sort((a, b) => b.value.compareTo(a.value));
                    return _KV(
                      tr(context, f.$3, f.$4),
                      [
                        tr(context, '${c.perMember[m.memberId] ?? 0} during', '${c.perMember[m.memberId] ?? 0} durante'),
                        if ((c.attributed[m.memberId] ?? 0) > 0) tr(context, '${c.attributed[m.memberId]} by them', '${c.attributed[m.memberId]} suyas'),
                        if (c.overlap[m.memberId] != null) d(c.overlap[m.memberId]!),
                        if (labels.isNotEmpty) labels.first.key,
                      ].join(' · '),
                    );
                  },
                ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              icon: Icons.list_alt,
              label: tr(context, 'Show sessions', 'Ver sesiones'),
              onPressed: () => fsShowRuns(context, title: fsMemberName(members[m.memberId]), runs: [...m.runs.reversed], members: members, unit: s.unit),
            ),
          ),
        ],
      ),
    );
  }
}

class _KV extends StatelessWidget {
  const _KV(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(k, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: t.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiny bar chart: one bar per label.
class _MiniBars extends StatelessWidget {
  const _MiniBars({required this.labels, required this.values, required this.color, required this.format});
  final List<String> labels;
  final List<double> values;
  final Color color;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 92,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Tooltip(
                message: '${labels[i]}: ${format(values[i])}',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: max <= 0 ? 2 : 2 + 60 * values[i] / max,
                      decoration: BoxDecoration(
                        color: values[i] <= 0 ? t.colorScheme.surfaceContainerHighest : color.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(labels[i], maxLines: 1, overflow: TextOverflow.clip, style: t.textTheme.labelSmall?.copyWith(fontSize: 10)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupsSection extends StatelessWidget {
  const _GroupsSection({required this.report, required this.groups, required this.s});
  final FsReport report;
  final Map<String, FsGroup> groups;
  final FsSettings s;

  @override
  Widget build(BuildContext context) {
    final u = s.unit == 'percent' ? 'auto' : s.unit;
    final list = [
      for (final g in groups.values)
        if ((report.groups[g.id]?.elapsed ?? Duration.zero) > Duration.zero) g,
    ]..sort((a, b) => report.groups[b.id]!.elapsed.compareTo(report.groups[a.id]!.elapsed));
    if (list.isEmpty) return const SizedBox.shrink();
    final peak = report.groups[list.first.id]!.elapsed.inSeconds;
    return FsSection(
      title: tr(context, 'Groups and subsystems', 'Grupos y subsistemas'),
      caption: tr(context, 'Elapsed time with at least one member fronting', 'Tiempo con al menos un miembro al frente'),
      child: Column(
        children: [
          for (final g in list)
            Builder(
              builder: (context) {
                final gs = report.groups[g.id]!;
                return FsBarRow(
                  leading: Icon(g.subsystem ? Icons.blur_circular : Icons.folder_outlined, size: 18, color: g.color),
                  label: g.name,
                  value: tr(
                    context,
                    '${fsDur(gs.elapsed, u)} · ${fsDur(gs.headmateHours, u)} headmate-hours · ${gs.switchesIn} switches in',
                    '${fsDur(gs.elapsed, u)} · ${fsDur(gs.headmateHours, u)} combinadas · ${gs.switchesIn} entradas',
                  ),
                  fraction: peak == 0 ? 0 : gs.elapsed.inSeconds / peak,
                  color: g.color,
                );
              },
            ),
        ],
      ),
    );
  }
}
