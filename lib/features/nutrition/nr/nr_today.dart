// Today: a diary-style page for one day. The date strip picks the day; the
// sections (quick actions, hydration, the food diary in one of five
// layouts, plans, recents, favourites, orders, spending, reminders, journal)
// can be reordered and hidden.
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_drinks.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_meals.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_pantry.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_planner.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_profiles.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Runs a quick action from the toolbar.
Future<void> nrRunQuickAction(
  BuildContext context,
  String key,
  DateTime day, {
  void Function(String tab)? goTab,
}) async {
  final now = DateTime.now();
  final at = nrDay(day) == nrDay(now) ? now : DateTime(day.year, day.month, day.day, 12);
  switch (key) {
    case 'drink':
      await showNrDrinkSheet(context, date: at);
    case 'quicktext':
      await showNrLogSheet(context, date: at, method: 'quick');
    case 'order':
      final r = await nrPickRestaurant(context);
      if (r != null && context.mounted) await showNrOrderSheet(context, restaurantKey: r.key, date: at);
    case 'scan':
      await showNrLogSheet(context, date: at, method: 'barcode');
    case 'photo':
      await showNrLogSheet(context, date: at, method: 'photo');
    case 'recipe':
      final r = await nrPickRecipe(context);
      if (r != null && context.mounted) await showNrLogSheet(context, date: at, recipe: r);
    case 'again':
      await showNrLogSheet(context, date: at, method: 'recent');
    case 'journal':
      await showNrJournal(context, day);
    case 'shopping':
      goTab?.call('shopping');
    default:
      await showNrLogSheet(context, date: at);
  }
}

class NrTodayTab extends ConsumerStatefulWidget {
  const NrTodayTab({super.key, this.member, required this.goTab});
  final String? member;
  final void Function(String tab) goTab;
  @override
  ConsumerState<NrTodayTab> createState() => _NrTodayTabState();
}

class _NrTodayTabState extends ConsumerState<NrTodayTab> {
  DateTime _day = nrDay(DateTime.now());
  final _collapsed = <String>{};

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final allMeals = ref.watch(nrMealsProvider);
    final allDrinks = ref.watch(nrDrinksProvider);
    final meals = [
      for (final m in allMeals)
        if (nrDay(nrWhen(m)) == _day && nrMatchesMember(m, widget.member)) m,
    ]..sort((a, b) => nrWhen(a).compareTo(nrWhen(b)));
    final drinks = [
      for (final d in allDrinks)
        if (nrDay(nrWhen(d)) == _day && nrMatchesMember(d, widget.member)) d,
    ]..sort((a, b) => nrWhen(a).compareTo(nrWhen(b)));
    final marks = {for (final m in allMeals) nrDay(nrWhen(m))};
    final hidden = s.hiddenSections;
    final sections = [
      for (final k in s.sectionOrder)
        if (!hidden.contains(k)) k,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrDateStrip(selected: _day, onChanged: (d) => setState(() => _day = nrDay(d)), marks: marks),
        for (final k in sections)
          switch (k) {
            'quick' => _QuickBar(day: _day, goTab: widget.goTab),
            'hydration' => _Hydration(day: _day, drinks: drinks, goTab: widget.goTab),
            'timeline' => _Diary(
              day: _day,
              meals: meals,
              drinks: drinks,
              layout: s.layout,
              collapsed: _collapsed,
              onToggle: (c) =>
                  setState(() => _collapsed.contains(c) ? _collapsed.remove(c) : _collapsed.add(c)),
            ),
            'planned' => _Planned(day: _day, member: widget.member),
            'recent' => const _Recent(),
            'favorites' => const _Favorites(),
            'orders' => _Orders(member: widget.member),
            'spending' => _Spending(day: _day, goTab: widget.goTab),
            'reminders' => _Reminders(goTab: widget.goTab),
            'journal' => _Journal(day: _day),
            _ => const SizedBox.shrink(),
          },
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            onPressed: () => _customise(context),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(nrL(context, 'Customise this page', 'Personalizar esta página')),
          ),
        ),
      ],
    );
  }

  Future<void> _customise(BuildContext context) => PrismSheet.show(
    context: context,
    title: nrL(context, 'Today page', 'Página de Hoy'),
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final s = ref.watch(nrSettingsProvider);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrackerLabel(nrL(ctx, 'Layout', 'Diseño')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, icon, en, es) in nrLayouts)
                  PrismChip(
                    avatar: Icon(icon, size: 15),
                    label: nrL(ctx, en, es),
                    selected: s.layout == k,
                    onTap: () => nrSaveSettings(ref, {'layout': k}),
                  ),
              ],
            ),
            TrackerLabel(nrL(ctx, 'Sections', 'Secciones')),
            NrOrderEditor(
              items: {for (final (k, en, es) in nrTodaySections) k: nrL(ctx, en, es)},
              order: s.sectionOrder,
              hidden: s.hiddenSections.difference({if (!s.spending) 'spending', if (!s.journal) 'journal'}),
              onChanged: (o, h) => nrSaveSettings(ref, {'sections': o, 'hiddenSections': h.toList()}),
            ),
          ],
        );
      },
    ),
  );
}

