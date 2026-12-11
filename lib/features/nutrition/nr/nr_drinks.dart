// Drinks: 60+ starter drink templates plus the person's own, a container
// library (their own bottles and cups), detailed drink logging, and a
// hydration history that describes without judging.
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_purchase.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

const nrIce = <(String, String, String)>[
  ('none', 'No ice', 'Sin hielo'),
  ('light', 'Light ice', 'Poco hielo'),
  ('regular', 'Regular ice', 'Hielo normal'),
  ('extra', 'Extra ice', 'Mucho hielo'),
];

const nrMilks = <(String, String, String)>[
  ('dairy', 'Dairy milk', 'Leche'),
  ('oat', 'Oat', 'Avena'),
  ('almond', 'Almond', 'Almendra'),
  ('soy', 'Soy', 'Soja'),
  ('coconut', 'Coconut', 'Coco'),
  ('none', 'No milk', 'Sin leche'),
];

const nrDrinkTemps = <(String, String, String)>[
  ('hot', 'Hot', 'Caliente'),
  ('warm', 'Warm', 'Tibio'),
  ('room', 'Room temperature', 'Ambiente'),
  ('cold', 'Cold', 'Frío'),
  ('iced', 'Iced', 'Con hielo'),
  ('frozen', 'Frozen / blended', 'Granizado'),
];

/// Logs a drink straight away from a template (quick buttons).
Future<TrackerRecord> nrQuickDrink(WidgetRef ref, NrDrinkTpl d, {int? ml, String? container, DateTime? at}) =>
    ref.read(trackerNotifierProvider.notifier).create(
      kind: NrKind.drink,
      title: d.name,
      memberId: currentFronterId(ref),
      occurredAt: at ?? DateTime.now(),
      fields: {
        'bev': d.key,
        'ml': ml ?? d.ml,
        'container': container ?? d.container,
        'temp': d.temp,
        'hydrating': d.hydrating,
      },
    );

/// Quick drink buttons (templates marked quick, then favourites).
class NrQuickDrinks extends ConsumerWidget {
  const NrQuickDrinks({super.key, this.date, this.compact = false});
  final DateTime? date;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider).where((d) => !d.hidden && (d.quick || d.favorite)).take(compact ? 4 : 8).toList();
    final at = date == null || nrDay(date!) == nrDay(DateTime.now()) ? null : DateTime(date!.year, date!.month, date!.day, 12);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final d in tpls)
          PrismChip(
            avatar: Icon(nrDrinkIcon(d.group), size: 16),
            label: '${d.name} · ${nrVolume(d.ml, s.volumeUnit)}',
selected: false,
            onTap: () async {
              await nrQuickDrink(ref, d, at: at);
              if (!context.mounted) return;
              PrismToast.show(
                context,
                icon: Icons.local_drink_outlined,
                message: nrL(context, 'Logged ${d.name}. Tap to edit from the diary.', 'Registrado ${d.name}. Edítalo desde el diario.'),
              );
            },
          ),
        PrismChip(
          avatar: const Icon(Icons.add, size: 16),
          label: nrL(context, 'Other drink', 'Otra bebida'),
selected: false,
          onTap: () => showNrDrinkSheet(context, date: date),
        ),
      ],
    );
  }
}

// ── Drink sheet ─────────────────────────────────────────────────────────────

Future<void> showNrDrinkSheet(BuildContext context, {TrackerRecord? editing, NrDrinkTpl? tpl, DateTime? date}) =>
    PrismSheet.showFullScreen(
      context: context,
      builder: (ctx, scroll) => _DrinkSheet(editing: editing, tpl: tpl, date: date, scroll: scroll),
    );

class _DrinkSheet extends ConsumerStatefulWidget {
  const _DrinkSheet({this.editing, this.tpl, this.date, required this.scroll});
  final TrackerRecord? editing;
  final NrDrinkTpl? tpl;
  final DateTime? date;
  final ScrollController scroll;
  @override
  ConsumerState<_DrinkSheet> createState() => _DrinkSheetState();
}

