// Meals: the whole food history, grouped by day, searchable and filterable
// by meal, headmate and how it was logged. The meal tile is shared with
// Today's layouts.
import 'dart:async';

import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_purchase.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Icon for a meal category (custom categories share one icon).
IconData nrCatIcon(List<NrMealCat> cats, String? id) => cats.where((c) => c.id == id).firstOrNull?.icon ?? Icons.restaurant_outlined;

/// One meal in a list: photo or category icon, name, time and a short line
/// of details. Tapping opens the detail sheet.
class NrMealTile extends ConsumerWidget {
  const NrMealTile({super.key, required this.meal, this.showDate = false, this.dense = false});
  final TrackerRecord meal;
  final bool showDate;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = meal;
    final s = ref.watch(nrSettingsProvider);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final rest = ref.watch(nrRestaurantByKeyProvider)[r.str('rest')];
    final p = NrPurchase.fromRecord(r);
    final when = nrWhen(r);
    final cat = cats.where((c) => c.id == r.str('cat')).firstOrNull;
    final items = nrOrderItems(r);
    final line = [
      if (showDate) nrShortDate(context, when),
      nrTime(context, when),
      if (!dense && cat != null) cat.name,
      if (rest != null) rest.name,
      if (items.length > 1) nrL(context, '${items.length} items', '${items.length} artículos'),
    ].join(' · ');
    final enjoy = r.integer('enjoy');
    final t = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 2 : 6),
      child: PrismSurface(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 6 : 8),
        onTap: () => showNrMealDetail(context, r.id),
        onLongPress: () async {
          final ok = await nrDeleteWithPurchase(context, ref, r);
          if (ok && context.mounted) PrismToast.show(context, message: nrL(context, 'Removed', 'Eliminado'));
        },
        child: Row(
          children: [
            if (!dense) ...[NrThumb(media: r.strings('media').firstOrNull, icon: nrCatIcon(cats, r.str('cat')), size: 40), const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.title.isEmpty ? nrL(context, 'Untitled meal', 'Comida sin nombre') : r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dense ? t.textTheme.bodyMedium : t.textTheme.bodyLarge,
                  ),
                  Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.bodySmall),
                ],
              ),
            ),
            if (enjoy != null && !dense)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite, size: 14, color: t.colorScheme.primary),
                    const SizedBox(width: 2),
                    Text('$enjoy', style: t.textTheme.labelSmall),
                  ],
                ),
              ),
            const SizedBox(width: 6),
            NrMemberStack(ids: nrMembersOf(r)),
            if (p?.paid != null && !s.hidePrices) Padding(padding: const EdgeInsets.only(left: 8), child: Text(nrMoney(ref, p!.paid!))),
          ],
        ),
      ),
    );
  }
}

