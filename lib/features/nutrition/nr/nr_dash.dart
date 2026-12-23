// Today's dashboard cards: greeting, overview ring, week strip, hydration
// glass, meals timeline, nutrition donut, quick-log tiles, gentle goals and
// a small insights chart. Colours come from the theme accent; nothing here
// judges what was eaten, and every reference value is one the person set.
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_drinks.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_insights.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_meals.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_planner.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/blur_popup.dart';

/// Everything the cards need about one day, computed once.
class NrDayData {
  NrDayData({required this.day, required this.meals, required this.drinks, required this.ml, required this.cats});
  final DateTime day;
  final List<TrackerRecord> meals;
  final List<TrackerRecord> drinks;
  final int ml;
  final List<NrMealCat> cats;

  Iterable<TrackerRecord> get all => [...meals, ...drinks];
  int get catsLogged =>
      {for (final m in meals) m.str('cat') ?? nrGuessCat(nrWhen(m))}.where((c) => cats.any((x) => x.id == c)).length;
}

/// A dashboard card: icon, title, optional trailing, content.
class NrCard extends StatelessWidget {
  const NrCard({super.key, required this.title, required this.icon, required this.child, this.trailing, this.onTitle});
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return PrismSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Icon(icon, size: 20, color: t.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                ?trailing,
                if (onTitle != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: title,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: onTitle,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

// ── Greeting ────────────────────────────────────────────────────────────────

class NrGreetingCard extends ConsumerWidget {
  const NrGreetingCard({super.key, required this.data});
  final NrDayData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final h = DateTime.now().hour;
    final today = nrDay(data.day) == nrDay(DateTime.now());
    final title = !today
        ? nrDate(context, data.day)
        : h < 12
        ? nrL(context, 'Good morning', 'Buenos días')
        : h < 18
        ? nrL(context, 'Good afternoon', 'Buenas tardes')
        : nrL(context, 'Good evening', 'Buenas noches');
    final line = data.meals.isEmpty && data.drinks.isEmpty
        ? nrL(
            context,
            'Log meals and drinks whenever it helps — there’s no wrong way to use this.',
            'Registra comidas y bebidas cuando te ayude; no hay forma incorrecta de usarlo.',
          )
        : nrL(
            context,
            '${data.meals.length} meals and ${data.drinks.length} drinks logged so far.',
            '${data.meals.length} comidas y ${data.drinks.length} bebidas registradas.',
          );
    return Container(
      constraints: const BoxConstraints(minHeight: 150),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(20)),
        border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
      ),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.onPrimaryContainer),
                ),
                const SizedBox(height: 6),
                Text(line, style: t.textTheme.bodyMedium?.copyWith(color: cs.onPrimaryContainer)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(Icons.restaurant_menu, size: 52, color: cs.primary.withValues(alpha: 0.7)),
        ],
      ),
    );
  }
}

// ── Overview ring ──────────────────────────────────────────────────────────

