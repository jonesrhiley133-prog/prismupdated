// Pantry: what is at home, where it is kept, when it was bought and when it
// expires; low-stock and expiry notes; barcode adding; shopping sync; and
// recipes that can be made from what is here.
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_off.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_shopping.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Built-in plus custom storage places (key, label, icon).
List<(String, String, IconData)> nrStoragePlaces(BuildContext c, NrSettings s) => [
  for (final x in nrStorage) (x.$1, nrL(c, x.$2, x.$3), x.$4),
  for (final x in s.customStorage) (x, x, Icons.inventory_2_outlined),
];

class NrPantryTab extends ConsumerStatefulWidget {
  const NrPantryTab({super.key});
  @override
  ConsumerState<NrPantryTab> createState() => _NrPantryTabState();
}

class _NrPantryTabState extends ConsumerState<NrPantryTab> {
  String? _storage;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final items = ref.watch(nrPantryProvider);
    final recipes = ref.watch(nrRecipesProvider);
    final now = DateTime.now();
    final places = nrStoragePlaces(context, s);
    final q = _q.toLowerCase();
    final shown = items.where((p) => (_storage == null || p.str('storage') == _storage) && (q.isEmpty || p.title.toLowerCase().contains(q))).toList()
      ..sort((a, b) {
        final da = nrDaysToExpiry(a, now), db = nrDaysToExpiry(b, now);
        if (da != null && db != null) return da.compareTo(db);
        if (da != null) return -1;
        if (db != null) return 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    final expiring = [
      for (final p in items)
        if ((nrDaysToExpiry(p, now) ?? 99) <= 3) p,
    ];
    final low = [
      for (final p in items)
        if (nrLowStock(p)) p,
    ];
    final canMake = [
      for (final r in recipes)
        if (nrRecipeIngredients(r).isNotEmpty && nrMissingIngredients(r, items).isEmpty) r,
    ];
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                hintText: nrL(context, 'Search the pantry', 'Buscar en la despensa'),
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) => setState(() => _q = v.trim()),
              ),
            ),
            const SizedBox(width: 6),
            PrismIconButton(icon: Icons.qr_code_scanner, tooltip: nrL(context, 'Add by barcode', 'Añadir por código'), onPressed: () => _scan(context)),
            PrismIconButton(
              icon: Icons.add,
              tooltip: nrL(context, 'Add item', 'Añadir artículo'),
              onPressed: () => showNrPantryEditor(context, storage: _storage),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(
                  label: nrL(context, 'Everything (${items.length})', 'Todo (${items.length})'),
                  selected: _storage == null,
                  onTap: () => setState(() => _storage = null),
                ),
              ),
              for (final (k, label, icon) in places)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    avatar: Icon(icon, size: 15),
                    label: '$label (${items.where((p) => p.str('storage') == k).length})',
                    selected: _storage == k,
                    onTap: () => setState(() => _storage = k),
                  ),
                ),
            ],
          ),
        ),
        SectionSwitcher(
          id: _storage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (expiring.isNotEmpty && _storage == null && q.isEmpty) ...[
                NrHeading(nrL(context, 'Use soon', 'Usar pronto'), icon: Icons.schedule),
                for (final p in expiring) _PantryRow(item: p),
              ],
              if (low.isNotEmpty && _storage == null && q.isEmpty) ...[
                NrHeading(
                  nrL(context, 'Running low', 'Queda poco'),
                  icon: Icons.trending_down,
                  action: nrL(context, 'Add to shopping', 'Añadir a compras'),
                  onAction: () async {
                    final n = await nrAddToShopping(ref, [for (final p in low) p.title]);
                    if (context.mounted) PrismToast.show(context, message: nrL(context, 'Added $n', 'Añadidos $n'));
                  },
                ),
                for (final p in low) _PantryRow(item: p),
              ],
              if (canMake.isNotEmpty && _storage == null && q.isEmpty) ...[
                NrHeading(nrL(context, 'You have what you need for', 'Tienes lo necesario para'), icon: Icons.receipt_long_outlined),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final r in canMake.take(8)) PrismChip(label: r.title, selected: false, onTap: () => showNrRecipeDetail(context, r.id))],
                ),
              ],
              NrHeading(_storage == null ? nrL(context, 'All items', 'Todos los artículos') : places.firstWhere((p) => p.$1 == _storage).$2),
              if (shown.isEmpty)
                NrEmpty(
                  nrL(context, 'Nothing here yet. Completing a shopping trip fills this in.', 'Aún no hay nada. Completar una compra lo llena.'),
                  icon: Icons.kitchen_outlined,
                ),
              for (final p in shown) _PantryRow(item: p),
              const SizedBox(height: 8),
              Text(
                nrL(context, 'Expiry dates are the ones you enter; trust your senses too.', 'Las fechas son las que ingresas; confía también en tus sentidos.'),
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _scan(BuildContext context) async {
    final code = await nrScanBarcode(context);
    if (code == null || !context.mounted) return;
    String? name;
    final local = ref.read(nrTemplatesProvider).where((t) => t.barcode == code).firstOrNull;
    if (local != null) {
      name = local.name;
    } else if (ref.read(nrSettingsProvider).onlineLookup) {
      name = (await NrOff.lookup(code))?.displayName;
    }
    if (!context.mounted) return;
    await showNrPantryEditor(context, name: name, barcode: code, storage: _storage);
  }
}