class _DrinkSheetState extends ConsumerState<_DrinkSheet> {
  late final e = widget.editing;
  late String? _bev = e?.str('bev') ?? widget.tpl?.key;
  late final _name = TextEditingController(text: e?.title ?? widget.tpl?.name);
  late final _amount = TextEditingController();
  late final _toppings = TextEditingController(text: e?.strings('toppings').join(', '));
  late final _flavor = TextEditingController(text: e?.str('flavor'));
  late final _caffeine = TextEditingController(text: e?.integer('caffeine')?.toString() ?? '');
  late final _brand = TextEditingController(text: e?.str('brand'));
  late final _note = TextEditingController(text: e?.body);
  late String? _container = e?.str('container');
  late String? _temp = e?.str('temp') ?? widget.tpl?.temp;
  late String? _ice = e?.str('ice');
  late String? _milk = e?.str('milk');
  late String? _rest = e?.str('rest');
  late bool _hydrating = e?.fields['hydrating'] is bool ? e!.fields['hydrating'] as bool : (widget.tpl?.hydrating ?? true);
  late String? _member = e?.memberId ?? currentFronterId(ref);
  late Set<String> _shared = {...?e?.strings('members')};
  late DateTime _at = e != null
      ? nrWhen(e!)
      : (widget.date == null || nrDay(widget.date!) == nrDay(DateTime.now())
            ? DateTime.now()
            : DateTime(widget.date!.year, widget.date!.month, widget.date!.day, DateTime.now().hour, DateTime.now().minute));
  late String _group = widget.tpl?.group ?? 'water';
  NrPurchaseDraft _draft = const NrPurchaseDraft();
  bool _saving = false;
  bool _saveAsTemplate = false;

  @override
  void initState() {
    super.initState();
    final unit = ref.read(nrSettingsProvider).volumeUnit;
    final ml = e?.integer('ml') ?? widget.tpl?.ml;
    if (ml != null) _amount.text = _fromMl(ml, unit);
    final t = nrDrinkTpl(ref.read(nrDrinkTplsProvider), _bev);
    if (t != null) _group = t.group;
  }

  static String _fromMl(int ml, String unit) => switch (unit) {
    'oz' => (ml / 29.5735).toStringAsFixed(1),
    'cups' => (ml / 240).toStringAsFixed(2),
    _ => '$ml',
  };

