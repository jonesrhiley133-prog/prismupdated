// Statistics settings, cross-feature picker and export.
import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Uint8List;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_data.dart';
import 'package:prism_plurality/features/fronting_stats/fs_engine.dart';
import 'package:prism_plurality/features/fronting_stats/fs_insights.dart';
import 'package:prism_plurality/features/fronting_stats/fs_widgets.dart';
import 'package:prism_plurality/features/settings/providers/terminology_provider.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:share_plus/share_plus.dart';

Future<void> showFsSettings(BuildContext context) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _FsSettingsSheet(scroll: scroll),
);

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.caption});
  final String text;
  final String? caption;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.w700, color: t.colorScheme.primary)),
          if (caption != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(caption!, style: t.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.options, required this.value, required this.onChanged});
  final String label;
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final (k, l) in options) PrismChip(label: l, selected: value == k, onTap: () => onChanged(k))],
        ),
      ],
    ),
  );
}

class _FsSettingsSheet extends ConsumerWidget {
  const _FsSettingsSheet({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final members = ref.watch(fsMembersProvider);
    final groups = ref.watch(fsGroupsProvider);
    final types = ref.watch(frontStatusTypesProvider);
    final terms = watchTerminology(context, ref);
    final t = Theme.of(context);
    final list = members.values.where((m) => !m.isDeleted && (s.includeArchived || m.isActive)).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    Future<void> toggleIn(String key, Set<String> current, String id) =>
        fsSave(ref, {key: (current.contains(id) ? (current..remove(id)) : (current..add(id))).toList()});

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(tr(context, 'Statistics settings', 'Ajustes de estadísticas'), style: t.textTheme.titleLarge),
        ),
        // ── Filters
        _Heading(tr(context, 'Filters', 'Filtros'), caption: tr(context, 'Applied to every tab', 'Se aplican a todas las pestañas')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(context, 'Included ${terms.plural.toLowerCase()}', '${terms.plural} incluidos'), style: t.textTheme.bodyMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in list)
                    PrismChip(
                      avatar: FsAvatar(member: m, size: 18),
                      label: fsMemberName(m),
                      selected: !s.excluded.contains(m.id),
                      onTap: () => toggleIn('excluded', s.excluded, m.id),
                    ),
                ],
              ),
              if (groups.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(tr(context, 'Group or subsystem', 'Grupo o subsistema'), style: t.textTheme.bodyMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PrismChip(label: tr(context, 'Everyone', 'Todos'), selected: s.groupFilter == null, onTap: () => fsSave(ref, {'group': null})),
                    for (final g in groups.values)
                      PrismChip(
                        label: g.subsystem ? '◇ ${g.name}' : g.name,
                        selected: s.groupFilter == g.id,
                        onTap: () => fsSave(ref, {'group': s.groupFilter == g.id ? null : g.id}),
                      ),
                  ],
                ),
              ],
              if (types.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(tr(context, 'Fronting statuses', 'Estados de frente'), style: t.textTheme.bodyMedium),
                Text(tr(context, 'None selected means all statuses', 'Sin selección = todos'), style: t.textTheme.bodySmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in types)
                      PrismChip(
                        label: st.name,
                        selected: s.statusFilter?.contains(st.id) ?? false,
                        onTap: () => toggleIn('statuses', {...?s.statusFilter}, st.id),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        PrismSwitchRow(
          title: tr(context, 'Include ongoing sessions', 'Incluir sesiones en curso'),
          subtitle: tr(context, 'Counted up to now', 'Contadas hasta ahora'),
          value: s.includeOngoing,
          onChanged: (v) => fsSave(ref, {'ongoing': v}),
        ),
        PrismSwitchRow(
          title: tr(context, 'Include archived ${terms.plural.toLowerCase()}', 'Incluir ${terms.plural.toLowerCase()} archivados'),
          value: s.includeArchived,
          onChanged: (v) => fsSave(ref, {'archived': v}),
        ),
        // ── Presets
        _Heading(tr(context, 'Saved filter presets', 'Filtros guardados')),
        for (final (i, pr) in s.presets.indexed)
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.filter_alt_outlined, size: 20),
            title: Text(pr['name'] as String),
            onTap: () async {
              await fsSave(ref, {for (final k in FsSettings.presetKeys) k: pr[k]});
              if (context.mounted) PrismToast.show(context, message: tr(context, 'Preset applied', 'Filtro aplicado'));
            },
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              tooltip: tr(context, 'Delete', 'Eliminar'),
              onPressed: () => fsSave(ref, {'presets': [...s.presets]..removeAt(i)}),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PrismButton(
              icon: Icons.add,
              label: tr(context, 'Save current filters', 'Guardar filtros actuales'),
              onPressed: () async {
                final name = await _askName(context);
                if (name == null || name.trim().isEmpty) return;
                final f = s.record?.fields ?? const <String, dynamic>{};
                await fsSave(ref, {
                  'presets': [
                    ...s.presets,
                    {'name': name.trim(), for (final k in FsSettings.presetKeys) k: f[k]},
                  ],
                });
              },
            ),
          ),
        ),
        // ── Display
        _Heading(tr(context, 'Display', 'Visualización')),
        _Choice(
          label: tr(context, 'Units', 'Unidades'),
          value: s.unit,
          onChanged: (v) => fsSave(ref, {'unit': v}),
          options: [
            ('auto', tr(context, 'Automatic', 'Automático')),
            ('minutes', tr(context, 'Minutes', 'Minutos')),
            ('hours', tr(context, 'Hours', 'Horas')),
            ('days', tr(context, 'Days', 'Días')),
            ('percent', tr(context, 'Percentages', 'Porcentajes')),
          ],
        ),
        _Choice(
          label: tr(context, 'Percentages of', 'Porcentajes respecto a'),
          value: s.percentBase,
          onChanged: (v) => fsSave(ref, {'pctBase': v}),
          options: [for (final b in const ['headmateHours', 'elapsed', 'range']) (b, fsBaseLabel(context, b))],
        ),
        _Choice(
          label: tr(context, 'Chart colours', 'Colores de gráficos'),
          value: s.colors,
          onChanged: (v) => fsSave(ref, {'colors': v}),
          options: [('member', tr(context, '${terms.singular} accents', 'Acentos de ${terms.singular.toLowerCase()}')), ('theme', tr(context, 'Theme palette', 'Paleta del tema'))],
        ),
        _Choice(
          label: tr(context, 'Trend charts', 'Gráficos de tendencia'),
          value: s.trendChart,
          onChanged: (v) => fsSave(ref, {'trend': v}),
          options: [('bars', tr(context, 'Bars', 'Barras')), ('lines', tr(context, 'Lines', 'Líneas'))],
        ),
        _Choice(
          label: tr(context, 'Sort ${terms.plural.toLowerCase()} by', 'Ordenar por'),
          value: s.sort,
          onChanged: (v) => fsSave(ref, {'sort': v}),
          options: [
            ('duration', tr(context, 'Duration', 'Duración')),
            ('frequency', tr(context, 'Frequency', 'Frecuencia')),
            ('name', tr(context, 'Name', 'Nombre')),
            ('recent', tr(context, 'Most recent', 'Más reciente')),
          ],
        ),
        _Choice(
          label: tr(context, 'Rapid transition window', 'Ventana de transición rápida'),
          value: '${s.rapidMinutes}',
          onChanged: (v) => fsSave(ref, {'rapid': int.parse(v)}),
          options: [for (final m in const [5, 10, 15, 30, 60, 120]) ('$m', m < 60 ? '$m min' : '${m ~/ 60} h')],
        ),
        // ── Overview layout
        _Heading(tr(context, 'Overview layout', 'Diseño del resumen'), caption: tr(context, 'Reorder or hide sections', 'Reordena u oculta secciones')),
        for (final (i, k) in s.overviewOrder.indexed)
          PrismListRow(
            dense: true,
            title: Text(tr(context, fsOverviewSections.firstWhere((x) => x.$1 == k).$2, fsOverviewSections.firstWhere((x) => x.$1 == k).$3)),
            leading: Checkbox(
              value: !s.hiddenSections.contains(k),
              onChanged: (_) => toggleIn('hiddenSections', s.hiddenSections, k),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  tooltip: tr(context, 'Move up', 'Subir'),
                  onPressed: i == 0 ? null : () => fsSave(ref, {'overviewOrder': [...s.overviewOrder]..insert(i - 1, k)..removeAt(i + 1)}),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  tooltip: tr(context, 'Move down', 'Bajar'),
                  onPressed: i == s.overviewOrder.length - 1
                      ? null
                      : () => fsSave(ref, {'overviewOrder': [...s.overviewOrder]..removeAt(i)..insert(i + 1, k)}),
                ),
              ],
            ),
          ),
        _Heading(tr(context, 'Statistics shown', 'Estadísticas visibles')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es) in fsOverviewStats)
                PrismChip(label: tr(context, en, es), selected: !s.hiddenStats.contains(k), onTap: () => toggleIn('hiddenStats', s.hiddenStats, k)),
            ],
          ),
        ),
        // ── Insights
        _Heading(
          tr(context, 'Insights', 'Observaciones'),
          caption: tr(context, 'Descriptive observations from recorded fronting only', 'Observaciones descriptivas solo de registros'),
        ),
        PrismSwitchRow(title: tr(context, 'Show insights', 'Mostrar observaciones'), value: s.insightsOn, onChanged: (v) => fsSave(ref, {'insights': v})),
        PrismReveal(open: s.insightsOn, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es) in fsInsightCategories)
                  PrismChip(
                    label: tr(context, en, es),
                    selected: s.insightCategories.contains(k),
                    onTap: () => toggleIn('insightCats', {...s.insightCategories}, k),
                  ),
              ],
            ),
          ),
          _Choice(
            label: tr(context, 'How many', 'Cuántas'),
            value: s.insightFrequency,
            onChanged: (v) => fsSave(ref, {'insightFreq': v}),
            options: [('few', tr(context, 'A few', 'Pocas')), ('normal', tr(context, 'Some', 'Algunas')), ('all', tr(context, 'All', 'Todas'))],
          ),
          _Choice(
            label: tr(context, 'Minimum sessions before an insight', 'Sesiones mínimas'),
            value: '${s.insightMinSessions}',
            onChanged: (v) => fsSave(ref, {'insightMin': int.parse(v)}),
            options: [for (final n in const [1, 3, 5, 10, 20]) ('$n', '$n')],
          ),
        ])),
        // ── Across Prism
        _Heading(
          tr(context, 'Across Prism', 'En todo Prism'),
          caption: tr(
            context,
            'Optionally show what else was recorded during fronting. Shown side by side only; this never implies one caused the other.',
            'Muestra opcionalmente lo que se registró durante el frente. Solo lado a lado; nunca implica causa.',
          ),
        ),
        const _ContextChips(),
      ],
    );
  }
}

