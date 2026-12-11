import 'package:collection/collection.dart';

import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart' show dxShareText;
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Neutral summaries of what was recorded. No diagnosis, predictions, risk
/// scores, streaks or rewards.
class DxInsightsPage extends ConsumerStatefulWidget {
  const DxInsightsPage({super.key});
  @override
  ConsumerState<DxInsightsPage> createState() => _DxInsightsPageState();
}

class _DxInsightsPageState extends ConsumerState<DxInsightsPage> {
  int _days = 30;
  String _tab = 'overview';

  @override
  Widget build(BuildContext context) {
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final now = DateTime.now();
    final from = dxDay(now).subtract(Duration(days: _days - 1));
    final list = [
      for (final e in ref.watch(dxEntriesProvider))
        if (!e.sortTime.isBefore(from)) e,
    ];
    final enough = list.length >= dxMinForInsights;
    final charts = s.showCharts && !(s.lowStim && s.lowStimHideCharts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'overview', label: tr(context, 'Overview', 'Resumen')),
            PrismSegment(value: 'patterns', label: tr(context, 'Patterns', 'Patrones')),
            PrismSegment(value: 'context', label: tr(context, 'Context', 'Contexto')),
            PrismSegment(value: 'reports', label: tr(context, 'Reports', 'Informes')),
          ],
          selected: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final d in const [7, 30, 90, 365])
              PrismChip(
                label: d == 365 ? tr(context, 'Year', 'Año') : tr(context, '$d days', '$d días'),
                selected: _days == d,
                onTap: () => setState(() => _days = d),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (!enough)
          DxPanel(
            child: DxEmpty(
              title: tr(context, 'Not enough data yet', 'Aún no hay suficientes datos'),
              body: tr(
                context,
                'Insights appear after at least $dxMinForInsights entries in this period (${list.length} so far). Logging is never required.',
                'Los patrones aparecen con al menos $dxMinForInsights entradas en este periodo (${list.length} hasta ahora). Registrar nunca es obligatorio.',
              ),
            ),
          )
        else
          SectionSwitcher(
            id: _tab,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...switch (_tab) {
                  'patterns' => _patterns(list, es, charts, s),
                  'context' => _context(list, es, charts, s),
                  'reports' => _reports(list, es, s),
                  _ => _overview(list, es, charts, s, from),
                },
              ],
            ),
          ),
        const SizedBox(height: 6),
        DxHint(
          tr(
            context,
            'Based only on what was logged. Days without entries are unknown, not empty.',
            'Basado solo en lo registrado. Los días sin entradas son desconocidos, no vacíos.',
          ),
          icon: Icons.info_outline,
        ),
      ],
    );
  }

  List<Widget> _overview(List<DxEntry> list, bool es, bool charts, DxSettings s, DateTime from) {
    final weeks = <DateTime, int>{};
    for (final e in list) {
      final d = dxDay(e.sortTime);
      final w = d.subtract(Duration(days: d.weekday - 1));
      weeks[w] = (weeks[w] ?? 0) + 1;
    }
    final firstW = from.subtract(Duration(days: from.weekday - 1));
    final wkeys = <DateTime>[];
    for (var w = firstW; !w.isAfter(DateTime.now()); w = DateTime(w.year, w.month, w.day + 7)) {
      wkeys.add(w);
    }
    final durations = [for (final e in list) ?e.durationAt(DateTime.now())];
    final median = durations.isEmpty ? null : (durations..sort())[durations.length ~/ 2];
    final withIntensity = list.where((e) => (e.intensity ?? 0) > 0).length;
    return [
      DxBlock(
        id: 'in.summary',
        title: tr(context, 'In this period', 'En este periodo'),
        icon: Icons.summarize_outlined,
        collapsible: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _line(
              tr(context, 'Entries logged', 'Entradas registradas'),
              s.showNumbers ? '${list.length}' : null,
            ),
            _line(
              tr(context, 'Days with at least one entry', 'Días con al menos una entrada'),
              s.showNumbers ? '${list.map((e) => dxDay(e.sortTime)).toSet().length}' : null,
            ),
            if (median != null)
              _line(
                tr(context, 'Typical length (where recorded)', 'Duración típica (si se registró)'),
                dxDuration(median, es: es),
              ),
            _line(
              tr(context, 'Entries with an intensity', 'Entradas con intensidad'),
              s.showNumbers ? '$withIntensity' : null,
            ),
          ],
        ),
      ),
      if (charts && wkeys.length > 1)
        DxBlock(
          id: 'in.trend',
          title: tr(context, 'Entries per week', 'Entradas por semana'),
          icon: Icons.bar_chart,
          child: _Columns(
            values: [for (final w in wkeys) (weeks[w] ?? 0).toDouble()],
            labels: [for (final w in wkeys) '${w.day}/${w.month}'],
            showNumbers: s.showNumbers,
          ),
        ),
      if (charts)
        DxBlock(
          id: 'in.tod',
          title: tr(context, 'Time of day (exact times only)', 'Hora del día (solo horas exactas)'),
          icon: Icons.schedule,
          child: _timeOfDay(list, es, s),
        ),
    ];
  }

  Widget _timeOfDay(List<DxEntry> list, bool es, DxSettings s) {
    final buckets = {'night': 0, 'morning': 0, 'afternoon': 0, 'evening': 0};
    for (final e in list) {
      if (e.startCertainty != DxCertainty.exact || e.start == null) continue;
      final h = e.start!.hour;
      final k = h < 6 ? 'night' : (h < 12 ? 'morning' : (h < 18 ? 'afternoon' : 'evening'));
      buckets[k] = buckets[k]! + 1;
    }
    final labels = {
      'night': tr(context, 'Night', 'Noche'),
      'morning': tr(context, 'Morning', 'Mañana'),
      'afternoon': tr(context, 'Afternoon', 'Tarde'),
      'evening': tr(context, 'Evening', 'Noche temprana'),
    };
    return _Bars(
      items: [for (final b in buckets.entries) (labels[b.key]!, b.value)],
      showNumbers: s.showNumbers,
    );
  }

  List<Widget> _patterns(List<DxEntry> list, bool es, bool charts, DxSettings s) {
    final choices = dxChoices(ref, context);
    final snap = <String, String>{for (final e in list) ...e.labels};
    final exp = dxCounts(list.map((e) => e.experiences)).take(10).toList();
    final custom = ref.watch(dxCustomDescriptorsProvider);
    String catOf(String k) =>
        dxBuiltInDescriptors.firstWhereOrNull((d) => d.key == k)?.cat ??
        custom.firstWhereOrNull((d) => d.key == k)?.category ??
        'gen';
    final cats = dxCounts(list.map((e) => e.experiences.map(catOf).toList())).toList();
    final names = ref.watch(dxMemberNamesProvider);
    final who = dxCounts(list.map((e) => e.members)).take(8).toList();
    final measures = <String, List<double>>{};
    for (final e in list) {
      for (final m in e.measures.entries) {
        (measures[m.key] ??= []).add(m.value);
      }
    }
    final steps = dxScaleSteps(s.scale, es, s.customScale);
    final intensity = <String, int>{};
    for (final e in list) {
      if (e.intensity == null) continue;
      final label = dxIntensityText(e, es: es);
      intensity[label] = (intensity[label] ?? 0) + 1;
    }
    return [
      DxBlock(
        id: 'in.exp',
        title: tr(context, 'Most often logged experiences', 'Experiencias registradas con más frecuencia'),
        icon: Icons.cloud_outlined,
        child: _Bars(
          items: [for (final (k, n) in exp) (dxLabel(k, choices, snapshot: snap, es: es), n)],
          showNumbers: s.showNumbers,
        ),
      ),
      DxBlock(
        id: 'in.cats',
        title: tr(context, 'By category', 'Por categoría'),
        icon: Icons.category_outlined,
        child: _Bars(
          items: [for (final (k, n) in cats) (dxCategory(k).label(es), n)],
          showNumbers: s.showNumbers,
        ),
      ),
      if (intensity.isNotEmpty && s.showNumbers)
        DxBlock(
          id: 'in.int',
          title: tr(context, 'Intensity as logged', 'Intensidad registrada'),
          icon: Icons.speed,
          child: _Bars(
            items: [
              for (final l in [...steps, es ? 'No sé' : 'Unsure'])
                if (intensity[l] != null) (l, intensity[l]!),
              for (final e in intensity.entries)
                if (!steps.contains(e.key) && e.key != (es ? 'No sé' : 'Unsure')) (e.key, e.value),
            ],
            showNumbers: s.showNumbers,
          ),
        ),
      if (measures.isNotEmpty && s.showNumbers)
        DxBlock(
          id: 'in.measures',
          title: tr(context, 'Measures (each on its own)', 'Medidas (cada una por separado)'),
          icon: Icons.tune,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in dxMeasures)
                if (measures[m.key] case final v?)
                  _line(
                    es ? m.es : m.en,
                    tr(
                      context,
                      'avg ${(v.sum / v.length).toStringAsFixed(1)}/10 · ${v.length} logged',
                      'media ${(v.sum / v.length).toStringAsFixed(1)}/10 · ${v.length} registros',
                    ),
                  ),
              const SizedBox(height: 4),
              DxHint(
                tr(
                  context,
                  'These are never combined into one score.',
                  'Nunca se combinan en una sola puntuación.',
                ),
              ),
            ],
          ),
        ),
      if (who.isNotEmpty)
        DxBlock(
          id: 'in.who',
          title: tr(context, 'Headmates noted', 'Headmates anotados'),
          icon: Icons.people_outline,
          child: _Bars(items: [for (final (k, n) in who) (names[k] ?? '?', n)], showNumbers: s.showNumbers),
        ),
    ];
  }

  List<Widget> _context(List<DxEntry> list, bool es, bool charts, DxSettings s) {
    String label(String k) => k.startsWith('t:')
        ? k.substring(2)
        : (dxContexts.firstWhereOrNull((c) => c.key == k)?.let4((c) => es ? c.es : c.en) ?? k);
    final along = dxCounts(list.map((e) => e.context)).take(10).toList();
    final contrib = dxCounts(list.map((e) => e.contributing)).take(10).toList();
    final fb = ref.watch(dxFeedbackProvider);
    final acts = ref.watch(dxActivitiesProvider((es: es, all: true)));
    final helped = <String, Map<String, int>>{};
    for (final f in fb) {
      (helped[f.activity] ??= {})[f.feedback] = (helped[f.activity]![f.feedback] ?? 0) + 1;
    }
    return [
      DxBlock(
        id: 'in.along',
        title: tr(context, 'Happened alongside', 'Ocurrió a la vez'),
        icon: Icons.place_outlined,
        child: along.isEmpty
            ? DxHint(
                tr(
                  context,
                  'No context recorded in this period.',
                  'Sin contexto registrado en este periodo.',
                ),
              )
            : _Bars(items: [for (final (k, n) in along) (label(k), n)], showNumbers: s.showNumbers),
      ),
      DxBlock(
        id: 'in.contrib',
        title: tr(context, 'You noted as possibly contributing', 'Anotaste como posible influencia'),
        icon: Icons.link,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (contrib.isEmpty)
              DxHint(tr(context, 'Nothing noted in this period.', 'Nada anotado en este periodo.'))
            else
              _Bars(items: [for (final (k, n) in contrib) (label(k), n)], showNumbers: s.showNumbers),
            const SizedBox(height: 6),
            DxHint(
              tr(
                context,
                'Your own observations. Prism doesn’t decide causes.',
                'Tus propias observaciones. Prism no decide causas.',
              ),
            ),
          ],
        ),
      ),
      if (helped.isNotEmpty && s.showGroundingHistory)
        DxBlock(
          id: 'in.grounding',
          title: tr(context, 'Grounding notes', 'Notas de anclaje'),
          icon: Icons.spa_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final h in helped.entries)
                _line(
                  acts.firstWhereOrNull((a) => a.key == h.key)?.title ?? h.key,
                  h.value.entries
                      .map(
                        (e) =>
                            '${dxFeedback[e.key]?.let4((f) => es ? f.$2 : f.$1) ?? e.key}${s.showNumbers ? ' ${e.value}' : ''}',
                      )
                      .join(' · '),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _reports(List<DxEntry> list, bool es, DxSettings s) => [
    DxBlock(
      id: 'in.reports',
      title: tr(context, 'Summary to share', 'Resumen para compartir'),
      icon: Icons.description_outlined,
      collapsible: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DxHint(
            tr(
              context,
              'Create a plain summary of this period to bring to an appointment or keep for yourself. You choose whether private entries are included.',
              'Crea un resumen de este periodo para llevar a una cita o guardarlo. Tú eliges si incluir las entradas privadas.',
            ),
          ),
          const SizedBox(height: 10),
          PrismButton(
            label: tr(context, 'Create summary', 'Crear resumen'),
            icon: Icons.ios_share,
            tone: PrismButtonTone.filled,
            onPressed: () => dxShareSummary(context, ref, list, _days),
          ),
        ],
      ),
    ),
  ];

  Widget _line(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        if (value != null) Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );
}

