import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_state.dart';
import 'package:prism_plurality/features/mood/center/mood_center_stats.dart';
import 'package:prism_plurality/features/mood/center/mood_center_widgets.dart';
import 'package:prism_plurality/features/mood/center/mood_check_in.dart';
import 'package:prism_plurality/features/mood/providers/mood_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ── Calendar ─────────────────────────────────────────────────────────────────

class MoodCalendarPage extends ConsumerStatefulWidget {
  const MoodCalendarPage({super.key});

  @override
  ConsumerState<MoodCalendarPage> createState() => _MoodCalendarPageState();
}

class _MoodCalendarPageState extends ConsumerState<MoodCalendarPage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final entries = ref.watch(moodVisibleEntriesProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final byDay = groupsByDay(entries, customGroups: groups);
    final counts = <DateTime, int>{};
    for (final e in entries) {
      final d = DateUtils.dateOnly(e.recordedAt.toLocal());
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final first = DateTime(_month.year, _month.month);
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = (first.weekday + 6) % 7;
    final maxCount = counts.entries
        .where((e) => e.key.year == _month.year && e.key.month == _month.month)
        .fold<int>(1, (m, e) => e.value > m ? e.value : m);
    final today = DateUtils.dateOnly(DateTime.now());
    final dayEntries = _day == null
        ? const <MoodEntry>[]
        : dayTimeline(entries, _day!);
    final weekdays = es
        ? const ['L', 'M', 'X', 'J', 'V', 'S', 'D']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoodCard(
          child: Column(
            children: [
              Row(
                children: [
                  PrismIconButton(
                    icon: Icons.chevron_left,
                    tooltip: tr(context, 'Previous month', 'Mes anterior'),
                    onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month - 1),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM(es ? 'es' : 'en').format(_month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.chevron_right,
                    tooltip: tr(context, 'Next month', 'Mes siguiente'),
                    onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month + 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final w in weekdays)
                    Expanded(
                      child: Text(
                        w,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 0.82,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= daysIn; d++)
                    _DayCell(
                      day: DateTime(_month.year, _month.month, d),
                      groups:
                          byDay[DateTime(_month.year, _month.month, d)] ??
                          const [],
                      count:
                          counts[DateTime(_month.year, _month.month, d)] ?? 0,
                      maxCount: maxCount,
                      selected: _day == DateTime(_month.year, _month.month, d),
                      today: today == DateTime(_month.year, _month.month, d),
                      settings: settings,
                      onTap: () => setState(
                        () => _day = DateTime(_month.year, _month.month, d),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  context,
                  'Each bar is a mood group logged that day. Stronger shading means more check-ins.',
                  'Cada barra es un grupo registrado ese día. Más intensidad, más registros.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (_day != null)
          MoodCard(
            title: DateFormat.MMMMEEEEd(es ? 'es' : 'en').format(_day!),
            trailing: PrismButton(
              label: tr(context, 'Add', 'Añadir'),
              icon: Icons.add,
              density: PrismControlDensity.compact,
              onPressed: () => showMoodCheckIn(
                context,
                at: _day == today ? null : _day!.add(const Duration(hours: 12)),
              ),
            ),
            child: dayEntries.isEmpty
                ? Text(
                    tr(context, 'Nothing logged this day.', 'Nada este día.'),
                    style: theme.textTheme.bodySmall,
                  )
                : Column(
                    children: [
                      for (final e in dayEntries.reversed)
                        MoodEntryCard(
                          entry: e,
                          onTap: () => showMoodCheckIn(context, editing: e),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.groups,
    required this.count,
    required this.maxCount,
    required this.selected,
    required this.today,
    required this.settings,
    required this.onTap,
  });
  final DateTime day;
  final List<String> groups;
  final int count;
  final int maxCount;
  final bool selected;
  final bool today;
  final MoodSettings settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = groups.isEmpty
        ? theme.colorScheme.onSurface
        : settings.groupColor(moodGroupByKey(groups.first)!);
    final heat = count == 0 ? 0.04 : 0.10 + 0.22 * count / maxCount;
    return Semantics(
      button: true,
      selected: selected,
      label: '${day.day}, $count',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: base.withValues(alpha: heat),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : (today
                        ? theme.colorScheme.primary.withValues(alpha: 0.4)
                        : Colors.transparent),
              width: selected ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${day.day}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: today ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  for (final g in groups.take(4))
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: settings.groupColor(moodGroupByKey(g)!),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── History ──────────────────────────────────────────────────────────────────

class MoodHistoryPage extends ConsumerStatefulWidget {
  const MoodHistoryPage({super.key, this.memberId});
  final String? memberId;

  @override
  ConsumerState<MoodHistoryPage> createState() => _MoodHistoryPageState();
}

class _MoodHistoryPageState extends ConsumerState<MoodHistoryPage> {
  final _q = TextEditingController();
  String? _group;
  String? _member;
  String? _influence;
  final Set<String> _selected = {};
  int _limit = 60;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _bulk(String action, List<MoodEntry> all) async {
    final picked = all.where((e) => _selected.contains(e.id)).toList();
    if (picked.isEmpty) return;
    final actions = ref.read(moodCenterActionsProvider);
    final meta = ref.read(moodMetaProvider);
    if (action == 'delete') {
      final ok = await PrismDialog.confirm(
        context: context,
        title: tr(
          context,
          'Delete ${picked.length} check-ins?',
          '¿Borrar ${picked.length} registros?',
        ),
        message: tr(context, 'This can’t be undone.', 'No se puede deshacer.'),
        confirmLabel: tr(context, 'Delete', 'Borrar'),
        destructive: true,
      );
      if (!ok) return;
      for (final e in picked) {
        await actions.delete(e);
      }
    } else {
      for (final e in picked) {
        final d = MoodDraft.fromEntry(e, meta[e.id]);
        await actions.save(
          MoodDraft(
            emotions: d.emotions,
            primary: d.primary,
            overall: d.overall,
            scales: d.scales,
            duration: d.duration,
            trend: d.trend,
            needs: d.needs,
            influences: d.influences,
            members: d.members,
            attribution: switch (action) {
              'collective' => MoodAttribution.collective,
              'unattributed' => MoodAttribution.unattributed,
              _ => d.attribution,
            },
            isPrivate: switch (action) {
              'private' => true,
              'public' => false,
              _ => d.isPrivate,
            },
            note: d.note,
            answers: d.answers,
            bodySensations: d.bodySensations,
            at: d.at,
          ),
          existing: e,
        );
      }
    }
    if (!mounted) return;
    PrismToast.show(
      context,
      message: tr(
        context,
        'Updated ${picked.length}',
        'Actualizados ${picked.length}',
      ),
    );
    setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final es = moodEs(context);
    final settings = ref.watch(moodSettingsProvider);
    final meta = ref.watch(moodMetaProvider);
    final groups = ref.watch(customMoodGroupsProvider);
    final showPrivate = ref.watch(moodShowPrivateProvider);
    final all = ref.watch(moodEntriesProvider).value ?? const <MoodEntry>[];
    final members = ref.watch(allMembersProvider).value ?? const [];
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final influences = ref.watch(moodInfluencesProvider(es));
    final list = filterEntries(
      all,
      meta,
      query: _q.text,
      group: _group,
      member: widget.memberId ?? _member,
      influence: _influence,
      includePrivate: showPrivate,
      customGroups: groups,
    );
    final selecting = _selected.isNotEmpty;
    final shown = list.take(_limit).toList();
    String? lastDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          controller: _q,
          hintText: tr(
            context,
            'Search feelings and notes',
            'Buscar sentimientos y notas',
          ),
          prefixIcon: const Icon(Icons.search),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PrismSelect<String?>(
                value: _group,
                hintText: es ? 'Grupo' : 'Group',
                items: [
                  PrismSelectItem(
                    value: null,
                    label: es ? 'Todos los grupos' : 'All groups',
                  ),
                  for (final g in moodGroups)
                    PrismSelectItem(
                      value: g.key,
                      label: '${g.emoji} ${settings.groupLabel(g, es)}',
                    ),
                ],
                onChanged: (v) => setState(() => _group = v),
              ),
            ),
            if (widget.memberId == null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: PrismSelect<String?>(
                  value: _member,
                  hintText: 'Headmate',
                  items: [
                    PrismSelectItem(
                      value: null,
                      label: es ? 'Todos' : 'Everyone',
                    ),
                    for (final m in members)
                      PrismSelectItem(
                        value: m.id,
                        label: m.effectiveName(preferDisplayName: prefer),
                      ),
                  ],
                  onChanged: (v) => setState(() => _member = v),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        PrismSelect<String?>(
          value: _influence,
          hintText: es ? 'Influencia' : 'Influence',
          items: [
            PrismSelectItem(
              value: null,
              label: es ? 'Cualquier influencia' : 'Any influence',
            ),
            for (final i in influences)
              PrismSelectItem(value: i.id, label: i.label),
            PrismSelectItem(
              value: unknownInfluence,
              label: es ? 'No lo sé' : 'I don’t know',
            ),
          ],
          onChanged: (v) => setState(() => _influence = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PrismChip(
              avatar: const Icon(Icons.lock_outline, size: 16),
              label: es ? 'Mostrar privados' : 'Show private',
              selected: showPrivate,
              onTap: () => ref.read(moodShowPrivateProvider.notifier).toggle(),
            ),
            PrismChip(
              avatar: const Icon(Icons.checklist, size: 16),
              label: selecting
                  ? (es ? 'Cancelar selección' : 'Cancel selection')
                  : (es ? 'Seleccionar' : 'Select'),
              selected: selecting,
              onTap: () => setState(() {
                if (selecting) {
                  _selected.clear();
                } else if (shown.isNotEmpty) {
                  _selected.add(shown.first.id);
                }
              }),
            ),
            Text(
              es ? '${list.length} registros' : '${list.length} check-ins',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        if (selecting) ...[
          const SizedBox(height: 8),
          PrismSurface(
            padding: const EdgeInsets.all(10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Text(
                  es
                      ? '${_selected.length} elegidos'
                      : '${_selected.length} selected',
                  style: theme.textTheme.labelLarge,
                ),
                PrismChip(
                  label: es ? 'Todos' : 'Select all',
                  selected: false,
                  onTap: () =>
                      setState(() => _selected.addAll(list.map((e) => e.id))),
                ),
                PrismChip(
                  label: es ? 'Hacer privado' : 'Make private',
                  selected: false,
                  onTap: () => _bulk('private', all),
                ),
                PrismChip(
                  label: es ? 'Quitar privado' : 'Not private',
                  selected: false,
                  onTap: () => _bulk('public', all),
                ),
                PrismChip(
                  label: es ? 'Colectivo' : 'Collective',
                  selected: false,
                  onTap: () => _bulk('collective', all),
                ),
                PrismChip(
                  label: es ? 'Sin atribuir' : 'Unattributed',
                  selected: false,
                  onTap: () => _bulk('unattributed', all),
                ),
                PrismChip(
                  label: es ? 'Borrar' : 'Delete',
                  selected: false,
                  tintColor: theme.colorScheme.error,
                  onTap: () => _bulk('delete', all),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (list.isEmpty)
          EmptyState(
            icon: const Icon(Icons.history),
            title: tr(
              context,
              'No matching check-ins',
              'Sin registros que coincidan',
            ),
            subtitle: tr(
              context,
              'Try clearing a filter.',
              'Prueba a quitar un filtro.',
            ),
          ),
        for (final e in shown) ...[
          if (DateFormat.yMMMMEEEEd(
                es ? 'es' : 'en',
              ).format(e.recordedAt.toLocal())
              case final day when day != lastDay) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Text(
                lastDay = day,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          MoodEntryCard(
            entry: e,
            selected: _selected.contains(e.id),
            onTap: selecting
                ? () => setState(() {
                    if (!_selected.remove(e.id)) _selected.add(e.id);
                  })
                : () => showMoodCheckIn(context, editing: e),
            onLongPress: () => setState(() {
              if (!_selected.remove(e.id)) _selected.add(e.id);
            }),
          ),
        ],
        if (list.length > _limit)
          PrismButton(
            label: tr(context, 'Show more', 'Ver más'),
            onPressed: () => setState(() => _limit += 60),
          ),
      ],
    );
  }
}
