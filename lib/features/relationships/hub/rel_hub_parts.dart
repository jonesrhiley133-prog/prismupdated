import 'package:prism_plurality/shared/widgets/prism_reveal.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/relationships/hub/rel_editor.dart';
import 'package:prism_plurality/features/relationships/hub/rel_map.dart';
import 'package:prism_plurality/features/relationships/hub/rel_model.dart';
import 'package:prism_plurality/features/relationships/hub/rel_profile.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ───────────────────────── Shared helpers ─────────────────────────

const relDirectoryLayouts = ['compact', 'detailed', 'visual'];

String relDirectoryLayoutLabel(BuildContext c, String k) => switch (k) {
  'compact' => tr(c, 'Compact', 'Compacto'),
  'visual' => tr(c, 'Visual', 'Visual'),
  _ => tr(c, 'Detailed', 'Detallado'),
};

String relArrangementLabel(BuildContext c, String k) => switch (k) {
  'circle' => tr(c, 'Circle', 'Círculo'),
  'clusters' => tr(c, 'Clusters', 'Grupos'),
  _ => tr(c, 'Organic', 'Orgánico'),
};

/// A colour per status (always shown next to its name).
Color relStatusColor(ThemeData theme, String status) => switch (status) {
  'active' => theme.colorScheme.primary,
  'close' => const Color(0xFF5E9E6E),
  'exploring' => const Color(0xFF9C86C9),
  'distant' => const Color(0xFF7FA7D6),
  'complicated' => const Color(0xFFDB8A4E),
  'paused' => const Color(0xFFB5ADA5),
  'ended' => theme.colorScheme.outline,
  _ => theme.colorScheme.outline,
};

/// Short relative time: today, yesterday, 3d ago, 2w ago, or a date.
String relAgo(BuildContext context, DateTime at, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(at.year, at.month, at.day)).inDays;
  if (days <= 0) return tr(context, 'today', 'hoy');
  if (days == 1) return tr(context, 'yesterday', 'ayer');
  if (days < 7) return tr(context, '${days}d ago', 'hace $days d');
  if (days < 60) {
    final w = days ~/ 7;
    return tr(context, '${w}w ago', 'hace $w sem');
  }
  return DateFormat.yMMMd(context.dateLocale).format(at);
}

/// The colour that represents a relationship (its first category).
Color relMainColor(Rel r, RelSettings s) {
  final cats = relCategoriesOf(r, s);
  return Color(s.categoryColor(cats.isEmpty ? 'other' : cats.first));
}

/// Display names for a relationship's two sides.
(String, String) relNames(WidgetRef ref, Rel r) {
  final alters = ref.watch(relAlterIndexProvider);
  final prefer = ref.watch(memberNamePreferDisplayProvider);
  String n(Member? m, String? fb) =>
      m?.effectiveName(preferDisplayName: prefer) ?? fb ?? '—';
  return (n(alters[r.a], null), n(alters[r.b], r.otherName));
}