Future<String?> _askName(BuildContext context) {
  final c = TextEditingController();
  final nav = Navigator.of(context, rootNavigator: true);
  return PrismDialog.show<String>(
    context: context,
    title: tr(context, 'Preset name', 'Nombre del filtro'),
    builder: (ctx) => PrismTextField(controller: c, autofocus: true, onSubmitted: (v) => nav.pop(v)),
    actions: [
      PrismButton(label: tr(context, 'Cancel', 'Cancelar'), onPressed: () => nav.pop()),
      PrismButton(label: tr(context, 'Save', 'Guardar'), tone: PrismButtonTone.filled, onPressed: () => nav.pop(c.text)),
    ],
  );
}

class _ContextChips extends ConsumerWidget {
  const _ContextChips();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(fsSettingsProvider);
    final available = [
      for (final f in fsContextFeatures)
        if (ref.watch(featureEnabledProvider(f.$1))) f,
    ];
    if (available.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(tr(context, 'No related features are turned on.', 'No hay funciones relacionadas activadas.'), style: Theme.of(context).textTheme.bodySmall),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (id, icon, en, es) in available)
            PrismChip(
              avatar: Icon(icon, size: 16),
              label: tr(context, en, es),
              selected: s.contextFeatures.contains(id),
              onTap: () {
                final next = {...s.contextFeatures};
                next.contains(id) ? next.remove(id) : next.add(id);
                fsSave(ref, {'context': next.toList()});
              },
            ),
        ],
      ),
    );
  }
}

