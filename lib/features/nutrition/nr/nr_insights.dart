// Insights: descriptive patterns only — what was eaten, enjoyed and tried,
// hydration, timing and food spending (read from Finances). No scores,
// targets, streaks or judgements. Nutrition sums show only known values.
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Range start for an insights window ending today.
DateTime nrRangeStart(String range, DateTime now) => switch (range) {
  'week' => nrDay(now).subtract(const Duration(days: 6)),
  'quarter' => DateTime(now.year, now.month - 3, now.day),
  'year' => DateTime(now.year - 1, now.month, now.day),
  _ => DateTime(now.year, now.month - 1, now.day),
};

/// Foods logged for the first time inside the window.
List<String> nrNewFoods(Iterable<TrackerRecord> all, DateTime from) {
  final first = <String, (DateTime, String)>{};
  for (final m in all) {
    final k = m.title.trim().toLowerCase();
    if (k.isEmpty) continue;
    final w = nrWhen(m);
    final cur = first[k];
    if (cur == null || w.isBefore(cur.$1)) first[k] = (w, m.title.trim());
  }
  return [
    for (final v in first.values)
      if (!v.$1.isBefore(from)) v.$2,
  ];
}

class NrInsightsTab extends ConsumerStatefulWidget {
  const NrInsightsTab({super.key, this.member});
  final String? member;
  @override
  ConsumerState<NrInsightsTab> createState() => _NrInsightsTabState();
}

class _NrInsightsTabState extends ConsumerState<NrInsightsTab> {
  String _range = 'month';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = nrRangeStart(_range, now);
    final end = nrDay(now).add(const Duration(days: 1));
    final s = ref.watch(nrSettingsProvider);
    final allMeals = [
      for (final m in ref.watch(nrMealsProvider))
        if (nrMatchesMember(m, widget.member)) m,
    ];
    final meals = [
      for (final m in allMeals)
        if (!nrWhen(m).isBefore(from)) m,
    ];
    final drinks = [
      for (final d in ref.watch(nrDrinksProvider))
        if (nrMatchesMember(d, widget.member) && !nrWhen(d).isBefore(from)) d,
    ];
    final tpls = ref.watch(nrDrinkTplsProvider);
    final templates = ref.watch(nrTemplateByKeyProvider);
    final restaurants = ref.watch(nrRestaurantByKeyProvider);
    final members = ref.watch(nrMembersByIdProvider);
    final t = Theme.of(context);

    final distinct = {for (final m in meals) m.title.trim().toLowerCase()}..remove('');
    final newFoods = nrNewFoods(allMeals, from);
    final out = meals.where((m) => m.str('rest') != null).length;
    final cooked = meals.where((m) => m.str('recipe') != null).length;
    final top = nrTopFoods(meals);
    final enjoyed = nrMostEnjoyed(meals);
    final variety = nrVarietyByWeek(allMeals, now);
    final cuisines = nrCuisineCounts(meals, templates, restaurants).entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // When meals happen (descriptive).
    final timing = <String, int>{'morning': 0, 'midday': 0, 'evening': 0, 'late': 0};
    for (final m in meals) {
      final h = nrWhen(m).hour;
      final k = h >= 5 && h < 11
          ? 'morning'
          : h < 16 && h >= 11
          ? 'midday'
          : h >= 16 && h < 22
          ? 'evening'
          : 'late';
      timing[k] = timing[k]! + 1;
    }

    // Hydration.
    final hyd = nrHydrationByDay(drinks, tpls);
    final hydDays = hyd.values.where((v) => v > 0).length;
    final hydTotal = hyd.values.fold<int>(0, (a, b) => a + b);
    final drinkGroups = <String, int>{};
    for (final d in drinks) {
      final g = nrDrinkTpl(tpls, d.str('bev'))?.group ?? 'water';
      drinkGroups[g] = (drinkGroups[g] ?? 0) + 1;
    }

    // Who.
    final byMember = <String, int>{};
    for (final m in meals) {
      for (final id in nrMembersOf(m)) {
        byMember[id] = (byMember[id] ?? 0) + 1;
      }
    }

