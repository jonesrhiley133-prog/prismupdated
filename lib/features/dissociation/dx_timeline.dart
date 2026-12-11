import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Timeline filters. Empty sets mean "any".
class DxFilter {
  const DxFilter({
    this.query = '',
    this.categories = const {},
    this.intensity = const {},
    this.members = const {},
    this.tags = const {},
    this.minMinutes,
    this.showDrafts = false,
    this.showArchived = false,
    this.showHidden = false,
    this.approxOnly = false,
  });
  final String query;
  final Set<String> categories;
  final Set<int> intensity;
  final Set<String> members;
  final Set<String> tags;
  final int? minMinutes;
  final bool showDrafts;
  final bool showArchived;
  final bool showHidden;
  final bool approxOnly;

  int get activeCount =>
      categories.length +
      intensity.length +
      members.length +
      tags.length +
      (minMinutes == null ? 0 : 1) +
      (showDrafts ? 1 : 0) +
      (showArchived ? 1 : 0) +
      (showHidden ? 1 : 0) +
      (approxOnly ? 1 : 0);

  DxFilter copyWith({
    String? query,
    Set<String>? categories,
    Set<int>? intensity,
    Set<String>? members,
    Set<String>? tags,
    int? minMinutes,
    bool clearMin = false,
    bool? showDrafts,
    bool? showArchived,
    bool? showHidden,
    bool? approxOnly,
  }) => DxFilter(
    query: query ?? this.query,
    categories: categories ?? this.categories,
    intensity: intensity ?? this.intensity,
    members: members ?? this.members,
    tags: tags ?? this.tags,
    minMinutes: clearMin ? null : (minMinutes ?? this.minMinutes),
    showDrafts: showDrafts ?? this.showDrafts,
    showArchived: showArchived ?? this.showArchived,
    showHidden: showHidden ?? this.showHidden,
    approxOnly: approxOnly ?? this.approxOnly,
  );
}

String _catOf(String key, List<DxCustomDescriptor> custom) =>
    dxBuiltInDescriptors.firstWhereOrNull((d) => d.key == key)?.cat ??
    custom.firstWhereOrNull((d) => d.key == key)?.category ??
    'gen';

/// Applies [f] to every entry. Pure, so it can be tested.
List<DxEntry> dxApplyFilter(
  List<DxEntry> all,
  DxFilter f, {
  required bool showPrivate,
  List<DxCustomDescriptor> custom = const [],
  String Function(DxEntry)? text,
  DateTime? now,
}) {
  final q = f.query.trim().toLowerCase();
  final t = now ?? DateTime.now();
  return [
    for (final e in all)
      if ((e.status == 'complete' || (f.showDrafts && e.isDraft)) &&
          (!e.archived || f.showArchived) &&
          (!e.hidden || f.showHidden) &&
          (showPrivate || !e.isPrivate) &&
          (!f.approxOnly || e.isApproximate) &&
          (f.categories.isEmpty || e.experiences.any((k) => f.categories.contains(_catOf(k, custom)))) &&
          (f.intensity.isEmpty || (e.intensity != null && f.intensity.contains(e.intensity))) &&
          (f.members.isEmpty || e.members.any(f.members.contains)) &&
          (f.tags.isEmpty || [...e.context, ...e.contributing].any(f.tags.contains)) &&
          (f.minMinutes == null || (e.durationAt(t)?.inMinutes ?? -1) >= f.minMinutes!) &&
          (q.isEmpty || (text?.call(e) ?? e.note ?? '').toLowerCase().contains(q)))
        e,
  ];
}

class DxTimelinePage extends ConsumerStatefulWidget {
  const DxTimelinePage({super.key});
  @override
  ConsumerState<DxTimelinePage> createState() => _DxTimelinePageState();
}

class _DxTimelinePageState extends ConsumerState<DxTimelinePage> {
  String _view = 'list';
  DxFilter _f = const DxFilter();
  int _limit = 30;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _weekStart = _mondayOf(DateTime.now());
  final _search = TextEditingController();