Future<void> showFsContextPicker(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Across Prism', 'En todo Prism'),
  subtitle: tr(
    context,
    'Choose which features to show alongside fronting. Nothing is shared outside your device.',
    'Elige qué funciones mostrar junto al frente. Nada sale de tu dispositivo.',
  ),
  builder: (ctx) => const _ContextChips(),
);

// ── Export ──────────────────────────────────────────────────────────────────

const _reportSections = <(String, String, String)>[
  ('summary', 'System summary', 'Resumen del sistema'),
  ('headmates', 'Per-headmate statistics', 'Estadísticas por integrante'),
  ('switches', 'Switching', 'Cambios'),
  ('cofront', 'Co-fronting', 'Co-frente'),
  ('monthly', 'Monthly history', 'Historial mensual'),
  ('sessions', 'Session list', 'Lista de sesiones'),
];

Future<void> showFsExport(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Export statistics', 'Exportar estadísticas'),
  subtitle: tr(
    context,
    'Uses the current range and filters. Each chart can also be shared as an image from its section menu.',
    'Usa el rango y filtros actuales. Cada gráfico también puede compartirse como imagen.',
  ),
  builder: (ctx) => const _ExportSheet(),
);

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet();
  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  String _format = 'pdf';
  final _sections = {for (final x in _reportSections) x.$1};
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final (k, l) in const [('pdf', 'PDF report'), ('csv', 'CSV'), ('json', 'JSON')])
              PrismChip(label: l, selected: _format == k, onTap: () => setState(() => _format = k)),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          _format == 'csv' ? tr(context, 'One row per recorded session in the period.', 'Una fila por sesión registrada.') : tr(context, 'Include', 'Incluir'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_format != 'csv') ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es) in _reportSections)
                PrismChip(
                  label: tr(context, en, es),
                  selected: _sections.contains(k),
                  onTap: () => setState(() => _sections.contains(k) ? _sections.remove(k) : _sections.add(k)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        PrismButton(
          tone: PrismButtonTone.filled,
          expanded: true,
          isLoading: _busy,
          icon: Icons.ios_share,
          label: tr(context, 'Export', 'Exportar'),
          onPressed: _export,
        ),
      ],
    );
  }

  Future<void> _export() async {
    final r = ref.read(fsCurrentReportProvider).value;
    if (r == null) return;
    setState(() => _busy = true);
    final members = ref.read(fsMembersProvider);
    final types = ref.read(frontStatusTypesProvider);
    final s = ref.read(fsSettingsProvider);
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    try {
      switch (_format) {
        case 'csv':
          await shareTextFile(context, 'prism-fronting-$stamp.csv', fsCsv(r, members, types));
        case 'json':
          await shareTextFile(
            context,
            'prism-fronting-$stamp.json',
            const JsonEncoder.withIndent('  ').convert(fsJson(r, members, types, _sections)),
          );
        default:
          final bytes = await fsPdf(r, members, types, _sections, s.unit == 'percent' ? 'auto' : s.unit);
          if (kIsWeb) {
            await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: 'prism-fronting-$stamp.pdf')]));
          } else {
            final dir = await getTemporaryDirectory();
            final f = File(p.join(dir.path, 'prism-fronting-$stamp.pdf'));
            await f.writeAsBytes(bytes);
            await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
          }
      }
      if (mounted) unawaited(Navigator.of(context).maybePop());
    } catch (_) {
      if (mounted) PrismToast.show(context, message: tr(context, 'Export failed', 'No se pudo exportar'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

String _csvCell(Object? v) {
  final s = '${v ?? ''}';
  return s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String _name(Map<String, Member> m, String id) => fsMemberName(m[id]);

/// One row per merged run (consecutive rows of one headmate).
String fsCsv(FsReport r, Map<String, Member> members, List<FrontStatusType> types) {
  final b = StringBuffer('headmate,start,end,minutes,shared_minutes,statuses,session_ids\n');
  final runs = [for (final m in r.members.values) ...m.runs]..sort((a, b) => a.start.compareTo(b.start));
  for (final run in runs) {
    var shared = Duration.zero;
    final statuses = <String>{};
    for (final seg in r.segmentsIn(run.start, run.end)) {
      if (!seg.members.contains(run.memberId)) continue;
      final a = seg.start.isBefore(run.start) ? run.start : seg.start;
      final e = seg.end.isAfter(run.end) ? run.end : seg.end;
      if (seg.members.length > 1) shared += e.difference(a);
      final st = seg.statuses[run.memberId];
      if (st != null) statuses.add(fsStatusName(types, st));
    }
    b.writeln([
      _name(members, run.memberId),
      run.start.toIso8601String(),
      run.end.toIso8601String(),
      run.length.inMinutes,
      shared.inMinutes,
      statuses.join('; '),
      run.sessionIds.join(' '),
    ].map(_csvCell).join(','));
  }
  return b.toString();
}

Map<String, Object?> fsJson(FsReport r, Map<String, Member> members, List<FrontStatusType> types, Set<String> sections) {
  int m(Duration d) => d.inMinutes;
  return {
    'generated': DateTime.now().toIso8601String(),
    'from': r.from.toIso8601String(),
    'to': r.to.toIso8601String(),
    'note': 'Minutes. elapsed = wall-clock time with at least one fronter; headmate_hours = sum of each fronter\'s time.',
    if (sections.contains('summary'))
      'summary': {
        'elapsed_minutes': m(r.elapsed),
        'headmate_minutes': m(r.headmateHours),
        'solo_minutes': m(r.solo),
        'shared_minutes': m(r.shared),
        'unrecorded_minutes': m(r.gap),
        'sleep_minutes': m(r.sleep),
        'sessions': r.sessions,
        'switches': r.switches.length,
        'average_session_minutes': m(r.averageSession),
        'median_session_minutes': m(r.medianSession),
        'unique_fronters': r.uniqueFronters,
        'coverage': r.coverage,
      },
    if (sections.contains('headmates'))
      'headmates': [
        for (final x in r.members.values)
          {
            'name': _name(members, x.memberId),
            'id': x.memberId,
            'minutes': m(x.total),
            'solo_minutes': m(x.solo),
            'shared_minutes': m(x.shared),
            'aware_minutes': m(x.awareness),
            'sessions': x.sessions,
            'average_minutes': m(x.average),
            'longest_minutes': m(x.longest),
            'days': x.days.length,
            'status_minutes': {for (final e in x.statusTime.entries) fsStatusName(types, e.key): m(e.value)},
            'monthly_minutes': {for (final e in x.monthTime.entries) e.key: m(e.value)},
          },
      ],
    if (sections.contains('switches'))
      'switches': {
        'count': r.switches.length,
        'transitions': {
          for (final e in r.transitions.entries)
            e.key.split('>').map((id) => _name(members, id)).join(' > '): e.value,
        },
        'status_changes': r.statusChanges,
      },
    if (sections.contains('cofront'))
      'cofront': {
        'pairs': {
          for (final e in r.pairTime.entries) e.key.split('|').map((id) => _name(members, id)).join(' + '): m(e.value),
        },
        'largest_group': r.largestGroup,
        'average_simultaneous': r.averageSimultaneous,
      },
    if (sections.contains('monthly'))
      'monthly': {
        for (final k in fsMonthsBetween(r.from, r.to))
          k: {'elapsed_minutes': m(r.monthElapsed[k] ?? Duration.zero), 'sessions': r.monthRuns[k] ?? 0, 'shared_minutes': m(r.monthShared[k] ?? Duration.zero)},
      },
    if (sections.contains('sessions'))
      'sessions': [
        for (final x in r.members.values)
          for (final run in x.runs)
            {'headmate': _name(members, run.memberId), 'start': run.start.toIso8601String(), 'end': run.end.toIso8601String(), 'minutes': m(run.length)},
      ],
  };
}

Future<Uint8List> fsPdf(FsReport r, Map<String, Member> members, List<FrontStatusType> types, Set<String> sections, String unit) async {
  String d(Duration x) => fsDur(x, unit);
  String pct(double f) => fsPct(f);
  final doc = pw.Document();
  const muted = pw.TextStyle(color: PdfColors.grey700, fontSize: 9);
  pw.Widget table(List<String> head, List<List<String>> rows) => pw.TableHelper.fromTextArray(
    headers: head,
    data: rows,
    headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
    cellStyle: const pw.TextStyle(fontSize: 9),
    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
    cellAlignment: pw.Alignment.centerLeft,
  );
  final ranked = r.members.values.toList()..sort((a, b) => b.total.compareTo(a.total));
  final fmt = '${r.from.toIso8601String().substring(0, 10)} – ${r.to.subtract(const Duration(seconds: 1)).toIso8601String().substring(0, 10)}';
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Header(level: 0, text: 'Fronting statistics'),
        pw.Paragraph(text: fmt, style: muted),
        pw.Paragraph(
          text: 'All figures come from recorded fronting logs. Unrecorded time is not inactivity. '
              'Elapsed time counts each moment once; headmate-hours add every fronter\'s time.',
          style: muted,
        ),
        if (sections.contains('summary')) ...[
          pw.Header(level: 1, text: 'System summary'),
          table(['Measure', 'Value'], [
            ['Recorded front time (elapsed)', d(r.elapsed)],
            ['Combined headmate-hours', d(r.headmateHours)],
            ['Solo / shared', '${d(r.solo)} / ${d(r.shared)}'],
            ['Unrecorded time', d(r.gap)],
            ['Sessions', '${r.sessions}'],
            ['Switches', '${r.switches.length} (${r.switchesPerDay.toStringAsFixed(1)} per day)'],
            ['Average / median session', '${d(r.averageSession)} / ${d(r.medianSession)}'],
            ['Longest / shortest session', '${d(r.longestSession)} / ${d(r.shortestSession)}'],
            ['Unique fronters', '${r.uniqueFronters}'],
            ['Logging coverage', pct(r.coverage)],
          ]),
        ],
        if (sections.contains('headmates') && ranked.isNotEmpty) ...[
          pw.Header(level: 1, text: 'Per-headmate statistics'),
          table(
            ['Headmate', 'Time', '% of headmate-hours', 'Sessions', 'Average', 'Shared', 'Days'],
            [
              for (final x in ranked)
                [
                  _name(members, x.memberId),
                  d(x.total),
                  pct(r.headmateHours.inSeconds == 0 ? 0 : x.total.inSeconds / r.headmateHours.inSeconds),
                  '${x.sessions}',
                  d(x.average),
                  d(x.shared),
                  '${x.days.length}',
                ],
            ],
          ),
        ],
        if (sections.contains('switches')) ...[
          pw.Header(level: 1, text: 'Switching'),
          pw.Paragraph(
            text: '${r.switches.length} switches · morning ${r.morningSwitches} · afternoon ${r.afternoonSwitches} · '
                'evening ${r.eveningSwitches} · night ${r.nightSwitches} · status changes (not switches) ${r.statusChanges}',
          ),
          if (r.transitions.isNotEmpty)
            table(['Transition', 'Count'], [
              for (final e in (r.transitions.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(15))
                [e.key.split('>').map((id) => _name(members, id)).join(' → '), '${e.value}'],
            ]),
        ],
        if (sections.contains('cofront')) ...[
          pw.Header(level: 1, text: 'Co-fronting'),
          pw.Paragraph(
            text: 'Shared ${d(r.shared)} · largest group ${r.largestGroup} · average simultaneous ${r.averageSimultaneous.toStringAsFixed(2)}',
          ),
          if (r.combos.isNotEmpty)
            table(['Combination', 'Time', 'Times'], [
              for (final c in (r.combos.values.toList()..sort((a, b) => b.time.compareTo(a.time))).take(15))
                [c.members.map((id) => _name(members, id)).join(' + '), d(c.time), '${c.runs}'],
            ]),
        ],
        if (sections.contains('monthly')) ...[
          pw.Header(level: 1, text: 'Monthly history'),
          table(['Month', 'Front time', 'Sessions', 'Shared'], [
            for (final k in fsMonthsBetween(r.from, r.to))
              [k, d(r.monthElapsed[k] ?? Duration.zero), '${r.monthRuns[k] ?? 0}', d(r.monthShared[k] ?? Duration.zero)],
          ]),
        ],
        if (sections.contains('sessions')) ...[
          pw.Header(level: 1, text: 'Sessions'),
          table(['Headmate', 'Start', 'End', 'Length'], [
            for (final run in ([for (final x in r.members.values) ...x.runs]..sort((a, b) => b.start.compareTo(a.start))).take(500))
              [
                _name(members, run.memberId),
                run.start.toIso8601String().substring(0, 16).replaceFirst('T', ' '),
                run.end.toIso8601String().substring(0, 16).replaceFirst('T', ' '),
                d(run.length),
              ],
          ]),
        ],
      ],
    ),
  );
  return doc.save();
}