  int? get _ml {
    final v = double.tryParse(_amount.text.replaceAll(',', '.'));
    return v == null ? null : nrToMl(v, ref.read(nrSettingsProvider).volumeUnit);
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _toppings, _flavor, _caffeine, _brand, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _pickTpl(NrDrinkTpl d) {
    final unit = ref.read(nrSettingsProvider).volumeUnit;
    setState(() {
      _bev = d.key;
      _name.text = d.name;
      _temp = d.temp;
      _hydrating = d.hydrating;
      _group = d.group;
      if (_container == null) _amount.text = _fromMl(d.ml, unit);
      if (d.milk != null) _milk = d.milk;
      if (d.ice != null) _ice = d.ice;
      if (d.caffeine != null) _caffeine.text = '${d.caffeine}';
      if (d.brand != null) _brand.text = d.brand!;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider).where((d) => !d.hidden).toList();
    final containers = ref.watch(nrContainersProvider);
    final rs = ref.watch(nrRestaurantByKeyProvider);
    final inGroup = [for (final d in tpls) if (d.group == _group) d];
    final unitLabel = switch (s.volumeUnit) {
      'oz' => 'oz',
      'cups' => nrL(context, 'cups', 'tazas'),
      _ => 'ml',
    };
    final t = Theme.of(context);
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Log a drink', 'Registrar bebida') : nrL(context, 'Edit drink', 'Editar bebida'),
      canSave: _name.text.trim().isNotEmpty && (_ml ?? 0) > 0 && !_saving,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final g in nrDrinkGroups.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    avatar: Icon(g.value.$3, size: 15),
                    label: nrL(context, g.value.$1, g.value.$2),
                    selected: _group == g.key,
                    onTap: () => setState(() => _group = g.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in inGroup)
              PrismChip(
                variant: PrismChipVariant.inline,
                label: d.name,
                selected: _bev == d.key,
                tintColor: d.color == null ? null : Color(d.color!),
                onTap: () => _pickTpl(d),
              ),
          ],
        ),
        const SizedBox(height: 10),
        PrismTextField(controller: _name, labelText: nrL(context, 'Drink', 'Bebida'), onChanged: (_) => setState(() {})),
        TrackerLabel(nrL(context, 'Container', 'Recipiente')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in containers)
              PrismChip(
                avatar: Icon(nrContainerKinds[c.kind]?.$3 ?? Icons.local_drink_outlined, size: 15),
                label: '${c.name} · ${nrVolume(c.ml, s.volumeUnit)}',
                selected: _container == c.key,
                onTap: () => setState(() {
                  _container = _container == c.key ? null : c.key;
                  if (_container != null) _amount.text = _fromMl(c.ml, s.volumeUnit);
                }),
              ),
            PrismChip(
              avatar: const Icon(Icons.add, size: 16),
              label: nrL(context, 'My container', 'Mi recipiente'),
selected: false,
              onTap: () => showNrContainerEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _amount,
          labelText: nrL(context, 'Amount ($unitLabel)', 'Cantidad ($unitLabel)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() => _container = null),
        ),
        const SizedBox(height: 8),
        PrismButton(
          icon: Icons.schedule,
          label: '${nrDate(context, _at)} · ${nrTime(context, _at)}',
          onPressed: () async {
            final d = await showPrismDatePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime.now().add(const Duration(days: 1)), initialDate: _at);
            if (d == null || !context.mounted) return;
            final tm = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
            setState(() => _at = DateTime(d.year, d.month, d.day, tm?.hour ?? _at.hour, tm?.minute ?? _at.minute));
          },
        ),
        TrackerLabel(nrL(context, 'Temperature', 'Temperatura')),
        NrChoice(options: nrDrinkTemps, value: _temp, onChanged: (v) => setState(() => _temp = v)),
        PrismExpandableSection(title: Text(nrL(context, 'Details (optional)', 'Detalles (opcional)')), children: [
            TrackerLabel(nrL(context, 'Ice', 'Hielo')),
            NrChoice(options: nrIce, value: _ice, onChanged: (v) => setState(() => _ice = v)),
            TrackerLabel(nrL(context, 'Milk', 'Leche')),
            NrChoice(options: nrMilks, value: _milk, onChanged: (v) => setState(() => _milk = v)),
            const SizedBox(height: 8),
            PrismTextField(controller: _flavor, labelText: nrL(context, 'Flavour / syrup', 'Sabor / sirope')),
            const SizedBox(height: 8),
            PrismTextField(controller: _toppings, labelText: nrL(context, 'Toppings (comma separated)', 'Toppings (separados por comas)')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PrismTextField(
                    controller: _caffeine,
                    labelText: nrL(context, 'Caffeine mg (if known)', 'Cafeína mg (si la sabes)'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: PrismTextField(controller: _brand, labelText: nrL(context, 'Brand', 'Marca'))),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: PrismButton(
                icon: Icons.storefront_outlined,
                label: _rest == null ? nrL(context, 'From a restaurant or café', 'De un restaurante o café') : (rs[_rest]?.name ?? _rest!),
                onPressed: () async {
                  final r = await nrPickRestaurant(context);
                  if (r != null) setState(() => _rest = r.key);
                },
              ),
            ),
            PrismSwitchRow(
              padding: const EdgeInsets.symmetric(vertical: 6),
              title: nrL(context, 'Counts towards hydration', 'Cuenta para la hidratación'),
              value: _hydrating,
              onChanged: (v) => setState(() => _hydrating = v),
            ),
            const SizedBox(height: 8),
          ]),
        NrWhoPicker(
          member: _member,
          shared: _shared,
          onMember: (m) => setState(() => _member = m),
          onShared: (v) => setState(() => _shared = v),
        ),
        const SizedBox(height: 8),
        PrismTextField(controller: _note, labelText: nrL(context, 'Note', 'Nota'), minLines: 1, maxLines: 3),
        const SizedBox(height: 12),
        NrPurchaseSection(
          initial: e == null ? null : NrPurchase.fromRecord(e!),
          kind: NrPurchaseKind.drink,
          merchant: _rest == null ? (_brand.text.trim().isEmpty ? null : _brand.text.trim()) : rs[_rest]?.name,
          date: _at,
          memberId: _member,
          suggestedSubtotal: e == null ? nrDrinkTpl(tpls, _bev)?.price : null,
          onChanged: (d) => _draft = d,
        ),
        if (_bev == null && e == null)
          PrismSwitchRow(
            padding: const EdgeInsets.symmetric(vertical: 6),
            title: nrL(context, 'Save as a drink template', 'Guardar como plantilla'),
            value: _saveAsTemplate,
            onChanged: (v) => setState(() => _saveAsTemplate = v),
          ),
        if (!s.hydrationHistory)
          Text(
            nrL(context, 'Hydration history is hidden in settings.', 'El historial de hidratación está oculto.'),
            style: t.textTheme.bodySmall,
          ),
      ],
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final caffeine = int.tryParse(_caffeine.text.trim());
      final fields = <String, Object?>{
        'bev': _bev,
        'ml': _ml,
        'container': _container,
        'temp': _temp,
        'ice': _ice,
        'milk': _milk,
        'flavor': _flavor.text.trim().isEmpty ? null : _flavor.text.trim(),
        'toppings': parseTagInput(_toppings.text),
        'caffeine': caffeine,
        'n': caffeine == null ? null : {'caffeine': caffeine},
        'brand': _brand.text.trim().isEmpty ? null : _brand.text.trim(),
        'rest': _rest,
        'hydrating': _hydrating,
        'members': [for (final m in _shared) if (m != _member) m],
      };
      var draft = _draft;
      final s = ref.read(nrSettingsProvider);
      if (e == null && draft.record && draft.linkTxnId == null && s.finMode == NrFinMode.ask) {
        final ok = await nrAsk(
          context,
          title: nrL(context, 'Add to Finances?', '¿Añadir a Finanzas?'),
          message: nrL(context, 'Record ${nrMoney(ref, draft.purchase!.paid ?? 0)} as an expense.', 'Registrar ${nrMoney(ref, draft.purchase!.paid ?? 0)} como gasto.'),
          yes: nrL(context, 'Add expense', 'Añadir gasto'),
          no: nrL(context, 'Not now', 'Ahora no'),
        );
        if (ok == null) return;
        if (!ok) draft = NrPurchaseDraft(purchase: draft.purchase);
      }
      if (e == null) {
        await nrCreateWithPurchase(
          ref,
          kind: NrKind.drink,
          title: _name.text.trim(),
          body: _note.text.trim().isEmpty ? null : _note.text.trim(),
          memberId: _member,
          at: _at,
          fields: fields,
          draft: draft,
        );
        if (_saveAsTemplate) {
          await ref.read(trackerNotifierProvider.notifier).create(
            kind: NrKind.beverage,
            title: _name.text.trim(),
            fields: {'group': _group, 'ml': _ml, 'temp': _temp, 'hydrating': _hydrating, 'quick': true},
          );
        }
      } else {
        await nrSaveWithPurchase(
          ref,
          e!.copyWith(title: _name.text.trim(), body: _note.text.trim(), memberId: _member, occurredAt: _at).withFields(fields),
          draft: draft,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      if (mounted) PrismToast.error(context, message: '$err');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

// ── Tab ──────────────────────────────────────────────────────────────────────

class NrDrinksTab extends ConsumerStatefulWidget {
  const NrDrinksTab({super.key, this.member});
  final String? member;
  @override
  ConsumerState<NrDrinksTab> createState() => _NrDrinksTabState();
}

class _NrDrinksTabState extends ConsumerState<NrDrinksTab> {
  String _view = 'history';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final tpls = ref.watch(nrDrinkTplsProvider);
    final drinks = [for (final d in ref.watch(nrDrinksProvider)) if (nrMatchesMember(d, widget.member)) d]
      ..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
    final byDay = nrHydrationByDay(drinks, tpls);
    final today = nrDay(DateTime.now());
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.hydrationHistory) _HydrationWeek(byDay: byDay, goal: s.goalMl, unit: s.volumeUnit),
        const SizedBox(height: 10),
        const NrQuickDrinks(),
        const SizedBox(height: 12),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'history', label: nrL(context, 'History', 'Historial')),
            PrismSegment(value: 'templates', label: nrL(context, 'Drinks', 'Bebidas')),
            PrismSegment(value: 'containers', label: nrL(context, 'Containers', 'Recipientes')),
          ],
          selected: _view,
          onChanged: (v) => setState(() => _view = v),
        ),
        const SizedBox(height: 10),
        SectionSwitcher(
          id: _view,
          child: switch (_view) {
            'templates' => _TemplateManager(tpls: tpls),
            'containers' => const _ContainerManager(),
            _ => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (drinks.isEmpty) NrEmpty(nrL(context, 'Drinks you log appear here.', 'Aquí aparecen tus bebidas.'), icon: Icons.local_drink_outlined),
                for (final day in {for (final d in drinks.take(200)) nrDay(nrWhen(d))}) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      '${day == today ? nrL(context, 'Today', 'Hoy') : nrDate(context, day)}'
                      '${s.hydrationHistory && (byDay[day] ?? 0) > 0 ? ' · ${nrVolume(byDay[day]!, s.volumeUnit)}' : ''}',
                      style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary),
                    ),
                  ),
                  for (final d in drinks.where((x) => nrDay(nrWhen(x)) == day)) NrDrinkRow(drink: d),
                ],
              ],
            ),
          },
        ),
      ],
    );
  }
}