/// A square photo tile for the photo journal layout.
class NrMealPhoto extends ConsumerWidget {
  const NrMealPhoto({super.key, required this.meal});
  final TrackerRecord meal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final media = meal.strings('media').firstOrNull;
    final t = Theme.of(context);
    final radius = BorderRadius.circular(PrismShapes.of(context).radius(14));
    return Material(
      color: lookFillOf(context, t.colorScheme.surfaceContainerHigh),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showNrMealDetail(context, meal.id),
        child: LayoutBuilder(
          builder: (context, c) => Stack(
            fit: StackFit.expand,
            children: [
              if (media != null)
                PrismMediaView(id: media, width: c.maxWidth, height: c.maxHeight)
              else
                Icon(nrCatIcon(cats, meal.str('cat')), size: 34, color: t.colorScheme.primary),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                  color: t.colorScheme.surface.withValues(alpha: 0.82),
                  child: Text('${meal.title} · ${nrTime(context, nrWhen(meal))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.textTheme.labelSmall),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tab ──────────────────────────────────────────────────────────────────────

class NrMealsTab extends ConsumerStatefulWidget {
  const NrMealsTab({super.key, this.member});
  final String? member;
  @override
  ConsumerState<NrMealsTab> createState() => _NrMealsTabState();
}

class _NrMealsTabState extends ConsumerState<NrMealsTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  String? _cat;
  String _range = 'all';
  String? _kind; // restaurant | homemade | recipe | photo
  int _limit = 120;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  bool _keep(TrackerRecord r, DateTime now) {
    if (!nrMatchesMember(r, widget.member)) return false;
    if (_cat != null && r.str('cat') != _cat) return false;
    final w = nrWhen(r);
    if (_range == 'week' && w.isBefore(nrDay(now).subtract(const Duration(days: 6)))) return false;
    if (_range == 'month' && w.isBefore(DateTime(now.year, now.month - 1, now.day))) return false;
    switch (_kind) {
      case 'restaurant' when r.str('rest') == null:
      case 'recipe' when r.str('recipe') == null:
      case 'photo' when r.strings('media').isEmpty:
      case 'homemade' when r.str('rest') != null:
        return false;
    }
    if (_q.isEmpty) return true;
    final hay = [
      r.title,
      r.body ?? '',
      ...r.strings('ingredients'),
      ...r.tags,
      r.str('location') ?? '',
      for (final i in nrOrderItems(r)) i.name,
    ].join(' ').toLowerCase();
    return _q.split(' ').every(hay.contains);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final all = ref.watch(nrMealsProvider);
    final meals = [
      for (final m in all)
        if (_keep(m, now)) m,
    ]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final shown = meals.take(_limit).toList();
    final days = <DateTime>[];
    for (final m in shown) {
      final d = nrDay(nrWhen(m));
      if (days.isEmpty || days.last != d) days.add(d);
    }
    final t = Theme.of(context);
    final today = nrDay(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          controller: _search,
          hintText: nrL(context, 'Search meals, ingredients, places', 'Buscar comidas, ingredientes, lugares'),
          prefixIcon: const Icon(Icons.search),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 250), () {
              if (mounted) setState(() => _q = v.trim().toLowerCase());
            });
          },
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (k, en, es) in const [('all', 'All time', 'Todo'), ('week', '7 days', '7 días'), ('month', 'Month', 'Mes')])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: nrL(context, en, es), selected: _range == k, onTap: () => setState(() => _range = k)),
                ),
              const SizedBox(width: 6),
              for (final c in cats)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: c.name, selected: _cat == c.id, onTap: () => setState(() => _cat = _cat == c.id ? null : c.id)),
                ),
              const SizedBox(width: 6),
              for (final (k, en, es) in const [
                ('restaurant', 'Restaurant', 'Restaurante'),
                ('homemade', 'Not from a restaurant', 'No de restaurante'),
                ('recipe', 'From a recipe', 'De receta'),
                ('photo', 'With photos', 'Con fotos'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(label: nrL(context, en, es), selected: _kind == k, onTap: () => setState(() => _kind = _kind == k ? null : k)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SectionSwitcher(
          id: (_cat, _kind, _range),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (meals.isEmpty)
                NrEmpty(
                  all.isEmpty
                      ? nrL(context, 'Meals you log appear here.', 'Aquí aparecen las comidas que registras.')
                      : nrL(context, 'Nothing matches these filters.', 'Nada coincide con estos filtros.'),
                  icon: Icons.restaurant_menu_outlined,
                  action: all.isEmpty ? nrL(context, 'Log food', 'Registrar comida') : null,
                  onAction: all.isEmpty ? () => showNrLogSheet(context) : null,
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(nrL(context, '${meals.length} logged', '${meals.length} registradas'), style: t.textTheme.bodySmall),
                ),
              for (final day in days) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Text(
                    day == today
                        ? nrL(context, 'Today', 'Hoy')
                        : day == today.subtract(const Duration(days: 1))
                        ? nrL(context, 'Yesterday', 'Ayer')
                        : nrDate(context, day),
                    style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary),
                  ),
                ),
                for (final m in shown.where((x) => nrDay(nrWhen(x)) == day)) NrMealTile(meal: m),
              ],
              if (meals.length > _limit)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PrismButton(label: nrL(context, 'Show more', 'Ver más'), tone: PrismButtonTone.subtle, onPressed: () => setState(() => _limit += 120)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