class _PantryRow extends ConsumerWidget {
  const _PantryRow({required this.item});
  final TrackerRecord item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = item;
    final t = Theme.of(context);
    final days = nrDaysToExpiry(p, DateTime.now());
    final q = p.number('qty');
    final place = nrStorage.where((s) => s.$1 == p.str('storage')).firstOrNull;
    final expiry = days == null
        ? null
        : days < 0
        ? nrL(context, 'past date', 'fecha pasada')
        : days == 0
        ? nrL(context, 'date is today', 'fecha hoy')
        : nrL(context, 'in $days days', 'en $days días');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        onTap: () => showNrPantryEditor(context, editing: p),
        child: Row(
          children: [
            NrThumb(media: p.strings('media').firstOrNull, icon: place?.$4 ?? Icons.inventory_2_outlined, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      if (place != null) nrL(context, place.$2, place.$3) else ?p.str('storage'),
                      ?expiry,
                      if (nrLowStock(p)) nrL(context, 'low', 'poco'),
                    ].join(' · '),
                    style: t.textTheme.bodySmall?.copyWith(color: (days ?? 9) <= 1 ? t.colorScheme.error : t.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            PrismIconButton(icon: Icons.remove, size: 32, tooltip: nrL(context, 'Use one', 'Usar uno'), onPressed: () => nrAdjustPantry(ref, p, -1)),
            SizedBox(
              width: 36,
              child: Text(q == null ? '–' : (q % 1 == 0 ? '${q.toInt()}' : q.toStringAsFixed(1)), textAlign: TextAlign.center, style: t.textTheme.titleSmall),
            ),
            PrismIconButton(icon: Icons.add, size: 32, tooltip: nrL(context, 'Add one', 'Añadir uno'), onPressed: () => nrAdjustPantry(ref, p, 1)),
          ],
        ),
      ),
    );
  }
}

/// Changes a pantry quantity. Items are kept at zero (so they can be put
/// on the shopping list) rather than deleted.
Future<void> nrAdjustPantry(WidgetRef ref, TrackerRecord p, num delta) {
  final q = ((p.number('qty') ?? 1) + delta).clamp(0, 1 << 20);
  return ref.read(trackerNotifierProvider.notifier).save(p.withFields({'qty': q}));
}

Future<void> showNrPantryEditor(BuildContext context, {TrackerRecord? editing, String? name, String? barcode, String? storage}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _PantryEditor(editing: editing, name: name, barcode: barcode, storage: storage, scroll: scroll),
);

class _PantryEditor extends ConsumerStatefulWidget {
  const _PantryEditor({this.editing, this.name, this.barcode, this.storage, required this.scroll});
  final TrackerRecord? editing;
  final String? name;
  final String? barcode;
  final String? storage;
  final ScrollController scroll;
  @override
  ConsumerState<_PantryEditor> createState() => _PantryEditorState();
}

class _PantryEditorState extends ConsumerState<_PantryEditor> {
  late final e = widget.editing;
  late final _name = TextEditingController(text: e?.title ?? widget.name);
  late final _qty = TextEditingController(text: e?.number('qty')?.toString() ?? '1');
  late final _unit = TextEditingController(text: e?.str('unit'));
  late final _low = TextEditingController(text: e?.number('low')?.toString() ?? '');
  late final _price = TextEditingController(text: nrCentsText(e?.integer('price')));
  late final _barcode = TextEditingController(text: e?.str('barcode') ?? widget.barcode);
  late String _storage = e?.str('storage') ?? widget.storage ?? 'cupboard';
  late DateTime? _expires = DateTime.tryParse(e?.str('expires') ?? '');
  late DateTime? _bought = DateTime.tryParse(e?.str('bought') ?? '') ?? (e == null ? DateTime.now() : null);
  late List<String> _media = [...?e?.strings('media')];