class NrOverviewCard extends ConsumerWidget {
  const NrOverviewCard({super.key, required this.data, required this.goTab});
  final NrDayData data;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final unit = s.volumeUnit;
    final rows = <(IconData, String, String, double?)>[];
    final kcalRef = s.refs['kcal'];
    if (s.showEnergy) {
      final e = nrNutrientSum(data.all, 'kcal');
      final target = kcalRef?.$2 ?? kcalRef?.$1;
      rows.add((
        Icons.local_fire_department_outlined,
        nrL(context, 'Energy', 'Energía'),
        e.known == 0 ? '—' : '${_n(e.sum)}${target == null ? '' : ' / ${_n(target)}'} kcal',
        target == null || target == 0 ? null : (e.sum / target).clamp(0, 1).toDouble(),
      ));
    }
    rows.add((
      Icons.water_drop_outlined,
      nrL(context, 'Water', 'Agua'),
      s.goalMl == null ? nrVolume(data.ml, unit) : '${nrVolume(data.ml, unit)} / ${nrVolume(s.goalMl!, unit)}',
      s.goalMl == null || s.goalMl == 0 ? null : (data.ml / s.goalMl!).clamp(0, 1).toDouble(),
    ));
    rows.add((
      Icons.restaurant_outlined,
      nrL(context, 'Meals', 'Comidas'),
      '${data.catsLogged} / ${data.cats.length}',
      data.cats.isEmpty ? null : data.catsLogged / data.cats.length,
    ));
    final refKeys = [
      for (final k in s.metrics)
        if (s.refs[k] != null) k,
    ];
    if (refKeys.isNotEmpty) {
      var met = 0;
      for (final k in refKeys) {
        final v = nrNutrientSum(data.all, k);
        final (lo, hi) = s.refs[k]!;
        if (v.known > 0 && (lo == null || v.sum >= lo) && (hi == null || v.sum <= hi)) met++;
      }
      rows.add((
        Icons.eco_outlined,
        nrL(context, 'Nutrients', 'Nutrientes'),
        '$met / ${refKeys.length}',
        met / refKeys.length,
      ));
    }
    final fr = [for (final r in rows) ?r.$4];
    final pct = fr.isEmpty ? null : fr.reduce((a, b) => a + b) / fr.length;
    final t = Theme.of(context);
    return NrCard(
      title: nrL(context, 'Today’s overview', 'Resumen de hoy'),
      icon: Icons.auto_awesome_outlined,
      onTitle: () => goTab('insights'),
      child: _RingLayout(
        children: [
          NrRing(
            value: pct ?? (data.meals.isEmpty ? 0 : 1),
            size: 118,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pct == null ? '${data.meals.length}' : '${(pct * 100).round()}%',
                  style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  pct == null ? nrL(context, 'logged', 'registradas') : nrL(context, 'of your day', 'de tu día'),
                  style: t.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              children: [
                for (final (icon, label, value, f) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 16, color: t.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                label,
                                style: t.textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Flexible(
                              flex: 2,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(value, style: t.textTheme.labelMedium, maxLines: 1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        NrBar(value: f ?? 0, faded: f == null),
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

String _n(num v) => v >= 1000
    ? '${(v / 1000).floor()},${(v % 1000).round().toString().padLeft(3, '0')}'
    : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1));

/// Thin rounded progress bar in the accent colour.
class NrBar extends StatelessWidget {
  const NrBar({super.key, required this.value, this.color, this.faded = false});
  final double value;
  final Color? color;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => LinearProgressIndicator(
          value: faded ? 0 : v,
          minHeight: 5,
          color: color ?? cs.primary,
          backgroundColor: cs.surfaceContainerHighest,
        ),
      ),
    );
  }
}

/// Progress ring with a centre label.
class NrRing extends StatelessWidget {
  const NrRing({super.key, required this.value, required this.child, this.size = 120});
  final double value;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, cs.primary, cs.tertiary, cs.surfaceContainerHighest),
          child: Center(child: c),
        ),
      ),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.a, this.b, this.track);
  final double v;
  final Color a, b, track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (v <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [a, b, a],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.a != a || o.b != b;
}

// ── Week strip ─────────────────────────────────────────────────────────────

class NrWeekCard extends ConsumerWidget {
  const NrWeekCard({super.key, required this.day, required this.onDay});
  final DateTime day;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(nrMealsProvider);
    final drinks = ref.watch(nrDrinksProvider);
    final marks = {for (final m in meals) nrDay(nrWhen(m))};
    final start = nrDay(day).subtract(Duration(days: day.weekday - 1));
    final logged = {
      for (final r in [...meals, ...drinks])
        if (!nrDay(nrWhen(r)).isBefore(start) && nrDay(nrWhen(r)).isBefore(start.add(const Duration(days: 7))))
          nrDay(nrWhen(r)),
    }.length;
    final t = Theme.of(context);
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: lookFillOf(context, t.colorScheme.surfaceContainerHigh),
        borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_available_outlined, size: 18, color: t.colorScheme.primary),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$logged / 7', style: t.textTheme.labelLarge),
              Text(nrL(context, 'days logged', 'días con registros'), style: t.textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
    return PrismSurface(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: LayoutBuilder(
        builder: (context, c) => c.maxWidth < 560
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NrDateStrip(selected: day, onChanged: onDay, marks: marks),
                  Align(alignment: Alignment.centerRight, child: badge),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: NrDateStrip(selected: day, onChanged: onDay, marks: marks),
                  ),
                  const SizedBox(width: 10),
                  badge,
                ],
              ),
      ),
    );
  }
}

// ── Hydration glass ────────────────────────────────────────────────────────

class NrHydrationGlassCard extends ConsumerWidget {
  const NrHydrationGlassCard({super.key, required this.data, required this.goTab});
  final NrDayData data;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final water = nrDrinkTpl(ref.watch(nrDrinkTplsProvider), 'water');
    final today = nrDay(data.day) == nrDay(DateTime.now());
    final at = today ? null : DateTime(data.day.year, data.day.month, data.day.day, 12);
    final small = s.volumeUnit == 'ml' ? 250 : (s.volumeUnit == 'oz' ? 237 : 240);
    final big = s.volumeUnit == 'ml' ? 500 : (s.volumeUnit == 'oz' ? 473 : 480);
    Future<void> add(int ml) async {
      if (water == null) return showNrDrinkSheet(context, date: at ?? DateTime.now());
      await nrQuickDrink(ref, water, ml: ml, at: at);
      if (context.mounted) {
        PrismToast.show(
          context,
          icon: Icons.water_drop_outlined,
          message: nrL(context, 'Added ${nrVolume(ml, s.volumeUnit)}', 'Añadido ${nrVolume(ml, s.volumeUnit)}'),
        );
      }
    }