extension _Let4<T> on T {
  R let4<R>(R Function(T) f) => f(this);
}

/// Neutral summary text of a period.
Future<void> dxShareSummary(BuildContext context, WidgetRef ref, List<DxEntry> list, int days) async {
  final es = dxEs(context);
  final choices = ref.read(dxChoicesProvider(es));
  final names = ref.read(dxMemberNamesProvider);
  var entries = list;
  final priv = list.where((e) => e.isPrivate).length;
  if (priv > 0) {
    final include = await PrismDialog.confirm(
      context: context,
      title: tr(context, 'Include private entries?', '¿Incluir entradas privadas?'),
      message: tr(context, '$priv entries are private.', '$priv entradas son privadas.'),
      confirmLabel: tr(context, 'Include', 'Incluir'),
      cancelLabel: tr(context, 'Leave out', 'Excluir'),
    );
    entries = include
        ? list
        : [
            for (final e in list)
              if (!e.isPrivate) e,
          ];
  }
  final snap = <String, String>{for (final e in entries) ...e.labels};
  final b = StringBuffer()
    ..writeln(es ? 'Resumen de los últimos $days días' : 'Summary of the last $days days')
    ..writeln(
      es
          ? 'Solo lo registrado; los días sin entradas son desconocidos.'
          : 'Only what was logged; days without entries are unknown.',
    )
    ..writeln()
    ..writeln('${es ? 'Entradas' : 'Entries'}: ${entries.length}')
    ..writeln(
      '${es ? 'Días con entradas' : 'Days with entries'}: ${entries.map((e) => dxDay(e.sortTime)).toSet().length}',
    )
    ..writeln();
  final exp = dxCounts(entries.map((e) => e.experiences)).take(8);
  if (exp.isNotEmpty) {
    b.writeln(es ? 'Experiencias más registradas:' : 'Most logged experiences:');
    for (final (k, n) in exp) {
      b.writeln('  • ${dxLabel(k, choices, snapshot: snap, es: es)} ($n)');
    }
    b.writeln();
  }
  final who = dxCounts(entries.map((e) => e.members)).take(8);
  if (who.isNotEmpty) {
    b.writeln(es ? 'Headmates anotados:' : 'Headmates noted:');
    for (final (k, n) in who) {
      b.writeln('  • ${names[k] ?? '?'} ($n)');
    }
  }
  if (!context.mounted) return;
  await PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Summary', 'Resumen'),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(b.toString()),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(ctx, 'Share or export', 'Compartir o exportar'),
            icon: Icons.ios_share,
            tone: PrismButtonTone.filled,
            onPressed: () async {
              Navigator.of(ctx).pop();
              await dxShareText(context, b.toString());
            },
          ),
        ],
      ),
    ),
  );
}