class NrDrinkRow extends ConsumerWidget {
  const NrDrinkRow({super.key, required this.drink});
  final TrackerRecord drink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = drink;
    final s = ref.watch(nrSettingsProvider);
    final tpl = nrDrinkTpl(ref.watch(nrDrinkTplsProvider), d.str('bev'));
    final p = NrPurchase.fromRecord(d);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => showNrDrinkSheet(context, editing: d),
        onLongPress: () async {
          final ok = await nrDeleteWithPurchase(context, ref, d);
          if (ok && context.mounted) PrismToast.show(context, message: nrL(context, 'Removed', 'Eliminado'));
        },
        child: Row(
          children: [
            NrThumb(icon: nrDrinkIcon(tpl?.group ?? 'water'), size: 34, color: tpl?.color == null ? null : Color(tpl!.color!)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    [nrTime(context, nrWhen(d)), nrVolume(nrDrinkMl(d), s.volumeUnit), if (!nrDrinkHydrates(d, ref.watch(nrDrinkTplsProvider))) nrL(context, 'not counted', 'no cuenta')].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            NrMemberStack(ids: nrMembersOf(d)),
            if (p?.paid != null && !s.hidePrices) Padding(padding: const EdgeInsets.only(left: 8), child: Text(nrMoney(ref, p!.paid!))),
          ],
        ),
      ),
    );
  }
}

