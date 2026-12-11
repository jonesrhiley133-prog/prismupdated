// Restaurants: a directory of chain names (no official menus, prices or
// nutrition are bundled), people's own restaurants, profile pages with the
// menu items they add, order history and spending, "usual" orders per
// headmate, and the order builder that logs one meal with one expense.
import 'dart:async';

import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_purchase.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Last time each restaurant was ordered from.
final nrRestaurantLastUsedProvider = Provider<Map<String, DateTime>>((ref) {
  final out = <String, DateTime>{};
  for (final m in ref.watch(nrOrderLogsProvider)) {
    final k = m.str('rest')!;
    final d = nrWhen(m);
    if (out[k] == null || d.isAfter(out[k]!)) out[k] = d;
  }
  return out;
});

// ── Tab ──────────────────────────────────────────────────────────────────────

class NrRestaurantsTab extends ConsumerStatefulWidget {
  const NrRestaurantsTab({super.key});
  @override
  ConsumerState<NrRestaurantsTab> createState() => _NrRestaurantsTabState();
}

class _NrRestaurantsTabState extends ConsumerState<NrRestaurantsTab> {
  String _q = '';
  String? _kind;
  bool _favs = false;
  Timer? _d;
  int _limit = 30;

  @override
  void dispose() {
    _d?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(nrRestaurantsProvider);
    final used = ref.watch(nrRestaurantLastUsedProvider);
    final orders = ref.watch(nrOrderLogsProvider);
    final recent = [...orders]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final q = _q.toLowerCase();
    final list = all
        .where(
          (r) =>
              !r.hidden &&
              (!_favs || r.favorite) &&
              (_kind == null || r.kind == _kind) &&
              (q.isEmpty || r.name.toLowerCase().contains(q) || nrCuisineName(context, r.cuisine).toLowerCase().contains(q)),
        )
        .toList()
      ..sort((a, b) {
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        final ua = used[a.key], ub = used[b.key];
        if (ua != null || ub != null) {
          if (ua == null) return 1;
          if (ub == null) return -1;
          return ub.compareTo(ua);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                hintText: nrL(context, 'Search restaurants', 'Buscar restaurantes'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) {
                  _d?.cancel();
                  _d = Timer(const Duration(milliseconds: 200), () => mounted ? setState(() => _q = v.trim()) : null);
                },
              ),
            ),
            const SizedBox(width: 8),
            PrismIconButton(
              icon: Icons.add_business_outlined,
              tooltip: nrL(context, 'Add a restaurant', 'Añadir restaurante'),
              onPressed: () => showNrRestaurantEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PrismButton(
          icon: Icons.receipt_long_outlined,
          tone: PrismButtonTone.filled,
          label: nrL(context, 'Log a restaurant order', 'Registrar un pedido'),
          onPressed: () => showNrOrderSheet(context),
        ),
        if (recent.isNotEmpty) ...[
          NrHeading(nrL(context, 'Recent orders', 'Pedidos recientes')),
          for (final m in recent.take(3)) NrOrderRow(meal: m),
        ],
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  avatar: const Icon(Icons.star_outline, size: 15),
                  label: nrL(context, 'Favourites', 'Favoritos'),
                  selected: _favs,
                  onTap: () => setState(() => _favs = !_favs),
                ),
              ),
              for (final k in nrRestaurantKinds.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    avatar: Icon(k.value.$3, size: 15),
                    label: nrL(context, k.value.$1, k.value.$2),
                    selected: _kind == k.key,
                    onTap: () => setState(() => _kind = _kind == k.key ? null : k.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          NrEmpty(
            nrL(context, 'No restaurants match.', 'Ningún restaurante coincide.'),
            action: _q.isEmpty ? null : nrL(context, 'Add "$_q"', 'Añadir "$_q"'),
            onAction: () => showNrRestaurantEditor(context, name: _q),
          ),
        for (final r in list.take(_limit)) _RestaurantRow(r: r, last: used[r.key]),
        if (list.length > _limit)
          Center(
            child: TextButton(
              onPressed: () => setState(() => _limit += 40),
              child: Text(nrL(context, 'Show more', 'Mostrar más')),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          nrL(
            context,
            'Restaurant names are a starting point only. Prism does not include official menus, prices or nutrition; the items and prices you add are labelled as yours.',
            'Los nombres son solo un punto de partida. Prism no incluye menús, precios ni nutrición oficiales; lo que añadas se marca como tuyo.',
          ),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _RestaurantRow extends ConsumerWidget {
  const _RestaurantRow({required this.r, this.last});
  final NrRestaurant r;
  final DateTime? last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final items = ref.watch(nrMenuItemsProvider)[r.key]?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => showNrRestaurantProfile(context, r.key),
        child: Row(
          children: [
            NrThumb(media: r.image, icon: nrRestaurantIcon(r.kind), size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge),
                  Text(
                    [
                      nrRestaurantKindName(context, r.kind),
                      if (r.cuisine != 'other') nrCuisineName(context, r.cuisine),
                      if (items > 0) nrL(context, '$items items', '$items artículos'),
                      if (last != null) nrL(context, 'last ${nrShortDate(context, last!)}', 'último ${nrShortDate(context, last!)}'),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (r.favorite) Icon(Icons.star, size: 18, color: cs.primary),
          ],
        ),
      ),
    );
  }
}

/// One logged restaurant order.
class NrOrderRow extends ConsumerWidget {
  const NrOrderRow({super.key, required this.meal});
  final TrackerRecord meal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rs = ref.watch(nrRestaurantByKeyProvider);
    final s = ref.watch(nrSettingsProvider);
    final r = rs[meal.str('rest')];
    final p = NrPurchase.fromRecord(meal);
    final items = nrOrderItems(meal);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => showNrMealDetail(context, meal.id),
        child: Row(
          children: [
            Icon(nrRestaurantIcon(r?.kind ?? 'local'), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r?.name ?? meal.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      nrShortDate(context, nrWhen(meal)),
                      if (items.isNotEmpty) items.map((i) => i.describe()).join(', ') else meal.title,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (p?.paid != null && !s.hidePrices) Text(nrMoney(ref, p!.paid!)),
            if (p?.status == NrLinkStatus.linked)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(Icons.link, size: 14, color: Theme.of(context).colorScheme.primary),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Picker ───────────────────────────────────────────────────────────────────

Future<NrRestaurant?> nrPickRestaurant(BuildContext context) => PrismSheet.showFullScreen<NrRestaurant>(
  context: context,
  builder: (ctx, scroll) => _RestaurantPicker(scroll: scroll),
);

class _RestaurantPicker extends ConsumerStatefulWidget {
  const _RestaurantPicker({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_RestaurantPicker> createState() => _RestaurantPickerState();
}

class _RestaurantPickerState extends ConsumerState<_RestaurantPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final used = ref.watch(nrRestaurantLastUsedProvider);
    final q = _q.toLowerCase();
    final list = ref.watch(nrRestaurantsProvider).where((r) => !r.hidden && (q.isEmpty || r.name.toLowerCase().contains(q))).toList()
      ..sort((a, b) {
        final ua = used[a.key], ub = used[b.key];
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        if (ua != null || ub != null) {
          if (ua == null) return 1;
          if (ub == null) return -1;
          return ub.compareTo(ua);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: nrL(context, 'Restaurant', 'Restaurante')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PrismTextField(
              autofocus: true,
              hintText: nrL(context, 'Search or type a new name', 'Busca o escribe un nombre nuevo'),
              prefixIcon: const Icon(Icons.search),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (_q.isNotEmpty && !list.any((r) => r.name.toLowerCase() == q))
                  PrismListRow(
                    leading: const Icon(Icons.add_business_outlined),
                    title: Text(nrL(context, 'Add "$_q"', 'Añadir "$_q"')),
                    onTap: () async {
                      final rec = await ref.read(trackerNotifierProvider.notifier).create(
                        kind: NrKind.restaurant,
                        title: _q,
                        fields: {'kind': 'local', 'cuisine': 'other'},
                      );
                      if (context.mounted) Navigator.of(context).pop(NrRestaurant(key: rec.id, record: rec));
                    },
                  ),
                for (final r in list.take(120))
                  PrismListRow(
                    dense: true,
                    leading: Icon(nrRestaurantIcon(r.kind)),
                    title: Text(r.name),
                    subtitle: Text(nrRestaurantKindName(context, r.kind)),
                    trailing: r.favorite ? const Icon(Icons.star, size: 16) : null,
                    onTap: () => Navigator.of(context).pop(r),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Restaurant editor ───────────────────────────────────────────────────────

Future<void> showNrRestaurantEditor(BuildContext context, {NrRestaurant? editing, String? name}) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _RestaurantEditor(editing: editing, name: name, scroll: scroll),
    );

class _RestaurantEditor extends ConsumerStatefulWidget {
  const _RestaurantEditor({this.editing, this.name, required this.scroll});
  final NrRestaurant? editing;
  final String? name;
  final ScrollController scroll;
  @override
  ConsumerState<_RestaurantEditor> createState() => _RestaurantEditorState();
}

class _RestaurantEditorState extends ConsumerState<_RestaurantEditor> {
  late final NrRestaurant? r = widget.editing;
  late final _name = TextEditingController(text: r?.name ?? widget.name);
  late final _location = TextEditingController(text: r?.location);
  late final _notes = TextEditingController(text: r?.notes);
  late String _kind = r?.kind ?? 'local';
  late String? _cuisine = r?.cuisine;
  late Set<String> _sections = {...?r?.sections};
  late int? _rating = r?.rating;
  late List<String> _image = [?r?.image];

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TrackerEditorScaffold(
    title: r == null ? nrL(context, 'Add restaurant', 'Añadir restaurante') : nrL(context, 'Edit restaurant', 'Editar restaurante'),
    canSave: _name.text.trim().isNotEmpty,
    scrollController: widget.scroll,
    onSave: _save,
    children: [
      PrismTextField(
        controller: _name,
        enabled: r?.isChain != true,
        labelText: nrL(context, 'Name', 'Nombre'),
        onChanged: (_) => setState(() {}),
      ),
      TrackerLabel(nrL(context, 'Kind', 'Tipo')),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final k in nrRestaurantKinds.entries)
            PrismChip(
              avatar: Icon(k.value.$3, size: 15),
              label: nrL(context, k.value.$1, k.value.$2),
              selected: _kind == k.key,
              onTap: () => setState(() => _kind = k.key),
            ),
        ],
      ),
      TrackerLabel(nrL(context, 'Cuisine', 'Cocina')),
      NrChoice(options: nrCuisines, value: _cuisine, onChanged: (v) => setState(() => _cuisine = v)),
      TrackerLabel(nrL(context, 'Menu sections', 'Secciones del menú')),
      NrTagPicker(options: nrMenuSections, selected: _sections, onChanged: (v) => setState(() => _sections = v)),
      const SizedBox(height: 8),
      PrismTextField(
        controller: _location,
        labelText: nrL(context, 'Location (optional)', 'Ubicación (opcional)'),
        prefixIcon: const Icon(Icons.place_outlined),
      ),
      TrackerLabel(nrL(context, 'Your rating', 'Tu valoración')),
      NrDots(value: _rating, onChanged: (v) => setState(() => _rating = v)),
      const SizedBox(height: 8),
      PrismTextField(
        controller: _notes,
        labelText: nrL(context, 'Notes (allergen info, what to avoid…)', 'Notas (alérgenos, qué evitar…)'),
        minLines: 1,
        maxLines: 4,
      ),
      TrackerLabel(nrL(context, 'Photo', 'Foto')),
      MediaAttachRow(
        ids: _image,
        allowVideo: false,
        allowAudio: false,
        onChanged: (v) => setState(() => _image = v.take(1).toList()),
      ),
    ],
  );

  Future<void> _save() async {
    final f = <String, Object?>{
      'kind': _kind,
      'cuisine': _cuisine ?? 'other',
      'sections': [for (final s in nrMenuSections) if (_sections.contains(s.$1)) s.$1],
      'location': _location.text.trim().isEmpty ? null : _location.text.trim(),
      'rating': _rating,
      'image': _image.firstOrNull,
    };
    await nrSaveRestaurant(ref, r, f, title: r?.isChain == true ? null : _name.text.trim(), body: _notes.text.trim());
    if (mounted) Navigator.of(context).pop();
  }
}

/// Saves restaurant fields, creating the personal record for a directory
/// chain the first time.
Future<TrackerRecord> nrSaveRestaurant(
  WidgetRef ref,
  NrRestaurant? r,
  Map<String, Object?> fields, {
  String? title,
  String? body,
}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  if (r?.record != null) {
    var x = r!.record!.withFields(fields);
    if (title != null) x = x.copyWith(title: title);
    if (body != null) x = x.copyWith(body: body);
    await n.save(x);
    return x;
  }
  if (r?.chain != null) {
    return n.create(kind: NrKind.restaurant, body: body, fields: {'chain': r!.chain!.key, ...fields});
  }
  return n.create(kind: NrKind.restaurant, title: title ?? '', body: body, fields: fields);
}

// ── Profile ──────────────────────────────────────────────────────────────────

Future<void> showNrRestaurantProfile(BuildContext context, String key) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _Profile(keyId: key, scroll: scroll),
);

class _Profile extends ConsumerWidget {
  const _Profile({required this.keyId, required this.scroll});
  final String keyId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(nrRestaurantByKeyProvider)[keyId];
    if (r == null) return NrEmpty(nrL(context, 'Removed.', 'Eliminado.'));
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final s = ref.watch(nrSettingsProvider);
    final menu = ref.watch(nrMenuItemsProvider)[r.key] ?? const <TrackerRecord>[];
    final saved = [for (final o in ref.watch(nrSavedOrdersProvider)) if (o.str('rest') == r.key) o];
    final orders = [for (final m in ref.watch(nrOrderLogsProvider)) if (m.str('rest') == r.key) m]
      ..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final members = ref.watch(nrMembersByIdProvider);
    final now = DateTime.now();
    final money = ref.watch(financeMoneyFormatterProvider);
    var spent = 0;
    for (final o in orders) {
      final p = NrPurchase.fromRecord(o);
      if (p != null && NrPayer.records(p.payer)) spent += (p.paid ?? 0) - p.refunds.fold(0, (a, x) => a + x.amount);
    }
    final bySection = <String, List<TrackerRecord>>{};
    for (final m in menu) {
      (bySection[m.str('section') ?? 'other'] ??= []).add(m);
    }
    final sectionOrder = [...r.sections, for (final k in bySection.keys) if (!r.sections.contains(k)) k];
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: r.name,
            trailing: PrismIconButton(
              icon: r.favorite ? Icons.star : Icons.star_outline,
              color: r.favorite ? cs.primary : null,
              tooltip: nrL(context, 'Favourite', 'Favorito'),
              onPressed: () => nrSaveRestaurant(ref, r, {'favorite': !r.favorite}),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Row(
                  children: [
                    NrThumb(media: r.image, icon: nrRestaurantIcon(r.kind), size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [nrRestaurantKindName(context, r.kind), if (r.cuisine != 'other') nrCuisineName(context, r.cuisine)].join(' · '),
                          ),
                          if (r.location != null) Text(r.location!, style: t.textTheme.bodySmall),
                          if (r.rating != null) Padding(padding: const EdgeInsets.only(top: 4), child: NrDots(value: r.rating, size: 16)),
                        ],
                      ),
                    ),
                  ],
                ),
                if ((r.notes ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.notes!)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      icon: Icons.receipt_long_outlined,
                      tone: PrismButtonTone.filled,
                      label: nrL(context, 'New order', 'Nuevo pedido'),
                      onPressed: () => showNrOrderSheet(context, restaurantKey: r.key),
                    ),
                    PrismButton(
                      icon: Icons.edit_outlined,
                      label: nrL(context, 'Edit', 'Editar'),
                      onPressed: () => showNrRestaurantEditor(context, editing: r),
                    ),
                    PrismButton(
                      icon: r.hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      label: r.hidden ? nrL(context, 'Show in list', 'Mostrar') : nrL(context, 'Hide from list', 'Ocultar'),
                      onPressed: () => nrSaveRestaurant(ref, r, {'hidden': !r.hidden}),
                    ),
                    if (!r.isChain && r.record != null)
                      PrismButton(
                        icon: Icons.delete_outline,
                        tone: PrismButtonTone.destructive,
                        label: nrL(context, 'Delete', 'Eliminar'),
                        onPressed: () async {
                          final ok = await PrismDialog.confirm(
                            context: context,
                            title: nrL(context, 'Delete restaurant?', '¿Eliminar restaurante?'),
                            message: nrL(context, 'Logged orders are kept.', 'Los pedidos registrados se conservan.'),
                            confirmLabel: nrL(context, 'Delete', 'Eliminar'),
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref.read(trackerNotifierProvider.notifier).delete(r.record!.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),
                if (orders.isNotEmpty && !s.hidePrices)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      nrL(
                        context,
                        '${orders.length} orders · ${money(spent)} spent (your share, after refunds)',
                        '${orders.length} pedidos · ${money(spent)} gastado (tu parte, tras reembolsos)',
                      ),
                      style: t.textTheme.bodyMedium,
                    ),
                  ),
                if (saved.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Usual & saved orders', 'Pedidos habituales y guardados')),
                  for (final o in saved)
                    PrismListRow(
                      dense: true,
                      leading: Icon(o.str('usualFor') != null ? Icons.person_pin_outlined : Icons.bookmark_outline),
                      title: Text(o.title.isEmpty ? nrL(context, 'Saved order', 'Pedido guardado') : o.title),
                      subtitle: Text(
                        [
                          if (o.str('usualFor') != null)
                            nrL(context, 'Usual for ${nrMemberName(members, o.str('usualFor'))}', 'Habitual de ${nrMemberName(members, o.str('usualFor'))}'),
                          nrOrderItems(o).map((i) => i.describe()).join(', '),
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: PrismIconButton(
                        icon: Icons.delete_outline,
                        size: 34,
                        tooltip: nrL(context, 'Remove', 'Quitar'),
                        onPressed: () => ref.read(trackerNotifierProvider.notifier).delete(o.id),
                      ),
                      onTap: () => showNrOrderSheet(context, restaurantKey: r.key, savedOrder: o),
                    ),
                ],
                NrHeading(
                  nrL(context, 'Menu', 'Menú'),
                  action: nrL(context, 'Add item', 'Añadir'),
                  onAction: () => showNrMenuItemEditor(context, restaurant: r),
                ),
                if (menu.isEmpty)
                  NrEmpty(
                    nrL(
                      context,
                      'Add the things you order here, with the price you paid. They are saved as entered by you.',
                      'Añade lo que pides, con el precio que pagaste. Se guarda como ingresado por ti.',
                    ),
                  ),
                for (final sec in sectionOrder)
                  if (bySection[sec] != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Text(nrSectionName(context, sec), style: t.textTheme.labelLarge?.copyWith(color: cs.primary)),
                    ),
                    for (final m in bySection[sec]!)
                      PrismListRow(
                        dense: true,
                        title: Text(m.title),
                        subtitle: Row(
                          children: [
                            NrSourceBadge(source: m.str('source') ?? NrInfoSource.user, stale: nrPriceStale(m, now)),
                            if (m.strings('allergens').isNotEmpty)
                              Flexible(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    m.strings('allergens').map((a) => nrAllergenName(context, a)).join(', '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.textTheme.bodySmall,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        trailing: m.integer('price') == null || s.hidePrices ? null : Text(money(m.integer('price')!)),
                        onTap: () => showNrMenuItemEditor(context, restaurant: r, editing: m),
                      ),
                  ],
                if (orders.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Order history', 'Historial de pedidos')),
                  for (final o in orders.take(20)) NrOrderRow(meal: o),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Menu item editor ────────────────────────────────────────────────────────

Future<void> showNrMenuItemEditor(BuildContext context, {required NrRestaurant restaurant, TrackerRecord? editing}) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _MenuItemEditor(r: restaurant, editing: editing, scroll: scroll),
    );

class _MenuItemEditor extends ConsumerStatefulWidget {
  const _MenuItemEditor({required this.r, this.editing, required this.scroll});
  final NrRestaurant r;
  final TrackerRecord? editing;
  final ScrollController scroll;
  @override
  ConsumerState<_MenuItemEditor> createState() => _MenuItemEditorState();
}

class _MenuItemEditorState extends ConsumerState<_MenuItemEditor> {
  late final e = widget.editing;
  late final _name = TextEditingController(text: e?.title);
  late final _price = TextEditingController(text: nrCentsText(e?.integer('price')));
  late final _sizes = TextEditingController(text: e?.strings('sizes').join(', '));
  late final _notes = TextEditingController(text: e?.body);
  late String _section = e?.str('section') ?? widget.r.sections.first;
  late String _source = e?.str('source') ?? NrInfoSource.user;
  late Set<String> _allergens = {...?e?.strings('allergens')};
  late Set<String> _diet = {...?e?.strings('diet')};
  late List<String> _media = [...?e?.strings('media')];
  late bool _fav = e?.flag('favorite') ?? false;

  @override
  void dispose() {
    for (final c in [_name, _price, _sizes, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asOf = DateTime.tryParse(e?.str('priceAsOf') ?? '');
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Add menu item', 'Añadir artículo') : nrL(context, 'Menu item', 'Artículo'),
      canSave: _name.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismTextField(
          controller: _name,
          labelText: nrL(context, 'Item name', 'Nombre del artículo'),
          onChanged: (_) => setState(() {}),
        ),
        TrackerLabel(nrL(context, 'Section', 'Sección')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in {...widget.r.sections, 'other'})
              PrismChip(label: nrSectionName(context, s), selected: _section == s, onTap: () => setState(() => _section = s)),
          ],
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _price,
          labelText: nrL(context, 'Price you paid (optional)', 'Precio que pagaste (opcional)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        if (asOf != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              nrL(context, 'Price from ${nrDate(context, asOf)}', 'Precio del ${nrDate(context, asOf)}'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        TrackerLabel(nrL(context, 'Where this information came from', 'De dónde viene esta información')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, en, es) in const [
              (NrInfoSource.user, 'Entered by me', 'Ingresado por mí'),
              (NrInfoSource.estimated, 'My estimate', 'Mi estimación'),
              (NrInfoSource.official, 'Copied from the official menu', 'Copiado del menú oficial'),
            ])
              PrismChip(label: nrL(context, en, es), selected: _source == k, onTap: () => setState(() => _source = k)),
          ],
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _sizes,
          labelText: nrL(context, 'Sizes (comma separated, optional)', 'Tamaños (separados por comas, opcional)'),
          hintText: nrL(context, 'Small, Medium, Large', 'Pequeño, Mediano, Grande'),
        ),
        TrackerLabel(nrL(context, 'Allergens', 'Alérgenos')),
        NrTagPicker(options: nrAllergens, selected: _allergens, onChanged: (v) => setState(() => _allergens = v)),
        TrackerLabel(nrL(context, 'Dietary tags', 'Etiquetas dietéticas')),
        NrTagPicker(options: nrDietTags, selected: _diet, onChanged: (v) => setState(() => _diet = v)),
        const SizedBox(height: 8),
        PrismTextField(controller: _notes, labelText: nrL(context, 'Notes', 'Notas'), minLines: 1, maxLines: 3),
        TrackerLabel(nrL(context, 'Photo', 'Foto')),
        MediaAttachRow(
          ids: _media,
          allowVideo: false,
          allowAudio: false,
          onChanged: (v) => setState(() => _media = v.take(1).toList()),
        ),
        PrismSwitchRow(
          padding: const EdgeInsets.symmetric(vertical: 6),
          title: nrL(context, 'Favourite', 'Favorito'),
          value: _fav,
          onChanged: (v) => setState(() => _fav = v),
        ),
        if (e != null)
          PrismButton(
            icon: Icons.delete_outline,
            tone: PrismButtonTone.destructive,
            label: nrL(context, 'Delete item', 'Eliminar artículo'),
            onPressed: () async {
              await ref.read(trackerNotifierProvider.notifier).delete(e!.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
      ],
    );
  }

  Future<void> _save() async {
    final price = nrParseMoney(_price.text);
    final priceChanged = price != e?.integer('price');
    final f = <String, Object?>{
      'rest': widget.r.key,
      'section': _section,
      'price': price,
      'priceAsOf': price == null ? null : (priceChanged ? DateTime.now().toIso8601String() : e?.str('priceAsOf')),
      'source': _source,
      'sizes': parseTagInput(_sizes.text),
      'allergens': _allergens.toList(),
      'diet': _diet.toList(),
      'media': _media,
      'favorite': _fav,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(kind: NrKind.menuItem, title: _name.text.trim(), body: _notes.text.trim(), fields: f);
    } else {
      await n.save(e!.copyWith(title: _name.text.trim(), body: _notes.text.trim()).withFields(f));
    }
    if (mounted) Navigator.of(context).pop();
  }
}

// ── Order builder ───────────────────────────────────────────────────────────

Future<void> showNrOrderSheet(
  BuildContext context, {
  String? restaurantKey,
  TrackerRecord? editing,
  TrackerRecord? savedOrder,
  DateTime? date,
}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _OrderSheet(
    restaurantKey: restaurantKey ?? editing?.str('rest') ?? savedOrder?.str('rest'),
    editing: editing,
    savedOrder: savedOrder,
    date: date,
    scroll: scroll,
  ),
);

class _OrderSheet extends ConsumerStatefulWidget {
  const _OrderSheet({this.restaurantKey, this.editing, this.savedOrder, this.date, required this.scroll});
  final String? restaurantKey;
  final TrackerRecord? editing;
  final TrackerRecord? savedOrder;
  final DateTime? date;
  final ScrollController scroll;
  @override
  ConsumerState<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<_OrderSheet> {
  late final e = widget.editing;
  late String? _rest = widget.restaurantKey;
  late List<NrOrderItem> _items = nrOrderItems(e ?? widget.savedOrder ?? _empty);
  late final _instructions = TextEditingController(text: e?.body ?? widget.savedOrder?.str('instructions'));
  late final _saveName = TextEditingController();
  late DateTime _at = e == null ? (widget.date != null && nrDay(widget.date!) != nrDay(DateTime.now()) ? DateTime(widget.date!.year, widget.date!.month, widget.date!.day, 12) : DateTime.now()) : nrWhen(e!);
  late String _prep = e?.str('prep') ?? widget.savedOrder?.str('prep') ?? 'dinein';
  late String _cat = e?.str('cat') ?? nrGuessCat(_at);
  late String? _member = e?.memberId ?? currentFronterId(ref);
  late Set<String> _shared = {...?e?.strings('members')};
  late List<String> _media = [...?e?.strings('media')];
  late int? _enjoy = e?.integer('enjoy');
  bool _saveOrder = false;
  bool _usual = false;
  bool _saving = false;
  NrPurchaseDraft _draft = const NrPurchaseDraft();

  static final _empty = TrackerRecord(
    id: '',
    kind: NrKind.savedOrder,
    title: '',
    body: '',
    createdAt: DateTime(2000),
    modifiedAt: DateTime(2000),
  );

  @override
  void dispose() {
    _instructions.dispose();
    _saveName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rs = ref.watch(nrRestaurantByKeyProvider);
    final r = _rest == null ? null : rs[_rest];
    final menu = _rest == null ? const <TrackerRecord>[] : (ref.watch(nrMenuItemsProvider)[_rest] ?? const <TrackerRecord>[]);
    final usual = [
      for (final o in ref.watch(nrSavedOrdersProvider))
        if (o.str('rest') == _rest) o,
    ];
    final members = ref.watch(nrMembersByIdProvider);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final t = Theme.of(context);
    final subtotal = nrItemsSubtotal(_items);
    final s = ref.watch(nrSettingsProvider);
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Restaurant order', 'Pedido de restaurante') : nrL(context, 'Edit order', 'Editar pedido'),
      canSave: (_items.isNotEmpty || r != null) && !_saving,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismSurface(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: () async {
            final x = await nrPickRestaurant(context);
            if (x != null) setState(() => _rest = x.key);
          },
          child: Row(
            children: [
              Icon(nrRestaurantIcon(r?.kind ?? 'local')),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  r?.name ?? nrL(context, 'Choose a restaurant', 'Elegir restaurante'),
                  style: t.textTheme.titleMedium,
                ),
              ),
              const Icon(Icons.expand_more),
            ],
          ),
        ),
        if (usual.isNotEmpty && e == null) ...[
          TrackerLabel(nrL(context, 'Start from', 'Empezar desde')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in usual)
                ActionChip(
                  avatar: Icon(o.str('usualFor') != null ? Icons.person_pin_outlined : Icons.bookmark_outline, size: 16),
                  label: Text(
                    o.str('usualFor') != null
                        ? nrL(context, "${nrMemberName(members, o.str('usualFor'))}'s usual", 'Lo habitual de ${nrMemberName(members, o.str('usualFor'))}')
                        : (o.title.isEmpty ? nrL(context, 'Saved order', 'Pedido guardado') : o.title),
                  ),
                  onPressed: () => setState(() {
                    _items = [..._items, ...nrOrderItems(o)];
                    if (o.str('prep') != null) _prep = o.str('prep')!;
                    if ((o.str('instructions') ?? '').isNotEmpty) _instructions.text = o.str('instructions')!;
                  }),
                ),
            ],
          ),
        ],
        TrackerLabel(nrL(context, 'How', 'Cómo')),
        NrChoice(
          options: const [
            ('dinein', 'Dine-in', 'En el local'),
            ('takeout', 'Takeout', 'Para llevar'),
            ('delivery', 'Delivery', 'A domicilio'),
            ('drivethru', 'Drive-thru', 'Autoservicio'),
          ],
          value: _prep,
          onChanged: (v) => setState(() => _prep = v ?? 'dinein'),
        ),
        TrackerLabel(nrL(context, 'Meal', 'Comida')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in cats) PrismChip(label: c.name, selected: _cat == c.id, onTap: () => setState(() => _cat = c.id)),
          ],
        ),
        const SizedBox(height: 8),
        PrismButton(
          icon: Icons.schedule,
          label: '${nrDate(context, _at)} · ${nrTime(context, _at)}',
          onPressed: () async {
            final d = await showPrismDatePicker(
              context: context,
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 30)),
              initialDate: _at,
            );
            if (d == null || !context.mounted) return;
            final tm = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
            setState(() => _at = DateTime(d.year, d.month, d.day, tm?.hour ?? _at.hour, tm?.minute ?? _at.minute));
          },
        ),
        NrHeading(
          nrL(context, 'Items', 'Artículos'),
          action: nrL(context, 'Add', 'Añadir'),
          onAction: () => _addItem(context, menu),
        ),
        if (_items.isEmpty)
          NrEmpty(
            nrL(context, 'Add what was ordered. Prices are optional.', 'Añade lo que se pidió. Los precios son opcionales.'),
            action: nrL(context, 'Add item', 'Añadir artículo'),
            onAction: () => _addItem(context, menu),
          ),
        for (final (i, it) in _items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              onTap: () async {
                final x = await _editItem(context, it, menu);
                if (x != null) setState(() => _items = [..._items]..[i] = x);
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.describe()),
                        if (it.memberId != null || it.note != null)
                          Text(
                            [if (it.memberId != null) nrMemberName(members, it.memberId), ?it.note].join(' · '),
                            style: t.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (it.lineTotal != null && !s.hidePrices) Text(nrMoney(ref, it.lineTotal!)),
                  PrismIconButton(
                    icon: Icons.remove,
                    size: 32,
                    tooltip: nrL(context, 'One less', 'Uno menos'),
                    onPressed: () => setState(() {
                      if (it.qty <= 1) {
                        _items = [..._items]..removeAt(i);
                      } else {
                        _items = [..._items]..[i] = it.copyWith(qty: it.qty - 1);
                      }
                    }),
                  ),
                  PrismIconButton(
                    icon: Icons.add,
                    size: 32,
                    tooltip: nrL(context, 'One more', 'Uno más'),
                    onPressed: () => setState(() => _items = [..._items]..[i] = it.copyWith(qty: it.qty + 1)),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _instructions,
          labelText: nrL(context, 'Special instructions (optional)', 'Instrucciones especiales (opcional)'),
          minLines: 1,
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        NrWhoPicker(
          member: _member,
          shared: _shared,
          onMember: (m) => setState(() => _member = m),
          onShared: (v) => setState(() => _shared = v),
        ),
        TrackerLabel(nrL(context, 'How much did you enjoy it?', '¿Cuánto lo disfrutaste?')),
        NrDots(value: _enjoy, onChanged: (v) => setState(() => _enjoy = v)),
        TrackerLabel(nrL(context, 'Photos', 'Fotos')),
        MediaAttachRow(
          ids: _media,
          allowVideo: false,
          allowAudio: false,
          owner: _member,
          onChanged: (v) => setState(() => _media = v),
        ),
        const SizedBox(height: 12),
        NrPurchaseSection(
          initial: e == null ? null : NrPurchase.fromRecord(e!),
          kind: NrPurchaseKind.dining,
          merchant: r?.name,
          date: _at,
          memberId: _member,
          suggestedSubtotal: subtotal,
          startOpen: true,
          onChanged: (d) => _draft = d,
        ),
        if (e == null && r != null) ...[
          PrismSwitchRow(
            padding: const EdgeInsets.symmetric(vertical: 6),
            title: nrL(context, 'Save this order to reuse', 'Guardar este pedido para reutilizarlo'),
            value: _saveOrder,
            onChanged: (v) => setState(() => _saveOrder = v),
          ),
          if (_saveOrder) ...[
            PrismTextField(controller: _saveName, labelText: nrL(context, 'Name (optional)', 'Nombre (opcional)')),
            if (_member != null)
              PrismSwitchRow(
                padding: const EdgeInsets.symmetric(vertical: 6),
                title: nrL(
                  context,
                  "Make it ${nrMemberName(members, _member)}'s usual here",
                  'Hacerlo lo habitual de ${nrMemberName(members, _member)} aquí',
                ),
                value: _usual,
                onChanged: (v) => setState(() => _usual = v),
              ),
          ],
        ],
      ],
    );
  }

  Future<void> _addItem(BuildContext context, List<TrackerRecord> menu) async {
    final x = await _editItem(context, null, menu);
    if (x != null) setState(() => _items = [..._items, x]);
  }

  Future<NrOrderItem?> _editItem(BuildContext context, NrOrderItem? it, List<TrackerRecord> menu) =>
      PrismSheet.show<NrOrderItem>(
        context: context,
        title: it == null ? nrL(context, 'Add item', 'Añadir artículo') : nrL(context, 'Item', 'Artículo'),
        builder: (ctx) => _ItemEditor(item: it, menu: menu, member: _member, restKey: _rest),
      );

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final r = _rest == null ? null : ref.read(nrRestaurantByKeyProvider)[_rest];
      final names = _items.map((i) => i.describe()).toList();
      final title = names.isEmpty ? (r?.name ?? '') : (names.length <= 2 ? names.join(', ') : '${names.take(2).join(', ')} +${names.length - 2}');
      final itemMembers = {for (final i in _items) ?i.memberId};
      final shared = {..._shared, ...itemMembers}..remove(_member);
      final fields = <String, Object?>{
        'cat': _cat,
        'rest': _rest,
        'items': [for (final i in _items) i.toJson()],
        'prep': _prep,
        'members': shared.isEmpty ? null : shared.toList(),
        'media': _media,
        'enjoy': _enjoy,
        'cuisine': r?.cuisine == 'other' ? null : r?.cuisine,
        'allergens': () {
          final menu = ref.read(nrMenuItemsProvider)[_rest] ?? const <TrackerRecord>[];
          final a = <String>{
            for (final i in _items)
              for (final m in menu)
                if (m.id == i.menuId) ...m.strings('allergens'),
          };
          return a.isEmpty ? null : a.toList();
        }(),
      };
      var draft = _draft;
      final s = ref.read(nrSettingsProvider);
      if (e == null && draft.record && draft.linkTxnId == null && s.finMode == NrFinMode.ask && mounted) {
        final ok = await nrAsk(
          context,
          title: nrL(context, 'Add to Finances?', '¿Añadir a Finanzas?'),
          message: nrL(
            context,
            'Record ${nrMoney(ref, draft.purchase!.paid ?? 0)} at ${r?.name ?? 'this restaurant'} as an expense.',
            'Registrar ${nrMoney(ref, draft.purchase!.paid ?? 0)} en ${r?.name ?? 'este restaurante'} como gasto.',
          ),
          yes: nrL(context, 'Add expense', 'Añadir gasto'),
          no: nrL(context, 'Not now', 'Ahora no'),
        );
        if (ok == null) return;
        if (!ok) draft = NrPurchaseDraft(purchase: draft.purchase);
      }
      if (e == null) {
        await nrCreateWithPurchase(
          ref,
          kind: NrKind.meal,
          title: title,
          body: _instructions.text.trim().isEmpty ? null : _instructions.text.trim(),
          memberId: _member,
          at: _at,
          fields: fields,
          draft: draft,
        );
        if (_saveOrder && _rest != null) {
          final n = ref.read(trackerNotifierProvider.notifier);
          if (_usual && _member != null) {
            // One usual per headmate per restaurant.
            for (final o in ref.read(nrSavedOrdersProvider)) {
              if (o.str('rest') == _rest && o.str('usualFor') == _member) await n.delete(o.id);
            }
          }
          await n.create(
            kind: NrKind.savedOrder,
            title: _saveName.text.trim(),
            fields: {
              'rest': _rest,
              'items': [for (final i in _items) i.toJson()],
              'prep': _prep,
              'instructions': _instructions.text.trim().isEmpty ? null : _instructions.text.trim(),
              'usualFor': _usual ? _member : null,
            },
          );
        }
      } else {
        final edited = e!
            .copyWith(title: title, body: _instructions.text.trim(), memberId: _member, occurredAt: _at)
            .withFields(fields);
        await nrSaveWithPurchase(ref, edited, draft: draft);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      if (mounted) PrismToast.error(context, message: '$err');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ItemEditor extends ConsumerStatefulWidget {
  const _ItemEditor({this.item, required this.menu, this.member, this.restKey});
  final NrOrderItem? item;
  final String? restKey;
  final List<TrackerRecord> menu;
  final String? member;
  @override
  ConsumerState<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends ConsumerState<_ItemEditor> {
  late final it = widget.item;
  late final _name = TextEditingController(text: it?.name);
  late final _price = TextEditingController(text: nrCentsText(it?.price));
  late final _add = TextEditingController(text: it?.add.join(', '));
  late final _remove = TextEditingController(text: it?.remove.join(', '));
  late final _note = TextEditingController(text: it?.note);
  late String? _size = it?.size;
  late String? _menuId = it?.menuId;
  late String? _member = it?.memberId;
  late int _qty = it?.qty ?? 1;
  bool _saveToMenu = false;

  @override
  void dispose() {
    for (final c in [_name, _price, _add, _remove, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.menu.where((x) => x.id == _menuId).firstOrNull;
    final sizes = m?.strings('sizes') ?? const <String>[];
    final q = _name.text.trim().toLowerCase();
    final matches = it != null || q.isEmpty
        ? widget.menu.take(8).toList()
        : widget.menu.where((x) => x.title.toLowerCase().contains(q)).take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.menu.isNotEmpty && _menuId == null) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in matches)
                ActionChip(
                  label: Text(x.integer('price') == null ? x.title : '${x.title} · ${nrMoney(ref, x.integer('price')!)}'),
                  onPressed: () => setState(() {
                    _menuId = x.id;
                    _name.text = x.title;
                    _price.text = nrCentsText(x.integer('price'));
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        PrismTextField(
          controller: _name,
          autofocus: it == null && widget.menu.isEmpty,
          labelText: nrL(context, 'Item', 'Artículo'),
          onChanged: (_) => setState(() {}),
        ),
        if (sizes.isNotEmpty) ...[
          TrackerLabel(nrL(context, 'Size', 'Tamaño')),
          Wrap(
            spacing: 6,
            children: [
              for (final s in sizes)
                PrismChip(label: s, selected: _size == s, onTap: () => setState(() => _size = _size == s ? null : s)),
            ],
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              initialValue: _size,
              labelText: nrL(context, 'Size (optional)', 'Tamaño (opcional)'),
              onChanged: (v) => _size = v.trim().isEmpty ? null : v.trim(),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _price,
                labelText: nrL(context, 'Price each (optional)', 'Precio unitario (opcional)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            PrismIconButton(
              icon: Icons.remove,
              tooltip: nrL(context, 'Fewer', 'Menos'),
              onPressed: () => _qty > 1 ? setState(() => _qty--) : null,
            ),
            Text('$_qty', style: Theme.of(context).textTheme.titleMedium),
            PrismIconButton(icon: Icons.add, tooltip: nrL(context, 'More', 'Más'), onPressed: () => setState(() => _qty++)),
          ],
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _add,
          labelText: nrL(context, 'Add / extras / sides (comma separated)', 'Añadir / extras / acompañantes (comas)'),
        ),
        const SizedBox(height: 8),
        PrismTextField(controller: _remove, labelText: nrL(context, 'Leave out (comma separated)', 'Sin (separado por comas)')),
        const SizedBox(height: 8),
        PrismTextField(controller: _note, labelText: nrL(context, 'Note', 'Nota')),
        const SizedBox(height: 8),
        TrackerMemberPicker(
          label: nrL(context, 'For', 'Para'),
          value: _member,
          noneLabel: nrL(context, 'Everyone / unspecified', 'Todos / sin especificar'),
          onChanged: (v) => setState(() => _member = v),
        ),
        if (_menuId == null && widget.restKey != null)
          PrismSwitchRow(
            padding: const EdgeInsets.symmetric(vertical: 6),
            title: nrL(context, "Add to this restaurant's menu", 'Añadir al menú de este restaurante'),
            value: _saveToMenu,
            onChanged: (v) => setState(() => _saveToMenu = v),
          ),
        const SizedBox(height: 8),
        PrismButton(
          label: nrL(context, 'Done', 'Listo'),
          tone: PrismButtonTone.filled,
          onPressed: () async {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            var menuId = _menuId;
            final price = nrParseMoney(_price.text);
            if (_saveToMenu && menuId == null) {
              final rest = widget.restKey;
              if (rest != null) {
                final rec = await ref.read(trackerNotifierProvider.notifier).create(
                  kind: NrKind.menuItem,
                  title: name,
                  fields: {
                    'rest': rest,
                    'section': 'other',
                    'price': price,
                    'priceAsOf': price == null ? null : DateTime.now().toIso8601String(),
                    'source': NrInfoSource.user,
                  },
                );
                menuId = rec.id;
              }
            }
            if (!context.mounted) return;
            Navigator.of(context).pop(
              NrOrderItem(
                name: name,
                qty: _qty,
                size: _size,
                price: price,
                menuId: menuId,
                add: parseTagInput(_add.text),
                remove: parseTagInput(_remove.text),
                note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                memberId: _member,
              ),
            );
          },
        ),
      ],
    );
  }
}