class _QuickBar extends ConsumerWidget {
  const _QuickBar({required this.day, required this.goTab});
  final DateTime day;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final actions = [for (final k in s.quick) ?nrQuickActions.where((q) => q.$1 == k).firstOrNull];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (i, (k, icon, en, es)) in actions.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: i == 0
                    ? PrismButton(
                        icon: icon,
                        label: nrL(context, en, es),
                        tone: PrismButtonTone.filled,
                        onPressed: () => nrRunQuickAction(context, k, day, goTab: goTab),
                      )
                    : PrismButton(
                        icon: icon,
                        label: nrL(context, en, es),
                        onPressed: () => nrRunQuickAction(context, k, day, goTab: goTab),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hydration extends ConsumerWidget {
  const _Hydration({required this.day, required this.drinks, required this.goTab});
  final DateTime day;
  final List<TrackerRecord> drinks;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider);
    final ml = drinks.where((d) => nrDrinkHydrates(d, tpls)).fold<int>(0, (a, d) => a + nrDrinkMl(d));
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(
          nrL(context, 'Hydration', 'Hidratación'),
          icon: Icons.water_drop_outlined,
          action: s.hydrationHistory && ml > 0
              ? nrVolume(ml, s.volumeUnit)
              : nrL(context, 'History', 'Historial'),
          onAction: () => goTab('drinks'),
        ),
        if (s.hydrationHistory && s.goalMl != null && ml > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (ml / s.goalMl!).clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: t.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        NrQuickDrinks(date: day, compact: true),
      ],
    );
  }
}

