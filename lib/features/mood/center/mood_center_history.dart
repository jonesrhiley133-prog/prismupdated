import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/mood/center/mood_center_data.dart';
import 'package:prism_plurality/features/mood/center/mood_center_parts.dart';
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
    final entries = ref.watch(moodVisibleEntriesProvider);
    final meta = ref.watch(moodMetaProvider);
    final levels = {for (final (d, v) in levelByDay(entries, meta)) DateUtils.dateOnly(d): v};
    final counts = <DateTime, int>{};
    for (final e in entries) {
      final d = DateUtils.dateOnly(e.recordedAt.toLocal());
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final first = DateTime(_month.year, _month.month);
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = (first.weekday + 6) % 7;
    final today = DateUtils.dateOnly(DateTime.now());
    final dayEntries = _day == null ? const <MoodEntry>[] : dayTimeline(entries, _day!);
    final weekdays = es
        ? const ['L', 'M', 'X', 'J', 'V', 'S', 'D']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final monthEntries = [
      for (final e in entries)
        if (e.recordedAt.toLocal().year == _month.year && e.recordedAt.toLocal().month == _month.month) e,
    ];
    final monthLevels = [
      for (final MapEntry(:key, :value) in levels.entries)
        if (key.year == _month.year && key.month == _month.month) value,
    ];
    final avg = monthLevels.isEmpty ? null : monthLevels.reduce((a, b) => a + b) / monthLevels.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoodPanel(
          child: Column(
            children: [
              Row(
                children: [
                  PrismIconButton(
                    icon: Icons.chevron_left,
                    size: 36,
                    tooltip: tr(context, 'Previous month', 'Mes anterior'),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM(es ? 'es' : 'en').format(_month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  PrismIconButton(
                    icon: Icons.chevron_right,
                    size: 36,
                    tooltip: tr(context, 'Next month', 'Mes siguiente'),
                    onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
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
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 0.8,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= daysIn; d++)
                    _DayCell(
                      day: DateTime(_month.year, _month.month, d),
                      level: levels[DateTime(_month.year, _month.month, d)],
                      count: counts[DateTime(_month.year, _month.month, d)] ?? 0,
                      selected: _day == DateTime(_month.year, _month.month, d),
                      today: today == DateTime(_month.year, _month.month, d),
                      onTap: () => setState(() => _day = DateTime(_month.year, _month.month, d)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final l in moodLevels)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Tooltip(
                        message: l.label(es),
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(color: l.color, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  context,
                  'Each day is shaded by its average mood.',
                  'Cada día se colorea según su ánimo medio.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MoodStatCard(
                  lead: Text(
                    avg == null ? '😶' : moodLevel(avg.round()).emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                  value: avg == null ? '–' : moodLevel(avg.round()).label(es),
                  label: tr(context, 'Month average', 'Media del mes'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MoodStatCard(
                  lead: Icon(Icons.bar_chart_rounded, color: theme.colorScheme.primary, size: 24),
                  value: '${monthEntries.length}',
                  label: tr(context, 'Check-ins', 'Registros'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MoodStatCard(
                  lead: Icon(Icons.event_available_outlined, color: theme.colorScheme.primary, size: 24),
                  value: '${monthLevels.length}',
                  label: tr(context, 'Days logged', 'Días con registro'),
                ),
              ),
            ],
          ),
        ),
        if (_day != null) ...[
          const SizedBox(height: 14),
          MoodPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MoodSectionTitle(
                  DateFormat.MMMMEEEEd(es ? 'es' : 'en').format(_day!),
                  subtitle: dayEntries.isEmpty
                      ? null
                      : tr(context, '${dayEntries.length} check-ins', '${dayEntries.length} registros'),
                  trailing: MoodPill(
                    dense: true,
                    leading: const Icon(Icons.add, size: 16),
                    label: tr(context, 'Add', 'Añadir'),
                    onTap: () => showMoodCheckIn(
                      context,
                      at: _day == today ? null : _day!.add(const Duration(hours: 12)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (dayEntries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      tr(context, 'Nothing logged this day.', 'Nada este día.'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                for (final e in dayEntries.reversed)
                  MoodCheckInRow(entry: e, timeOnly: true, showEmotion: true),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.level,
    required this.count,
    required this.selected,
    required this.today,
    required this.onTap,
  });
  final DateTime day;
  final double? level;
  final int count;
  final bool selected;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = level == null ? null : moodLevel(level!.round());
    final c = l?.color ?? theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: '${day.day}, $count',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: c.withValues(alpha: l == null ? 0.04 : 0.20),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : (today
                          ? theme.colorScheme.primary.withValues(alpha: 0.5)
                          : c.withValues(alpha: l == null ? 0.08 : 0.45)),
                width: selected ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Text(
                  '${day.day}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
                if (l != null)
                  Text(l.emoji, style: const TextStyle(fontSize: 15))
                else
                  const SizedBox(height: 18),
              ],
            ),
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
        title: tr(context, 'Delete ${picked.length} check-ins?', '¿Borrar ${picked.length} registros?'),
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
          d.copyWith(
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
          ),
          existing: e,
        );
      }
    }
    if (!mounted) return;
    PrismToast.show(
      context,
      message: tr(context, 'Updated ${picked.length}', 'Actualizados ${picked.length}'),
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
        MoodPanel(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismTextField(
                controller: _q,
                hintText: tr(context, 'Search feelings and notes', 'Buscar sentimientos y notas'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: PrismSelect<String?>.compact(
                      value: _group,
                      hintText: es ? 'Grupo' : 'Group',
                      items: [
                        PrismSelectItem(value: null, label: es ? 'Todos los grupos' : 'All groups'),
                        for (final g in moodGroups)
                          PrismSelectItem(value: g.key, label: '${g.emoji} ${settings.groupLabel(g, es)}'),
                      ],
                      onChanged: (v) => setState(() => _group = v),
                    ),
                  ),
                  if (widget.memberId == null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: PrismSelect<String?>.compact(
                        value: _member,
                        hintText: 'Headmate',
                        items: [
                          PrismSelectItem(value: null, label: es ? 'Todos' : 'Everyone'),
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
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrismSelect<String?>.compact(
                      value: _influence,
                      hintText: es ? 'Influencia' : 'Influence',
                      items: [
                        PrismSelectItem(value: null, label: es ? 'Cualquier influencia' : 'Any influence'),
                        for (final i in influences) PrismSelectItem(value: i.id, label: i.label),
                        PrismSelectItem(value: unknownInfluence, label: es ? 'No lo sé' : 'I don’t know'),
                      ],
                      onChanged: (v) => setState(() => _influence = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            MoodPill(
              dense: true,
              leading: const Icon(Icons.lock_outline, size: 15),
              label: es ? 'Mostrar privados' : 'Show private',
              selected: showPrivate,
              onTap: () => ref.read(moodShowPrivateProvider.notifier).toggle(),
            ),
            const SizedBox(width: 8),
            MoodPill(
              dense: true,
              leading: const Icon(Icons.checklist, size: 15),
              label: selecting ? (es ? 'Cancelar' : 'Cancel') : (es ? 'Seleccionar' : 'Select'),
              selected: selecting,
              onTap: () => setState(() {
                if (selecting) {
                  _selected.clear();
                } else if (shown.isNotEmpty) {
                  _selected.add(shown.first.id);
                }
              }),
            ),
            const Spacer(),
            Text(
              es ? '${list.length} registros' : '${list.length} check-ins',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        if (selecting) ...[
          const SizedBox(height: 8),
          MoodPanel(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Text(
                  es ? '${_selected.length} elegidos' : '${_selected.length} selected',
                  style: theme.textTheme.labelLarge,
                ),
                MoodPill(
                  dense: true,
                  label: es ? 'Todos' : 'Select all',
                  onTap: () => setState(() => _selected.addAll(list.map((e) => e.id))),
                ),
                MoodPill(
                  dense: true,
                  label: es ? 'Hacer privado' : 'Make private',
                  onTap: () => _bulk('private', all),
                ),
                MoodPill(
                  dense: true,
                  label: es ? 'Quitar privado' : 'Not private',
                  onTap: () => _bulk('public', all),
                ),
                MoodPill(
                  dense: true,
                  label: es ? 'Colectivo' : 'Collective',
                  onTap: () => _bulk('collective', all),
                ),
                MoodPill(
                  dense: true,
                  label: es ? 'Sin atribuir' : 'Unattributed',
                  onTap: () => _bulk('unattributed', all),
                ),
                MoodPill(dense: true, label: es ? 'Borrar' : 'Delete', onTap: () => _bulk('delete', all)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (list.isEmpty)
          EmptyState(
            icon: const Icon(Icons.history),
            title: tr(context, 'No matching check-ins', 'Sin registros que coincidan'),
            subtitle: tr(context, 'Try clearing a filter.', 'Prueba a quitar un filtro.'),
          ),
        for (final e in shown) ...[
          if (DateFormat.yMMMMEEEEd(es ? 'es' : 'en').format(e.recordedAt.toLocal()) case final day
              when day != lastDay) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Text(
                lastDay = day,
                style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
          MoodCheckInRow(
            entry: e,
            timeOnly: true,
            showEmotion: true,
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