/// Seven days of hydrating volume as plain bars. A goal, when set, is a
/// reference line only — no warnings, no streaks.
class _HydrationWeek extends StatelessWidget {
  const _HydrationWeek({required this.byDay, required this.goal, required this.unit});
  final Map<DateTime, int> byDay;
  final int? goal;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final today = nrDay(DateTime.now());
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
    final maxV = [for (final d in days) byDay[d] ?? 0, goal ?? 0].reduce((a, b) => a > b ? a : b).clamp(1, 1 << 30);
    return PrismSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nrL(context, 'Today', 'Hoy'), style: t.textTheme.labelMedium),
          Text(nrVolume(byDay[today] ?? 0, unit), style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (goal != null)
            Text(
              nrL(context, 'Your reference: ${nrVolume(goal!, unit)}', 'Tu referencia: ${nrVolume(goal!, unit)}'),
              style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in days)
                  Expanded(
                    child: Semantics(
                      label: '${nrDate(context, d)}: ${nrVolume(byDay[d] ?? 0, unit)}',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 52 * ((byDay[d] ?? 0) / maxV),
                              decoration: BoxDecoration(
                                color: d == today ? cs.primary : cs.primary.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('${d.day}', style: t.textTheme.labelSmall),
                          ],
                        ),
                      ),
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

class _TemplateManager extends ConsumerWidget {
  const _TemplateManager({required this.tpls});
  final List<NrDrinkTpl> tpls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismButton(
          icon: Icons.add,
          label: nrL(context, 'New drink', 'Nueva bebida'),
          onPressed: () => showNrDrinkTplEditor(context),
        ),
        const SizedBox(height: 8),
        for (final g in nrDrinkGroups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(nrL(context, g.value.$1, g.value.$2), style: Theme.of(context).textTheme.labelLarge),
          ),
          for (final d in tpls.where((x) => x.group == g.key))
            PrismListRow(
              dense: true,
              leading: Icon(nrDrinkIcon(d.group), color: d.hidden ? Theme.of(context).disabledColor : null),
              title: Text(d.name, style: d.hidden ? TextStyle(color: Theme.of(context).disabledColor) : null),
              subtitle: Text(nrVolume(d.ml, s.volumeUnit)),
              trailing: PrismIconButton(
                icon: d.quick ? Icons.bolt : Icons.bolt_outlined,
                size: 34,
                tooltip: nrL(context, 'Quick button', 'Botón rápido'),
                onPressed: () => nrSaveDrinkTpl(ref, d, {'quick': !d.quick}),
              ),
              onTap: () => showNrDrinkTplEditor(context, tpl: d),
            ),
        ],
      ],
    );
  }
}