/// Horizontal bars with a label, most first.
class _Bars extends StatelessWidget {
  const _Bars({required this.items, required this.showNumbers});
  final List<(String, int)> items;
  final bool showNumbers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    if (items.isEmpty) return DxHint(tr(context, 'Nothing recorded.', 'Nada registrado.'));
    final max = items.map((i) => i.$2).max;
    return Column(
      children: [
        for (final (label, n) in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              label: '$label: $n',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      if (showNumbers) Text('$n', style: theme.textTheme.labelLarge),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: max == 0 ? 0 : n / max,
                      minHeight: 8,
                      backgroundColor: c.onSurface.withValues(alpha: 0.08),
                      color: c.primary.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Vertical columns for a short series.
class _Columns extends StatelessWidget {
  const _Columns({required this.values, required this.labels, required this.showNumbers});
  final List<double> values;
  final List<String> labels;
  final bool showNumbers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final max = values.isEmpty ? 0 : values.max;
    final step = (labels.length / 8).ceil().clamp(1, 100);
    return SizedBox(
      height: 140,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, v) in values.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showNumbers && v > 0 && values.length <= 14)
                      Text(v.round().toString(), style: theme.textTheme.labelSmall),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: max == 0 ? 0.02 : (v / max).clamp(0.02, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: v == 0
                                ? c.onSurface.withValues(alpha: 0.08)
                                : c.primary.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i % step == 0 ? labels[i] : '',
                      style: theme.textTheme.labelSmall,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
