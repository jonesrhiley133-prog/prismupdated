import 'package:collection/collection.dart';

import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_grounding.dart';
import 'package:prism_plurality/features/dissociation/dx_log.dart';
import 'package:prism_plurality/features/dissociation/dx_screen.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/dissociation/dx_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Overview: a vertical stack of sections the user can reorder, resize,
/// hide and restore.
class DxOverview extends ConsumerWidget {
  const DxOverview({super.key, required this.open});
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dxSettingsProvider);
    final ongoing = ref.watch(dxOngoingProvider);
    final sections = [
      for (final k in s.overviewOrder)
        if (!s.overviewHidden.contains(k) &&
            !(s.hideHistory && (k == 'week' || k == 'recent' || k == 'patterns')) &&
            !(s.lowStim && s.lowStimHideCharts && k == 'patterns') &&
            !(k == 'timer' && ongoing.isEmpty) &&
            !(k == 'note' && !s.showNote))
          k,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in sections) _section(context, ref, k, s.overviewSizes[k] == 'compact'),
        const SizedBox(height: 4),
        Center(
          child: PrismButton(
            label: tr(context, 'Customize overview', 'Personalizar resumen'),
            icon: Icons.tune,
            onPressed: () => showDxOverviewCustomizer(context),
          ),
        ),
      ],
    );
  }

  Widget _section(BuildContext context, WidgetRef ref, String k, bool compact) => switch (k) {
    'checkin' => _CheckIn(compact: compact),
    'timer' => const _Timer(),
    'week' => _Week(compact: compact, open: open),
    'recent' => _Recent(compact: compact, open: open),
    'grounding' => _Grounding(compact: compact, open: open),
    'patterns' => _Patterns(open: open),
    'note' => const _Note(),
    _ => const SizedBox.shrink(),
  };
}

String _title(BuildContext context, String k) {
  final t = dxOverviewSections[k];
  return t == null ? k : tr(context, t.$1, t.$2);
}