Future<void> nrSaveDrinkTpl(WidgetRef ref, NrDrinkTpl d, Map<String, Object?> f, {String? title}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  if (d.record != null) {
    var r = d.record!.withFields(f);
    if (title != null) r = r.copyWith(title: title);
    await n.save(r);
  } else {
    await n.create(kind: NrKind.beverage, title: title ?? '', fields: {'builtin': d.key, ...f});
  }
}

Future<void> showNrDrinkTplEditor(BuildContext context, {NrDrinkTpl? tpl}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _DrinkTplEditor(tpl: tpl, scroll: scroll),
);

class _DrinkTplEditor extends ConsumerStatefulWidget {
  const _DrinkTplEditor({this.tpl, required this.scroll});
  final NrDrinkTpl? tpl;
  final ScrollController scroll;
  @override
  ConsumerState<_DrinkTplEditor> createState() => _DrinkTplEditorState();
}

class _DrinkTplEditorState extends ConsumerState<_DrinkTplEditor> {
  late final d = widget.tpl;
  late final _name = TextEditingController(text: d?.name);
  late final _ml = TextEditingController(text: '${d?.ml ?? 250}');
  late final _caffeine = TextEditingController(text: d?.caffeine?.toString() ?? '');
  late final _price = TextEditingController(text: nrCentsText(d?.price));
  late final _brand = TextEditingController(text: d?.brand);
  late final _flavor = TextEditingController(text: d?.flavor);
  late String _group = d?.group ?? 'water';
  late String _temp = d?.temp ?? 'cold';
  late String? _milk = d?.milk;
  late String? _ice = d?.ice;
  late bool _hydrating = d?.hydrating ?? true;
  late bool _hidden = d?.hidden ?? false;
  late bool _quick = d?.quick ?? false;
  late int? _color = d?.color;

