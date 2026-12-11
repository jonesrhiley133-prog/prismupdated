// Shopping lists: shared, per headmate or per store, reusable templates,
// categories, estimated and actual prices. Completing a trip moves the
// checked items into the Pantry and records ONE expense for what was paid —
// pantry items and the meals made from them are never charged again.
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_purchase.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Guesses a shopping category from an item name.
String nrGuessShopCat(String name) {
  final n = name.toLowerCase();
  bool any(List<String> w) => w.any(n.contains);
  if (any(['apple', 'banana', 'lettuce', 'tomato', 'onion', 'pepper', 'carrot', 'potato', 'fruit', 'berr', 'lime', 'lemon', 'garlic', 'spinach', 'avocado', 'herb', 'cilantro', 'plantain'])) {
    return 'produce';
  }
  if (any(['bread', 'tortilla', 'bagel', 'bun', 'roll', 'pita'])) return 'bakery';
  if (any(['milk', 'cheese', 'yogurt', 'butter', 'egg', 'cream'])) return 'dairy';
  if (any(['chicken', 'beef', 'pork', 'fish', 'salmon', 'tuna', 'shrimp', 'turkey', 'sausage', 'bacon'])) return 'meat';
  if (any(['frozen', 'ice cream'])) return 'frozen';
  if (any(['juice', 'soda', 'water', 'coffee', 'tea'])) return 'drinks';
  if (any(['chips', 'cookie', 'cracker', 'candy', 'snack', 'chocolate'])) return 'snacks';
  if (any(['soap', 'paper', 'detergent', 'foil', 'bags'])) return 'household';
  if (any(['rice', 'pasta', 'beans', 'flour', 'sugar', 'oil', 'salt', 'sauce', 'spice', 'cereal', 'oats', 'can'])) return 'pantry';
  return 'other';
}

/// Adds [names] to a shopping list (the first list, or a new "Groceries"
/// list). Names already on the list and not yet checked are skipped.
Future<int> nrAddToShopping(WidgetRef ref, List<String> names, {String? listId, String? recipeId}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final lists = [for (final l in ref.read(nrShopListsProvider)) if (!l.flag('trip') && !l.flag('template')) l];
  var id = listId ?? lists.firstOrNull?.id;
  id ??= (await n.create(kind: NrKind.shopList, title: 'Groceries', fields: {'shared': true})).id;
  final existing = {
    for (final i in ref.read(nrShopItemsProvider)[id] ?? const <TrackerRecord>[])
      if (!i.flag('done')) i.title.toLowerCase(),
  };
  var added = 0;
  var order = (ref.read(nrShopItemsProvider)[id]?.length ?? 0);
  for (final raw in names) {
    final name = raw.trim();
    if (name.isEmpty || !existing.add(name.toLowerCase())) continue;
    await n.create(
      kind: NrKind.shopItem,
      title: name,
      parentId: id,
      sortOrder: order++,
      fields: {'cat': nrGuessShopCat(name), 'recipe': recipeId},
    );
    added++;
  }
  return added;
}

class NrShoppingTab extends ConsumerStatefulWidget {
  const NrShoppingTab({super.key});
  @override
  ConsumerState<NrShoppingTab> createState() => _NrShoppingTabState();
}