/// The day's food diary in the chosen layout.
class _Diary extends ConsumerWidget {
  const _Diary({
    required this.day,
    required this.meals,
    required this.drinks,
    required this.layout,
    required this.collapsed,
    required this.onToggle,
  });
  final DateTime day;
  final List<TrackerRecord> meals;
  final List<TrackerRecord> drinks;
  final String layout;
  final Set<String> collapsed;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final empty = meals.isEmpty && drinks.isEmpty;
    final title = nrDay(day) == nrDay(DateTime.now())
        ? nrL(context, 'Today’s diary', 'Diario de hoy')
        : nrL(context, 'Diary · ${nrDate(context, day)}', 'Diario · ${nrDate(context, day)}');
    Widget body;
    if (empty) {
      body = NrEmpty(
        nrL(context, 'Nothing logged for this day yet.', 'Aún no hay nada registrado este día.'),
        icon: Icons.restaurant_outlined,
        action: nrL(context, 'Log food', 'Registrar comida'),
        onAction: () => showNrLogSheet(
          context,
          date: nrDay(day) == nrDay(DateTime.now()) ? null : DateTime(day.year, day.month, day.day, 12),
        ),
      );
    } else {
      body = switch (layout) {
        'diary' => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in cats)
              _DiarySection(
                cat: c,
                meals: [
                  for (final m in meals)
                    if ((m.str('cat') ?? nrGuessCat(nrWhen(m))) == c.id) m,
                ],
                open: !collapsed.contains(c.id),
                onToggle: () => onToggle(c.id),
                day: day,
              ),
            if (drinks.isNotEmpty)
              _DrinksSection(
                drinks: drinks,
                open: !collapsed.contains('_drinks'),
                onToggle: () => onToggle('_drinks'),
              ),
          ],
        ),
        'compact' => PrismSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final r in _merged())
                PrismListRow(
                  dense: true,
                  leading: SizedBox(
                    width: 64,
                    child: Text(nrTime(context, nrWhen(r)), style: t.textTheme.bodySmall),
                  ),
                  title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Icon(
                    r.kind == NrKind.drink ? Icons.local_drink_outlined : nrCatIcon(cats, r.str('cat')),
                    size: 18,
                  ),
                  onTap: () => r.kind == NrKind.drink
                      ? showNrDrinkSheet(context, editing: r)
                      : showNrMealDetail(context, r.id),
                ),
            ],
          ),
        ),
        'photo' => LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth > 700
                ? 4
                : c.maxWidth > 420
                ? 3
                : 2;
            return GridView.count(
              crossAxisCount: cols,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [for (final m in meals) NrMealPhoto(meal: m)],
            );
          },
        ),
        'overview' => _Overview(meals: meals, drinks: drinks),
        _ => _Timeline(items: _merged()),
      };
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(title, icon: Icons.menu_book_outlined),
        body,
      ],
    );
  }

  List<TrackerRecord> _merged() => [...meals, ...drinks]..sort((a, b) => nrWhen(a).compareTo(nrWhen(b)));
}