class _CheckIn extends ConsumerWidget {
  const _CheckIn({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final es = dxEs(context);
    Widget option(String key, String label) => PrismChip(
      label: label,
      selected: false,
      onTap: () => showDxLog(context, mode: 'quick', initial: [key]),
    );
    return DxBlock(
      id: 'ov.checkin',
      title: tr(context, 'How are things right now?', '¿Cómo va todo ahora?'),
      icon: Icons.self_improvement,
      collapsible: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[
            Text(
              tr(
                context,
                'Log as much or as little as you like. Only the experience is needed.',
                'Registra tanto o tan poco como quieras. Solo hace falta la experiencia.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              option('gen.off', tr(context, 'Something feels off', 'Algo no va bien')),
              option('gen.unsure', tr(context, "I'm not sure", 'No estoy seguro')),
              PrismChip(
                label: tr(context, 'Log now, describe later', 'Registrar ahora, describir después'),
                selected: false,
                onTap: () async {
                  await ref
                      .read(dxActionsProvider)
                      .save(
                        DxDraft(start: DateTime.now(), describeLater: true),
                        mode: 'quick',
                        status: 'draft',
                        choices: ref.read(dxChoicesProvider(es)),
                      );
                  if (context.mounted) {
                    PrismToast.show(
                      context,
                      message: tr(
                        context,
                        'Time saved. Describe it whenever you like.',
                        'Hora guardada. Descríbelo cuando quieras.',
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DxAction(
                  icon: Icons.bolt,
                  label: tr(context, 'Quick log', 'Registro rápido'),
                  primary: true,
                  onTap: () => showDxLog(context, mode: 'quick'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DxAction(
                  icon: Icons.timer_outlined,
                  label: tr(context, 'Start timer', 'Temporizador'),
                  onTap: () => startDxTimer(context, ref),
                ),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DxAction(
                    icon: Icons.list_alt,
                    label: tr(context, 'Detailed', 'Detallado'),
                    onTap: () => showDxLog(context, mode: 'detailed'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DxAction(
                    icon: Icons.history,
                    label: tr(context, 'From earlier', 'De antes'),
                    onTap: () => showDxLog(context, mode: 'retro'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Timer extends ConsumerWidget {
  const _Timer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(dxOngoingProvider);
    if (running.isEmpty) return const SizedBox.shrink();
    return DxBlock(
      id: 'ov.timer',
      title: _title(context, 'timer'),
      icon: Icons.timer_outlined,
      child: DxTimerPanel(id: running.first.id),
    );
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.compact, required this.open});
  final bool compact;
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final days = dxByDay(ref.watch(dxEntriesProvider), DateTime.now());
    final maxN = days.map((d) => d.$2.length).fold(0, (a, b) => a > b ? a : b);
    return DxBlock(
      id: 'ov.week',
      title: _title(context, 'week'),
      icon: Icons.calendar_view_week,
      trailing: PrismIconButton(
        icon: Icons.open_in_new,
        tooltip: tr(context, 'Open timeline', 'Abrir línea de tiempo'),
        size: 36,
        onPressed: () => open(DxPage.timeline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (day, list) in days)
                Expanded(
                  child: Semantics(
                    label: '${DateFormatShim.weekday(day, es)}: ${list.length}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: list.isEmpty ? null : () => showDxDay(context, day),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                        child: Column(
                          children: [
                            SizedBox(
                              height: compact ? 36 : 64,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: list.isEmpty
                                    ? Container(
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: c.onSurface.withValues(alpha: 0.10),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      )
                                    : FractionallySizedBox(
                                        heightFactor: maxN == 0 ? 0 : (0.25 + 0.75 * list.length / maxN),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: c.primary.withValues(alpha: 0.55),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              DateFormatShim.weekday(day, es),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: dxDay(DateTime.now()) == day ? FontWeight.w800 : null,
                              ),
                            ),
                            if (s.showNumbers && !compact)
                              Text(list.isEmpty ? ' ' : '${list.length}', style: theme.textTheme.labelSmall),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          DxHint(
            tr(
              context,
              'A day with no entries only means nothing was logged.',
              'Un día sin entradas solo significa que no se registró nada.',
            ),
          ),
        ],
      ),
    );
  }
}

/// Short weekday names without pulling in a date formatter per bar.
abstract final class DateFormatShim {
  static const _en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _es = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  static String weekday(DateTime d, bool es) => (es ? _es : _en)[d.weekday - 1];
}

class _Recent extends ConsumerWidget {
  const _Recent({required this.compact, required this.open});
  final bool compact;
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(dxEntriesProvider);
    final drafts = ref.watch(dxDraftsProvider);
    final n = compact ? 3 : 5;
    return DxBlock(
      id: 'ov.recent',
      title: _title(context, 'recent'),
      icon: Icons.history,
      trailing: entries.length > n
          ? PrismButton(
              label: tr(context, 'See all', 'Ver todo'),
              density: PrismControlDensity.compact,
              onPressed: () => open(DxPage.timeline),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (drafts.isNotEmpty) ...[
            DxInset(
              onTap: () => open(DxPage.log),
              child: Row(
                children: [
                  const Icon(Icons.drafts_outlined, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        drafts.length == 1
                            ? '1 draft to finish when you like'
                            : '${drafts.length} drafts to finish when you like',
                        drafts.length == 1
                            ? '1 borrador para cuando quieras'
                            : '${drafts.length} borradores para cuando quieras',
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (entries.isEmpty)
            DxEmpty(
              title: tr(context, 'Nothing logged yet', 'Aún no hay registros'),
              body: tr(
                context,
                'Entries you save will appear here.',
                'Las entradas que guardes aparecerán aquí.',
              ),
            )
          else
            for (final e in entries.take(n)) ...[
              DxEntryTile(entry: e, onTap: () => showDxEntry(context, e.id)),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _Grounding extends ConsumerWidget {
  const _Grounding({required this.compact, required this.open});
  final bool compact;
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = dxEs(context);
    final s = ref.watch(dxSettingsProvider);
    final acts = ref.watch(dxActivitiesProvider((es: es, all: false))).take(compact ? 2 : 4).toList();
    return DxBlock(
      id: 'ov.grounding',
      title: _title(context, 'grounding'),
      icon: Icons.spa_outlined,
      trailing: PrismButton(
        label: tr(context, 'All', 'Todo'),
        density: PrismControlDensity.compact,
        onPressed: () => open(DxPage.grounding),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth > 520 ? 4 : 2;
          final w = (box.maxWidth - (cols - 1) * 8) / cols;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in acts)
                SizedBox(
                  width: w,
                  child: DxInset(
                    onTap: () => showDxActivity(context, a.key),
                    child: Row(
                      children: [
                        Icon(dxActivityIcon(a), size: 22, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            a.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        if (s.groundingFavorites.contains(a.key)) const Icon(Icons.star_rounded, size: 16),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Patterns extends ConsumerWidget {
  const _Patterns({required this.open});
  final void Function(DxPage) open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = dxEs(context);
    final now = DateTime.now();
    final recent = [
      for (final e in ref.watch(dxEntriesProvider))
        if (e.sortTime.isAfter(now.subtract(const Duration(days: 30)))) e,
    ];
    final choices = dxChoices(ref, context);
    final s = ref.watch(dxSettingsProvider);
    final top = dxCounts(recent.map((e) => e.experiences)).take(3).toList();
    final snap = <String, String>{for (final e in recent) ...e.labels};
    return DxBlock(
      id: 'ov.patterns',
      title: _title(context, 'patterns'),
      subtitle: tr(context, 'Last 30 days, from what you logged', 'Últimos 30 días, según lo registrado'),
      icon: Icons.insights_outlined,
      child: recent.length < dxMinForInsights
          ? DxHint(
              tr(
                context,
                'Not enough entries yet to say anything. That’s completely fine.',
                'Aún no hay suficientes entradas para decir algo. Está bien.',
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(context, 'Most often logged', 'Registrado con más frecuencia'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                for (final (k, n) in top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(dxLabel(k, choices, snapshot: snap, es: es)),
                        ),
                        if (s.showNumbers)
                          Text(
                            tr(context, '$n of ${recent.length}', '$n de ${recent.length}'),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: tr(context, 'Open insights', 'Abrir patrones'),
                    density: PrismControlDensity.compact,
                    onPressed: () => open(DxPage.insights),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Note extends ConsumerWidget {
  const _Note();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dxSettingsProvider);
    final theme = Theme.of(context);
    Future<void> edit() async {
      final c = TextEditingController(text: s.personalNote ?? '');
      final v = await PrismDialog.show<String>(
        context: context,
        title: tr(context, 'Personal note', 'Nota personal'),
        builder: (ctx) => PrismTextField(controller: c, maxLines: 6, minLines: 3, autofocus: true),
        actions: [
          Builder(
            builder: (ctx) => PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(c.text),
            ),
          ),
        ],
      );
      if (v != null) {
        await ref.read(dxActionsProvider).saveSettings({'note': v.trim().isEmpty ? null : v.trim()});
      }
    }

    return DxBlock(
      id: 'ov.note',
      title: _title(context, 'note'),
      icon: Icons.sticky_note_2_outlined,
      trailing: PrismIconButton(
        icon: Icons.edit_outlined,
        tooltip: tr(context, 'Edit', 'Editar'),
        size: 36,
        onPressed: edit,
      ),
      child: s.personalNote == null
          ? DxHint(
              tr(
                context,
                'A reminder to yourself, like “You’ve felt this before and it passed.”',
                'Un recordatorio para ti, como «Ya lo has sentido antes y pasó».',
              ),
            )
          : Text(s.personalNote!, style: theme.textTheme.bodyLarge),
    );
  }
}

// ── Customizer ───────────────────────────────────────────────────────────────

Future<void> showDxOverviewCustomizer(BuildContext context) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Customize overview', 'Personalizar resumen'),
  subtitle: tr(
    context,
    'Drag to reorder. Hidden sections can be restored any time.',
    'Arrastra para ordenar. Puedes restaurar lo oculto cuando quieras.',
  ),
  builder: (ctx) => const _Customizer(),
);

class _Customizer extends ConsumerWidget {
  const _Customizer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dxSettingsProvider);
    final a = ref.read(dxActionsProvider);
    final order = s.overviewOrder;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (from, to) {
            final l = [...order];
            final x = l.removeAt(from);
            l.insert(to > from ? to - 1 : to, x);
            a.saveSettings({'ovOrder': l});
          },
          children: [
            for (final (i, k) in order.indexed)
              Padding(
                key: ValueKey(k),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: DxInset(
                  padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(padding: EdgeInsets.all(10), child: Icon(Icons.drag_indicator)),
                      ),
                      Expanded(child: Text(_title(context, k))),
                      if (k != 'timer' && k != 'note' && k != 'patterns')
                        PrismIconButton(
                          icon: s.overviewSizes[k] == 'compact' ? Icons.unfold_more : Icons.unfold_less,
                          tooltip: s.overviewSizes[k] == 'compact'
                              ? tr(context, 'Make larger', 'Agrandar')
                              : tr(context, 'Make compact', 'Compactar'),
                          size: 36,
                          onPressed: () => a.saveSettings({
                            'ovSize': {
                              ...s.overviewSizes,
                              k: s.overviewSizes[k] == 'compact' ? 'large' : 'compact',
                            },
                          }),
                        ),
                      Switch(
                        value: !s.overviewHidden.contains(k),
                        onChanged: (v) {
                          final h = {...s.overviewHidden};
                          v ? h.remove(k) : h.add(k);
                          a.saveSettings({'ovHide': h.toList()});
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: PrismButton(
            label: tr(context, 'Restore default layout', 'Restaurar diseño original'),
            icon: Icons.restart_alt,
            onPressed: () => a.saveSettings({'ovOrder': null, 'ovHide': null, 'ovSize': null}),
          ),
        ),
        if (order.firstWhereOrNull((k) => k == 'timer') != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: DxHint(
              tr(
                context,
                'The timer section only shows while a timer is running.',
                'La sección del temporizador solo aparece mientras está en marcha.',
              ),
            ),
          ),
      ],
    );
  }
}