class _NrShoppingTabState extends ConsumerState<NrShoppingTab> {
  String? _list;
  final _add = TextEditingController();
  bool _history = false;

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(nrShopListsProvider);
    final lists = [for (final l in all) if (!l.flag('trip')) l]..sort((a, b) => a.title.compareTo(b.title));
    final trips = [for (final l in all) if (l.flag('trip')) l]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final members = ref.watch(nrMembersByIdProvider);
    final cur = lists.where((l) => l.id == _list).firstOrNull ?? lists.where((l) => !l.flag('template')).firstOrNull ?? lists.firstOrNull;
    final items = cur == null ? const <TrackerRecord>[] : (ref.watch(nrShopItemsProvider)[cur.id] ?? const <TrackerRecord>[]);
    final s = ref.watch(nrSettingsProvider);
    final t = Theme.of(context);
    final byCat = <String, List<TrackerRecord>>{};
    for (final i in items) {
      (byCat[i.str('cat') ?? 'other'] ??= []).add(i);
    }
    final done = items.where((i) => i.flag('done')).toList();
    var est = 0, actual = 0;
    for (final i in items) {
      final q = (i.number('qty') ?? 1).ceil();
      est += (i.integer('est') ?? 0) * q;
      if (i.flag('done')) actual += i.integer('actual') ?? ((i.integer('est') ?? 0) * q);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final l in lists)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    avatar: Icon(
                      l.flag('template')
                          ? Icons.content_copy
                          : l.memberId != null
                          ? Icons.person_outline
                          : (l.str('store') != null ? Icons.store_outlined : Icons.shopping_basket_outlined),
                      size: 15,
                    ),
                    label: l.title,
                    selected: !_history && cur?.id == l.id,
                    onTap: () => setState(() {
                      _list = l.id;
                      _history = false;
                    }),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  avatar: const Icon(Icons.history, size: 15),
                  label: nrL(context, 'Trips', 'Compras hechas'),
                  selected: _history,
                  onTap: () => setState(() => _history = true),
                ),
              ),
              PrismChip(
                avatar: const Icon(Icons.add, size: 16),
                label: nrL(context, 'New list', 'Nueva lista'),
selected: false,
                onTap: () => _editList(context, null),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_history) ...[
          if (trips.isEmpty) NrEmpty(nrL(context, 'Completed trips appear here.', 'Aquí aparecen las compras completadas.')),
          for (final tr in trips) _TripRow(trip: tr),
        ] else if (cur == null)
          NrEmpty(
            nrL(context, 'Make a list for groceries, a store or a headmate.', 'Crea una lista para el súper, una tienda o un integrante.'),
            icon: Icons.shopping_basket_outlined,
            action: nrL(context, 'New list', 'Nueva lista'),
            onAction: () => _editList(context, null),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cur.title, style: t.textTheme.titleMedium),
                    Text(
                      [
                        if (cur.flag('template')) nrL(context, 'Reusable template', 'Plantilla reutilizable'),
                        if (cur.str('store') != null) cur.str('store')!,
                        if (cur.memberId != null) nrMemberName(members, cur.memberId),
                        if (cur.flag('shared')) nrL(context, 'Shared', 'Compartida'),
                        if (est > 0 && !s.hidePrices) nrL(context, 'about ${nrMoney(ref, est)}', 'aprox. ${nrMoney(ref, est)}'),
                      ].join(' · '),
                      style: t.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PrismIconButton(
                icon: Icons.tune,
                tooltip: nrL(context, 'List options', 'Opciones de la lista'),
                onPressed: () => _editList(context, cur),
              ),
            ],
          ),
          const SizedBox(height: 8),
          PrismTextField(
            controller: _add,
            hintText: nrL(context, 'Add an item (e.g. "2 avocados")', 'Añadir (p. ej. "2 aguacates")'),
            prefixIcon: const Icon(Icons.add),
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => _quickAdd(cur.id, v),
          ),
          const SizedBox(height: 8),
          if (cur.flag('template'))
            PrismButton(
              icon: Icons.playlist_add,
              label: nrL(context, 'Start a list from this template', 'Crear lista desde esta plantilla'),
              onPressed: () => _fromTemplate(cur, items),
            ),
          if (items.isEmpty) NrEmpty(nrL(context, 'Nothing on this list yet.', 'Aún no hay nada en esta lista.')),
          for (final c in nrShopCats)
            if (byCat[c.$1] != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Text(nrL(context, c.$2, c.$3), style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
              ),
              for (final i in byCat[c.$1]!) _ItemRow(item: i, hidePrices: s.hidePrices),
            ],
          if (done.isNotEmpty && !cur.flag('template')) ...[
            const SizedBox(height: 12),
            PrismButton(
              icon: Icons.task_alt,
              tone: PrismButtonTone.filled,
              label: nrL(context, 'Complete trip (${done.length} items)', 'Completar compra (${done.length})'),
              onPressed: () => showNrCompleteTrip(context, cur, done, actual),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _quickAdd(String listId, String v) async {
    final raw = v.trim();
    if (raw.isEmpty) return;
    final m = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(x\s+)?(.+)$').firstMatch(raw);
    final qty = m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
    final name = m == null ? raw : m.group(3)!.trim();
    await ref.read(trackerNotifierProvider.notifier).create(
      kind: NrKind.shopItem,
      title: name,
      parentId: listId,
      sortOrder: ref.read(nrShopItemsProvider)[listId]?.length ?? 0,
      fields: {'qty': qty, 'cat': nrGuessShopCat(name)},
    );
    _add.clear();
  }

  Future<void> _fromTemplate(TrackerRecord tpl, List<TrackerRecord> items) async {
    final n = ref.read(trackerNotifierProvider.notifier);
    final l = await n.create(
      kind: NrKind.shopList,
      title: tpl.title,
      memberId: tpl.memberId,
      fields: {'store': tpl.str('store'), 'shared': tpl.flag('shared')},
    );
    for (final (k, i) in items.indexed) {
      await n.create(
        kind: NrKind.shopItem,
        title: i.title,
        parentId: l.id,
        sortOrder: k,
        fields: {...i.fields, 'done': null, 'actual': null},
      );
    }
    setState(() => _list = l.id);
  }

  Future<void> _editList(BuildContext context, TrackerRecord? l) => PrismSheet.show(
    context: context,
    title: l == null ? nrL(context, 'New list', 'Nueva lista') : nrL(context, 'List', 'Lista'),
    builder: (ctx) => _ListEditor(
      editing: l,
      onCreated: (id) => setState(() {
        _list = id;
        _history = false;
      }),
    ),
  );
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({required this.item, required this.hidePrices});
  final TrackerRecord item;
  final bool hidePrices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = item;
    final done = i.flag('done');
    final t = Theme.of(context);
    final q = i.number('qty');
    final price = i.integer('actual') ?? i.integer('est');
    return Dismissible(
      key: ValueKey(i.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: t.colorScheme.errorContainer,
        child: Icon(Icons.delete_outline, color: t.colorScheme.onErrorContainer),
      ),
      onDismissed: (_) => ref.read(trackerNotifierProvider.notifier).delete(i.id),
      child: InkWell(
        onTap: () => _edit(context, ref),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Checkbox(
                value: done,
                onChanged: (v) => ref.read(trackerNotifierProvider.notifier).save(i.withFields({'done': v == true ? true : null})),
              ),
              Expanded(
                child: Text(
                  [if (q != null) '${q % 1 == 0 ? q.toInt() : q}${i.str('unit') == null ? '×' : ' ${i.str('unit')}'}', i.title].join(' '),
                  style: t.textTheme.bodyLarge?.copyWith(
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? t.colorScheme.onSurfaceVariant : null,
                  ),
                ),
              ),
              if (price != null && !hidePrices)
                Text(
                  nrMoney(ref, price),
                  style: t.textTheme.bodySmall?.copyWith(fontStyle: i.integer('actual') == null ? FontStyle.italic : null),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController(text: item.title);
    final qty = TextEditingController(text: item.number('qty')?.toString() ?? '');
    final unit = TextEditingController(text: item.str('unit'));
    final est = TextEditingController(text: nrCentsText(item.integer('est')));
    final actual = TextEditingController(text: nrCentsText(item.integer('actual')));
    var cat = item.str('cat') ?? 'other';
    await PrismSheet.show(
      context: context,
      title: nrL(context, 'Item', 'Artículo'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(controller: name, labelText: nrL(ctx, 'Name', 'Nombre')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: qty,
                    labelText: nrL(ctx, 'Quantity', 'Cantidad'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: PrismTextField(controller: unit, labelText: nrL(ctx, 'Unit', 'Unidad'))),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: est,
                    labelText: nrL(ctx, 'Estimated price', 'Precio estimado'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PrismTextField(
                    controller: actual,
                    labelText: nrL(ctx, 'Actual price', 'Precio real'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            TrackerLabel(nrL(ctx, 'Category', 'Categoría')),
            NrChoice(options: nrShopCats, value: cat, onChanged: (v) => set(() => cat = v ?? 'other')),
            const SizedBox(height: 12),
            PrismButton(
              label: nrL(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                await ref.read(trackerNotifierProvider.notifier).save(
                  item.copyWith(title: name.text.trim().isEmpty ? item.title : name.text.trim()).withFields({
                    'qty': double.tryParse(qty.text.replaceAll(',', '.')),
                    'unit': unit.text.trim().isEmpty ? null : unit.text.trim(),
                    'est': nrParseMoney(est.text),
                    'actual': nrParseMoney(actual.text),
                    'cat': cat,
                  }),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
    for (final c in [name, qty, unit, est, actual]) {
      c.dispose();
    }
  }
}

class _ListEditor extends ConsumerStatefulWidget {
  const _ListEditor({this.editing, required this.onCreated});
  final TrackerRecord? editing;
  final ValueChanged<String> onCreated;
  @override
  ConsumerState<_ListEditor> createState() => _ListEditorState();
}

class _ListEditorState extends ConsumerState<_ListEditor> {
  late final e = widget.editing;
  late final _name = TextEditingController(text: e?.title);
  late final _store = TextEditingController(text: e?.str('store'));
  late String? _member = e?.memberId;
  late bool _shared = e?.flag('shared') ?? true;
  late bool _template = e?.flag('template') ?? false;

  @override
  void dispose() {
    _name.dispose();
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      PrismTextField(controller: _name, autofocus: e == null, labelText: nrL(context, 'Name', 'Nombre')),
      const SizedBox(height: 8),
      PrismTextField(controller: _store, labelText: nrL(context, 'Store (optional)', 'Tienda (opcional)')),
      const SizedBox(height: 8),
      TrackerMemberPicker(
        label: nrL(context, 'Belongs to', 'Pertenece a'),
        value: _member,
        noneLabel: nrL(context, 'Everyone', 'Todos'),
        onChanged: (v) => setState(() => _member = v),
      ),
      PrismSwitchRow(
        padding: const EdgeInsets.symmetric(vertical: 6),
        title: nrL(context, 'Shared list', 'Lista compartida'),
        value: _shared,
        onChanged: (v) => setState(() => _shared = v),
      ),
      PrismSwitchRow(
        padding: const EdgeInsets.symmetric(vertical: 6),
        title: nrL(context, 'Reusable template', 'Plantilla reutilizable'),
        subtitle: nrL(context, 'Start new lists from it; never completed itself', 'Crea listas desde ella; no se completa'),
        value: _template,
        onChanged: (v) => setState(() => _template = v),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          if (e != null)
            PrismButton(
              label: nrL(context, 'Delete list', 'Eliminar lista'),
              tone: PrismButtonTone.destructive,
              onPressed: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: nrL(context, 'Delete this list?', '¿Eliminar esta lista?'),
                  confirmLabel: nrL(context, 'Delete', 'Eliminar'),
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(trackerNotifierProvider.notifier).delete(e!.id, children: true);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          const Spacer(),
          PrismButton(
            label: nrL(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () async {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              final f = {
                'store': _store.text.trim().isEmpty ? null : _store.text.trim(),
                'shared': _shared,
                'template': _template ? true : null,
              };
              final n = ref.read(trackerNotifierProvider.notifier);
              if (e == null) {
                final l = await n.create(kind: NrKind.shopList, title: name, memberId: _member, fields: f);
                widget.onCreated(l.id);
              } else {
                await n.save(e!.copyWith(title: name, memberId: _member).withFields(f));
              }
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    ],
  );
}

class _TripRow extends ConsumerWidget {
  const _TripRow({required this.trip});
  final TrackerRecord trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = NrPurchase.fromRecord(trip);
    final s = ref.watch(nrSettingsProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => _detail(context, ref),
        child: Row(
          children: [
            const Icon(Icons.shopping_bag_outlined, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trip.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    '${nrShortDate(context, nrWhen(trip))} · ${nrL(context, '${trip.strings('items').length} items', '${trip.strings('items').length} artículos')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (p?.paid != null && !s.hidePrices) Text(nrMoney(ref, p!.paid!)),
            if (p?.status == NrLinkStatus.linked)
              Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.link, size: 14, color: Theme.of(context).colorScheme.primary)),
          ],
        ),
      ),
    );
  }

  Future<void> _detail(BuildContext context, WidgetRef ref) => PrismSheet.show(
    context: context,
    title: trip.title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(nrDate(ctx, nrWhen(trip))),
        const SizedBox(height: 6),
        Text(trip.strings('items').join(', ')),
        const SizedBox(height: 12),
        PrismButton(
          icon: Icons.delete_outline,
          tone: PrismButtonTone.destructive,
          label: nrL(ctx, 'Delete trip record', 'Eliminar registro de compra'),
          onPressed: () async {
            final done = await nrDeleteWithPurchase(ctx, ref, trip);
            if (done && ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ],
    ),
  );
}

// ── Complete trip ───────────────────────────────────────────────────────────

Future<void> showNrCompleteTrip(BuildContext context, TrackerRecord list, List<TrackerRecord> done, int actual) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _CompleteTrip(list: list, done: done, actual: actual, scroll: scroll),
    );

class _CompleteTrip extends ConsumerStatefulWidget {
  const _CompleteTrip({required this.list, required this.done, required this.actual, required this.scroll});
  final TrackerRecord list;
  final List<TrackerRecord> done;
  final int actual;
  final ScrollController scroll;
  @override
  ConsumerState<_CompleteTrip> createState() => _CompleteTripState();
}

class _CompleteTripState extends ConsumerState<_CompleteTrip> {
  late final Set<String> _toPantry = {for (final i in widget.done) i.id};
  late final _store = TextEditingController(text: widget.list.str('store'));
  NrPurchaseDraft _draft = const NrPurchaseDraft();
  DateTime _at = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  static String _storageFor(String? cat) => switch (cat) {
    'dairy' || 'meat' || 'produce' => 'fridge',
    'frozen' => 'freezer',
    _ => 'cupboard',
  };

  @override
  Widget build(BuildContext context) => TrackerEditorScaffold(
    title: nrL(context, 'Complete trip', 'Completar compra'),
    canSave: !_saving,
    scrollController: widget.scroll,
    onSave: _save,
    children: [
      PrismTextField(controller: _store, labelText: nrL(context, 'Store', 'Tienda'), onChanged: (_) => setState(() {})),
      const SizedBox(height: 8),
      PrismButton(
        icon: Icons.event_outlined,
        label: nrDate(context, _at),
        onPressed: () async {
          final d = await showPrismDatePicker(
            context: context,
            firstDate: DateTime(2000),
            lastDate: DateTime.now(),
            initialDate: _at,
          );
          if (d != null) setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
        },
      ),
      NrHeading(nrL(context, 'Add to Pantry', 'Añadir a la despensa')),
      for (final i in widget.done)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _toPantry.contains(i.id),
          title: Text(i.title),
          subtitle: Text(
            nrL(
              context,
              nrStorage.firstWhere((s) => s.$1 == _storageFor(i.str('cat')), orElse: () => nrStorage[2]).$2,
              nrStorage.firstWhere((s) => s.$1 == _storageFor(i.str('cat')), orElse: () => nrStorage[2]).$3,
            ),
          ),
          onChanged: (v) => setState(() => v == true ? _toPantry.add(i.id) : _toPantry.remove(i.id)),
        ),
      const SizedBox(height: 4),
      Text(
        nrL(
          context,
          'Pantry items carry this trip\'s cost already; eating them later is never charged again.',
          'Los artículos de la despensa ya incluyen el coste de esta compra; comerlos después no se cobra otra vez.',
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      NrPurchaseSection(
        kind: NrPurchaseKind.grocery,
        merchant: _store.text.trim().isEmpty ? null : _store.text.trim(),
        date: _at,
        suggestedSubtotal: widget.actual > 0 ? widget.actual : null,
        startOpen: true,
        onChanged: (d) => _draft = d,
      ),
    ],
  );

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final n = ref.read(trackerNotifierProvider.notifier);
      final store = _store.text.trim();
      var draft = _draft;
      final s = ref.read(nrSettingsProvider);
      if (draft.record && !s.finGroceries) draft = NrPurchaseDraft(purchase: draft.purchase);
      final trip = await nrCreateWithPurchase(
        ref,
        kind: NrKind.shopList,
        title: store.isEmpty ? widget.list.title : store,
        at: _at,
        memberId: widget.list.memberId,
        fields: {
          'trip': true,
          'from': widget.list.id,
          'items': [for (final i in widget.done) i.title],
        },
        draft: draft,
      );
      for (final i in widget.done) {
        if (_toPantry.contains(i.id)) {
          await n.create(
            kind: NrKind.pantry,
            title: i.title,
            fields: {
              'qty': i.number('qty') ?? 1,
              'unit': i.str('unit'),
              'storage': _storageFor(i.str('cat')),
              'cat': i.str('cat'),
              'bought': _at.toIso8601String(),
              'price': i.integer('actual') ?? i.integer('est'),
              'trip': trip.id,
            },
          );
        }
        await n.delete(i.id);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      if (mounted) PrismToast.error(context, message: '$err');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