/// Vertical timeline: a time rail on the left, entries on the right.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.items});
  final List<TrackerRecord> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      children: [
        for (final (i, r) in items.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 58,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      nrTime(context, nrWhen(r)),
                      style: t.textTheme.labelSmall,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ),
                SizedBox(
                  width: 22,
                  child: Column(
                    children: [
                      Container(
                        width: 2,
                        height: 14,
                        color: i == 0 ? Colors.transparent : t.colorScheme.outlineVariant,
                      ),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: r.kind == NrKind.drink ? t.colorScheme.tertiary : t.colorScheme.primary,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          width: 2,
                          color: i == items.length - 1 ? Colors.transparent : t.colorScheme.outlineVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: r.kind == NrKind.drink ? NrDrinkRow(drink: r) : NrMealTile(meal: r),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DiarySection extends StatelessWidget {
  const _DiarySection({
    required this.cat,
    required this.meals,
    required this.open,
    required this.onToggle,
    required this.day,
  });
  final NrMealCat cat;
  final List<TrackerRecord> meals;
  final bool open;
  final VoidCallback onToggle;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Row(
              children: [
                Icon(cat.icon, size: 18, color: t.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(cat.name, style: t.textTheme.labelLarge)),
                if (meals.isNotEmpty) Text('${meals.length}', style: t.textTheme.labelMedium),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: nrL(context, 'Add to ${cat.name}', 'Añadir a ${cat.name}'),
                  icon: const Icon(Icons.add, size: 20),
                  onPressed: () => showNrLogSheet(
                    context,
                    cat: cat.id,
                    date: nrDay(day) == nrDay(DateTime.now())
                        ? null
                        : DateTime(day.year, day.month, day.day, 12),
                  ),
                ),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.expand_more, size: 20),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: open
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (meals.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 28, bottom: 6),
                        child: Text(nrL(context, 'Nothing here', 'Nada aquí'), style: t.textTheme.bodySmall),
                      ),
                    for (final m in meals) NrMealTile(meal: m),
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
        Divider(height: 1, color: t.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ],
    );
  }
}

class _DrinksSection extends StatelessWidget {
  const _DrinksSection({required this.drinks, required this.open, required this.onToggle});
  final List<TrackerRecord> drinks;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Row(
              children: [
                Icon(Icons.local_drink_outlined, size: 18, color: t.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(nrL(context, 'Drinks', 'Bebidas'), style: t.textTheme.labelLarge)),
                Text('${drinks.length}', style: t.textTheme.labelMedium),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.expand_more, size: 20),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: open
              ? Column(children: [for (final d in drinks) NrDrinkRow(drink: d)])
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Personalised overview: a short summary line, photos, then the list.
class _Overview extends ConsumerWidget {
  const _Overview({required this.meals, required this.drinks});
  final List<TrackerRecord> meals;
  final List<TrackerRecord> drinks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider);
    final ml = drinks.where((d) => nrDrinkHydrates(d, tpls)).fold<int>(0, (a, d) => a + nrDrinkMl(d));
    final enjoyed = [
      for (final m in meals)
        if ((m.integer('enjoy') ?? 0) >= 4) m.title,
    ];
    final photos = [
      for (final m in meals)
        if (m.strings('media').isNotEmpty) m,
    ];
    final t = Theme.of(context);
    final facts = [
      nrL(context, '${meals.length} meals', '${meals.length} comidas'),
      if (drinks.isNotEmpty) nrL(context, '${drinks.length} drinks', '${drinks.length} bebidas'),
      if (s.hydrationHistory && ml > 0) nrVolume(ml, s.volumeUnit),
      if (enjoyed.isNotEmpty)
        nrL(context, 'enjoyed: ${enjoyed.take(3).join(', ')}', 'disfrutado: ${enjoyed.take(3).join(', ')}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(facts.join(' · '), style: t.textTheme.bodyMedium),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final m in photos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(width: 96, child: NrMealPhoto(meal: m)),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        for (final m in meals) NrMealTile(meal: m, dense: true),
        for (final d in drinks) NrDrinkRow(drink: d),
      ],
    );
  }
}

class _Planned extends ConsumerWidget {
  const _Planned({required this.day, this.member});
  final DateTime day;
  final String? member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = [
      for (final p in nrPlansOn(ref.watch(nrPlansProvider), day))
        if (member == null || nrMatchesMember(p, member) || p.str('prep') == member) p,
    ];
    if (plans.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Planned', 'Planificado'), icon: Icons.event_note_outlined),
        for (final p in plans) NrPlanRow(plan: p, day: day),
      ],
    );
  }
}

class _Recent extends ConsumerWidget {
  const _Recent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = [...ref.watch(nrMealsProvider)]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final seen = <String>{};
    final recent = <TrackerRecord>[];
    for (final m in meals) {
      if (seen.add(m.title.trim().toLowerCase()) && m.title.trim().isNotEmpty) recent.add(m);
      if (recent.length >= 8) break;
    }
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Log again', 'Registrar de nuevo'), icon: Icons.history),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in recent)
              PrismChip(
                avatar: const Icon(Icons.replay, size: 15),
                label: m.title,
                selected: false,
                onTap: () => showNrLogSheet(context, copyFrom: m),
              ),
          ],
        ),
      ],
    );
  }
}

class _Favorites extends ConsumerWidget {
  const _Favorites();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favs = [
      for (final t in ref.watch(nrTemplatesProvider))
        if (t.favorite && !t.archived) t,
    ];
    if (favs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Favourites', 'Favoritos'), icon: Icons.star_outline),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in favs.take(12))
              PrismChip(
                avatar: Icon(nrGroupIcon(t.group), size: 15),
                label: t.name,
                selected: false,
                onTap: () => showNrLogSheet(context, template: t),
              ),
          ],
        ),
      ],
    );
  }
}

class _Orders extends ConsumerWidget {
  const _Orders({this.member});
  final String? member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = [
      for (final o in ref.watch(nrOrderLogsProvider))
        if (nrMatchesMember(o, member)) o,
    ]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    if (orders.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Recent orders', 'Pedidos recientes'), icon: Icons.storefront_outlined),
        for (final o in orders.take(3)) NrOrderRow(meal: o),
      ],
    );
  }
}