  @override
  void dispose() {
    for (final c in [_name, _ml, _caffeine, _price, _brand, _flavor]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TrackerEditorScaffold(
    title: d == null ? nrL(context, 'New drink', 'Nueva bebida') : d!.name,
    canSave: _name.text.trim().isNotEmpty,
    scrollController: widget.scroll,
    onSave: _save,
    children: [
      PrismTextField(controller: _name, labelText: nrL(context, 'Name', 'Nombre'), onChanged: (_) => setState(() {})),
      TrackerLabel(nrL(context, 'Group', 'Grupo')),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final g in nrDrinkGroups.entries)
            PrismChip(label: nrL(context, g.value.$1, g.value.$2), selected: _group == g.key, onTap: () => setState(() => _group = g.key)),
        ],
      ),
      const SizedBox(height: 8),
      PrismTextField(controller: _ml, labelText: nrL(context, 'Usual amount (ml)', 'Cantidad habitual (ml)'), keyboardType: TextInputType.number),
      TrackerLabel(nrL(context, 'Temperature', 'Temperatura')),
      NrChoice(options: nrDrinkTemps, value: _temp, onChanged: (v) => setState(() => _temp = v ?? 'cold')),
      TrackerLabel(nrL(context, 'Milk', 'Leche')),
      NrChoice(options: nrMilks, value: _milk, onChanged: (v) => setState(() => _milk = v)),
      TrackerLabel(nrL(context, 'Ice', 'Hielo')),
      NrChoice(options: nrIce, value: _ice, onChanged: (v) => setState(() => _ice = v)),
      const SizedBox(height: 8),
      PrismTextField(controller: _flavor, labelText: nrL(context, 'Flavour', 'Sabor')),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: PrismTextField(controller: _caffeine, labelText: nrL(context, 'Caffeine mg (yours)', 'Cafeína mg (tuya)'), keyboardType: TextInputType.number)),
          const SizedBox(width: 8),
          Expanded(child: PrismTextField(controller: _price, labelText: nrL(context, 'Usual price', 'Precio habitual'), keyboardType: const TextInputType.numberWithOptions(decimal: true))),
        ],
      ),
      const SizedBox(height: 8),
      PrismTextField(controller: _brand, labelText: nrL(context, 'Brand', 'Marca')),
      TrackerLabel(nrL(context, 'Colour', 'Color')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in const [null, 0xFF4FA3D9, 0xFF6B8E23, 0xFF8B5A2B, 0xFFE07A5F, 0xFFF2CC8F, 0xFF9B5DE5, 0xFFE76F51, 0xFF2A9D8F])
            InkWell(
              onTap: () => setState(() => _color = c),
              customBorder: const CircleBorder(),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c == null ? Theme.of(context).colorScheme.primary : Color(c),
                  border: Border.all(width: _color == c ? 3 : 1, color: Theme.of(context).colorScheme.onSurface),
                ),
              ),
            ),
        ],
      ),
      PrismSwitchRow(padding: const EdgeInsets.symmetric(vertical: 6), title: nrL(context, 'Counts towards hydration', 'Cuenta para la hidratación'), value: _hydrating, onChanged: (v) => setState(() => _hydrating = v)),
      PrismSwitchRow(padding: const EdgeInsets.symmetric(vertical: 6), title: nrL(context, 'Quick button', 'Botón rápido'), value: _quick, onChanged: (v) => setState(() => _quick = v)),
      PrismSwitchRow(padding: const EdgeInsets.symmetric(vertical: 6), title: nrL(context, 'Hidden', 'Oculta'), value: _hidden, onChanged: (v) => setState(() => _hidden = v)),
      if (d?.record != null)
        PrismButton(
          icon: d!.isStarter ? Icons.restart_alt : Icons.delete_outline,
          tone: d!.isStarter ? PrismButtonTone.subtle : PrismButtonTone.destructive,
          label: d!.isStarter ? nrL(context, 'Reset to starter', 'Restablecer') : nrL(context, 'Delete', 'Eliminar'),
          onPressed: () async {
            await ref.read(trackerNotifierProvider.notifier).delete(d!.record!.id);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
    ],
  );

  Future<void> _save() async {
    final f = <String, Object?>{
      'group': _group,
      'ml': int.tryParse(_ml.text.trim()) ?? 250,
      'temp': _temp,
      'milk': _milk,
      'ice': _ice,
      'flavor': _flavor.text.trim().isEmpty ? null : _flavor.text.trim(),
      'caffeine': int.tryParse(_caffeine.text.trim()),
      'price': nrParseMoney(_price.text),
      'brand': _brand.text.trim().isEmpty ? null : _brand.text.trim(),
      'color': _color ?? 0,
      'hydrating': _hydrating,
      'quick': _quick,
      'hidden': _hidden,
    };
    if (d == null) {
      await ref.read(trackerNotifierProvider.notifier).create(kind: NrKind.beverage, title: _name.text.trim(), fields: f);
    } else {
      await nrSaveDrinkTpl(ref, d!, f, title: _name.text.trim());
    }
    if (mounted) Navigator.of(context).pop();
  }
}