/// Two profile pictures overlapping, ringed in the relationship's colour.
class RelPairAvatars extends ConsumerWidget {
  const RelPairAvatars({
    super.key,
    required this.rel,
    this.size = 36,
    this.ring,
  });
  final Rel rel;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final alters = ref.watch(relAlterIndexProvider);
    final a = alters[rel.a], b = alters[rel.b];
    final border = ring ?? theme.colorScheme.surface;
    Widget ringed(Widget child) => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: prismRound(context),
        color: theme.colorScheme.surface,
        border: Border.all(color: border, width: 2),
      ),
      child: child,
    );
    Widget other() => b != null
        ? relAvatar(ref, b, size)
        : PrismCircleAvatar(
            radius: size / 2,
            child: Icon(PhosphorIcons.user(), size: size * 0.45),
          );
    final step = size * 0.62;
    final box = size + 8;
    return SizedBox(
      width: box + step,
      height: box,
      child: Stack(
        children: [
          if (a != null)
            Positioned(left: 0, child: ringed(relAvatar(ref, a, size))),
          Positioned(left: step, child: ringed(other())),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: prismRound(context),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: c),
            const SizedBox(width: 4),
          ] else ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: c,
                borderRadius: prismRound(context),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Status as a coloured pill.
class RelStatusPill extends StatelessWidget {
  const RelStatusPill({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext context) => _Pill(
    relStatusText(context, status),
    color: relStatusColor(Theme.of(context), status),
  );
}

/// What an activity entry says, in a few words.
String relActivityText(BuildContext context, RelActivity a, RelSettings s) {
  String labels(List<String> l) =>
      l.map((x) => labelText(context, x, s)).join(', ');
  switch (a.type) {
    case 'change':
      final c = a.change!;
      return switch (c.kind) {
        'created' => tr(
          context,
          'Relationship documented',
          'Relación documentada',
        ),
        'labels' => [
          if (c.added.isNotEmpty)
            tr(
              context,
              'Added ${labels(c.added)}',
              'Añadido: ${labels(c.added)}',
            ),
          if (c.removed.isNotEmpty)
            tr(
              context,
              'Removed ${labels(c.removed)}',
              'Quitado: ${labels(c.removed)}',
            ),
        ].join(' · '),
        'status' => tr(
          context,
          'Status: ${relStatusText(context, c.from ?? '')} → ${relStatusText(context, c.to ?? '')}',
          'Estado: ${relStatusText(context, c.from ?? '')} → ${relStatusText(context, c.to ?? '')}',
        ),
        'confidence' => tr(
          context,
          'Now ${relConfidenceText(context, c.to ?? '').toLowerCase()} (was ${relConfidenceText(context, c.from ?? '').toLowerCase()})',
          'Ahora ${relConfidenceText(context, c.to ?? '').toLowerCase()} (antes ${relConfidenceText(context, c.from ?? '').toLowerCase()})',
        ),
        'title' =>
          (c.to ?? '').trim().isEmpty
              ? tr(context, 'Title removed', 'Título quitado')
              : tr(context, 'Renamed “${c.to}”', 'Renombrada «${c.to}»'),
        'privacy' =>
          c.to == 'private'
              ? tr(context, 'Made private', 'Ahora privada')
              : tr(context, 'No longer private', 'Ya no es privada'),
        _ => tr(context, 'Changed', 'Cambio'),
      };
    case 'event':
      final r = a.record!;
      final cat = r.str('category');
      final head = cat == null
          ? tr(context, 'Timeline event', 'Evento')
          : relEventCategoryText(context, cat);
      return r.title.isEmpty ? head : '$head: ${r.title}';
    case 'checkin':
      return tr(context, 'Check-in', 'Registro');
    case 'note':
      final r = a.record!;
      if (r.isPrivate || a.rel?.private == true) {
        return tr(context, 'Private note added', 'Nota privada añadida');
      }
      return r.title.isEmpty
          ? tr(context, 'Note added', 'Nota añadida')
          : tr(context, 'Note: ${r.title}', 'Nota: ${r.title}');
    case 'removed':
      return tr(context, 'Relationship removed', 'Relación eliminada');
  }
  return '';
}

IconData relActivityIcon(RelActivity a) => switch (a.type) {
  'change' => switch (a.change?.kind) {
    'created' => PhosphorIcons.sparkle(),
    'labels' => PhosphorIcons.tag(),
    'status' => PhosphorIcons.arrowsLeftRight(),
    'privacy' => PhosphorIcons.lockSimple(),
    _ => PhosphorIcons.pencilSimple(),
  },
  'event' => switch (a.record?.str('category')) {
    'memory' => PhosphorIcons.heart(),
    'milestone' || 'met' || 'friends' => PhosphorIcons.flag(),
    'conflict' => PhosphorIcons.lightning(),
    _ => PhosphorIcons.calendarBlank(),
  },
  'checkin' => PhosphorIcons.checkCircle(),
  'note' => PhosphorIcons.notePencil(),
  'removed' => PhosphorIcons.trash(),
  _ => PhosphorIcons.dot(),
};

// ───────────────────────── Overview ─────────────────────────

/// A one-line summary that opens into counts by category and status.
/// Tapping a count filters the directory.
class RelOverviewPanel extends ConsumerStatefulWidget {
  const RelOverviewPanel({
    super.key,
    required this.filter,
    required this.status,
    required this.onFilter,
    required this.onStatus,
  });
  final String? filter;
  final String? status;
  final ValueChanged<String?> onFilter;
  final ValueChanged<String?> onStatus;

  /// Special filters beyond plain categories.
  static const complicated = '__complicated';
  static const exploring = '__exploring';

  @override
  ConsumerState<RelOverviewPanel> createState() => _RelOverviewPanelState();
}

class _RelOverviewPanelState extends ConsumerState<RelOverviewPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(relSettingsProvider);
    final rels = ref.watch(relsProvider);
    final stats = RelStats(rels, s);
    final byCat = <String, int>{
      for (final c in s.categories)
        c: rels.where((r) => relCategoriesOf(r, s).contains(c)).length,
    };
    final byStatus = <String, int>{
      for (final st in relStatuses)
        st: rels.where((r) => r.status == st).length,
    };
    final catTotal = byCat.values.fold<int>(0, (a, b) => a + b);
    final activity = ref.watch(relActivityProvider);
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final recent = activity.where((a) => a.at.isAfter(weekAgo)).length;

    return PrismSurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: prismCorners(context, PrismTokens.radiusMedium),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        PhosphorIcons.graph(),
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: tr(
                                  context,
                                  '${stats.total} relationships',
                                  '${stats.total} relaciones',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: tr(
                                  context,
                                  ' · ${stats.alters} alters connected',
                                  ' · ${stats.alters} alters conectados',
                                ),
                              ),
                              if (recent > 0)
                                TextSpan(
                                  text: tr(
                                    context,
                                    ' · $recent updates this week',
                                    ' · $recent cambios esta semana',
                                  ),
                                ),
                            ],
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Icon(
                        _open
                            ? PhosphorIcons.caretUp()
                            : PhosphorIcons.caretDown(),
                        size: 18,
                        semanticLabel: _open
                            ? tr(
                                context,
                                'Collapse overview',
                                'Contraer resumen',
                              )
                            : tr(context, 'Expand overview', 'Ampliar resumen'),
                      ),
                    ],
                  ),
                  if (catTotal > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: prismRound(context),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: [
                            for (final e in byCat.entries)
                              if (e.value > 0)
                                Expanded(
                                  flex: e.value,
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 2),
                                    color: Color(s.categoryColor(e.key)),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr(context, 'By category', 'Por categoría'),
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e in byCat.entries)
                              _CountChip(
                                label: relCategoryLabel(context, e.key, s),
                                count: e.value,
                                color: Color(s.categoryColor(e.key)),
                                selected: widget.filter == e.key,
                                onTap: () => widget.onFilter(
                                  widget.filter == e.key ? null : e.key,
                                ),
                              ),
                            _CountChip(
                              label: tr(
                                context,
                                'Complicated or uncertain',
                                'Complicadas o inciertas',
                              ),
                              count: stats.complicated,
                              color: relStatusColor(theme, 'complicated'),
                              selected:
                                  widget.filter == RelOverviewPanel.complicated,
                              onTap: () => widget.onFilter(
                                widget.filter == RelOverviewPanel.complicated
                                    ? null
                                    : RelOverviewPanel.complicated,
                              ),
                            ),
                            _CountChip(
                              label: tr(
                                context,
                                'Being explored',
                                'Explorándose',
                              ),
                              count: stats.exploring,
                              color: relStatusColor(theme, 'exploring'),
                              selected:
                                  widget.filter == RelOverviewPanel.exploring,
                              onTap: () => widget.onFilter(
                                widget.filter == RelOverviewPanel.exploring
                                    ? null
                                    : RelOverviewPanel.exploring,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr(context, 'By status', 'Por estado'),
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final e in byStatus.entries)
                              if (e.value > 0)
                                _CountChip(
                                  label: relStatusText(context, e.key),
                                  count: e.value,
                                  color: relStatusColor(theme, e.key),
                                  selected: widget.status == e.key,
                                  onTap: () => widget.onStatus(
                                    widget.status == e.key ? null : e.key,
                                  ),
                                ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr(
                            context,
                            'Tap a count to filter the directory. A relationship with labels in several categories counts in each.',
                            'Toca un número para filtrar el directorio. Una relación con etiquetas de varias categorías cuenta en cada una.',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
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
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $count',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: prismRound(context),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.22)
                : theme.colorScheme.surfaceContainerHigh,
            borderRadius: prismRound(context),
            border: Border.all(
              color: selected ? color : theme.colorScheme.outlineVariant,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: prismRound(context),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 5),
              Text(label, style: theme.textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Legend ─────────────────────────

/// Category colours (tap to show or hide) and line styles, folded away
/// until needed.
class RelMapLegend extends StatefulWidget {
  const RelMapLegend({
    super.key,
    required this.settings,
    required this.hidden,
    required this.onToggle,
  });
  final RelSettings settings;
  final Set<String> hidden;
  final ValueChanged<String> onToggle;
  @override
  State<RelMapLegend> createState() => _RelMapLegendState();
}

class _RelMapLegendState extends State<RelMapLegend> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.settings;
    Widget line(Color c, List<double>? dash, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(24, 8), painter: RelLegendLine(c, dash)),
        const SizedBox(width: 5),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(text, style: theme.textTheme.labelSmall),
        ),
      ],
    );
    return PrismSurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: prismCorners(context, PrismTokens.radiusMedium),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(
                children: [
                  Icon(PhosphorIcons.info(), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    tr(context, 'Legend', 'Leyenda'),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Colour preview while folded.
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      children: [
                        if (!_open)
                          for (final c in s.categories)
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(s.categoryColor(c)).withValues(
                                  alpha: widget.hidden.contains(c) ? 0.25 : 1,
                                ),
                                borderRadius: prismRound(context),
                              ),
                            ),
                      ],
                    ),
                  ),
                  if (widget.hidden.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        tr(
                          context,
                          '${widget.hidden.length} hidden',
                          '${widget.hidden.length} ocultas',
                        ),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  Icon(
                    _open ? PhosphorIcons.caretUp() : PhosphorIcons.caretDown(),
                    size: 16,
                    semanticLabel: _open
                        ? tr(context, 'Collapse legend', 'Contraer leyenda')
                        : tr(context, 'Expand legend', 'Ampliar leyenda'),
                  ),
                ],
              ),
            ),
          ),
          PrismReveal(open: _open, child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      context,
                      'Categories — tap to show or hide on the map',
                      'Categorías: toca para mostrar u ocultar',
                    ),
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in s.categories)
                        PrismChip(
                          label:
                              '${widget.hidden.contains(c) ? '○' : '●'} ${relCategoryLabel(context, c, s)}',
                          selected: !widget.hidden.contains(c),
                          selectedColor: Color(s.categoryColor(c)),
                          onTap: () => widget.onToggle(c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr(context, 'Lines', 'Líneas'),
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      for (final st in relStyles)
                        line(
                          relColor(s, st),
                          relDash(st, 'confirmed'),
                          relStyleText(context, st),
                        ),
                      for (final c in s.customCategories)
                        line(Color(c.color), null, c.name),
                      line(
                        theme.colorScheme.onSurfaceVariant,
                        const [10, 5],
                        tr(context, 'Developing', 'En desarrollo'),
                      ),
                      line(
                        theme.colorScheme.onSurfaceVariant,
                        const [3, 4],
                        tr(
                          context,
                          'Suspected / uncertain',
                          'Sospechada / incierta',
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(PhosphorIcons.arrowRight(), size: 14),
                          const SizedBox(width: 5),
                          Text(
                            tr(
                              context,
                              'Arrow shows direction (parent to child)',
                              'La flecha indica dirección (de madre/padre a hijo)',
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.tertiary,
                              borderRadius: prismRound(context),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            tr(context, 'Fronting now', 'Al frente ahora'),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      context,
                      'Colours can be changed in relationship settings.',
                      'Los colores se cambian en los ajustes de relaciones.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )),
        ],
      ),
    );
  }
}

class RelLegendLine extends CustomPainter {
  RelLegendLine(this.color, this.dash);
  final Color color;
  final List<double>? dash;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (dash == null) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      return;
    }
    var x = 0.0;
    var i = 0;
    while (x < size.width) {
      final seg = dash![i % dash!.length];
      if (i.isEven) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + seg).clamp(0, size.width), y),
          p,
        );
      }
      x += seg;
      i++;
    }
  }

  @override
  bool shouldRepaint(RelLegendLine o) => o.color != color || o.dash != dash;
}