class _Spending extends ConsumerWidget {
  const _Spending({required this.day, required this.goTab});
  final DateTime day;
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    if (s.hidePrices) return const SizedBox.shrink();
    final txns = ref.watch(nrFoodTxnsProvider);
    final d = nrDay(day);
    final dayS = nrSpending(txns, (d, d.add(const Duration(days: 1))), s);
    final weekS = nrSpending(txns, (d.subtract(const Duration(days: 6)), d.add(const Duration(days: 1))), s);
    if (weekS.count == 0 && weekS.refunds == 0) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(
          nrL(context, 'Food spending', 'Gasto en comida'),
          icon: Icons.account_balance_wallet_outlined,
          action: nrL(context, 'More', 'Más'),
          onAction: () => goTab('insights'),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nrMoney(ref, dayS.total), style: t.textTheme.titleMedium),
                  Text(nrL(context, 'This day', 'Este día'), style: t.textTheme.bodySmall),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nrMoney(ref, weekS.total), style: t.textTheme.titleMedium),
                  Text(nrL(context, 'Last 7 days', 'Últimos 7 días'), style: t.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Reminders extends ConsumerWidget {
  const _Reminders({required this.goTab});
  final void Function(String) goTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final pantry = ref.watch(nrPantryProvider);
    final soon = [
      for (final p in pantry)
        if ((nrDaysToExpiry(p, now) ?? 99) <= 3) p,
    ]..sort((a, b) => (nrDaysToExpiry(a, now) ?? 0).compareTo(nrDaysToExpiry(b, now) ?? 0));
    final low = [
      for (final p in pantry)
        if (nrLowStock(p)) p,
    ];
    final openLists = ref
        .watch(nrShopItemsProvider)
        .values
        .fold<int>(0, (a, l) => a + l.where((i) => !i.flag('done')).length);
    if (soon.isEmpty && low.isEmpty && openLists == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Reminders', 'Recordatorios'), icon: Icons.notifications_none),
        for (final p in soon.take(4))
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.event_busy_outlined, size: 20),
            title: Text(p.title),
            subtitle: Text(_expiryText(context, nrDaysToExpiry(p, now)!)),
            onTap: () => showNrPantryEditor(context, editing: p),
          ),
        if (low.isNotEmpty)
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.inventory_2_outlined, size: 20),
            title: Text(nrL(context, 'Running low', 'Queda poco')),
            subtitle: Text(low.take(4).map((p) => p.title).join(', ')),
            onTap: () => goTab('pantry'),
          ),
        if (openLists > 0)
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.shopping_basket_outlined, size: 20),
            title: Text(nrL(context, '$openLists on your shopping lists', '$openLists en tus listas')),
            onTap: () => goTab('shopping'),
          ),
      ],
    );
  }

  String _expiryText(BuildContext context, int d) => d < 0
      ? nrL(context, 'Past its date', 'Pasada la fecha')
      : d == 0
      ? nrL(context, 'Best used today', 'Mejor usar hoy')
      : d == 1
      ? nrL(context, 'Best used by tomorrow', 'Mejor usar mañana')
      : nrL(context, 'Best used within $d days', 'Mejor usar en $d días');
}

class _Journal extends ConsumerWidget {
  const _Journal({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = nrJournalOn(ref.watch(nrJournalProvider), day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NrHeading(nrL(context, 'Food journal', 'Diario de comida'), icon: Icons.edit_note),
        PrismSurface(
          padding: const EdgeInsets.all(12),
          onTap: () => showNrJournal(context, day),
          child: Text(
            (e?.body ?? '').isNotEmpty
                ? e!.body!
                : nrL(context, 'Write a few words about food today…', 'Escribe algo sobre la comida de hoy…'),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: (e?.body ?? '').isEmpty
                ? Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)
                : null,
          ),
        ),
      ],
    );
  }
}