    return NrCard(
      title: nrL(context, 'Hydration', 'Hidratación'),
      icon: Icons.water_drop_outlined,
      trailing: IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: nrL(context, 'Drinks', 'Bebidas'),
        icon: const Icon(Icons.more_horiz),
        onPressed: () => goTab('drinks'),
      ),
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: NrWaterGlass(ml: data.ml, goal: s.goalMl, unit: s.volumeUnit, height: 170),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 128,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrismButton(label: '+${nrVolume(small, s.volumeUnit)}', onPressed: () => add(small)),
                const SizedBox(height: 8),
                PrismButton(label: '+${nrVolume(big, s.volumeUnit)}', onPressed: () => add(big)),
                const SizedBox(height: 8),
                PrismButton(
                  label: nrL(context, 'Custom', 'Otra'),
                  onPressed: () => showNrDrinkSheet(context, date: at ?? DateTime.now()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The original Nourish water glass: fills with a gentle wave as you drink.
class NrWaterGlass extends StatelessWidget {
  const NrWaterGlass({super.key, required this.ml, required this.goal, required this.unit, this.height = 150});
  final int ml;
  final int? goal;
  final String unit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final frac = (goal == null || goal == 0 ? ml / 2000 : ml / goal!).clamp(0.0, 1.0);
    final t = Theme.of(context);
    return Semantics(
      label: goal == null ? nrVolume(ml, unit) : '${nrVolume(ml, unit)} / ${nrVolume(goal!, unit)}',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: frac.toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          width: height * 0.78,
          height: height,
          child: CustomPaint(
            painter: _GlassPainter(v, t.colorScheme.primary, t.colorScheme.outlineVariant),
            child: Padding(
              padding: EdgeInsets.only(bottom: height * 0.3),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(nrVolume(ml, unit), style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    if (goal != null)
                      Text(
                        nrL(context, 'of ${nrVolume(goal!, unit)}', 'de ${nrVolume(goal!, unit)}'),
                        style: t.textTheme.labelMedium,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter(this.frac, this.color, this.outline);
  final double frac;
  final Color color;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glass = Path()
      ..moveTo(w * 0.06, h * 0.04)
      ..lineTo(w * 0.94, h * 0.04)
      ..lineTo(w * 0.82, h * 0.95)
      ..quadraticBezierTo(w * 0.5, h, w * 0.18, h * 0.95)
      ..close();
    canvas.save();
    canvas.clipPath(glass);
    canvas.drawRect(Offset.zero & size, Paint()..color = color.withValues(alpha: 0.08));
    final top = h * (0.95 - 0.9 * frac);
    final wave = Path()..moveTo(0, top);
    for (double x = 0; x <= w; x += 4) {
      wave.lineTo(x, top + math.sin(x / w * math.pi * 2) * 3);
    }
    wave
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0.85)],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();
    canvas.drawPath(
      glass,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_GlassPainter o) => o.frac != frac || o.color != color;
}

// ── Today's meals ──────────────────────────────────────────────────────────

class NrMealsCard extends ConsumerWidget {
  const NrMealsCard({super.key, required this.data, required this.child});
  final NrDayData data;

  /// The layout-specific body (diary, compact, photo, overview); null uses
  /// the meal-category timeline.
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final today = nrDay(data.day) == nrDay(DateTime.now());
    final at = today ? null : DateTime(data.day.year, data.day.month, data.day.day, 12);
    Widget toggle(String k, IconData icon, String tip) => IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: tip,
      isSelected: s.layout == k,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(backgroundColor: s.layout == k ? t.colorScheme.secondaryContainer : null),
      onPressed: () => nrSaveSettings(ref, {'layout': k}),
    );
    final rows = <Widget>[];
    if (child == null) {
      final cats = data.cats;
      for (final (i, c) in cats.indexed) {
        final ms = [
          for (final m in data.meals)
            if ((m.str('cat') ?? nrGuessCat(nrWhen(m))) == c.id) m,
        ];
        rows.add(
          _CatRow(cat: c, meals: ms, first: i == 0, last: i == cats.length - 1 && data.drinks.isEmpty, date: at),
        );
      }
      final other = [
        for (final m in data.meals)
          if (!cats.any((c) => c.id == (m.str('cat') ?? nrGuessCat(nrWhen(m))))) m,
      ];
      for (final m in other) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: NrMealTile(meal: m),
          ),
        );
      }
      if (data.drinks.isNotEmpty) {
        rows.add(
          _Rail(
            first: false,
            last: true,
            filled: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                nrL(
                  context,
                  '${data.drinks.length} drinks · ${nrVolume(data.ml, s.volumeUnit)}',
                  '${data.drinks.length} bebidas · ${nrVolume(data.ml, s.volumeUnit)}',
                ),
                style: t.textTheme.bodySmall,
              ),
            ),
          ),
        );
      }
    }
    return NrCard(
      title: today ? nrL(context, 'Today’s meals', 'Comidas de hoy') : nrL(context, 'Meals', 'Comidas'),
      icon: Icons.restaurant_outlined,
      trailing: Container(
        decoration: BoxDecoration(
          color: lookFillOf(context, t.colorScheme.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            toggle('timeline', Icons.format_list_bulleted, nrL(context, 'Timeline', 'Línea')),
            toggle('compact', Icons.view_headline, nrL(context, 'Compact', 'Compacta')),
            toggle('photo', Icons.grid_view, nrL(context, 'Photos', 'Fotos')),
          ],
        ),
      ),
      child: child ?? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.first, required this.last, required this.filled, required this.child});
  final bool first, last, filled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(width: 2, height: 18, color: first ? Colors.transparent : cs.outlineVariant),
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? cs.primary : Colors.transparent,
                    border: Border.all(color: cs.primary, width: 2),
                  ),
                ),
                Expanded(child: Container(width: 2, color: last ? Colors.transparent : cs.outlineVariant)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _CatRow extends ConsumerWidget {
  const _CatRow({required this.cat, required this.meals, required this.first, required this.last, this.date});
  final NrMealCat cat;
  final List<TrackerRecord> meals;
  final bool first, last;
  final DateTime? date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final m = meals.firstOrNull;
    final media = [for (final x in meals) ...x.strings('media')].firstOrNull;
    final kcal = nrNutrientSum(meals, 'kcal');
    final r = BorderRadius.circular(PrismShapes.of(context).radius(12));
    return _Rail(
      first: first,
      last: last,
      filled: m != null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: lookFillOf(context, t.colorScheme.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: m == null
                ? () => showNrLogSheet(context, cat: cat.id, date: date)
                : meals.length == 1
                ? () => showNrMealDetail(context, m.id)
                : null,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: r,
                        child: SizedBox(
                          width: 56,
                          height: 44,
                          child: media != null
                              ? PrismMediaView(id: media, width: 56, height: 44)
                              : ColoredBox(
                                  color: lookFillOf(context, t.colorScheme.surfaceContainerHighest),
                                  child: Icon(cat.icon, color: t.colorScheme.onSurfaceVariant),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cat.name, style: t.textTheme.titleSmall),
                            Text(
                              m == null
                                  ? '—'
                                  : meals.length == 1
                                  ? '${m.title} · ${nrTime(context, nrWhen(m))}'
                                  : nrL(context, '${meals.length} logged', '${meals.length} registradas'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (s.showEnergy && kcal.known > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text('${_n(kcal.sum)} kcal', style: t.textTheme.labelMedium),
                        ),
                      m == null
                          ? Icon(Icons.add_circle_outline, color: t.colorScheme.primary)
                          : Icon(Icons.check_circle, color: t.colorScheme.primary),
                    ],
                  ),
                  if (meals.length > 1) ...[
                    const SizedBox(height: 6),
                    for (final x in meals) NrMealTile(meal: x, dense: true),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Nutrition donut ─────────────────────────────────────────────────────────

class NrNutritionCard extends ConsumerWidget {
  const NrNutritionCard({super.key, required this.data, required this.goTab});
  final NrDayData data;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    if (!s.showNutrition || s.gentle) return const SizedBox.shrink();
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final macros = [
      ('protein', nrL(context, 'Protein', 'Proteína'), 4, cs.primary),
      ('carbs', nrL(context, 'Carbs', 'Carbohidratos'), 4, cs.tertiary),
      ('fat', nrL(context, 'Fats', 'Grasas'), 9, cs.secondary),
    ];
    final sums = {for (final m in macros) m.$1: nrNutrientSum(data.all, m.$1)};
    final energyFromMacros = macros.fold<num>(0, (a, m) => a + sums[m.$1]!.sum * m.$3);
    final kcal = nrNutrientSum(data.all, 'kcal');
    final kcalRef = s.refs['kcal'];
    final any = sums.values.any((x) => x.known > 0);
    return NrCard(
      title: nrL(context, 'Nutrition breakdown', 'Desglose nutricional'),
      icon: Icons.donut_large_outlined,
      onTitle: () => goTab('insights'),
      child: !any
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                nrL(
                  context,
                  'Add protein, carbs or fat to a log to see the breakdown. Logs without values are left out, not counted as zero.',
                  'Añade proteína, carbohidratos o grasa a un registro para ver el desglose. Los registros sin valores se omiten.',
                ),
                style: t.textTheme.bodySmall,
              ),
            )
          : _RingLayout(
              children: [
                SizedBox(
                  width: 128,
                  height: 128,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 44,
                          startDegreeOffset: -90,
                          sections: [
                            for (final (k, _, f, c) in macros)
                              if (sums[k]!.sum > 0)
                                PieChartSectionData(
                                  value: (sums[k]!.sum * f).toDouble(),
                                  color: c,
                                  radius: 14,
                                  showTitle: false,
                                ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (s.showEnergy && kcal.known > 0) ...[
                            Text(_n(kcal.sum), style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                            Text(
                              kcalRef?.$2 == null
                                  ? 'kcal'
                                  : nrL(context, 'of ${_n(kcalRef!.$2!)}', 'de ${_n(kcalRef.$2!)}'),
                              style: t.textTheme.labelSmall,
                            ),
                          ] else
                            Text(nrL(context, 'macros', 'macros'), style: t.textTheme.labelMedium),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      for (final (k, label, f, c) in macros)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: t.textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    sums[k]!.known == 0 ? '—' : '${_n(sums[k]!.sum)} g',
                                    style: t.textTheme.labelMedium,
                                  ),
                                  SizedBox(
                                    width: 46,
                                    child: Text(
                                      energyFromMacros <= 0
                                          ? ''
                                          : '(${(sums[k]!.sum * f * 100 / energyFromMacros).round()}%)',
                                      textAlign: TextAlign.end,
                                      style: t.textTheme.labelSmall,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              NrBar(
                                value: energyFromMacros <= 0 ? 0 : (sums[k]!.sum * f / energyFromMacros).toDouble(),
                                color: c,
                              ),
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

// ── Quick log tiles ────────────────────────────────────────────────────────

class NrQuickLogCard extends ConsumerWidget {
  const NrQuickLogCard({super.key, required this.onAction, required this.onCustomise});
  final void Function(String key) onAction;
  final VoidCallback onCustomise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context);
    final actions = [for (final k in s.quick) ?nrQuickActions.where((q) => q.$1 == k).firstOrNull];
    final tones = [
      (cs.primaryContainer, cs.onPrimaryContainer),
      (cs.tertiaryContainer, cs.onTertiaryContainer),
      (cs.secondaryContainer, cs.onSecondaryContainer),
      (cs.surfaceContainerHighest, cs.onSurface),
    ];
    return NrCard(
      title: nrL(context, 'Quick log', 'Registro rápido'),
      icon: Icons.bolt_outlined,
      onTitle: onCustomise,
      child: LayoutBuilder(
        builder: (context, c) {
          final per = (c.maxWidth / 84).floor().clamp(3, 6);
          final w = (c.maxWidth - (per - 1) * 8) / per;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, (k, icon, en, es)) in actions.indexed)
                SizedBox(
                  width: w,
                  height: 84,
                  child: Material(
                    color: tones[i % tones.length].$1,
                    borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
                      onTap: () => onAction(k),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, size: 26, color: tones[i % tones.length].$2),
                            const SizedBox(height: 6),
                            Text(
                              nrL(context, en, es),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.labelMedium?.copyWith(color: tones[i % tones.length].$2),
                            ),
                          ],
                        ),
                      ),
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

// ── Goals ──────────────────────────────────────────────────────────────────

/// Whether [g] is met by [data] (manual goals read the ticked set).
bool nrGoalMet(NrGoal g, NrDayData data, NrSettings s, List<TrackerRecord> allMeals, Set<String> ticked) {
  switch (g.type) {
    case 'water':
      return s.goalMl != null && data.ml >= s.goalMl!;
    case 'meals':
      return data.meals.length >= (g.n ?? 3);
    case 'variety':
      return {for (final m in data.meals) m.title.trim().toLowerCase()}.where((x) => x.isNotEmpty).length >= (g.n ?? 3);
    case 'enjoy':
      return data.meals.any((m) => (m.integer('enjoy') ?? 0) >= 4);
    case 'newfood':
      final day = nrDay(data.day);
      return nrNewFoods(allMeals.where((m) => !nrDay(nrWhen(m)).isAfter(day)), day).isNotEmpty;
    case 'nutrient':
      final v = nrNutrientSum(data.all, g.key ?? '');
      return v.known > 0 && (g.min == null || v.sum >= g.min!) && (g.max == null || v.sum <= g.max!);
    default:
      return ticked.contains(g.id);
  }
}

String nrGoalLabel(BuildContext context, NrGoal g, NrSettings s) {
  if (g.label != null && g.label!.isNotEmpty) return g.label!;
  switch (g.type) {
    case 'water':
      return s.goalMl == null
          ? nrL(context, 'Drink water', 'Beber agua')
          : nrL(context, 'Drink ${nrVolume(s.goalMl!, s.volumeUnit)}', 'Beber ${nrVolume(s.goalMl!, s.volumeUnit)}');
    case 'meals':
      return nrL(context, 'Have ${g.n ?? 3} meals or snacks', 'Tomar ${g.n ?? 3} comidas o tentempiés');
    case 'variety':
      return nrL(context, 'Eat ${g.n ?? 3} different foods', 'Comer ${g.n ?? 3} alimentos distintos');
    case 'enjoy':
      return nrL(context, 'Enjoy something you like', 'Disfrutar algo que te guste');
    case 'newfood':
      return nrL(context, 'Try something new', 'Probar algo nuevo');
    case 'nutrient':
      final info = nrNutrients.where((n) => n.$1 == g.key).firstOrNull;
      final name = info == null ? (g.key ?? '') : nrL(context, info.$2, info.$3);
      final u = info?.$4 ?? '';
      final range = g.min != null && g.max != null
          ? '${_n(g.min!)}–${_n(g.max!)} $u'
          : g.min != null
          ? nrL(context, 'at least ${_n(g.min!)} $u', 'al menos ${_n(g.min!)} $u')
          : nrL(context, 'up to ${_n(g.max ?? 0)} $u', 'hasta ${_n(g.max ?? 0)} $u');
      return '$name: $range';
    default:
      return nrL(context, 'Goal', 'Meta');
  }
}

class NrGoalsCard extends ConsumerWidget {
  const NrGoalsCard({super.key, required this.data, required this.onEdit});
  final NrDayData data;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final allMeals = ref.watch(nrMealsProvider);
    final dayKey = nrIsoDay(data.day);
    final ticked = s.checksOn(dayKey);
    final t = Theme.of(context);
    return NrCard(
      title: nrL(context, 'Goals and trackers', 'Metas y seguimiento'),
      icon: Icons.track_changes_outlined,
      onTitle: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.goals.isEmpty)
            NrEmpty(
              nrL(
                context,
                'Add gentle goals if they help. They never count streaks.',
                'Añade metas suaves si te ayudan. Nunca cuentan rachas.',
              ),
              action: nrL(context, 'Add a goal', 'Añadir meta'),
              onAction: onEdit,
            ),
          for (final g in s.goals)
            Builder(
              builder: (context) {
                final met = nrGoalMet(g, data, s, allMeals, ticked);
                final manual = g.type == 'manual';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: lookFillOf(context, t.colorScheme.surfaceContainerHigh),
                    borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(14)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(14)),
                      onTap: manual
                          ? () {
                              final checks = s.rawChecks;
                              final cur = {...ticked};
                              cur.contains(g.id) ? cur.remove(g.id) : cur.add(g.id);
                              final keep = (checks.keys.toList()..sort()).reversed.take(14).toSet()..add(dayKey);
                              nrSaveSettings(ref, {
                                'checks': {
                                  for (final e in checks.entries)
                                    if (keep.contains(e.key) && e.key != dayKey) e.key: e.value,
                                  dayKey: cur.toList(),
                                },
                              });
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        child: Row(
                          children: [
                            Icon(
                              met ? Icons.check_circle : Icons.radio_button_unchecked,
                              size: 22,
                              color: met ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                nrGoalLabel(context, g, s),
                                style: t.textTheme.bodyMedium?.copyWith(
                                  color: met ? t.colorScheme.onSurfaceVariant : null,
                                ),
                              ),
                            ),
                            Icon(_goalIcon(g.type), size: 18, color: t.colorScheme.primary.withValues(alpha: 0.8)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

IconData _goalIcon(String type) => switch (type) {
  'water' => Icons.water_drop_outlined,
  'meals' => Icons.restaurant_outlined,
  'variety' => Icons.grid_view,
  'enjoy' => Icons.favorite_outline,
  'newfood' => Icons.auto_awesome_outlined,
  'nutrient' => Icons.eco_outlined,
  _ => Icons.star_outline,
};

// ── Insights chart ─────────────────────────────────────────────────────────

class NrInsightsCard extends ConsumerStatefulWidget {
  const NrInsightsCard({super.key, required this.day, this.member, required this.goTab});
  final DateTime day;
  final String? member;
  final void Function(String) goTab;
  @override
  ConsumerState<NrInsightsCard> createState() => _NrInsightsCardState();
}

class _NrInsightsCardState extends ConsumerState<NrInsightsCard> {
  bool _month = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final end = nrDay(widget.day).add(const Duration(days: 1));
    final days = _month ? 28 : 7;
    final start = end.subtract(Duration(days: days));
    bool inRange(TrackerRecord r) =>
        !nrWhen(r).isBefore(start) && nrWhen(r).isBefore(end) && nrMatchesMember(r, widget.member);
    final meals = [
      for (final m in ref.watch(nrMealsProvider))
        if (inRange(m)) m,
    ];
    final drinks = [
      for (final d in ref.watch(nrDrinksProvider))
        if (inRange(d)) d,
    ];
    final tpls = ref.watch(nrDrinkTplsProvider);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    // Bars: meals per day (week) or per week (month).
    final buckets = List<int>.filled(_month ? 4 : 7, 0);
    for (final m in meals) {
      final i = nrDay(nrWhen(m)).difference(start).inDays ~/ (_month ? 7 : 1);
      if (i >= 0 && i < buckets.length) buckets[i]++;
    }
    final hyd = nrHydrationByDay(drinks, tpls);
    final hydDays = hyd.values.where((v) => v > 0).length;
    final kcalDays = <DateTime, num>{};
    for (final r in [...meals, ...drinks]) {
      final v = nrNutrition(r)['kcal'];
      if (v != null) kcalDays[nrDay(nrWhen(r))] = (kcalDays[nrDay(nrWhen(r))] ?? 0) + v;
    }
    final catCount = <String, int>{};
    for (final m in meals) {
      final c = m.str('cat') ?? nrGuessCat(nrWhen(m));
      catCount[c] = (catCount[c] ?? 0) + 1;
    }
    final common = (catCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).firstOrNull;
    final maxY = buckets.fold<int>(1, (a, b) => b > a ? b : a).toDouble();
    final stats = <(IconData, String, String)>[
      if (s.showEnergy && kcalDays.isNotEmpty)
        (
          Icons.local_fire_department_outlined,
          nrL(context, 'Avg. energy', 'Energía media'),
          '${_n(kcalDays.values.reduce((a, b) => a + b) / kcalDays.length)} kcal',
        ),
      if (hydDays > 0)
        (
          Icons.water_drop_outlined,
          nrL(context, 'Avg. water', 'Agua media'),
          nrVolume(hyd.values.fold<int>(0, (a, b) => a + b) ~/ hydDays, s.volumeUnit),
        ),
      (Icons.calendar_today_outlined, nrL(context, 'Meals logged', 'Comidas'), '${meals.length}'),
      if (common != null)
        (
          Icons.restaurant_outlined,
          nrL(context, 'Most common', 'Más común'),
          cats.where((c) => c.id == common.key).firstOrNull?.name ?? common.key,
        ),
    ];
    final chart = SizedBox(
      height: 132,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: const BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 18,
                getTitlesWidget: (v, m) {
                  final d = start.add(Duration(days: v.toInt() * (_month ? 7 : 1)));
                  return Text(
                    _month ? nrShortDate(context, d) : nrL(context, 'MTWTFSS', 'LMXJVSD')[d.weekday - 1],
                    style: t.textTheme.labelSmall,
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (final (i, v) in buckets.indexed)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: v.toDouble(),
                    width: _month ? 26 : 16,
                    borderRadius: BorderRadius.circular(5),
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [cs.primary.withValues(alpha: 0.55), cs.primary],
                    ),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: maxY,
                      color: lookFillOf(context, cs.surfaceContainerHighest),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    final list = Column(
      children: [
        for (final (icon, label, value) in stats)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: lookFillOf(context, cs.surfaceContainerHigh),
              borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 16, color: cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(label, style: t.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Text(value, style: t.textTheme.labelMedium),
              ],
            ),
          ),
      ],
    );
    return NrCard(
      title: nrL(context, 'Insights', 'Patrones'),
      icon: Icons.insights_outlined,
      trailing: BlurPopupAnchor(
        trigger: BlurPopupTrigger.tap,
        width: 200,
        maxHeight: 160,
        itemCount: 2,
        semanticLabel: nrL(context, 'Range', 'Rango'),
        itemBuilder: (ctx, i, close) => PrismListRow(
          dense: true,
          title: Text(i == 0 ? nrL(context, 'This week', 'Esta semana') : nrL(context, 'Last 4 weeks', 'Últimas 4 semanas')),
          trailing: _month == (i == 1) ? const Icon(Icons.check, size: 18) : null,
          onTap: () {
            close();
            setState(() => _month = i == 1);
          },
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(12)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _month ? nrL(context, '4 weeks', '4 semanas') : nrL(context, 'This week', 'Esta semana'),
                style: t.textTheme.labelMedium,
              ),
              const Icon(Icons.expand_more, size: 18),
            ],
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) => c.maxWidth < 420
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [chart, const SizedBox(height: 10), list],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: chart),
                  const SizedBox(width: 12),
                  Expanded(child: list),
                ],
              ),
      ),
    );
  }
}

// ── Goals and reference ranges editor ───────────────────────────────────────

/// Edits the gentle goals and, when nutrition is shown, optional reference
/// ranges. Nothing here is required; empty fields mean “no reference”.
Future<void> showNrGoalsEditor(BuildContext context) => PrismSheet.show(
  context: context,
  title: nrL(context, 'Goals and references', 'Metas y referencias'),
  builder: (ctx) => const _GoalsEditor(),
);

class _GoalsEditor extends ConsumerWidget {
  const _GoalsEditor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final goals = s.goals;
    Future<void> save(List<NrGoal> g) => nrSaveSettings(ref, {
      'goals': [for (final x in g) x.toJson()],
    });
    String id() => 'g${DateTime.now().microsecondsSinceEpoch}';
    final nutrition = s.showNutrition && !s.gentle;
    final adds = <(String, IconData, String, Future<NrGoal?> Function())>[
      ('water', Icons.water_drop_outlined, nrL(context, 'Water', 'Agua'), () async => NrGoal(id(), 'water')),
      (
        'meals',
        Icons.restaurant_outlined,
        nrL(context, 'Meals', 'Comidas'),
        () async {
          final n = await _askNumber(
            context,
            nrL(context, 'How many meals or snacks?', '¿Cuántas comidas o tentempiés?'),
            3,
          );
          return n == null ? null : NrGoal(id(), 'meals', n: n.toInt());
        },
      ),
      (
        'variety',
        Icons.grid_view,
        nrL(context, 'Variety', 'Variedad'),
        () async {
          final n = await _askNumber(
            context,
            nrL(context, 'How many different foods?', '¿Cuántos alimentos distintos?'),
            3,
          );
          return n == null ? null : NrGoal(id(), 'variety', n: n.toInt());
        },
      ),
      ('enjoy', Icons.favorite_outline, nrL(context, 'Enjoyment', 'Disfrute'), () async => NrGoal(id(), 'enjoy')),
      (
        'newfood',
        Icons.auto_awesome_outlined,
        nrL(context, 'Try something new', 'Probar algo nuevo'),
        () async => NrGoal(id(), 'newfood'),
      ),
      if (nutrition)
        (
          'nutrient',
          Icons.eco_outlined,
          nrL(context, 'Nutrient range', 'Rango de nutriente'),
          () => _askNutrient(context, s, id()),
        ),
      (
        'manual',
        Icons.edit_outlined,
        nrL(context, 'Your own', 'Personalizada'),
        () async {
          final v = await _askText(context, nrL(context, 'Goal', 'Meta'));
          return v == null ? null : NrGoal(id(), 'manual', label: v);
        },
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          nrL(
            context,
            'Goals are reminders, not rules. Missing one is fine, and nothing here counts streaks.',
            'Las metas son recordatorios, no reglas. No pasa nada si no se cumplen, y no se cuentan rachas.',
          ),
          style: t.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (goals.isEmpty) Text('—', style: t.textTheme.bodyMedium),
        ReorderableListView(
          shrinkWrap: true,
          buildDefaultDragHandles: false,
          physics: const NeverScrollableScrollPhysics(),
          onReorderItem: (a, b) {
            final g = [...goals];
            final x = g.removeAt(a);
            g.insert(b, x);
            save(g);
          },
          children: [
            for (final (i, g) in goals.indexed)
              PrismListRow(
                key: ValueKey(g.id),
                dense: true,
                leading: ReorderableDragStartListener(index: i, child: Icon(_goalIcon(g.type), size: 20)),
                title: Text(nrGoalLabel(context, g, s)),
                trailing: IconButton(
                  tooltip: nrL(context, 'Remove', 'Quitar'),
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => save([
                    for (final x in goals)
                      if (x.id != g.id) x,
                  ]),
                ),
              ),
          ],
        ),
        TrackerLabel(nrL(context, 'Add a goal', 'Añadir meta')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (_, icon, label, make) in adds)
              PrismChip(
                avatar: Icon(icon, size: 15),
                label: label,
                selected: false,
                onTap: () async {
                  final g = await make();
                  if (g != null) await save([...goals, g]);
                },
              ),
          ],
        ),
        if (nutrition) ...[
          TrackerLabel(nrL(context, 'Reference ranges (optional)', 'Rangos de referencia (opcional)')),
          Text(
            nrL(
              context,
              'Used only for the overview bars. Leave blank for none. Everyone’s needs differ — a clinician can help pick ranges.',
              'Solo se usan en las barras del resumen. Déjalo en blanco si no quieres. Las necesidades varían; un profesional puede ayudar.',
            ),
            style: t.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          for (final (k, en, es, unit) in nrNutrients)
            if ((k == 'kcal' && s.showEnergy) || s.metrics.contains(k))
              _RefRow(key: ValueKey('ref$k'), nutrient: k, label: '${nrL(context, en, es)} ($unit)', value: s.refs[k]),
        ],
      ],
    );
  }
}

class _RefRow extends ConsumerStatefulWidget {
  const _RefRow({super.key, required this.nutrient, required this.label, required this.value});
  final String nutrient;
  final String label;
  final (num?, num?)? value;
  @override
  ConsumerState<_RefRow> createState() => _RefRowState();
}

class _RefRowState extends ConsumerState<_RefRow> {
  late final _min = TextEditingController(
    text: widget.value?.$1 == null ? '' : _n(widget.value!.$1!).replaceAll(',', ''),
  );
  late final _max = TextEditingController(
    text: widget.value?.$2 == null ? '' : _n(widget.value!.$2!).replaceAll(',', ''),
  );

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _save() {
    num? p(String v) => num.tryParse(v.trim().replaceAll(',', '.'));
    final lo = p(_min.text), hi = p(_max.text);
    final refs = {
      for (final e in ref.read(nrSettingsProvider).refs.entries) e.key: {'min': e.value.$1, 'max': e.value.$2},
    };
    if (lo == null && hi == null) {
      refs.remove(widget.nutrient);
    } else {
      refs[widget.nutrient] = {'min': lo, 'max': hi};
    }
    nrSaveSettings(ref, {'refs': refs});
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(flex: 3, child: Text(widget.label, style: Theme.of(context).textTheme.bodyMedium)),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: PrismTextField(
            controller: _min,
            labelText: nrL(context, 'From', 'Desde'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _save(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: PrismTextField(
            controller: _max,
            labelText: nrL(context, 'To', 'Hasta'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _save(),
          ),
        ),
      ],
    ),
  );
}

Future<String?> _askText(BuildContext context, String title, {String initial = '', String? hint}) async {
  final c = TextEditingController(text: initial);
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (_) => PrismTextField(controller: c, autofocus: true, hintText: hint),
    actions: [
      Builder(
        builder: (b) =>
            PrismButton(label: 'OK', tone: PrismButtonTone.filled, onPressed: () => Navigator.of(b).pop(true)),
      ),
    ],
  );
  final v = c.text.trim();
  c.dispose();
  return ok == true && v.isNotEmpty ? v : null;
}

Future<num?> _askNumber(BuildContext context, String title, num initial) async {
  final v = await _askText(context, title, initial: '$initial');
  final n = v == null ? null : num.tryParse(v.replaceAll(',', '.'));
  return n == null || n <= 0 ? null : n;
}

Future<NrGoal?> _askNutrient(BuildContext context, NrSettings s, String id) async {
  final keys = [
    for (final n in nrNutrients)
      if ((n.$1 == 'kcal' && s.showEnergy) || s.metrics.contains(n.$1)) n,
  ];
  if (keys.isEmpty) return null;
  var key = keys.first.$1;
  final lo = TextEditingController(), hi = TextEditingController();
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: nrL(context, 'Nutrient range', 'Rango de nutriente'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es, _) in keys)
                PrismChip(label: nrL(context, en, es), selected: key == k, onTap: () => set(() => key = k)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PrismTextField(
                  controller: lo,
                  labelText: nrL(context, 'From', 'Desde'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismTextField(
                  controller: hi,
                  labelText: nrL(context, 'To', 'Hasta'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    actions: [
      Builder(
        builder: (b) =>
            PrismButton(label: 'OK', tone: PrismButtonTone.filled, onPressed: () => Navigator.of(b).pop(true)),
      ),
    ],
  );
  final min = num.tryParse(lo.text.trim().replaceAll(',', '.'));
  final max = num.tryParse(hi.text.trim().replaceAll(',', '.'));
  lo.dispose();
  hi.dispose();
  if (ok != true || (min == null && max == null)) return null;
  return NrGoal(id, 'nutrient', key: key, min: min, max: max);
}

/// Ring beside its rows, or above them when the card is very narrow.
/// Expects [ring, gap, Expanded(rows)].
class _RingLayout extends StatelessWidget {
  const _RingLayout({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth >= 330) return Row(children: children);
      final rows = children.last is Expanded ? (children.last as Expanded).child : children.last;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: children.first),
          const SizedBox(height: 12),
          rows,
        ],
      );
    },
  );
}