  static DateTime _mondayOf(DateTime d) => dxDay(d).subtract(Duration(days: d.weekday - 1));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _searchText(DxEntry e, List<DxChoice> choices, Map<String, String> names, bool es) => [
    for (final k in e.experiences) dxLabel(k, choices, snapshot: e.labels, es: es),
    e.note ?? '',
    e.timeNote ?? '',
    for (final m in e.members) names[m] ?? '',
    for (final c in [...e.context, ...e.contributing]) c.startsWith('t:') ? c.substring(2) : c,
    for (final u in e.updates) u.text,
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final choices = dxChoices(ref, context);
    final names = ref.watch(dxMemberNamesProvider);
    final entries = dxApplyFilter(
      ref.watch(dxAllEntriesProvider),
      _f,
      showPrivate: s.showPrivate,
      custom: ref.watch(dxCustomDescriptorsProvider),
      text: (e) => _searchText(e, choices, names, es),
    );
    if (s.hideHistory) {
      return DxPanel(
        child: DxEmpty(
          title: tr(context, 'History is hidden', 'El historial está oculto'),
          body: tr(
            context,
            'You chose to hide past entries. You can show them again in Settings.',
            'Elegiste ocultar las entradas pasadas. Puedes mostrarlas en Ajustes.',
          ),
          action: PrismButton(
            label: tr(context, 'Show history', 'Mostrar historial'),
            onPressed: () => ref.read(dxActionsProvider).saveSettings({'hideHist': false}),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'list', label: tr(context, 'Daily', 'Diario')),
            PrismSegment(value: 'week', label: tr(context, 'Weekly', 'Semanal')),
            PrismSegment(value: 'month', label: tr(context, 'Monthly', 'Mensual')),
            PrismSegment(value: 'cal', label: tr(context, 'Calendar', 'Calendario')),
          ],
          selected: _view,
          onChanged: (v) => setState(() => _view = v),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _search,
                hintText: tr(context, 'Search entries', 'Buscar entradas'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) => setState(() => _f = _f.copyWith(query: v)),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: _f.activeCount > 0,
              label: Text('${_f.activeCount}'),
              child: PrismIconButton(
                icon: Icons.filter_list,
                tooltip: tr(context, 'Filters', 'Filtros'),
                onPressed: () async {
                  final r = await showDxFilters(context, _f);
                  if (r != null) setState(() => _f = r);
                },
              ),
            ),
            PrismIconButton(
              icon: Icons.ios_share,
              tooltip: tr(context, 'Export these', 'Exportar estas'),
              onPressed: () => dxShareEntries(context, ref, entries),
              enabled: entries.isNotEmpty,
            ),
          ],
        ),
        const SizedBox(height: 14),
        SectionSwitcher(
 id: _view,
 child: switch (_view) {
          'week' => _weekView(entries),
          'month' => _monthView(entries, grid: false),
          'cal' => _monthView(entries, grid: true),
          _ => _listView(entries),
        },
),
      ],
    );
  }

  Widget _groupedList(List<DxEntry> entries, {int? limit}) {
    final es = dxEs(context);
    final groups = groupBy(entries, (DxEntry e) => dxDay(e.sortTime));
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    var shown = 0;
    final children = <Widget>[];
    for (final k in keys) {
      if (limit != null && shown >= limit) break;
      final list = groups[k]!;
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Text(
            dxDate(k, es: es),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );
      for (final e in list) {
        children
          ..add(DxEntryTile(entry: e, showDate: false, onTap: () => showDxEntry(context, e.id)))
          ..add(const SizedBox(height: 8));
        shown++;
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _listView(List<DxEntry> entries) {
    if (entries.isEmpty) return DxPanel(child: _empty());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _groupedList(entries, limit: _limit),
        if (entries.length > _limit)
          Center(
            child: PrismButton(
              label: tr(context, 'Show more', 'Mostrar más'),
              onPressed: () => setState(() => _limit += 30),
            ),
          ),
      ],
    );
  }

  Widget _empty() => DxEmpty(
    title: _f.activeCount > 0 || _f.query.isNotEmpty
        ? tr(context, 'No entries match', 'Ninguna entrada coincide')
        : tr(context, 'Nothing logged yet', 'Aún no hay registros'),
    body: tr(
      context,
      'A day with no entries only means nothing was logged.',
      'Un día sin entradas solo significa que no se registró nada.',
    ),
  );

  Widget _nav(String label, VoidCallback prev, VoidCallback next) => Row(
    children: [
      PrismIconButton(
        icon: Icons.chevron_left,
        tooltip: tr(context, 'Previous', 'Anterior'),
        onPressed: prev,
      ),
      Expanded(
        child: Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      ),
      PrismIconButton(icon: Icons.chevron_right, tooltip: tr(context, 'Next', 'Siguiente'), onPressed: next),
    ],
  );

  Widget _weekView(List<DxEntry> all) {
    final es = dxEs(context);
    final end = _weekStart.add(const Duration(days: 7));
    final list = [
      for (final e in all)
        if (!e.sortTime.isBefore(_weekStart) && e.sortTime.isBefore(end)) e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _nav(
          '${DateFormat.MMMd(es ? 'es' : null).format(_weekStart)} – ${DateFormat.MMMd(es ? 'es' : null).format(end.subtract(const Duration(days: 1)))}',
          () => setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7))),
          () => setState(() => _weekStart = _weekStart.add(const Duration(days: 7))),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty) DxPanel(child: _empty()) else _groupedList(list),
      ],
    );
  }

  Widget _monthView(List<DxEntry> all, {required bool grid}) {
    final es = dxEs(context);
    final next = DateTime(_month.year, _month.month + 1);
    final list = [
      for (final e in all)
        if (!e.sortTime.isBefore(_month) && e.sortTime.isBefore(next)) e,
    ];
    final s = ref.watch(dxSettingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _nav(
          DateFormat.yMMMM(es ? 'es' : null).format(_month),
          () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
          () => setState(() => _month = next),
        ),
        const SizedBox(height: 8),
        if (grid)
          DxPanel(padding: const EdgeInsets.all(10), child: _calendar(list, s))
        else if (list.isEmpty)
          DxPanel(child: _empty())
        else
          _groupedList(list),
      ],
    );
  }

  Widget _calendar(List<DxEntry> list, DxSettings s) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final es = dxEs(context);
    final counts = <int, int>{};
    for (final e in list) {
      counts[e.sortTime.day] = (counts[e.sortTime.day] ?? 0) + 1;
    }
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = _month.weekday - 1;
    final wd = es ? ['L', 'M', 'X', 'J', 'V', 'S', 'D'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final today = dxDay(DateTime.now());
    return Column(
      children: [
        Row(
          children: [
            for (final d in wd)
              Expanded(
                child: Center(child: Text(d, style: theme.textTheme.labelSmall)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++)
              Padding(
                padding: const EdgeInsets.all(2),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: counts[d] == null
                      ? null
                      : () => showDxDay(context, DateTime(_month.year, _month.month, d)),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: counts[d] == null
                          ? null
                          : c.primary.withValues(alpha: 0.12 + 0.12 * (counts[d]!.clamp(1, 4))),
                      border: DateTime(_month.year, _month.month, d) == today
                          ? Border.all(color: c.primary, width: 1.5)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('$d', style: theme.textTheme.labelMedium),
                        if (counts[d] != null && s.showNumbers)
                          Text(
                            '${counts[d]}',
                            style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        DxHint(
          tr(context, 'Tap a shaded day to see its entries.', 'Toca un día sombreado para ver sus entradas.'),
        ),
      ],
    );
  }
}

// ── Filters ──────────────────────────────────────────────────────────────────

Future<DxFilter?> showDxFilters(BuildContext context, DxFilter current) => PrismSheet.show<DxFilter>(
  context: context,
  title: tr(context, 'Filters', 'Filtros'),
  builder: (ctx) => _Filters(initial: current),
);

class _Filters extends ConsumerStatefulWidget {
  const _Filters({required this.initial});
  final DxFilter initial;
  @override
  ConsumerState<_Filters> createState() => _FiltersState();
}

class _FiltersState extends ConsumerState<_Filters> {
  late DxFilter _f = widget.initial;

  Set<T> _toggle<T>(Set<T> s, T v) {
    final n = {...s};
    if (!n.remove(v)) n.add(v);
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final theme = Theme.of(context);
    final s = ref.watch(dxSettingsProvider);
    final members = ref.watch(dxMembersProvider);
    final names = ref.watch(dxMemberNamesProvider);
    final steps = dxScaleSteps(s.scale, es, s.customScale);
    Widget h(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      child: Text(t, style: theme.textTheme.titleSmall),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          h(tr(context, 'Category', 'Categoría')),
          DxChoiceWrap<DxCategory>(
            options: dxCategories,
            label: (c) => c.label(es),
            selected: (c) => _f.categories.contains(c.key),
            onTap: (c) => setState(() => _f = _f.copyWith(categories: _toggle(_f.categories, c.key))),
          ),
          if (steps.isNotEmpty) ...[
            h(tr(context, 'Intensity', 'Intensidad')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, l) in steps.indexed)
                  PrismChip(
                    label: l,
                    selected: _f.intensity.contains(i + 1),
                    onTap: () => setState(() => _f = _f.copyWith(intensity: _toggle(_f.intensity, i + 1))),
                  ),
                PrismChip(
                  label: tr(context, 'Unsure', 'No sé'),
                  selected: _f.intensity.contains(-1),
                  onTap: () => setState(() => _f = _f.copyWith(intensity: _toggle(_f.intensity, -1))),
                ),
              ],
            ),
          ],
          if (members.isNotEmpty) ...[
            h(tr(context, 'Headmate', 'Headmate')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in members)
                  PrismChip(
                    label: names[m.id] ?? m.name,
                    selected: _f.members.contains(m.id),
                    onTap: () => setState(() => _f = _f.copyWith(members: _toggle(_f.members, m.id))),
                  ),
              ],
            ),
          ],
          h(tr(context, 'Context tags', 'Etiquetas de contexto')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in dxContexts)
                PrismChip(
                  label: es ? c.es : c.en,
                  selected: _f.tags.contains(c.key),
                  onTap: () => setState(() => _f = _f.copyWith(tags: _toggle(_f.tags, c.key))),
                ),
              for (final c in s.customContexts)
                PrismChip(
                  label: c,
                  selected: _f.tags.contains('t:$c'),
                  onTap: () => setState(() => _f = _f.copyWith(tags: _toggle(_f.tags, 't:$c'))),
                ),
            ],
          ),
          h(tr(context, 'Duration', 'Duración')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in const [5, 15, 30, 60, 180])
                PrismChip(
                  label: es
                      ? '≥ ${m < 60 ? '$m min' : '${m ~/ 60} h'}'
                      : '${m < 60 ? '$m min' : '${m ~/ 60} h'}+',
                  selected: _f.minMinutes == m,
                  onTap: () => setState(
                    () => _f = _f.minMinutes == m ? _f.copyWith(clearMin: true) : _f.copyWith(minMinutes: m),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          PrismSwitchRow(
            title: tr(context, 'Include drafts', 'Incluir borradores'),
            value: _f.showDrafts,
            padding: const EdgeInsets.symmetric(vertical: 6),
            onChanged: (v) => setState(() => _f = _f.copyWith(showDrafts: v)),
          ),
          PrismSwitchRow(
            title: tr(context, 'Include archived', 'Incluir archivadas'),
            value: _f.showArchived,
            padding: const EdgeInsets.symmetric(vertical: 6),
            onChanged: (v) => setState(() => _f = _f.copyWith(showArchived: v)),
          ),
          PrismSwitchRow(
            title: tr(context, 'Include hidden', 'Incluir ocultas'),
            value: _f.showHidden,
            padding: const EdgeInsets.symmetric(vertical: 6),
            onChanged: (v) => setState(() => _f = _f.copyWith(showHidden: v)),
          ),
          PrismSwitchRow(
            title: tr(context, 'Only approximate times', 'Solo horas aproximadas'),
            value: _f.approxOnly,
            padding: const EdgeInsets.symmetric(vertical: 6),
            onChanged: (v) => setState(() => _f = _f.copyWith(approxOnly: v)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Clear all', 'Quitar todo'),
                  expanded: true,
                  onPressed: () => Navigator.of(context).pop(DxFilter(query: _f.query)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrismButton(
                  label: tr(context, 'Apply', 'Aplicar'),
                  tone: PrismButtonTone.filled,
                  expanded: true,
                  onPressed: () => Navigator.of(context).pop(_f),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Day sheet ────────────────────────────────────────────────────────────────

Future<void> showDxDay(BuildContext context, DateTime day) => PrismSheet.show<void>(
  context: context,
  title: dxDate(day, es: dxEs(context)),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final list = [
        for (final e in ref.watch(dxEntriesProvider))
          if (dxDay(e.sortTime) == dxDay(day)) e,
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (list.isEmpty) DxHint(tr(ctx, 'No entries for this day.', 'Sin entradas este día.')),
            for (final e in list) ...[
              DxEntryTile(entry: e, showDate: false, onTap: () => showDxEntry(context, e.id)),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
    },
  ),
);

// ── Entry details ────────────────────────────────────────────────────────────

Future<void> showDxEntry(BuildContext context, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _EntryDetail(id: id, scroll: scroll),
);

class _EntryDetail extends ConsumerWidget {
  const _EntryDetail({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(dxAllEntriesProvider).firstWhereOrNull((x) => x.id == id);
    final theme = Theme.of(context);
    final es = dxEs(context);
    if (e == null) {
      return Column(
        children: [
          PrismSheetTopBar(title: tr(context, 'Entry', 'Entrada')),
          Padding(
            padding: const EdgeInsets.all(24),
            child: DxHint(tr(context, 'This entry was deleted.', 'Esta entrada se eliminó.')),
          ),
        ],
      );
    }
    final s = ref.watch(dxSettingsProvider);
    final a = ref.read(dxActionsProvider);
    final choices = dxChoices(ref, context);
    final dur = e.durationAt(DateTime.now());
    final who = dxWhoText(ref, e, es: es);
    String ctxLabel(String k) => k.startsWith('t:')
        ? k.substring(2)
        : (dxContexts.firstWhereOrNull((c) => c.key == k)?.let2((c) => es ? c.es : c.en) ?? k);

    Widget row(IconData icon, String label, Widget value) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                const SizedBox(height: 2),
                value,
              ],
            ),
          ),
        ],
      ),
    );

    Future<void> confirmDelete() async {
      final ok = await PrismDialog.confirm(
        context: context,
        title: tr(context, 'Delete permanently?', '¿Eliminar para siempre?'),
        message: tr(
          context,
          'This can’t be undone. Archive it instead if you might want it later.',
          'No se puede deshacer. Archívala si quizá la quieras después.',
        ),
        confirmLabel: tr(context, 'Delete', 'Eliminar'),
        destructive: true,
      );
      if (!ok) return;
      await a.delete(e.id);
      if (context.mounted) Navigator.of(context).pop();
    }

    return Column(
      children: [
        PrismSheetTopBar(
          title: dxEntryTitle(ref, context, e),
          trailing: PrismButton(
            label: tr(context, 'Edit', 'Editar'),
            icon: Icons.edit_outlined,
            density: PrismControlDensity.compact,
            onPressed: () => showDxLog(context, editing: e),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (e.isDraft) DxTag(tr(context, 'Draft', 'Borrador'), icon: Icons.drafts_outlined),
                  if (e.isOngoing) DxTag(tr(context, 'Ongoing', 'En curso'), icon: Icons.timer_outlined),
                  if (e.isPrivate) DxTag(tr(context, 'Private', 'Privada'), icon: Icons.lock_outline),
                  if (e.hidden) DxTag(tr(context, 'Hidden', 'Oculta'), icon: Icons.visibility_off_outlined),
                  if (e.archived) DxTag(tr(context, 'Archived', 'Archivada'), icon: Icons.archive_outlined),
                  if (e.isApproximate)
                    DxTag(tr(context, 'Approximate time', 'Hora aproximada'), icon: Icons.blur_on),
                  DxTag(switch (e.mode) {
                    'detailed' => tr(context, 'Detailed', 'Detallado'),
                    'ongoing' => tr(context, 'Timer', 'Temporizador'),
                    'retro' => tr(context, 'Logged later', 'Registrada después'),
                    _ => tr(context, 'Quick', 'Rápido'),
                  }),
                ],
              ),
              const SizedBox(height: 14),
              DxPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    row(
                      Icons.schedule,
                      tr(context, 'When', 'Cuándo'),
                      Text(
                        '${e.start == null ? '' : '${dxDate(e.start!, es: es)} · '}${dxWhen(e, h24: s.h24, es: es)}${dur != null && s.showNumbers ? ' · ${dxDuration(dur, es: es)}' : ''}',
                      ),
                    ),
                    if (e.experiences.isNotEmpty)
                      row(
                        Icons.cloud_outlined,
                        tr(context, 'Experience', 'Experiencia'),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final k in e.experiences)
                              DxTag(dxLabel(k, choices, snapshot: e.labels, es: es)),
                          ],
                        ),
                      ),
                    if (e.intensity != null && s.showNumbers)
                      row(
                        Icons.speed,
                        tr(context, 'Intensity', 'Intensidad'),
                        Text(dxIntensityText(e, es: es)),
                      ),
                    if (who.isNotEmpty) row(Icons.people_outline, tr(context, 'Who', 'Quién'), Text(who)),
                    if (e.measures.isNotEmpty && s.showNumbers)
                      row(
                        Icons.tune,
                        tr(context, 'Measures', 'Medidas'),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final m in e.measures.entries)
                              Text(
                                '${dxMeasures.firstWhereOrNull((x) => x.key == m.key)?.let2((x) => es ? x.es : x.en) ?? m.key}: ${m.value.round()}/10',
                              ),
                          ],
                        ),
                      ),
                    if (e.context.isNotEmpty)
                      row(
                        Icons.place_outlined,
                        tr(context, 'Happened alongside', 'Ocurrió a la vez'),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [for (final c in e.context) DxTag(ctxLabel(c))],
                        ),
                      ),
                    if (e.contributing.isNotEmpty)
                      row(
                        Icons.link,
                        tr(context, 'I think contributed', 'Creo que influyó'),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [for (final c in e.contributing) DxTag(ctxLabel(c))],
                        ),
                      ),
                    if (e.grounding.isNotEmpty)
                      row(
                        Icons.spa_outlined,
                        tr(context, 'Grounding used', 'Anclaje usado'),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final g in e.grounding)
                              Text(
                                g.feedback == null
                                    ? g.label
                                    : '${g.label} — ${dxFeedback[g.feedback]?.let2((f) => es ? f.$2 : f.$1) ?? ''}',
                              ),
                          ],
                        ),
                      ),
                    if (e.answers.isNotEmpty)
                      row(
                        Icons.quiz_outlined,
                        tr(context, 'Your questions', 'Tus preguntas'),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final x in e.answers.entries)
                              Text(
                                '${e.questionSnap[x.key]?['label'] ?? '?'}: ${x.value is List ? (x.value as List).join(', ') : x.value}',
                              ),
                          ],
                        ),
                      ),
                    if ((e.note ?? '').isNotEmpty)
                      row(Icons.notes, tr(context, 'Notes', 'Notas'), Text(e.note!)),
                    if (e.updates.isNotEmpty)
                      row(
                        Icons.timeline,
                        tr(context, 'Updates', 'Notas en curso'),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final u in e.updates) Text('${dxTime(u.at, h24: s.h24)} — ${u.text}'),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DxPanel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    if (e.isOngoing)
                      PrismListRow(
                        leading: const Icon(Icons.timer_outlined),
                        title: Text(tr(context, 'Open timer', 'Abrir temporizador')),
                        onTap: () => showDxTimer(context, e.id),
                      ),
                    PrismListRow(
                      leading: const Icon(Icons.copy_outlined),
                      title: Text(tr(context, 'Duplicate', 'Duplicar')),
                      onTap: () async {
                        await a.duplicate(e);
                        if (context.mounted) {
                          PrismToast.show(
                            context,
                            message: tr(context, 'Duplicated as now', 'Duplicada con la hora actual'),
                          );
                        }
                      },
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.ios_share),
                      title: Text(tr(context, 'Export', 'Exportar')),
                      onTap: () => dxShareEntries(context, ref, [e]),
                    ),
                    PrismSwitchRow(
                      icon: Icons.lock_outline,
                      title: tr(context, 'Private', 'Privada'),
                      value: e.isPrivate,
                      onChanged: (v) => a.setFlags(e, isPrivate: v),
                    ),
                    PrismSwitchRow(
                      icon: Icons.visibility_off_outlined,
                      title: tr(context, 'Hide from timeline', 'Ocultar de la línea de tiempo'),
                      value: e.hidden,
                      onChanged: (v) => a.setFlags(e, hidden: v),
                    ),
                    PrismSwitchRow(
                      icon: Icons.archive_outlined,
                      title: tr(context, 'Archive', 'Archivar'),
                      value: e.archived,
                      onChanged: (v) => a.setFlags(e, archived: v),
                    ),
                    PrismListRow(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(tr(context, 'Delete permanently', 'Eliminar para siempre')),
                      destructive: true,
                      onTap: confirmDelete,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension _Let2<T> on T {
  R let2<R>(R Function(T) f) => f(this);
}

// ── Export ───────────────────────────────────────────────────────────────────

/// Plain-text summary of [entries] for sharing with someone the user chooses.
String dxEntriesText(
  List<DxEntry> entries,
  List<DxChoice> choices,
  Map<String, String> names, {
  bool es = false,
  bool h24 = false,
}) {
  final b = StringBuffer();
  for (final e in entries) {
    b.writeln(
      '${e.start == null ? '' : DateFormat.yMMMd(es ? 'es' : null).format(e.start!)} · ${dxWhen(e, h24: h24, es: es)}',
    );
    if (e.experiences.isNotEmpty) {
      b.writeln('  ${e.experiences.map((k) => dxLabel(k, choices, snapshot: e.labels, es: es)).join(', ')}');
    }
    final d = e.durationAt(DateTime.now());
    if (d != null) b.writeln('  ${es ? 'Duración' : 'Duration'}: ${dxDuration(d, es: es)}');
    if (e.intensity != null) b.writeln('  ${es ? 'Intensidad' : 'Intensity'}: ${dxIntensityText(e, es: es)}');
    for (final m in e.measures.entries) {
      final x = dxMeasures.firstWhereOrNull((x) => x.key == m.key);
      b.writeln('  ${x == null ? m.key : (es ? x.es : x.en)}: ${m.value.round()}/10');
    }
    if (e.members.isNotEmpty) b.writeln('  ${e.members.map((m) => names[m] ?? '?').join(', ')}');
    if ((e.note ?? '').isNotEmpty) b.writeln('  ${e.note}');
    b.writeln();
  }
  return b.toString().trimRight();
}

Future<void> dxShareEntries(BuildContext context, WidgetRef ref, List<DxEntry> entries) async {
  final es = dxEs(context);
  final s = ref.read(dxSettingsProvider);
  final privateCount = entries.where((e) => e.isPrivate).length;
  var list = entries;
  if (privateCount > 0) {
    final include = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Include private entries?', '¿Incluir entradas privadas?'),
      message: tr(
        context,
        '$privateCount of these are marked private.',
        '$privateCount de estas son privadas.',
      ),
      confirmLabel: tr(context, 'Include', 'Incluir'),
      cancelLabel: tr(context, 'Leave out', 'Excluir'),
    );
    list = include
        ? entries
        : [
            for (final e in entries)
              if (!e.isPrivate) e,
          ];
  }
  if (list.isEmpty || !context.mounted) return;
  final text = dxEntriesText(
    list,
    ref.read(dxChoicesProvider(es)),
    ref.read(dxMemberNamesProvider),
    es: es,
    h24: s.h24,
  );
  await dxShareText(context, text, subject: s.featureName(es));
}

/// Shares text with an app the user picks, or copies it if sharing fails.
Future<void> dxShareText(BuildContext context, String text, {String? subject}) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      PrismToast.show(context, message: tr(context, 'Copied to clipboard', 'Copiado al portapapeles'));
    }
  }
}