    // Enjoyment and comfort averages (only where rated).
    double? avg(String k) {
      final v = [for (final m in meals) ?m.integer(k)];
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    final spend = s.spending && !s.hidePrices ? nrSpending(ref.watch(nrFoodTxnsProvider), (from, end), s) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'week', label: nrL(context, '7 days', '7 días')),
            PrismSegment(value: 'month', label: nrL(context, 'Month', 'Mes')),
            PrismSegment(value: 'quarter', label: nrL(context, '3 months', '3 meses')),
            PrismSegment(value: 'year', label: nrL(context, 'Year', 'Año')),
          ],
          selected: _range,
          onChanged: (v) => setState(() => _range = v),
        ),
        const SizedBox(height: 10),
        SectionSwitcher(
          id: _range,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (meals.isEmpty && drinks.isEmpty)
                NrEmpty(
                  nrL(context, 'Patterns appear here as you log food and drinks.', 'Los patrones aparecen aquí al registrar comida y bebida.'),
                  icon: Icons.insights_outlined,
                ),
              if (meals.isNotEmpty) ...[
                _Facts(
                  items: [
                    (nrL(context, 'Meals logged', 'Comidas'), '${meals.length}'),
                    (nrL(context, 'Different foods', 'Comidas distintas'), '${distinct.length}'),
                    (nrL(context, 'New this time', 'Nuevas'), '${newFoods.length}'),
                    (nrL(context, 'From restaurants', 'De restaurantes'), '$out'),
                    (nrL(context, 'From recipes', 'De recetas'), '$cooked'),
                    if (avg('enjoy') != null) (nrL(context, 'Average enjoyment', 'Disfrute medio'), '${avg('enjoy')!.toStringAsFixed(1)} / 5'),
                  ],
                ),
                if (newFoods.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Tried for the first time', 'Probado por primera vez'), icon: Icons.auto_awesome_outlined),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final f in newFoods.take(16)) PrismChip(label: f, selected: false, onTap: null)]),
                ],
                if (top.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Most logged', 'Más registradas'), icon: Icons.restaurant_menu_outlined),
                  _Bars(rows: [for (final (n, c) in top) (n, c, '$c')]),
                ],
                if (enjoyed.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Enjoyed most', 'Lo más disfrutado'), icon: Icons.favorite_outline),
                  for (final (n, a, c) in enjoyed)
                    PrismListRow(
                      dense: true,
                      title: Text(n),
                      trailing: Text('${a.toStringAsFixed(1)} / 5 · ×$c', style: t.textTheme.bodySmall),
                    ),
                ],
                NrHeading(nrL(context, 'Variety by week', 'Variedad por semana'), icon: Icons.grid_view_outlined),
                _Columns(values: variety, labels: [for (var i = variety.length - 1; i >= 0; i--) i == 0 ? nrL(context, 'now', 'ahora') : '-$i']),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    nrL(context, 'Different foods each week. There is no right number.', 'Comidas distintas por semana. No hay un número correcto.'),
                    style: t.textTheme.bodySmall,
                  ),
                ),
                if (cuisines.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Cuisines', 'Cocinas'), icon: Icons.public),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final e in cuisines) PrismChip(label: '${nrCuisineName(context, e.key)} · ${e.value}', selected: false, onTap: null)],
                  ),
                ],
                NrHeading(nrL(context, 'When meals happen', 'Cuándo se come'), icon: Icons.schedule),
                _Bars(
                  rows: [
                    (nrL(context, 'Morning', 'Mañana'), timing['morning']!, '${timing['morning']}'),
                    (nrL(context, 'Midday', 'Mediodía'), timing['midday']!, '${timing['midday']}'),
                    (nrL(context, 'Evening', 'Tarde-noche'), timing['evening']!, '${timing['evening']}'),
                    (nrL(context, 'Late night', 'Madrugada'), timing['late']!, '${timing['late']}'),
                  ],
                ),
                if (byMember.length > 1 || (byMember.isNotEmpty && widget.member == null)) ...[
                  NrHeading(nrL(context, 'Who logged', 'Quién registró'), icon: Icons.people_outline),
                  _Bars(
                    rows: [
                      for (final e in (byMember.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(10))
                        (nrMemberName(members, e.key), e.value, '${e.value}'),
                    ],
                  ),
                ],
              ],
              if (drinks.isNotEmpty) ...[
                NrHeading(nrL(context, 'Drinks', 'Bebidas'), icon: Icons.local_drink_outlined),
                if (s.hydrationHistory)
                  _Facts(
                    items: [
                      (nrL(context, 'Drinks logged', 'Bebidas'), '${drinks.length}'),
                      (nrL(context, 'Days with drinks', 'Días con bebidas'), '$hydDays'),
                      if (hydDays > 0) (nrL(context, 'Typical day', 'Día típico'), nrVolume(hydTotal ~/ hydDays, s.volumeUnit)),
                    ],
                  ),
                const SizedBox(height: 6),
                _Bars(
                  rows: [
                    for (final e in (drinkGroups.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                      (nrDrinkGroupName(context, e.key), e.value, '${e.value}'),
                  ],
                ),
              ],
              if (spend != null) ...[
                NrHeading(
                  nrL(context, 'Food spending', 'Gasto en comida'),
                  icon: Icons.account_balance_wallet_outlined,
                  action: nrL(context, 'Budgets in Finances', 'Presupuestos en Finanzas'),
                  onAction: () => context.push(AppRoutePaths.finance),
                ),
                if (spend.count == 0 && spend.refunds == 0)
                  NrEmpty(nrL(context, 'No food spending recorded in Finances for this time.', 'No hay gasto en comida en Finanzas para este periodo.'))
                else ...[
                  _Facts(
                    items: [
                      (nrL(context, 'Total', 'Total'), nrMoney(ref, spend.total)),
                      (nrL(context, 'Eating out', 'Comer fuera'), nrMoney(ref, spend.dining)),
                      (nrL(context, 'Groceries', 'Súper'), nrMoney(ref, spend.groceries)),
                      (nrL(context, 'Drinks', 'Bebidas'), nrMoney(ref, spend.drinks)),
                      if (spend.refunds > 0) (nrL(context, 'Refunds and paybacks', 'Reembolsos'), '−${nrMoney(ref, spend.refunds)}'),
                      (nrL(context, 'Purchases', 'Compras'), '${spend.count}'),
                    ],
                  ),
                  if (spend.byMerchant.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(nrL(context, 'Where', 'Dónde'), style: t.textTheme.labelLarge),
                    _Bars(
                      rows: [
                        for (final e in (spend.byMerchant.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(8))
                          (e.key, e.value, nrMoney(ref, e.value)),
                      ],
                    ),
                  ],
                  if (spend.byMember.length > 1) ...[
                    const SizedBox(height: 8),
                    Text(nrL(context, 'Who paid', 'Quién pagó'), style: t.textTheme.labelLarge),
                    _Bars(rows: [for (final e in spend.byMember.entries) (nrMemberName(members, e.key), e.value, nrMoney(ref, e.value))]),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      nrL(
                        context,
                        'Read from your Finances ledger, including food purchases entered there directly.',
                        'Leído de tu registro de Finanzas, incluidas las compras de comida añadidas allí.',
                      ),
                      style: t.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
              if (s.showNutrition && !s.gentle && meals.isNotEmpty) ...[
                NrHeading(nrL(context, 'Nutrition you recorded', 'Nutrición registrada'), icon: Icons.science_outlined),
                for (final k in s.metrics)
                  Builder(
                    builder: (context) {
                      final info = nrNutrients.where((n) => n.$1 == k).firstOrNull;
                      if (info == null || (k == 'kcal' && !s.showEnergy)) return const SizedBox.shrink();
                      final r = nrNutrientSum([...meals, ...drinks], k);
                      return PrismListRow(
                        dense: true,
                        title: Text(nrL(context, info.$2, info.$3)),
                        subtitle: Text(nrL(context, '${r.known} of ${r.total} logs include this', '${r.known} de ${r.total} registros lo incluyen')),
                        trailing: Text(r.known == 0 ? '—' : '${_num(r.sum)} ${info.$4}'),
                      );
                    },
                  ),
                Text(
                  nrL(
                    context,
                    'Totals only add values you entered. Logs without a value are left out, not counted as zero.',
                    'Los totales solo suman valores introducidos. Los registros sin valor se omiten, no cuentan como cero.',
                  ),
                  style: t.textTheme.bodySmall,
                ),
              ],
              if (avg('comfort') != null) ...[
                NrHeading(nrL(context, 'Comfort after eating', 'Comodidad tras comer'), icon: Icons.spa_outlined),
                Text(
                  nrL(
                    context,
                    'Average ${avg('comfort')!.toStringAsFixed(1)} / 5 across rated meals.',
                    'Media ${avg('comfort')!.toStringAsFixed(1)} / 5 en comidas valoradas.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

String _num(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

class _Facts extends StatelessWidget {
  const _Facts({required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return PrismSurface(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 18,
        runSpacing: 10,
        children: [
          for (final (k, v) in items)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 90),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(v, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(k, style: t.textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Horizontal bars (label, value, shown text).
class _Bars extends StatelessWidget {
  const _Bars({required this.rows});
  final List<(String, int, String)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    final max = rows.map((r) => r.$2).fold<int>(1, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final (label, v, text) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: v <= 0 ? 0 : v / max, minHeight: 8, backgroundColor: t.colorScheme.surfaceContainerHighest),
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Text(text, textAlign: TextAlign.end, style: t.textTheme.bodySmall),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Small vertical columns for weekly values.
class _Columns extends StatelessWidget {
  const _Columns({required this.values, required this.labels});
  final List<int> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final max = values.fold<int>(1, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${values[i]}', style: t.textTheme.labelSmall),
                    const SizedBox(height: 2),
                    Container(
                      height: 56 * (values[i] / max),
                      decoration: BoxDecoration(
                        color: i == values.length - 1 ? t.colorScheme.primary : t.colorScheme.primary.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(labels[i], style: t.textTheme.labelSmall, maxLines: 1),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