class _ContainerManager extends ConsumerWidget {
  const _ContainerManager();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(nrSettingsProvider);
    final list = ref.watch(nrContainersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismButton(icon: Icons.add, label: nrL(context, 'Add my bottle or cup', 'Añadir mi botella o vaso'), onPressed: () => showNrContainerEditor(context)),
        const SizedBox(height: 8),
        for (final c in list)
          PrismListRow(
            dense: true,
            leading: Icon(nrContainerKinds[c.kind]?.$3 ?? Icons.local_drink_outlined, color: c.color == null ? null : Color(c.color!)),
            title: Text(c.name),
            subtitle: Text(nrVolume(c.ml, s.volumeUnit)),
            onTap: () => showNrContainerEditor(context, editing: c),
          ),
      ],
    );
  }
}

Future<void> showNrContainerEditor(BuildContext context, {NrContainer? editing}) => PrismSheet.show(
  context: context,
  title: editing == null ? nrL(context, 'New container', 'Nuevo recipiente') : editing.name,
  builder: (ctx) => _ContainerEditor(editing: editing),
);

class _ContainerEditor extends ConsumerStatefulWidget {
  const _ContainerEditor({this.editing});
  final NrContainer? editing;
  @override
  ConsumerState<_ContainerEditor> createState() => _ContainerEditorState();
}

class _ContainerEditorState extends ConsumerState<_ContainerEditor> {
  late final c = widget.editing;
  late final _name = TextEditingController(text: c?.name);
  late final _amount = TextEditingController(text: c == null ? '' : _show(c!.ml));
  late String _kind = c?.kind ?? 'bottle';

  String _show(int ml) {
    final u = ref.read(nrSettingsProvider).volumeUnit;
    return u == 'oz' ? (ml / 29.5735).toStringAsFixed(1) : (u == 'cups' ? (ml / 240).toStringAsFixed(2) : '$ml');
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(nrSettingsProvider).volumeUnit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PrismTextField(controller: _name, autofocus: c == null, labelText: nrL(context, 'Name (e.g. "Blue bottle")', 'Nombre (p. ej. "Botella azul")')),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _amount,
          labelText: nrL(context, 'Holds ($unit)', 'Capacidad ($unit)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        TrackerLabel(nrL(context, 'Kind', 'Tipo')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in nrContainerKinds.entries)
              PrismChip(avatar: Icon(k.value.$3, size: 15), label: nrL(context, k.value.$1, k.value.$2), selected: _kind == k.key, onTap: () => setState(() => _kind = k.key)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (c != null)
              PrismButton(
                label: c!.isStarter ? nrL(context, 'Hide', 'Ocultar') : nrL(context, 'Delete', 'Eliminar'),
                tone: PrismButtonTone.destructive,
                onPressed: () async {
                  final n = ref.read(trackerNotifierProvider.notifier);
                  if (c!.isStarter) {
                    if (c!.record != null) {
                      await n.save(c!.record!.withFields({'hidden': true}));
                    } else {
                      await n.create(kind: NrKind.container, fields: {'builtin': c!.key, 'hidden': true});
                    }
                  } else {
                    await n.delete(c!.record!.id);
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            const Spacer(),
            PrismButton(
              label: nrL(context, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () async {
                final v = double.tryParse(_amount.text.replaceAll(',', '.'));
                if (_name.text.trim().isEmpty || v == null) return;
                final f = {'kind': _kind, 'ml': nrToMl(v, unit)};
                final n = ref.read(trackerNotifierProvider.notifier);
                if (c?.record != null) {
                  await n.save(c!.record!.copyWith(title: _name.text.trim()).withFields(f));
                } else if (c != null) {
                  await n.create(kind: NrKind.container, title: _name.text.trim(), fields: {'builtin': c!.key, ...f});
                } else {
                  await n.create(kind: NrKind.container, title: _name.text.trim(), fields: f);
                }
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}