// ───────────────────────── Directory entries ─────────────────────────

/// A relationship in the directory (detailed) or on an alter's profile.
/// Overlapping pictures, title, labels (custom ones marked), status and the
/// latest activity; [expandable] adds an inline profile.
class RelCard extends ConsumerStatefulWidget {
  const RelCard({
    super.key,
    required this.rel,
    this.interactions = 0,
    this.onTap,
    this.viewer,
    this.expandable = false,
  });
  final Rel rel;
  final int interactions;
  final VoidCallback? onTap;

  /// When shown on an alter's profile: labels read from their side.
  final String? viewer;
  final bool expandable;

  @override
  ConsumerState<RelCard> createState() => _RelCardState();
}

class _RelCardState extends ConsumerState<RelCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rel = widget.rel;
    final viewer = widget.viewer;
    final settings = ref.watch(relSettingsProvider);
    final last = ref.watch(relLastActivityProvider)[rel.id];
    final (na, nb) = relNames(ref, rel);
    final labels = viewer == null ? rel.labels : rel.labelsFor(viewer);
    final color = relMainColor(rel, settings);
    final pair = '$na & $nb';
    final heading = viewer != null
        ? (viewer == rel.a ? nb : na)
        : (rel.title.isNotEmpty ? rel.title : pair);
    final custom = {for (final c in settings.customLabels) c.key};

    return PrismSurface(
      onTap: widget.onTap,
      padding: EdgeInsets.zero,
      semanticLabel:
          '$na and $nb: ${labels.map((l) => labelText(context, l, settings)).join(', ')}, ${relStatusText(context, rel.status)}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Category colour strip.
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(PrismTokens.radiusMedium),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        RelPairAvatars(rel: rel, size: 36, ring: color),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                heading,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (viewer == null && rel.title.isNotEmpty)
                                Text(
                                  pair,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (rel.private)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              PhosphorIcons.lockSimple(),
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        RelStatusPill(status: rel.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final l in labels)
                          _Pill(
                            labelText(context, l, settings),
                            color: relColor(settings, styleOf(l, settings)),
                            icon:
                                custom.contains(
                                  l.startsWith('~') ? l.substring(1) : l,
                                )
                                ? PhosphorIcons.tag()
                                : null,
                          ),
                        if (rel.confidence != 'confirmed')
                          Text(
                            relConfidenceText(context, rel.confidence),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                    if (rel.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        rel.private
                            ? tr(
                                context,
                                'Private description',
                                'Descripción privada',
                              )
                            : rel.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: rel.private ? FontStyle.italic : null,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (last != null) ...[
                          Icon(
                            relActivityIcon(last),
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            last == null
                                ? tr(
                                    context,
                                    'Updated ${relAgo(context, rel.updated)}',
                                    'Actualizada ${relAgo(context, rel.updated)}',
                                  )
                                : '${relActivityText(context, last, settings)} · ${relAgo(context, last.at)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (widget.interactions > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text(
                              tr(
                                context,
                                '${widget.interactions} entries',
                                '${widget.interactions} entradas',
                              ),
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        if (widget.expandable)
                          PrismTopBarAction(
                            icon: _open
                                ? PhosphorIcons.caretUp()
                                : PhosphorIcons.caretDown(),
                            tooltip: _open
                                ? tr(context, 'Hide profile', 'Ocultar perfil')
                                : tr(context, 'Show profile', 'Mostrar perfil'),
                            onPressed: () => setState(() => _open = !_open),
                          ),
                      ],
                    ),
                    PrismReveal(open: _open, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      const Divider(height: 16),
                      RelInlineProfile(rel: rel),
                    ])),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line per relationship.
class RelCompactRow extends ConsumerWidget {
  const RelCompactRow({super.key, required this.rel, this.onTap});
  final Rel rel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(relSettingsProvider);
    final (na, nb) = relNames(ref, rel);
    final last = ref.watch(relLastActivityProvider)[rel.id];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            RelPairAvatars(rel: rel, size: 26, ring: relMainColor(rel, s)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rel.title.isNotEmpty ? rel.title : '$na & $nb',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    rel.labels.map((l) => labelText(context, l, s)).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: relStatusColor(theme, rel.status),
                        borderRadius: prismRound(context),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      relStatusText(context, rel.status),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                Text(
                  relAgo(context, last?.at ?? rel.updated),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A picture-first tile: both alters joined by their connection line.
class RelVisualTile extends ConsumerWidget {
  const RelVisualTile({super.key, required this.rel, this.onTap});
  final Rel rel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(relSettingsProvider);
    final alters = ref.watch(relAlterIndexProvider);
    final (na, nb) = relNames(ref, rel);
    final color = relMainColor(rel, s);
    final a = alters[rel.a], b = alters[rel.b];
    Widget person(Member? m, String name) => Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: prismRound(context),
              border: Border.all(color: color, width: 2.5),
            ),
            child: m != null
                ? relAvatar(ref, m, 52)
                : PrismCircleAvatar(
                    radius: 26,
                    child: Icon(PhosphorIcons.user(), size: 22),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    return PrismSurface(
      onTap: onTap,
      fillColor: Color.alphaBlend(
        color.withValues(alpha: 0.10),
        theme.colorScheme.surfaceContainerLow,
      ),
      semanticLabel: '$na and $nb',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              person(a, na),
              Padding(
                padding: const EdgeInsets.only(top: 26),
                child: SizedBox(
                  width: 28,
                  child: CustomPaint(
                    size: const Size(28, 8),
                    painter: RelLegendLine(
                      color,
                      relDash(styleOf(rel.labels.first, s), rel.confidence),
                    ),
                  ),
                ),
              ),
              person(b, nb),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rel.title.isNotEmpty
                ? rel.title
                : rel.labels
                      .take(2)
                      .map((l) => labelText(context, l, s))
                      .join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          RelStatusPill(status: rel.status),
        ],
      ),
    );
  }
}

// ───────────────────────── Inline profile ─────────────────────────

/// Shared memories, boundaries, milestones, notes and history, readable
/// without leaving the directory.
class RelInlineProfile extends ConsumerWidget {
  const RelInlineProfile({super.key, required this.rel});
  final Rel rel;

  static const milestoneCategories = {
    'met',
    'friends',
    'milestone',
    'reconciliation',
    'restarted',
    'changed',
    'closeness',
    'ended',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final df = DateFormat.yMMMd(context.dateLocale);
    final events = ref.watch(
      relChildrenProvider((TrackerKind.relationshipEvent, rel.id)),
    );
    final notes = ref.watch(
      relChildrenProvider((TrackerKind.relationshipNote, rel.id)),
    );
    final memories = [
      for (final e in events)
        if (e.str('category') == 'memory') e,
    ];
    final milestones = [
      for (final e in events)
        if (milestoneCategories.contains(e.str('category'))) e,
    ];

    Widget section(
      String title,
      IconData icon,
      List<Widget> body, {
      String? addLabel,
      IconData? addIcon,
      VoidCallback? onAdd,
      String? empty,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onAdd != null)
                PrismButton(
                  label: addLabel ?? tr(context, 'Add', 'Añadir'),
                  icon: addIcon ?? AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: onAdd,
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (body.isEmpty && empty != null)
            Text(
              empty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ...body,
        ],
      ),
    );

    Widget recordRow(
      TrackerRecord r,
      VoidCallback onTap, {
      bool hide = false,
    }) => InkWell(
      onTap: onTap,
      borderRadius: prismCorners(context, 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 86,
              child: Text(
                df.format(r.occurredAt ?? r.createdAt),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                hide
                    ? tr(context, 'Private', 'Privada')
                    : [
                        if (r.title.isNotEmpty) r.title,
                        if ((r.body ?? '').isNotEmpty) r.body!,
                      ].join(' — '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: hide ? FontStyle.italic : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(
          tr(context, 'Shared memories', 'Recuerdos compartidos'),
          PhosphorIcons.heart(),
          [
            for (final m in memories.take(4))
              recordRow(m, () => editRelEvent(context, ref, rel, event: m)),
          ],
          addLabel: tr(context, 'Memory', 'Recuerdo'),
          onAdd: () => editRelEvent(context, ref, rel, category: 'memory'),
          empty: tr(context, 'No memories yet.', 'Aún no hay recuerdos.'),
        ),
        section(
          tr(context, 'Boundaries', 'Límites'),
          PhosphorIcons.shieldCheck(),
          [
            for (final b in rel.boundaries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• $b', style: theme.textTheme.bodySmall),
              ),
          ],
          addLabel: tr(context, 'Edit', 'Editar'),
          addIcon: AppIcons.editOutlined,
          onAdd: () => showRelEditor(context, editing: rel),
          empty: tr(
            context,
            'No boundaries written down.',
            'No hay límites anotados.',
          ),
        ),
        section(
          tr(context, 'Milestones', 'Hitos'),
          PhosphorIcons.flag(),
          [
            for (final m in milestones.take(4))
              recordRow(m, () => editRelEvent(context, ref, rel, event: m)),
          ],
          addLabel: tr(context, 'Milestone', 'Hito'),
          onAdd: () => editRelEvent(context, ref, rel, category: 'milestone'),
          empty: tr(context, 'No milestones yet.', 'Aún no hay hitos.'),
        ),
        section(
          tr(context, 'Notes', 'Notas'),
          PhosphorIcons.notePencil(),
          [
            for (final n in notes.take(3))
              recordRow(
                n,
                () => editRelNote(context, ref, rel, n),
                hide: n.isPrivate || rel.private,
              ),
          ],
          addLabel: tr(context, 'Note', 'Nota'),
          onAdd: () => editRelNote(context, ref, rel),
          empty: tr(context, 'No notes yet.', 'Aún no hay notas.'),
        ),
        section(
          tr(context, 'Relationship history', 'Historial de la relación'),
          PhosphorIcons.clockCounterClockwise(),
          [RelHistoryList(rel: rel, limit: 5)],
        ),
        Align(
          alignment: Alignment.centerRight,
          child: PrismButton(
            label: tr(context, 'Open full profile', 'Abrir perfil completo'),
            icon: PhosphorIcons.arrowSquareOut(),
            density: PrismControlDensity.compact,
            onPressed: () => context.push(relRoute(rel.id)),
          ),
        ),
      ],
    );
  }
}

/// A relationship's recorded changes and timeline events, newest first.
class RelHistoryList extends ConsumerWidget {
  const RelHistoryList({super.key, required this.rel, this.limit});
  final Rel rel;
  final int? limit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(relSettingsProvider);
    final df = DateFormat.yMMMd(context.dateLocale);
    final items = [
      for (final a in ref.watch(relActivityProvider))
        if (a.rel?.id == rel.id && (a.type == 'change' || a.type == 'event')) a,
    ];
    final shown = limit == null ? items : items.take(limit!).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  relActivityIcon(a),
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    relActivityText(context, a, s),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text(df.format(a.at), style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        if (limit != null && items.length > limit!)
          Text(
            tr(
              context,
              '+${items.length - limit!} earlier',
              '+${items.length - limit!} anteriores',
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Activity timeline ─────────────────────────

/// Every change across relationships, grouped by month.
class RelActivityTimeline extends ConsumerStatefulWidget {
  const RelActivityTimeline({super.key});
  @override
  ConsumerState<RelActivityTimeline> createState() =>
      _RelActivityTimelineState();
}

class _RelActivityTimelineState extends ConsumerState<RelActivityTimeline> {
  String? _type;
  int _shown = 40;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(relSettingsProvider);
    final alters = ref.watch(relAlterIndexProvider);
    final prefer = ref.watch(memberNamePreferDisplayProvider);
    final all = [
      for (final a in ref.watch(relActivityProvider))
        if (!(s.hidePrivate && a.rel?.private == true)) a,
    ];
    final list = [
      for (final a in all)
        if (_type == null || a.type == _type) a,
    ];
    final months = DateFormat.yMMMM(context.dateLocale);
    final day = DateFormat.MMMd(context.dateLocale);
    String nm(Object? id) =>
        alters[id]?.effectiveName(preferDisplayName: prefer) ?? '—';

    final children = <Widget>[];
    String? lastMonth;
    for (final a in list.take(_shown)) {
      final m = months.format(a.at);
      if (m != lastMonth) {
        lastMonth = m;
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(
              m,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
      }
      final rel = a.rel;
      final color = rel == null
          ? theme.colorScheme.outline
          : relMainColor(rel, s);
      final who = rel != null
          ? (rel.title.isNotEmpty
                ? rel.title
                : '${relNames(ref, rel).$1} & ${relNames(ref, rel).$2}')
          : '${nm(a.removed?['a'])} & ${a.removed?['b'] != null ? nm(a.removed?['b']) : (a.removed?['other'] ?? '—')}';
      children.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 30,
                child: Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(top: 8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.18),
                        borderRadius: prismRound(context),
                        border: Border.all(color: color),
                      ),
                      child: Icon(relActivityIcon(a), size: 13, color: color),
                    ),
                    Expanded(
                      child: Container(
                        width: 2,
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PrismSurface(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    onTap: rel == null
                        ? null
                        : () => context.push(relRoute(rel.id)),
                    child: Row(
                      children: [
                        if (rel != null) ...[
                          RelPairAvatars(rel: rel, size: 24, ring: color),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                relActivityText(context, a, s),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                who,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          day.format(a.at),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    int count(String t) => all.where((a) => a.type == t).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            context,
            'Changes are recorded whenever a relationship is added, relabelled, given a new status or confidence, renamed or removed — alongside timeline events, check-ins and notes.',
            'Los cambios se registran al añadir, reetiquetar, cambiar estado o confianza, renombrar o eliminar una relación, junto a eventos, registros y notas.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            PrismChip(
              label: tr(context, 'All ${all.length}', 'Todo ${all.length}'),
              selected: _type == null,
              onTap: () => setState(() => _type = null),
            ),
            for (final (t, en, es) in const [
              ('change', 'Changes', 'Cambios'),
              ('event', 'Events', 'Eventos'),
              ('checkin', 'Check-ins', 'Registros'),
              ('note', 'Notes', 'Notas'),
              ('removed', 'Removed', 'Eliminadas'),
            ])
              if (count(t) > 0)
                PrismChip(
                  label: '${tr(context, en, es)} ${count(t)}',
                  selected: _type == t,
                  onTap: () => setState(() => _type = _type == t ? null : t),
                ),
          ],
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr(
                context,
                'Nothing recorded yet. Changes appear here as you document relationships.',
                'Aún no hay nada. Los cambios aparecerán aquí al documentar relaciones.',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ...children,
        if (list.length > _shown)
          Center(
            child: PrismButton(
              label: tr(context, 'Show more', 'Mostrar más'),
              onPressed: () => setState(() => _shown += 40),
            ),
          ),
      ],
    );
  }
}