  @override
  void dispose() {
    for (final c in [_name, _qty, _unit, _low, _price, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    Future<DateTime?> pick(DateTime? init, {bool future = false}) => showPrismDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(Duration(days: future ? 3650 : 1)),
      initialDate: init ?? DateTime.now(),
    );
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Add to pantry', 'Añadir a la despensa') : nrL(context, 'Pantry item', 'Artículo'),
      canSave: _name.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismTextField(controller: _name, labelText: nrL(context, 'Name', 'Nombre'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _qty,
                labelText: nrL(context, 'Quantity', 'Cantidad'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(controller: _unit, labelText: nrL(context, 'Unit', 'Unidad')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(
                controller: _low,
                labelText: nrL(context, 'Low at', 'Poco con'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ],
        ),
        TrackerLabel(nrL(context, 'Kept in', 'Guardado en')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (k, label, icon) in nrStoragePlaces(context, s))
              PrismChip(avatar: Icon(icon, size: 15), label: label, selected: _storage == k, onTap: () => setState(() => _storage = k)),
            PrismChip(
              avatar: const Icon(Icons.add, size: 16),
              label: nrL(context, 'New place', 'Nuevo lugar'),
              selected: false,
              onTap: () async {
                final c = TextEditingController();
                final ok = await PrismDialog.show<bool>(
                  context: context,
                  title: nrL(context, 'Storage place', 'Lugar'),
                  builder: (ctx) => PrismTextField(controller: c, autofocus: true),
                  actions: [
                    Builder(
                      builder: (c2) => PrismButton(label: 'OK', tone: PrismButtonTone.filled, onPressed: () => Navigator.of(c2).pop(true)),
                    ),
                  ],
                );
                final v = c.text.trim();
                c.dispose();
                if (ok == true && v.isNotEmpty) {
                  await nrSaveSettings(ref, {
                    'storages': [...s.customStorage, v],
                  });
                  setState(() => _storage = v);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.shopping_bag_outlined,
              label: _bought == null
                  ? nrL(context, 'Bought: not set', 'Comprado: sin fecha')
                  : nrL(context, 'Bought ${nrShortDate(context, _bought!)}', 'Comprado ${nrShortDate(context, _bought!)}'),
              onPressed: () async {
                final d = await pick(_bought);
                if (d != null) setState(() => _bought = d);
              },
            ),
            PrismButton(
              icon: Icons.event_busy_outlined,
              label: _expires == null
                  ? nrL(context, 'Expires: not set', 'Caduca: sin fecha')
                  : nrL(context, 'Expires ${nrShortDate(context, _expires!)}', 'Caduca ${nrShortDate(context, _expires!)}'),
              onPressed: () async {
                final d = await pick(_expires, future: true);
                if (d != null) setState(() => _expires = d);
              },
            ),
            if (_expires != null)
              PrismButton(
                label: nrL(context, 'Clear expiry', 'Quitar fecha'),
                onPressed: () => setState(() => _expires = null),
                density: PrismControlDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _price,
                labelText: nrL(context, 'Price paid (for reference)', 'Precio pagado (referencia)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(controller: _barcode, labelText: nrL(context, 'Barcode', 'Código')),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            nrL(
              context,
              'Pantry prices are for reference only and are not sent to Finances. Record grocery spending by completing a shopping trip.',
              'Los precios de la despensa son solo de referencia y no van a Finanzas. Registra el gasto al completar una compra.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        TrackerLabel(nrL(context, 'Photo', 'Foto')),
        MediaAttachRow(ids: _media, allowVideo: false, allowAudio: false, onChanged: (v) => setState(() => _media = v.take(1).toList())),
        if (e != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PrismButton(
                icon: Icons.add_shopping_cart,
                label: nrL(context, 'Add to shopping', 'Añadir a compras'),
                onPressed: () async {
                  await nrAddToShopping(ref, [e!.title]);
                  if (context.mounted) PrismToast.show(context, message: nrL(context, 'Added', 'Añadido'));
                },
              ),
              PrismButton(
                icon: Icons.delete_outline,
                tone: PrismButtonTone.destructive,
                label: nrL(context, 'Remove', 'Quitar'),
                onPressed: () async {
                  await ref.read(trackerNotifierProvider.notifier).delete(e!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _save() async {
    final f = <String, Object?>{
      'qty': double.tryParse(_qty.text.replaceAll(',', '.')) ?? 1,
      'unit': _unit.text.trim().isEmpty ? null : _unit.text.trim(),
      'low': double.tryParse(_low.text.replaceAll(',', '.')),
      'storage': _storage,
      'expires': _expires?.toIso8601String(),
      'bought': _bought?.toIso8601String(),
      'price': nrParseMoney(_price.text),
      'barcode': _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      'media': _media,
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(kind: NrKind.pantry, title: _name.text.trim(), fields: f);
    } else {
      await n.save(e!.copyWith(title: _name.text.trim()).withFields(f));
    }
    if (mounted) Navigator.of(context).pop();
  }
}
