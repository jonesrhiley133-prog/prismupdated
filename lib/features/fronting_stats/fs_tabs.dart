// Switches, Patterns, Co-fronting, Compare and History tabs.
import 'dart:math' as math;

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

String _u(FsSettings s) => s.unit == 'percent' ? 'auto' : s.unit;

// ── Switches ────────────────────────────────────────────────────────────────

class FsSwitchesTab extends ConsumerStatefulWidget {
  const FsSwitchesTab({super.key, required this.report});
  final FsReport report;
  @override
  ConsumerState<FsSwitchesTab> createState() => _FsSwitchesTabState();
}

class _FsSwitchesTabState extends ConsumerState<FsSwitchesTab> {
  String? _node;
  String? _group;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(fsSettingsProvider);
    final prev = ref.watch(fsPreviousReportProvider);
    final members = ref.watch(fsMembersProvider);
    final groups = ref.watch(fsGroupsProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final r = widget.report;
    final t = Theme.of(context);
    final u = _u(s);
    final rapid = r.rapid(Duration(minutes: s.rapidMinutes));
    final colors = fsColors(context, s, members, r.members.keys);
    String n(String id) => id == '_' ? tr(context, 'Unrecorded', 'Sin registrar') : fsMemberName(members[id]);

    // Diagram edges, optionally including "unrecorded → X" and limited to a group.
    final allowed = _group == null ? null : groups[_group]?.members;
    final edges = <(String, String), int>{};
    for (final sw in r.switches) {
      final from = sw.left.isNotEmpty ? sw.left : sw.before;
      for (final b in sw.joined) {
        if (from.isEmpty) {
          if (!s.showUnrecordedNode) continue;
          if (allowed != null && !allowed.contains(b)) continue;
          edges[('_', b)] = (edges[('_', b)] ?? 0) + 1;
        }
        for (final a in from) {
          if (allowed != null && (!allowed.contains(a) || !allowed.contains(b))) continue;
          edges[(a, b)] = (edges[(a, b)] ?? 0) + 1;
        }
      }
    }
    final nodes = <String>{for (final e in edges.keys) ...[e.$1, e.$2]}.toList()
      ..sort((a, b) => (r.members[b]?.total ?? Duration.zero).compareTo(r.members[a]?.total ?? Duration.zero));
    final shown = nodes.take(12).toList();
    final pairs = (edges.entries.where((e) => e.key.$1 != '_').toList()..sort((a, b) => b.value.compareTo(a.value)));
    final maxPair = pairs.isEmpty ? 1 : pairs.first.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsSection(
          title: tr(context, 'Switching statistics', 'Estadísticas de cambios'),
          caption: tr(
            context,
            'A switch is a recorded change in who is fronting. Status changes alone are not switches.',
            'Un cambio es una variación registrada de quién está al frente. Cambiar solo de estado no cuenta.',
          ),
          child: FsStatGrid(
            children: [
              FsStatCell(
                label: tr(context, 'Switch frequency', 'Cambios'),
                value: '${r.switches.length}',
                delta: FsDelta(now: r.switches.length, before: prev?.switches.length, format: (v) => '${v.round()}'),
              ),
              FsStatCell(
                label: tr(context, 'Per day', 'Por día'),
                value: r.switchesPerDay.toStringAsFixed(1),
                delta: FsDelta(now: r.switchesPerDay, before: prev?.switchesPerDay, format: (v) => v.toStringAsFixed(1)),
              ),
              FsStatCell(
                label: tr(context, 'Average switch interval', 'Intervalo medio'),
                value: r.switches.length < 2 ? '—' : fsDur(r.averageSwitchInterval, u),
              ),
              FsStatCell(label: tr(context, 'Morning switches', 'Por la mañana'), value: '${r.morningSwitches}', hint: '06–12'),
              FsStatCell(label: tr(context, 'Afternoon switches', 'Por la tarde'), value: '${r.afternoonSwitches}', hint: '12–18'),
              FsStatCell(label: tr(context, 'Evening switches', 'Por la noche'), value: '${r.eveningSwitches}', hint: '18–24'),
              FsStatCell(label: tr(context, 'Night switches', 'De madrugada'), value: '${r.nightSwitches}', hint: '00–06'),
              FsStatCell(
                label: tr(context, 'Rapid transitions', 'Transiciones rápidas'),
                value: '${rapid.switches}',
                hint: tr(context, '${rapid.clusters} clusters within ${s.rapidMinutes} min', '${rapid.clusters} grupos en ${s.rapidMinutes} min'),
                onTap: () => _pickRapid(context),
              ),
              FsStatCell(label: tr(context, 'Status transitions', 'Cambios de estado'), value: '${r.statusChanges}', hint: tr(context, 'Not counted as switches', 'No cuentan como cambios')),
              FsStatCell(label: tr(context, 'Group transitions', 'Entre grupos'), value: '${r.groupTransitions.values.fold(0, (a, b) => a + b)}'),
              FsStatCell(label: tr(context, 'After unrecorded time', 'Tras tiempo sin registrar'), value: '${r.switches.where((x) => x.afterGap).length}'),
            ],
          ),
        ),
        FsSection(
          title: tr(context, 'Recorded front transitions', 'Transiciones registradas'),
          caption: tr(context, 'Thicker arrows are more frequently recorded transitions. Tap a headmate to focus.', 'Las flechas gruesas son transiciones más frecuentes. Toca para enfocar.'),
          exportName: 'front-transitions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PrismChip(label: tr(context, 'Everyone', 'Todos'), selected: _group == null, onTap: () => setState(() => _group = null)),
                  for (final g in groups.values)
                    PrismChip(label: g.name, selected: _group == g.id, onTap: () => setState(() => _group = _group == g.id ? null : g.id)),
                  PrismChip(
                    label: tr(context, 'Show unrecorded', 'Mostrar sin registrar'),
                    selected: s.showUnrecordedNode,
                    onTap: () => fsSave(ref, {'unrecordedNode': !s.showUnrecordedNode}),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (shown.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(tr(context, 'Not enough recorded transitions yet.', 'Aún no hay suficientes transiciones.'), style: t.textTheme.bodySmall),
                )
              else
                FsTransitionDiagram(
                  nodes: shown,
                  edges: {for (final e in edges.entries) if (shown.contains(e.key.$1) && shown.contains(e.key.$2)) e.key: e.value},
                  colors: {...colors, '_': t.colorScheme.outline},
                  labels: {for (final x in shown) x: n(x)},
                  selected: _node,
                  onNode: (x) => setState(() => _node = _node == x ? null : x),
                ),
              if (types.isNotEmpty && s.statusFilter != null)
                Text(
                  tr(context, 'Filtered to: ${s.statusFilter!.map((x) => fsStatusName(types, x)).join(', ')}', 'Filtrado: ${s.statusFilter!.map((x) => fsStatusName(types, x)).join(', ')}'),
                  style: t.textTheme.labelSmall,
                ),
            ],
          ),
        ),
        if (pairs.isNotEmpty)
          FsSection(
            plain: true,
            title: tr(context, 'Common switch pairs', 'Pares de cambio frecuentes'),
            child: Column(
              children: [
                for (final e in pairs.where((e) => _node == null || e.key.$1 == _node || e.key.$2 == _node).take(10))
                  FsBarRow(
                    leading: SizedBox(
                      width: 56,
                      child: Row(
                        children: [
                          FsAvatar(member: members[e.key.$1], size: 20),
                          const Icon(Icons.east, size: 12),
                          FsAvatar(member: members[e.key.$2], size: 20),
                        ],
                      ),
                    ),
                    label: '${n(e.key.$1)} → ${n(e.key.$2)}',
                    value: tr(context, '${e.value}×', '${e.value}×'),
                    fraction: e.value / maxPair,
                    color: colors[e.key.$2],
                  ),
              ],
            ),
          ),
        if (r.statusTransitions.isNotEmpty)
          FsSection(
            title: tr(context, 'Status transitions', 'Cambios de estado'),
            caption: tr(context, 'Changes between recorded fronting statuses', 'Cambios entre estados registrados'),
            child: Column(
              children: [
                for (final e in (r.statusTransitions.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8))
                  Builder(
                    builder: (context) {
                      final p = e.key.split('>');
                      String sn(String id) => id == kNoStatus ? tr(context, 'No status', 'Sin estado') : fsStatusName(types, id);
                      return FsBarRow(label: '${sn(p[0])} → ${sn(p[1])}', value: '${e.value}×', fraction: e.value / r.statusTransitions.values.reduce(math.max));
                    },
                  ),
              ],
            ),
          ),
        if (r.groupTransitions.isNotEmpty)
          FsSection(
            title: tr(context, 'Group transitions', 'Cambios entre grupos'),
            child: Column(
              children: [
                for (final e in (r.groupTransitions.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8))
                  Builder(
                    builder: (context) {
                      final p = e.key.split('>');
                      return FsBarRow(
                        label: '${groups[p[0]]?.name ?? '?'} → ${groups[p[1]]?.name ?? '?'}',
                        value: '${e.value}×',
                        fraction: e.value / r.groupTransitions.values.reduce(math.max),
                      );
                    },
                  ),
              ],
            ),
          ),
        if (r.notes.isNotEmpty)
          FsSection(
            plain: true,
            title: tr(context, 'Switch notes', 'Notas de cambios'),
            caption: tr(context, 'Notes written on sessions that started at a switch', 'Notas de sesiones que empezaron con un cambio'),
            child: Column(
              children: [
                for (final x in r.notes.reversed.take(8))
                  PrismListRow(
                    dense: true,
                    leading: FsAvatar(member: members[x.memberId]),
                    title: Text(x.note, maxLines: 3),
                    subtitle: Text('${n(x.memberId)} · ${fsDate(context, x.at, time: true)}'),
                    onTap: () => fsOpenSession(context, x.sessionId),
                  ),
              ],
            ),
          ),
        FsSection(
          plain: true,
          title: tr(context, 'Recent switches', 'Cambios recientes'),
          child: Column(
            children: [
              for (final sw in r.switches.reversed.take(15))
                PrismListRow(
                  dense: true,
                  leading: Icon(sw.afterGap ? Icons.more_horiz : Icons.swap_horiz, size: 18),
                  title: Text(
                    '${sw.before.isEmpty ? n('_') : sw.before.map(n).join(', ')} → ${sw.after.map(n).join(', ')}',
                    maxLines: 2,
                  ),
                  subtitle: Text(fsDate(context, sw.at, time: true)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickRapid(BuildContext context) => PrismSheet.show(
    context: context,
    title: tr(context, 'Rapid transition window', 'Ventana de transición rápida'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(fsSettingsProvider);
        return Wrap(
          spacing: 6,
          children: [
            for (final m in const [5, 10, 15, 30, 60, 120])
              PrismChip(label: m < 60 ? '$m min' : '${m ~/ 60} h', selected: s.rapidMinutes == m, onTap: () => fsSave(ref, {'rapid': m})),
          ],
        );
      },
    ),
  );
}

// ── Patterns ────────────────────────────────────────────────────────────────

class FsPatternsTab extends ConsumerStatefulWidget {
  const FsPatternsTab({super.key, required this.report});
  final FsReport report;
  @override
  ConsumerState<FsPatternsTab> createState() => _FsPatternsTabState();
}

class _FsPatternsTabState extends ConsumerState<FsPatternsTab> {
  String _metric = 'switches';
  String? _member;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final r = widget.report;
    final t = Theme.of(context);
    final u = _u(s);
    final colors = fsColors(context, s, members, r.members.keys);
    final ranked = fsSorted(r, s, members).where((m) => m.total > Duration.zero).toList();
    _member ??= ranked.firstOrNull?.memberId;
    _status ??= r.heatStatus.keys.firstOrNull;
    final values = switch (_metric) {
      'elapsed' => r.heatElapsed,
      'shared' => r.heatShared,
      'member' => r.heatMember[_member] ?? List<double>.filled(168, 0),
      'status' => r.heatStatus[_status] ?? List<double>.filled(168, 0),
      _ => r.heatSwitches,
    };
    final color = _metric == 'member' ? (colors[_member] ?? t.colorScheme.primary) : t.colorScheme.primary;
    String fmt(double v) => _metric == 'switches'
        ? tr(context, '${v.round()} switches', '${v.round()} cambios')
        : fsDur(Duration(seconds: (v * 60).round()), u);
    final byHour = List<double>.generate(24, (h) => [for (var d = 0; d < 7; d++) values[d * 24 + h]].fold(0.0, (a, b) => a + b));
    final byDay = List<double>.generate(7, (d) => values.sublist(d * 24, d * 24 + 24).fold(0.0, (a, b) => a + b));
    final dayPart = List<Duration>.filled(4, Duration.zero);
    for (var h = 0; h < 24; h++) {
      final mins = [for (var d = 0; d < 7; d++) r.heatElapsed[d * 24 + h]].fold(0.0, (a, b) => a + b);
      dayPart[fsDayPart(h)] += Duration(seconds: (mins * 60).round());
    }
    final dpTotal = dayPart.fold(Duration.zero, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsSection(
          title: tr(context, 'Fronting activity heatmap', 'Mapa de calor de actividad'),
          caption: tr(context, 'Weekday × hour across the period · tap a cell for its fronting logs', 'Día × hora en el periodo · toca una celda'),
          exportName: 'fronting-heatmap',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, en, es) in const [
                    ('switches', 'Switch frequency', 'Cambios'),
                    ('elapsed', 'Front duration', 'Duración'),
                    ('shared', 'Co-fronting', 'Co-frente'),
                    ('member', 'Headmate', 'Integrante'),
                    ('status', 'Front status', 'Estado'),
                  ])
                    PrismChip(label: tr(context, en, es), selected: _metric == k, onTap: () => setState(() => _metric = k)),
                ],
              ),
              if (_metric == 'member' && ranked.isNotEmpty) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final m in ranked)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: PrismChip(
                            avatar: FsAvatar(member: members[m.memberId], size: 18),
                            label: fsMemberName(members[m.memberId]),
                            selected: _member == m.memberId,
                            onTap: () => setState(() => _member = m.memberId),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (_metric == 'status' && r.heatStatus.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final k in r.heatStatus.keys)
                      PrismChip(label: fsStatusName(types, k), selected: _status == k, onTap: () => setState(() => _status = k)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FsHeatmap(
                values: values,
                color: color,
                format: fmt,
                onCell: (c) => fsShowRuns(
                  context,
                  title: '${fsWeekdayName(context, c ~/ 24 + 1)} ${(c % 24).toString().padLeft(2, '0')}:00',
                  runs: r.runsInCell(c, member: _metric == 'member' ? _member : null),
                  switches: _metric == 'switches' ? r.switchesInCell(c) : const [],
                  members: members,
                  unit: s.unit,
                ),
              ),
            ],
          ),
        ),
        FsSection(
          title: tr(context, 'By hour of day', 'Por hora del día'),
          exportName: 'by-hour',
          child: FsTrendChart(
            labels: [for (var h = 0; h < 24; h++) h.toString().padLeft(2, '0')],
            series: [(color, _metric == 'switches' ? byHour : [for (final v in byHour) v / 60])],
            format: (v) => _metric == 'switches' ? v.toStringAsFixed(0) : '${v.toStringAsFixed(0)}h',
            height: 150,
          ),
        ),
        FsSection(
          title: tr(context, 'By weekday', 'Por día de la semana'),
          exportName: 'by-weekday',
          child: Column(
            children: [
              for (var d = 0; d < 7; d++)
                FsBarRow(
                  label: fsWeekdayName(context, d + 1),
                  value: fmt(byDay[d]),
                  fraction: byDay.reduce(math.max) <= 0 ? 0 : byDay[d] / byDay.reduce(math.max),
                  color: color,
                ),
            ],
          ),
        ),
        FsSection(
          plain: true,
          title: tr(context, 'Recorded front time by time of day', 'Frente por momento del día'),
          child: Column(
            children: [
              for (var i = 0; i < 4; i++)
                FsBarRow(
                  label: fsDayPartName(context, i),
                  value: '${fsDur(dayPart[i], u)} · ${fsPct(dpTotal.inSeconds == 0 ? 0 : dayPart[i].inSeconds / dpTotal.inSeconds)}',
                  fraction: dpTotal.inSeconds == 0 ? 0 : dayPart[i].inSeconds / dpTotal.inSeconds,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Co-fronting ─────────────────────────────────────────────────────────────

class FsCofrontTab extends ConsumerWidget {
  const FsCofrontTab({super.key, required this.report});
  final FsReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final prev = ref.watch(fsPreviousReportProvider);
    final members = ref.watch(fsMembersProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final r = report;
    final t = Theme.of(context);
    final u = _u(s);
    final top = (r.members.values.where((m) => m.shared > Duration.zero).toList()..sort((a, b) => b.shared.compareTo(a.shared)))
        .take(8)
        .map((m) => m.memberId)
        .toList();
    final combos = r.combos.values.toList()..sort((a, b) => b.time.compareTo(a.time));
    final months = fsMonthsBetween(r.from, r.to);
    final aware = r.members.values.where((m) => m.awareness > Duration.zero).toList()..sort((a, b) => b.awareness.compareTo(a.awareness));
    String d(Duration x) => fsDur(x, u);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsSection(
          title: tr(context, 'Co-fronting', 'Co-frente'),
          caption: tr(context, 'Time with more than one recorded fronter', 'Tiempo con más de una persona al frente'),
          child: FsStatGrid(
            children: [
              FsStatCell(
                label: tr(context, 'Total overlapping time', 'Tiempo compartido'),
                value: d(r.shared),
                delta: FsDelta(now: r.shared.inSeconds, before: prev?.shared.inSeconds, format: (v) => d(Duration(seconds: v.round()))),
              ),
              FsStatCell(label: tr(context, 'Share of elapsed time', 'Parte del tiempo'), value: fsPct(r.elapsed.inSeconds == 0 ? 0 : r.shared.inSeconds / r.elapsed.inSeconds)),
              FsStatCell(label: tr(context, 'Co-fronting sessions', 'Sesiones compartidas'), value: '${r.sharedRuns}'),
              FsStatCell(label: tr(context, 'Average co-fronting session', 'Sesión compartida media'), value: d(r.averageSharedRun)),
              FsStatCell(label: tr(context, 'Largest recorded group', 'Grupo más grande'), value: '${r.largestGroup}'),
              FsStatCell(label: tr(context, 'Average simultaneous fronters', 'Media a la vez'), value: r.averageSimultaneous.toStringAsFixed(2)),
              FsStatCell(label: tr(context, 'Solo fronting', 'En solitario'), value: d(r.solo)),
              FsStatCell(label: tr(context, 'Combined headmate-hours', 'Horas combinadas'), value: d(r.headmateHours)),
            ],
          ),
        ),
        if (top.length >= 2)
          FsSection(
            title: tr(context, 'Co-fronting overlap matrix', 'Matriz de solapamiento'),
            caption: tr(context, 'Recorded overlap between each pair · tap a cell for the logs', 'Solapamiento registrado por pareja · toca una celda'),
            exportName: 'overlap-matrix',
            child: FsMatrix(
              ids: top,
              members: members,
              unit: u,
              time: (a, b) => r.pairTime[fsPairKey(a, b)] ?? Duration.zero,
              onPair: (a, b) {
                final runs = <FsRun>[
                  for (final x in r.members[a]?.runs ?? const <FsRun>[])
                    if ((r.members[b]?.runs ?? const <FsRun>[]).any((y) => y.start.isBefore(x.end) && y.end.isAfter(x.start))) x,
                ];
                fsShowRuns(context, title: '${fsMemberName(members[a])} + ${fsMemberName(members[b])}', runs: runs, members: members, unit: s.unit);
              },
            ),
          ),
        if (combos.isNotEmpty)
          FsSection(
            plain: true,
            title: tr(context, 'Most frequent combinations', 'Combinaciones más frecuentes'),
            child: Column(
              children: [
                for (final c in combos.take(10))
                  FsBarRow(
                    leading: SizedBox(
                      width: 22.0 + 14 * (math.min(c.members.length, 4) - 1),
                      height: 22,
                      child: Stack(
                        children: [
                          for (final (i, m) in c.members.take(4).indexed) Positioned(left: i * 14.0, child: FsAvatar(member: members[m], size: 22)),
                        ],
                      ),
                    ),
                    label: c.members.map((m) => fsMemberName(members[m])).join(' + '),
                    value: tr(context, '${d(c.time)} · ${c.runs}×', '${d(c.time)} · ${c.runs}×'),
                    fraction: c.time.inSeconds / combos.first.time.inSeconds,
                  ),
              ],
            ),
          ),
        if (r.statusCombos.isNotEmpty)
          FsSection(
            title: tr(context, 'Status combinations', 'Combinaciones de estado'),
            caption: tr(context, 'Statuses held together during shared fronting', 'Estados compartidos durante el co-frente'),
            child: Column(
              children: [
                for (final e in (r.statusCombos.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8))
                  FsBarRow(
                    label: e.key.split('+').map((x) => fsStatusName(types, x)).join(' + '),
                    value: d(e.value),
                    fraction: e.value.inSeconds / r.statusCombos.values.reduce((a, b) => a > b ? a : b).inSeconds,
                  ),
              ],
            ),
          ),
        if (aware.isNotEmpty)
          FsSection(
            plain: true,
            title: tr(context, 'Co-conscious activity', 'Actividad coconsciente'),
            caption: tr(context, 'Awareness statuses; never counted as front time', 'Estados de presencia; nunca cuentan como frente'),
            child: Column(
              children: [
                for (final m in aware.take(10))
                  FsBarRow(
                    leading: FsAvatar(member: members[m.memberId]),
                    label: fsMemberName(members[m.memberId]),
                    value: d(m.awareness),
                    fraction: m.awareness.inSeconds / aware.first.awareness.inSeconds,
                  ),
              ],
            ),
          ),
        if (months.length > 1)
          FsSection(
            title: tr(context, 'Solo and shared fronting over time', 'Solitario y compartido en el tiempo'),
            exportName: 'solo-shared',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FsTrendChart(
                  labels: [for (final k in months) fsMonthLabel(context, k)],
                  lines: s.trendChart == 'lines',
                  series: [
                    (t.colorScheme.primary, [for (final k in months) (r.monthSolo[k] ?? Duration.zero).inMinutes / 60]),
                    (t.colorScheme.tertiary, [for (final k in months) (r.monthShared[k] ?? Duration.zero).inMinutes / 60]),
                  ],
                  format: (v) => '${v.toStringAsFixed(0)}h',
                ),
                _Legend(items: [(tr(context, 'Solo', 'Solitario'), t.colorScheme.primary), (tr(context, 'Shared', 'Compartido'), t.colorScheme.tertiary)]),
              ],
            ),
          ),
        FsSection(
          plain: true,
          title: tr(context, 'Co-fronting by time of day', 'Co-frente por momento del día'),
          child: Column(
            children: [
              for (var i = 0; i < 4; i++)
                FsBarRow(
                  label: fsDayPartName(context, i),
                  value: d(r.sharedDayPart[i]),
                  fraction: r.shared.inSeconds == 0 ? 0 : r.sharedDayPart[i].inSeconds / r.shared.inSeconds,
                  color: t.colorScheme.tertiary,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.items});
  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final (l, c) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 4),
              Text(l, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
      ],
    ),
  );
}

// ── Compare ─────────────────────────────────────────────────────────────────

class FsCompareTab extends ConsumerWidget {
  const FsCompareTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final cur = ref.watch(fsRangeProvider);
    final members = ref.watch(fsMembersProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final t = Theme.of(context);
    final u = _u(s);
    final (pa, pb) = fsPreviousRange(cur.from, cur.to);
    final a = s.compareAFrom != null && s.compareATo != null ? FsRange(s.compareAFrom!, s.compareATo!) : FsRange(pa, pb);
    final b = s.compareBFrom != null && s.compareBTo != null ? FsRange(s.compareBFrom!, s.compareBTo!) : cur;
    final ra = ref.watch(fsReportProvider(a)).value;
    final rb = ref.watch(fsReportProvider(b)).value;
    final ca = t.colorScheme.secondary, cb = t.colorScheme.primary;

    Future<void> pick(String which) async {
      final r = which == 'A' ? a : b;
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime.now(),
        initialDateRange: DateTimeRange(start: r.from, end: r.to.isAfter(DateTime.now()) ? DateTime.now() : r.to),
      );
      if (picked == null) return;
      await fsSave(ref, {
        'cmp${which}From': DateTime(picked.start.year, picked.start.month, picked.start.day).toIso8601String(),
        'cmp${which}To': DateTime(picked.end.year, picked.end.month, picked.end.day + 1).toIso8601String(),
      });
    }

    Future<void> preset(String k) async {
      final now = DateTime.now();
      DateTime ym(int y, int m) => DateTime(y, m);
      final (af, at, bf, bt) = switch (k) {
        'month' => (ym(now.year, now.month - 1), ym(now.year, now.month), ym(now.year, now.month), ym(now.year, now.month + 1)),
        'year' => (DateTime(now.year - 1), DateTime(now.year), DateTime(now.year), DateTime(now.year + 1)),
        'semester' => now.month >= 7
            ? (DateTime(now.year, 1), DateTime(now.year, 7), DateTime(now.year, 7), DateTime(now.year + 1))
            : (DateTime(now.year - 1, 7), DateTime(now.year), DateTime(now.year), DateTime(now.year, 7)),
        _ => (null, null, null, null),
      };
      await fsSave(ref, {
        'cmpAFrom': af?.toIso8601String(),
        'cmpATo': at?.toIso8601String(),
        'cmpBFrom': bf?.toIso8601String(),
        'cmpBTo': bt?.toIso8601String(),
      });
    }

    String label(FsRange r) => '${fsDate(context, r.from)} – ${fsDate(context, r.to.subtract(const Duration(seconds: 1)))}';
    Widget periodButton(String which, FsRange r, Color c) => Expanded(
      child: InkWell(
        onTap: () => pick(which),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: c.withValues(alpha: 0.6)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(context, 'Period $which', 'Periodo $which'), style: t.textTheme.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w700)),
              Text(label(r), style: t.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );

    final rows = ra == null || rb == null
        ? <(String, String, String)>[]
        : [
            (tr(context, 'Recorded front time', 'Tiempo de frente'), fsDur(ra.elapsed, u), fsDur(rb.elapsed, u)),
            (tr(context, 'Headmate-hours', 'Horas combinadas'), fsDur(ra.headmateHours, u), fsDur(rb.headmateHours, u)),
            (tr(context, 'Sessions', 'Sesiones'), '${ra.sessions}', '${rb.sessions}'),
            (tr(context, 'Average session', 'Sesión media'), fsDur(ra.averageSession, u), fsDur(rb.averageSession, u)),
            (tr(context, 'Median session', 'Sesión mediana'), fsDur(ra.medianSession, u), fsDur(rb.medianSession, u)),
            (tr(context, 'Switches per day', 'Cambios por día'), ra.switchesPerDay.toStringAsFixed(1), rb.switchesPerDay.toStringAsFixed(1)),
            (
              tr(context, 'Co-fronting share', 'Parte compartida'),
              fsPct(ra.elapsed.inSeconds == 0 ? 0 : ra.shared.inSeconds / ra.elapsed.inSeconds),
              fsPct(rb.elapsed.inSeconds == 0 ? 0 : rb.shared.inSeconds / rb.elapsed.inSeconds),
            ),
            (tr(context, 'Unique fronters', 'Al frente distintos'), '${ra.uniqueFronters}', '${rb.uniqueFronters}'),
            (tr(context, 'Logging coverage', 'Cobertura'), fsPct(ra.coverage), fsPct(rb.coverage)),
          ];
    final ids = <String>{...?ra?.members.keys, ...?rb?.members.keys}.toList()
      ..sort((x, y) => ((rb?.members[y]?.total ?? Duration.zero) + (ra?.members[y]?.total ?? Duration.zero)).compareTo(
            (rb?.members[x]?.total ?? Duration.zero) + (ra?.members[x]?.total ?? Duration.zero),
          ));
    final statusIds = <String>{
      for (final m in [...?ra?.members.values, ...?rb?.members.values]) ...m.statusTime.keys,
    }.toList();
    Duration statusSum(FsReport? r, String id) =>
        (r?.members.values ?? const <FsMemberStats>[]).fold(Duration.zero, (a, m) => a + (m.statusTime[id] ?? Duration.zero));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsSection(
          title: tr(context, 'Compare two periods', 'Comparar dos periodos'),
          caption: tr(context, 'Tap a period to choose its dates', 'Toca un periodo para elegir fechas'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [periodButton('A', a, ca), const SizedBox(width: 10), periodButton('B', b, cb)]),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PrismChip(label: tr(context, 'Selected vs previous', 'Actual vs anterior'), selected: s.compareAFrom == null, onTap: () => preset('previous')),
                  PrismChip(label: tr(context, 'Last month vs this month', 'Mes pasado vs este'), selected: false, onTap: () => preset('month')),
                  PrismChip(label: tr(context, 'Last semester vs this one', 'Semestre anterior vs actual'), selected: false, onTap: () => preset('semester')),
                  PrismChip(label: tr(context, 'Last year vs this year', 'Año pasado vs este'), selected: false, onTap: () => preset('year')),
                ],
              ),
            ],
          ),
        ),
        if (ra == null || rb == null)
          const Padding(padding: EdgeInsets.all(32), child: PrismLoadingState())
        else ...[
          FsSection(
            plain: true,
            title: tr(context, 'Side by side', 'Lado a lado'),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
              children: [
                TableRow(
                  children: [
                    const SizedBox(),
                    Text('A', style: t.textTheme.labelMedium?.copyWith(color: ca, fontWeight: FontWeight.w700)),
                    Text('B', style: t.textTheme.labelMedium?.copyWith(color: cb, fontWeight: FontWeight.w700)),
                  ],
                ),
                for (final (l, x, y) in rows)
                  TableRow(
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: t.colorScheme.outlineVariant.withValues(alpha: 0.4)))),
                    children: [
                      Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text(l, style: t.textTheme.bodySmall)),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text(x, style: t.textTheme.labelLarge)),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text(y, style: t.textTheme.labelLarge)),
                    ],
                  ),
              ],
            ),
          ),
          if (ids.isNotEmpty)
            FsSection(
              title: tr(context, 'Front time by headmate', 'Tiempo por integrante'),
              exportName: 'compare-headmates',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FsTrendChart(
                    labels: [for (final id in ids.take(10)) fsMemberName(members[id])],
                    series: [
                      (ca, [for (final id in ids.take(10)) (ra.members[id]?.total ?? Duration.zero).inMinutes / 60]),
                      (cb, [for (final id in ids.take(10)) (rb.members[id]?.total ?? Duration.zero).inMinutes / 60]),
                    ],
                    format: (v) => '${v.toStringAsFixed(0)}h',
                  ),
                  _Legend(items: [('A', ca), ('B', cb)]),
                  const SizedBox(height: 8),
                  for (final id in ids.take(12))
                    PrismListRow(
                      dense: true,
                      leading: FsAvatar(member: members[id]),
                      title: Text(fsMemberName(members[id])),
                      subtitle: Text(
                        tr(
                          context,
                          'A ${fsDur(ra.members[id]?.total ?? Duration.zero, u)} · ${ra.members[id]?.sessions ?? 0} sessions  →  B ${fsDur(rb.members[id]?.total ?? Duration.zero, u)} · ${rb.members[id]?.sessions ?? 0} sessions',
                          'A ${fsDur(ra.members[id]?.total ?? Duration.zero, u)} · ${ra.members[id]?.sessions ?? 0}  →  B ${fsDur(rb.members[id]?.total ?? Duration.zero, u)} · ${rb.members[id]?.sessions ?? 0}',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (statusIds.isNotEmpty)
            FsSection(
              plain: true,
              title: tr(context, 'Front status distribution', 'Distribución de estados'),
              child: Column(
                children: [
                  for (final id in statusIds)
                    Builder(
                      builder: (context) {
                        final x = statusSum(ra, id), y = statusSum(rb, id);
                        final tx = ra.headmateHours.inSeconds, ty = rb.headmateHours.inSeconds;
                        return FsBarRow(
                          label: fsStatusName(types, id),
                          value: 'A ${fsPct(tx == 0 ? 0 : x.inSeconds / tx)} · B ${fsPct(ty == 0 ? 0 : y.inSeconds / ty)}',
                          fraction: ty == 0 ? 0 : y.inSeconds / ty,
                        );
                      },
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

// ── History ─────────────────────────────────────────────────────────────────

class FsHistoryTab extends ConsumerStatefulWidget {
  const FsHistoryTab({super.key, required this.report});
  final FsReport report;
  @override
  ConsumerState<FsHistoryTab> createState() => _FsHistoryTabState();
}

class _FsHistoryTabState extends ConsumerState<FsHistoryTab> {
  String _view = 'week';
  late DateTime _anchor = DateTime(widget.report.to.year, widget.report.to.month, widget.report.to.day);
  double _zoom = 1;
  String _trend = 'duration';

  (DateTime, int) _window() => switch (_view) {
    'day' => (_anchor, 1),
    'month' => (DateTime(_anchor.year, _anchor.month), DateUtils.getDaysInMonth(_anchor.year, _anchor.month)),
    'year' => (DateTime(_anchor.year), 12),
    _ => (_anchor.subtract(Duration(days: _anchor.weekday - 1)), 7),
  };

  void _step(int dir) => setState(() {
    _anchor = switch (_view) {
      'day' => DateTime(_anchor.year, _anchor.month, _anchor.day + dir),
      'month' => DateTime(_anchor.year, _anchor.month + dir, 1),
      'year' => DateTime(_anchor.year + dir, 1, 1),
      _ => DateTime(_anchor.year, _anchor.month, _anchor.day + 7 * dir),
    };
  });

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final r = widget.report;
    final t = Theme.of(context);
    final u = _u(s);
    final colors = fsColors(context, s, members, r.members.keys);
    final (start, count) = _window();
    final title = switch (_view) {
      'day' => fsDate(context, start),
      'month' => fsMonthLabel(context, fsMonthKey(start), short: false),
      'year' => '${start.year}',
      _ => '${fsDate(context, start)} – ${fsDate(context, start.add(const Duration(days: 6)))}',
    };
    final rowDays = _view == 'year' ? const <DateTime>[] : [for (var i = 0; i < count; i++) DateTime(start.year, start.month, start.day + i)];
    final present = <String>{
      for (final seg in r.segmentsIn(start, _view == 'year' ? DateTime(start.year + 1) : start.add(Duration(days: count)))) ...seg.members,
    }.toList()
      ..sort((a, b) => (r.members[b]?.total ?? Duration.zero).compareTo(r.members[a]?.total ?? Duration.zero));
    final months = fsMonthsBetween(r.from, r.to);
    final trendValues = <double>[
      for (final k in months)
        switch (_trend) {
          'sessions' => (r.monthRuns[k] ?? 0).toDouble(),
          'length' => (r.monthRuns[k] ?? 0) == 0 ? 0 : (r.monthRunTime[k] ?? Duration.zero).inMinutes / 60 / r.monthRuns[k]!,
          'shared' => (r.monthShared[k] ?? Duration.zero).inMinutes / 60,
          _ => (r.monthElapsed[k] ?? Duration.zero).inMinutes / 60,
        },
    ];
    final statusIds = <String>{for (final m in r.monthStatus.values) ...m.keys}.toList();
    final statusColors = [t.colorScheme.primary, t.colorScheme.tertiary, t.colorScheme.secondary, t.colorScheme.error, t.colorScheme.outline];
    final types = ref.watch(frontStatusTypesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsSection(
          title: tr(context, 'Fronting timeline', 'Línea de tiempo'),
          caption: tr(context, 'Recorded periods in headmate colours · tap a block to open and edit its session', 'Periodos registrados · toca un bloque para abrir y editar'),
          exportName: 'fronting-timeline',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrismSegmentedControl<String>(
                segments: [
                  PrismSegment(value: 'day', label: tr(context, 'Day', 'Día')),
                  PrismSegment(value: 'week', label: tr(context, 'Week', 'Semana')),
                  PrismSegment(value: 'month', label: tr(context, 'Month', 'Mes')),
                  PrismSegment(value: 'year', label: tr(context, 'Year', 'Año')),
                ],
                selected: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left), tooltip: tr(context, 'Earlier', 'Antes'), onPressed: () => _step(-1)),
                  Expanded(child: Text(title, textAlign: TextAlign.center, style: t.textTheme.titleSmall)),
                  IconButton(icon: const Icon(Icons.chevron_right), tooltip: tr(context, 'Later', 'Después'), onPressed: () => _step(1)),
                  if (_view != 'year') ...[
                    IconButton(
                      icon: const Icon(Icons.zoom_out),
                      tooltip: tr(context, 'Zoom out', 'Alejar'),
                      onPressed: _zoom <= 1 ? null : () => setState(() => _zoom = math.max(1, _zoom / 2)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.zoom_in),
                      tooltip: tr(context, 'Zoom in', 'Acercar'),
                      onPressed: _zoom >= 8 ? null : () => setState(() => _zoom = _zoom * 2),
                    ),
                  ],
                ],
              ),
              if (!(start.isBefore(r.to) && start.add(Duration(days: _view == 'year' ? 366 : count)).isAfter(r.from)))
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(tr(context, 'Outside the selected period. Change the range at the top to see it.', 'Fuera del periodo elegido. Cambia el rango arriba.'), style: t.textTheme.bodySmall),
                )
              else if (_view == 'year')
                SectionSwitcher(id: (_view, start), child: _YearGrid(year: start.year, report: r, colors: colors, onDay: (d) => setState(() {
                  _anchor = d;
                  _view = 'day';
                })))
              else
                SectionSwitcher(id: (_view, start), child: GestureDetector(
                  onScaleUpdate: (d) {
                    if (d.pointerCount < 2) return;
                    setState(() => _zoom = (_zoom * (1 + (d.scale - 1) * 0.05)).clamp(1, 8).toDouble());
                  },
                  child: LayoutBuilder(
                    builder: (context, c) {
                      const labelW = 44.0;
                      final w = (c.maxWidth - labelW) * _zoom;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: labelW),
                                SizedBox(
                                  width: w,
                                  child: Stack(
                                    children: [
                                      const SizedBox(height: 16),
                                      for (var h = 0; h <= 24; h += (_zoom >= 4 ? 1 : (_zoom >= 2 ? 3 : 6)))
                                        Positioned(
                                          left: (w * h / 24 - (h == 24 ? 26 : 0)).clamp(0, w - 26).toDouble(),
                                          child: Text(h == 24 ? '24' : h.toString().padLeft(2, '0'), style: t.textTheme.labelSmall),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            for (final day in rowDays)
                              Row(
                                children: [
                                  SizedBox(
                                    width: labelW,
                                    child: Text(
                                      _view == 'day' ? '' : '${fsWeekdayName(context, day.weekday, short: true)} ${day.day}',
                                      style: t.textTheme.labelSmall,
                                    ),
                                  ),
                                  _DayRow(
                                    day: day,
                                    width: w,
                                    height: _view == 'day' ? math.max(28.0, 22.0 * present.length) : (_view == 'month' ? 16 : 28),
                                    report: r,
                                    colors: colors,
                                    lanes: _view == 'day' ? present : null,
                                    onTapAt: (at) => _showAt(context, at, members, s.unit),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                )),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final id in present.take(12))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[id], borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 4),
                        Text(fsMemberName(members[id]), style: t.textTheme.labelSmall),
                      ],
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: t.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(2))),
                      const SizedBox(width: 4),
                      Text(tr(context, 'Unrecorded', 'Sin registrar'), style: t.textTheme.labelSmall),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        if (months.length > 1)
          FsSection(
            title: tr(context, 'Historical trends', 'Tendencias históricas'),
            caption: tr(context, 'By month across the selected period · use Compare for two custom periods', 'Por mes · usa Comparar para dos periodos'),
            exportName: 'historical-trends',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (k, en, es) in const [
                      ('duration', 'Front duration', 'Duración'),
                      ('sessions', 'Sessions', 'Sesiones'),
                      ('length', 'Session length', 'Duración media'),
                      ('shared', 'Co-fronting', 'Co-frente'),
                      ('status', 'Status distribution', 'Estados'),
                    ])
                      PrismChip(label: tr(context, en, es), selected: _trend == k, onTap: () => setState(() => _trend = k)),
                  ],
                ),
                const SizedBox(height: 12),
                if (_trend == 'status') ...[
                  FsTrendChart(
                    labels: [for (final k in months) fsMonthLabel(context, k)],
                    lines: s.trendChart == 'lines',
                    series: [
                      for (final (i, id) in statusIds.take(5).indexed)
                        (statusColors[i], [for (final k in months) (r.monthStatus[k]?[id] ?? Duration.zero).inMinutes / 60]),
                    ],
                    format: (v) => '${v.toStringAsFixed(0)}h',
                  ),
                  _Legend(items: [for (final (i, id) in statusIds.take(5).indexed) (fsStatusName(types, id), statusColors[i])]),
                ] else
                  FsTrendChart(
                    labels: [for (final k in months) fsMonthLabel(context, k)],
                    lines: s.trendChart == 'lines',
                    series: [(t.colorScheme.primary, trendValues)],
                    format: (v) => _trend == 'sessions' ? v.toStringAsFixed(0) : '${v.toStringAsFixed(v < 10 ? 1 : 0)}h',
                  ),
              ],
            ),
          ),
        FsSection(
          plain: true,
          title: tr(context, 'Monthly fronting history', 'Historial mensual'),
          child: Column(
            children: [
              for (final k in months.reversed.take(24))
                FsBarRow(
                  label: fsMonthLabel(context, k, short: false),
                  value: tr(
                    context,
                    '${fsDur(r.monthElapsed[k] ?? Duration.zero, u)} · ${r.monthRuns[k] ?? 0} sessions',
                    '${fsDur(r.monthElapsed[k] ?? Duration.zero, u)} · ${r.monthRuns[k] ?? 0} sesiones',
                  ),
                  fraction: (r.monthElapsed[k] ?? Duration.zero).inSeconds /
                      math.max(1, r.monthElapsed.values.fold<int>(1, (a, b) => math.max(a, b.inSeconds))),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showAt(BuildContext context, DateTime at, Map<String, Member> members, String unit) {
    final runs = <FsRun>[
      for (final m in widget.report.members.values)
        for (final run in m.runs)
          if (!at.isBefore(run.start) && at.isBefore(run.end)) run,
    ];
    if (runs.length == 1) {
      fsOpenSession(context, runs.first.sessionIds.first);
      return;
    }
    fsShowRuns(context, title: fsDate(context, at, time: true), runs: runs, members: members, unit: unit);
  }
}

/// One day: segments drawn across 24 h. With [lanes], each headmate gets a
/// lane (day view); otherwise overlapping fronters share the row's height.
class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.width,
    required this.height,
    required this.report,
    required this.colors,
    required this.onTapAt,
    this.lanes,
  });
  final DateTime day;
  final double width;
  final double height;
  final FsReport report;
  final Map<String, Color> colors;
  final List<String>? lanes;
  final ValueChanged<DateTime> onTapAt;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final end = DateTime(day.year, day.month, day.day + 1);
    final segs = report.segmentsIn(day, end).toList();
    return GestureDetector(
      onTapUp: (d) {
        final dayLen = end.difference(day).inSeconds;
        final at = day.add(Duration(seconds: (dayLen * (d.localPosition.dx / width)).round()));
        onTapAt(at);
      },
      child: Container(
        width: width,
        height: height,
        margin: const EdgeInsets.symmetric(vertical: 1.5),
        child: CustomPaint(
          painter: _DayPainter(
            day: day,
            end: end,
            segs: segs,
            colors: colors,
            lanes: lanes,
            bg: t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
            grid: t.colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _DayPainter extends CustomPainter {
  _DayPainter({required this.day, required this.end, required this.segs, required this.colors, required this.lanes, required this.bg, required this.grid});
  final DateTime day;
  final DateTime end;
  final List<FsSegment> segs;
  final Map<String, Color> colors;
  final List<String>? lanes;
  final Color bg;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas.drawRRect(rr, Paint()..color = bg);
    for (var h = 6; h < 24; h += 6) {
      final x = size.width * h / 24;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), Paint()
        ..color = grid
        ..strokeWidth = 1);
    }
    final total = end.difference(day).inSeconds;
    double xOf(DateTime d) => size.width * (d.difference(day).inSeconds.clamp(0, total)) / total;
    for (final s in segs) {
      final a = s.start.isBefore(day) ? day : s.start;
      final b = s.end.isAfter(end) ? end : s.end;
      final x0 = xOf(a), x1 = math.max(xOf(b), x0 + 1);
      if (lanes != null) {
        final laneH = size.height / math.max(1, lanes!.length);
        for (final m in s.members) {
          final i = lanes!.indexOf(m);
          if (i < 0) continue;
          final st = s.statuses[m];
          final alpha = st == 'primary' ? 1.0 : (st == 'cofront' ? 0.75 : 0.55);
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x0, i * laneH + 2, x1 - x0, laneH - 4), const Radius.circular(3)),
            Paint()..color = (colors[m] ?? grid).withValues(alpha: alpha),
          );
        }
      } else {
        final h = size.height / s.members.length;
        for (final (i, m) in s.members.indexed) {
          canvas.drawRect(Rect.fromLTWH(x0, i * h, x1 - x0, h), Paint()..color = colors[m] ?? grid);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DayPainter o) => o.segs != segs || o.colors != colors || o.lanes != lanes;
}

/// Year view: a cell per day coloured by the headmate with the most
/// recorded time that day; empty cells are unrecorded.
class _YearGrid extends StatelessWidget {
  const _YearGrid({required this.year, required this.report, required this.colors, required this.onDay});
  final int year;
  final FsReport report;
  final Map<String, Color> colors;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final top = <String, (String, double)>{}; // day → (member, fraction of day)
    final perDay = <String, Map<String, int>>{};
    for (final s in report.segmentsIn(DateTime(year), DateTime(year + 1))) {
      fsForEachHour(s.start, s.end, (at, l) {
        if (at.year != year) return;
        final k = fsDayKey(at);
        final m = perDay.putIfAbsent(k, () => {});
        for (final id in s.members) {
          m[id] = (m[id] ?? 0) + l.inSeconds;
        }
      });
    }
    for (final e in perDay.entries) {
      final best = (e.value.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;
      top[e.key] = (best.key, (best.value / 86400).clamp(0, 1).toDouble());
    }
    return LayoutBuilder(
      builder: (context, c) {
        const labelW = 34.0;
        final cell = ((c.maxWidth - labelW) / 31).clamp(5.0, 18.0);
        return Column(
          children: [
            for (var m = 1; m <= 12; m++)
              Row(
                children: [
                  SizedBox(width: labelW, child: Text(fsMonthLabel(context, fsMonthKey(DateTime(year, m))).split(' ').first, style: t.textTheme.labelSmall)),
                  for (var d = 1; d <= DateUtils.getDaysInMonth(year, m); d++)
                    Builder(
                      builder: (context) {
                        final k = fsDayKey(DateTime(year, m, d));
                        final v = top[k];
                        return GestureDetector(
                          onTap: () => onDay(DateTime(year, m, d)),
                          child: Container(
                            width: cell - 1.5,
                            height: cell - 1.5,
                            margin: const EdgeInsets.all(0.75),
                            decoration: BoxDecoration(
                              color: v == null
                                  ? t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6)
                                  : (colors[v.$1] ?? t.colorScheme.primary).withValues(alpha: 0.35 + 0.65 * v.$2),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
