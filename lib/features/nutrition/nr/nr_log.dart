// Logging food: one sheet for every method (manual, library, recents,
// favourites, barcode, photo, restaurant, recipe, quick text), with fields
// chosen by a logging form, and the shared price & payment section. Also
// the read-only detail view of a logged meal.
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_library.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_off.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_purchase.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

const nrTemps = <(String, String, String)>[
  ('hot', 'Hot', 'Caliente'),
  ('warm', 'Warm', 'Tibio'),
  ('room', 'Room temperature', 'Temperatura ambiente'),
  ('cold', 'Cold', 'Frío'),
  ('frozen', 'Frozen', 'Congelado'),
];

const nrTextures = <(String, String, String)>[
  ('crunchy', 'Crunchy', 'Crujiente'),
  ('crispy', 'Crispy', 'Tostado'),
  ('soft', 'Soft', 'Suave'),
  ('smooth', 'Smooth', 'Liso'),
  ('creamy', 'Creamy', 'Cremoso'),
  ('chewy', 'Chewy', 'Masticable'),
  ('mixed', 'Mixed', 'Mixto'),
];

const nrTastes = <(String, String, String)>[
  ('sweet', 'Sweet', 'Dulce'),
  ('salty', 'Salty', 'Salado'),
  ('savory', 'Savory', 'Sabroso'),
  ('sour', 'Sour', 'Ácido'),
  ('bitter', 'Bitter', 'Amargo'),
  ('spicy', 'Spicy', 'Picante'),
  ('mild', 'Mild', 'Suave'),
];

const nrAppetite = <(String, String, String)>[
  ('none', 'Not hungry', 'Sin hambre'),
  ('little', 'A little hungry', 'Algo de hambre'),
  ('hungry', 'Hungry', 'Con hambre'),
  ('very', 'Very hungry', 'Mucha hambre'),
];

const nrPrep = <(String, String, String)>[
  ('homemade', 'Homemade', 'Casero'),
  ('someone', 'Made by someone else', 'Hecho por otra persona'),
  ('dinein', 'Dine-in', 'En el local'),
  ('takeout', 'Takeout', 'Para llevar'),
  ('delivery', 'Delivery', 'A domicilio'),
  ('packaged', 'Packaged', 'Envasado'),
];

/// Parses quick text like "bagel and coffee 8:30am $4.50".
({String title, DateTime? at, int? cents, String? cat}) nrParseQuickText(String raw, DateTime day) {
  var s = raw.trim();
  int? cents;
  final price = RegExp(r'(?:[$€£]\s?(\d+(?:[.,]\d{1,2})?))|(?:(\d+[.,]\d{2})\s?(?:usd|eur|gbp|dollars)?\b)', caseSensitive: false)
      .firstMatch(s);
  if (price != null) {
    final v = (price.group(1) ?? price.group(2))!.replaceAll(',', '.');
    final d = double.tryParse(v);
    if (d != null) cents = (d * 100).round();
    s = s.replaceFirst(price.group(0)!, ' ');
  }
  DateTime? at;
  final time = RegExp(r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s?(am|pm)\b', caseSensitive: false).firstMatch(s) ??
      RegExp(r'\b(?:at\s+)?(\d{1,2}):(\d{2})\b').firstMatch(s);
  if (time != null) {
    var h = int.parse(time.group(1)!);
    final m = int.tryParse(time.group(2) ?? '') ?? 0;
    final ap = time.groupCount >= 3 ? time.group(3)?.toLowerCase() : null;
    if (ap == 'pm' && h < 12) h += 12;
    if (ap == 'am' && h == 12) h = 0;
    if (h < 24 && m < 60) {
      at = DateTime(day.year, day.month, day.day, h, m);
      s = s.replaceFirst(time.group(0)!, ' ');
    }
  }
  String? cat;
  for (final (k, words) in const [
    ('breakfast', ['breakfast', 'desayuno']),
    ('lunch', ['lunch', 'almuerzo']),
    ('dinner', ['dinner', 'supper', 'cena']),
    ('snack', ['snack', 'merienda']),
  ]) {
    for (final w in words) {
      final r = RegExp('\\b(for )?$w\\b[:,]?', caseSensitive: false);
      if (r.hasMatch(s)) {
        cat = k;
        s = s.replaceFirst(r, ' ');
        break;
      }
    }
    if (cat != null) break;
  }
  final title = s.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s,;:-]+|[\s,;:-]+$'), '').trim();
  return (title: title, at: at, cents: cents, cat: cat);
}

Future<void> showNrLogSheet(
  BuildContext context, {
  TrackerRecord? editing,
  NrTemplate? template,
  TrackerRecord? copyFrom,
  String? cat,
  DateTime? date,
  String? method,
  String? memberId,
  TrackerRecord? recipe,
}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _LogSheet(
    recipe: recipe,
    editing: editing,
    template: template,
    copyFrom: copyFrom,
    cat: cat,
    date: date,
    method: method,
    memberId: memberId,
    scroll: scroll,
  ),
);

class _LogSheet extends ConsumerStatefulWidget {
  const _LogSheet({
    this.editing,
    this.template,
    this.copyFrom,
    this.cat,
    this.date,
    this.method,
    this.memberId,
    this.recipe,
    required this.scroll,
  });
  final TrackerRecord? recipe;
  final TrackerRecord? editing;
  final NrTemplate? template;
  final TrackerRecord? copyFrom;
  final String? cat;
  final DateTime? date;
  final String? method;
  final String? memberId;
  final ScrollController scroll;

  @override
  ConsumerState<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<_LogSheet> {
  late final TrackerRecord? e = widget.editing;
  late final TrackerRecord? _src = widget.editing ?? widget.copyFrom;
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _serving = TextEditingController();
  final _ingredients = TextEditingController();
  final _sens = TextEditingController();
  final _location = TextEditingController();
  final _tags = TextEditingController();
  final _quick = TextEditingController();
  final Map<String, TextEditingController> _n = {};
  final Map<String, Object?> _custom = {};

  late String _cat = widget.cat ?? nrGuessCat(DateTime.now());
  late DateTime _at = _initialTime();
  String? _member;
  Set<String> _shared = {};
  String? _tpl;
  String? _prep;
  String? _temp;
  String? _texture;
  Set<String> _taste = {};
  int? _enjoy;
  String? _appetite;
  Set<String> _diet = {};
  Set<String> _allergens = {};
  int? _comfort;
  int? _moodBefore;
  int? _moodAfter;
  String? _rest;
  String? _recipe;
  String? _barcode;
  String? _cuisine;
  String? _nSource;
  List<String> _media = [];
  bool _private = false;
  bool _saveTemplate = false;
  late String _form;
  late String _method = widget.method ?? 'manual';
  NrPurchaseDraft _draft = const NrPurchaseDraft();
  int? _suggestedPrice;
  bool _saving = false;
  bool _more = false;

  DateTime _initialTime() {
    final now = DateTime.now();
    final d = widget.date;
    if (d == null || nrDay(d) == nrDay(now)) return now;
    return DateTime(d.year, d.month, d.day, now.hour, now.minute);
  }

  @override
  void initState() {
    super.initState();
    final s = ref.read(nrSettingsProvider);
    _form = s.defaultForm;
    _member = widget.memberId ?? currentFronterId(ref);
    final src = _src;
    if (src != null) {
      _title.text = src.title;
      _notes.text = src.body ?? '';
      _cat = src.str('cat') ?? _cat;
      if (e != null) {
        _at = nrWhen(src);
        _member = src.memberId;
        _private = src.isPrivate;
        _tags.text = src.tags.join(', ');
      }
      _shared = src.strings('members').toSet();
      _tpl = src.str('tpl');
      _serving.text = src.str('serving') ?? '';
      _ingredients.text = src.strings('ingredients').join(', ');
      _prep = src.str('prep');
      _temp = src.str('temp');
      _texture = src.str('texture');
      _taste = src.strings('taste').toSet();
      _enjoy = src.integer('enjoy');
      _appetite = src.str('appetite');
      _diet = src.strings('diet').toSet();
      _allergens = src.strings('allergens').toSet();
      _sens.text = src.strings('sens').join(', ');
      _comfort = src.integer('comfort');
      _moodBefore = src.integer('moodBefore');
      _moodAfter = src.integer('moodAfter');
      _location.text = src.str('location') ?? '';
      _rest = src.str('rest');
      _recipe = src.str('recipe');
      _barcode = src.str('barcode');
      _cuisine = src.str('cuisine');
      _media = src.strings('media');
      _nSource = src.str('nSource');
      nrNutrition(src).forEach((k, v) => _ctl(k).text = '$v');
      if (src.fields['custom'] is Map) _custom.addAll(Map<String, Object?>.from(src.fields['custom'] as Map));
      if (src.str('form') != null) _form = src.str('form')!;
    }
    if (widget.template != null) _applyTemplate(widget.template!);
    if (widget.recipe != null) {
      _applyRecipe(widget.recipe!);
      _method = 'recipe-done';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _startMethod(_method));
  }

  TextEditingController _ctl(String k) => _n.putIfAbsent(k, TextEditingController.new);

  @override
  void dispose() {
    for (final c in [_title, _notes, _serving, _ingredients, _sens, _location, _tags, _quick, ..._n.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyTemplate(NrTemplate t) {
    _tpl = t.key;
    _title.text = t.name;
    if (t.meal != null && widget.cat == null && e == null) _cat = t.meal!;
    _serving.text = t.serving ?? _serving.text;
    _ingredients.text = t.ingredients.join(', ');
    _diet = t.diet.toSet();
    _allergens = t.allergens.toSet();
    _cuisine = t.cuisine;
    if (_media.isEmpty && t.image != null) _media = [t.image!];
    if (t.prep != null && t.prep!.isNotEmpty && _notes.text.isEmpty) _notes.text = t.prep!;
    for (final c in _n.values) {
      c.clear();
    }
    t.nutrition.forEach((k, v) => _ctl(k).text = '$v');
    _nSource = t.nutritionSource;
    _barcode = t.barcode;
    if (t.price != null) _suggestedPrice = t.price;
    if (t.members.isNotEmpty && _member == null) _member = t.members.first;
    if (t.custom.isNotEmpty) _custom.addAll(t.custom);
  }

  void _applyRecipe(TrackerRecord r) {
    _recipe = r.id;
    _title.text = r.title;
    _ingredients.text = [for (final i in nrRecipeIngredients(r)) i.name].join(', ');
    _prep = 'homemade';
    if (_media.isEmpty && r.strings('media').isNotEmpty) _media = [r.strings('media').first];
    _diet = r.strings('diet').toSet();
    _allergens = r.strings('allergens').toSet();
    _cuisine = r.str('cuisine');
  }

  void _applyRecord(TrackerRecord r) {
    setState(() {
      _title.text = r.title;
      _serving.text = r.str('serving') ?? '';
      _ingredients.text = r.strings('ingredients').join(', ');
      _tpl = r.str('tpl');
      _diet = r.strings('diet').toSet();
      _allergens = r.strings('allergens').toSet();
      _rest = r.str('rest');
      _cuisine = r.str('cuisine');
      for (final c in _n.values) {
        c.clear();
      }
      nrNutrition(r).forEach((k, v) => _ctl(k).text = '$v');
      _nSource = r.str('nSource');
      final p = NrPurchase.fromRecord(r);
      if (p?.paid != null) _suggestedPrice = p!.subtotal ?? p.paid;
    });
  }

  Future<void> _startMethod(String m) async {
    setState(() => _method = m);
    switch (m) {
      case 'library':
        final t = await nrPickTemplate(context);
        if (t != null && mounted) setState(() => _applyTemplate(t));
      case 'recent' || 'favorites':
        final r = await _pickRecent(favorites: m == 'favorites');
        if (r != null && mounted) {
          if (r is NrTemplate) {
            setState(() => _applyTemplate(r));
          } else if (r is TrackerRecord) {
            _applyRecord(r);
          }
        }
      case 'barcode':
        await _scan();
      case 'photo':
        final id = await PrismMedia.pickImage(ref, camera: true, owner: _member);
        if (id != null && mounted) setState(() => _media = [..._media, id]);
      case 'restaurant':
        if (!mounted) return;
        Navigator.of(context).pop();
        await showNrOrderSheet(context, date: _at);
      case 'recipe':
        final r = await nrPickRecipe(context);
        if (r != null && mounted) setState(() => _applyRecipe(r));
    }
  }

  Future<Object?> _pickRecent({required bool favorites}) async {
    final meals = ref.read(nrMealsProvider);
    final tpls = ref.read(nrTemplatesProvider);
    final items = <(String, Object)>[];
    if (favorites) {
      for (final t in tpls) {
        if (t.favorite && !t.archived) items.add((t.name, t));
      }
    } else {
      final seen = <String>{};
      final sorted = [...meals]..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)));
      for (final m in sorted) {
        final k = m.title.trim().toLowerCase();
        if (k.isEmpty || !seen.add(k)) continue;
        items.add((m.title, m));
        if (items.length >= 30) break;
      }
    }
    return PrismSheet.show<Object>(
      context: context,
      title: favorites ? nrL(context, 'Favourites', 'Favoritos') : nrL(context, 'Recently logged', 'Recientes'),
      builder: (ctx) => items.isEmpty
          ? NrEmpty(
              favorites
                  ? nrL(ctx, 'Star templates in the Food Library to see them here.', 'Marca plantillas como favoritas en la Biblioteca.')
                  : nrL(ctx, 'Nothing logged yet.', 'Aún no hay registros.'),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (name, obj) in items)
                  PrismListRow(
                    dense: true,
                    leading: Icon(obj is NrTemplate ? Icons.star_outline : Icons.history),
                    title: Text(name),
                    subtitle: obj is TrackerRecord ? Text(nrShortDate(ctx, nrWhen(obj))) : null,
                    onTap: () => Navigator.of(ctx).pop(obj),
                  ),
              ],
            ),
    );
  }

  Future<void> _scan() async {
    final code = await nrScanBarcode(context);
    if (code == null || !mounted) return;
    _barcode = code;
    final local = ref.read(nrTemplatesProvider).where((t) => t.barcode == code).firstOrNull;
    if (local != null) {
      setState(() => _applyTemplate(local));
      return;
    }
    final s = ref.read(nrSettingsProvider);
    if (!s.onlineLookup) {
      PrismToast.show(
        context,
        message: nrL(
          context,
          'Barcode $code saved. Turn on online lookup in settings to fill details from Open Food Facts.',
          'Código $code guardado. Activa la búsqueda en línea en ajustes para completar datos desde Open Food Facts.',
        ),
      );
      setState(() {});
      return;
    }
    final p = await NrOff.lookup(code);
    if (!mounted) return;
    if (p == null) {
      PrismToast.show(
        context,
        message: nrL(context, 'No product found for $code. Enter it by hand.', 'No se encontró $code. Ingrésalo a mano.'),
      );
      return;
    }
    setState(() {
      _title.text = p.displayName;
      if (p.serving != null) _serving.text = p.serving!;
      if (p.ingredients.isNotEmpty) _ingredients.text = p.ingredients.join(', ');
      _allergens = {..._allergens, ...p.allergens};
      for (final c in _n.values) {
        c.clear();
      }
      p.nutrition.forEach((k, v) => _ctl(k).text = _fmtNum(v));
      _nSource = p.nutrition.isEmpty ? null : 'off:${p.basis}';
    });
  }

  static String _fmtNum(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);

  void _applyQuick() {
    final q = nrParseQuickText(_quick.text, _at);
    setState(() {
      if (q.title.isNotEmpty) _title.text = q.title;
      if (q.at != null) _at = q.at!;
      if (q.cat != null) _cat = q.cat!;
      if (q.cents != null) _suggestedPrice = q.cents;
      _quick.clear();
    });
  }

  List<String> _fields(List<NrForm> forms) {
    final f = forms.where((x) => x.id == _form).firstOrNull ?? forms.first;
    return f.fields;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final forms = [...nrBuiltInForms(context), ...s.customForms];
    final form = forms.where((x) => x.id == _form).firstOrNull ?? forms[1];
    final shown = {..._fields(forms), if (_more) ...[for (final f in nrLogFields) f.$1]};
    bool has(String k) => shown.contains(k);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final restaurants = ref.watch(nrRestaurantByKeyProvider);
    final t = Theme.of(context);
    final customFields = [
      for (final c in s.customFields)
        if (form.custom.contains(c.id) || _custom.containsKey(c.id) || _more) c,
    ];
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'Log food', 'Registrar comida') : nrL(context, 'Edit meal', 'Editar comida'),
      canSave: _title.text.trim().isNotEmpty && !_saving,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        if (e == null) ...[
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (k, icon, en, es) in const [
                  ('manual', Icons.edit_outlined, 'Manual', 'Manual'),
                  ('library', Icons.menu_book_outlined, 'Library', 'Biblioteca'),
                  ('recent', Icons.history, 'Recent', 'Recientes'),
                  ('favorites', Icons.star_outline, 'Favourites', 'Favoritos'),
                  ('quick', Icons.short_text, 'Quick text', 'Texto rápido'),
                  ('barcode', Icons.qr_code_scanner, 'Barcode', 'Código'),
                  ('photo', Icons.photo_camera_outlined, 'Photo', 'Foto'),
                  ('restaurant', Icons.storefront_outlined, 'Restaurant', 'Restaurante'),
                  ('recipe', Icons.receipt_long_outlined, 'Recipe', 'Receta'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      avatar: Icon(icon, size: 16),
                      label: nrL(context, en, es),
                      selected: _method == k,
                      onTap: () => _startMethod(k),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_method == 'quick') ...[
          PrismTextField(
            controller: _quick,
            autofocus: true,
            labelText: nrL(context, 'Type what you had', 'Escribe lo que comiste'),
            hintText: nrL(context, 'e.g. lunch: rice and beans 1pm \$8.50', 'p. ej. almuerzo: arroz con frijoles 1pm \$8.50'),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _applyQuick(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _applyQuick, child: Text(nrL(context, 'Fill in', 'Completar'))),
          ),
        ],
        PrismTextField(
          controller: _title,
          labelText: nrL(context, 'What did you have?', '¿Qué comiste?'),
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        if (_tpl != null || _barcode != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 6,
              children: [
                if (_tpl != null)
                  InputChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(nrL(context, 'From the library', 'De la biblioteca')),
                    onDeleted: () => setState(() => _tpl = null),
                  ),
                if (_barcode != null)
                  InputChip(
                    avatar: const Icon(Icons.qr_code, size: 16),
                    label: Text(_barcode!),
                    onDeleted: () => setState(() => _barcode = null),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in forms)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    variant: PrismChipVariant.inline,
                    label: f.name,
                    selected: f.id == form.id,
                    onTap: () => setState(() => _form = f.id),
                  ),
                ),
            ],
          ),
        ),
        if (has('cat')) ...[
          TrackerLabel(nrL(context, 'Meal', 'Comida')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in cats)
                PrismChip(
                  avatar: Icon(c.icon, size: 15),
                  label: c.name,
                  selected: _cat == c.id,
                  onTap: () => setState(() => _cat = c.id),
                ),
            ],
          ),
        ],
        if (has('time')) ...[
          const SizedBox(height: 8),
          PrismButton(
            label: '${nrDate(context, _at)} · ${nrTime(context, _at)}',
            icon: Icons.schedule,
            onPressed: _pickTime,
          ),
        ],
        if (has('who')) ...[
          const SizedBox(height: 8),
          NrWhoPicker(
            member: _member,
            shared: _shared,
            onMember: (m) => setState(() => _member = m),
            onShared: (v) => setState(() => _shared = v),
          ),
        ],
        if (has('serving'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              controller: _serving,
              labelText: nrL(context, 'Serving', 'Ración'),
              hintText: nrL(context, 'e.g. 1 bowl, 2 slices', 'p. ej. 1 tazón, 2 rebanadas'),
            ),
          ),
        if (has('ingredients'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              controller: _ingredients,
              labelText: nrL(context, 'Ingredients (comma separated)', 'Ingredientes (separados por comas)'),
              minLines: 1,
              maxLines: 3,
            ),
          ),
        if (has('prep')) ...[
          TrackerLabel(nrL(context, 'Preparation', 'Preparación')),
          NrChoice(options: nrPrep, value: _prep, onChanged: (v) => setState(() => _prep = v)),
        ],
        if (has('temp')) ...[
          TrackerLabel(nrL(context, 'Temperature', 'Temperatura')),
          NrChoice(options: nrTemps, value: _temp, onChanged: (v) => setState(() => _temp = v)),
        ],
        if (has('texture')) ...[
          TrackerLabel(nrL(context, 'Texture', 'Textura')),
          NrChoice(options: nrTextures, value: _texture, onChanged: (v) => setState(() => _texture = v)),
        ],
        if (has('taste')) ...[
          TrackerLabel(nrL(context, 'Taste', 'Sabor')),
          NrTagPicker(options: nrTastes, selected: _taste, onChanged: (v) => setState(() => _taste = v)),
        ],
        if (has('appetite')) ...[
          TrackerLabel(nrL(context, 'Appetite before', 'Apetito antes')),
          NrChoice(options: nrAppetite, value: _appetite, onChanged: (v) => setState(() => _appetite = v)),
        ],
        if (has('enjoy')) ...[
          TrackerLabel(nrL(context, 'How much did you enjoy it?', '¿Cuánto lo disfrutaste?')),
          NrDots(value: _enjoy, onChanged: (v) => setState(() => _enjoy = v)),
        ],
        if (has('comfort')) ...[
          TrackerLabel(nrL(context, 'Digestive comfort afterwards', 'Comodidad digestiva después')),
          NrDots(value: _comfort, onChanged: (v) => setState(() => _comfort = v)),
        ],
        if (has('mood')) ...[
          TrackerLabel(nrL(context, 'Mood before · after', 'Ánimo antes · después')),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              NrDots(value: _moodBefore, onChanged: (v) => setState(() => _moodBefore = v)),
              NrDots(value: _moodAfter, onChanged: (v) => setState(() => _moodAfter = v)),
            ],
          ),
        ],
        if (has('diet')) ...[
          TrackerLabel(nrL(context, 'Dietary tags', 'Etiquetas dietéticas')),
          NrTagPicker(options: nrDietTags, selected: _diet, onChanged: (v) => setState(() => _diet = v)),
        ],
        if (has('allergens')) ...[
          TrackerLabel(nrL(context, 'Contains (allergens)', 'Contiene (alérgenos)')),
          NrTagPicker(options: nrAllergens, selected: _allergens, onChanged: (v) => setState(() => _allergens = v)),
          if (s.bodyAllergies.any(_allergens.contains))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                nrL(
                  context,
                  'Heads up: this lists an allergen saved for the body (${s.bodyAllergies.where(_allergens.contains).map((a) => nrAllergenName(context, a)).join(', ')}).',
                  'Atención: incluye un alérgeno guardado para el cuerpo (${s.bodyAllergies.where(_allergens.contains).map((a) => nrAllergenName(context, a)).join(', ')}).',
                ),
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error),
              ),
            ),
        ],
        if (has('sensitivities'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              controller: _sens,
              labelText: nrL(context, 'Sensitivities noticed (comma separated)', 'Sensibilidades (separadas por comas)'),
            ),
          ),
        if (has('location'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              controller: _location,
              labelText: nrL(context, 'Where', 'Dónde'),
              prefixIcon: const Icon(Icons.place_outlined),
            ),
          ),
        if (has('restaurant')) ...[
          const SizedBox(height: 8),
          PrismButton(
            icon: Icons.storefront_outlined,
            label: _rest == null
                ? nrL(context, 'Choose a restaurant', 'Elegir restaurante')
                : (restaurants[_rest]?.name ?? _rest!),
            onPressed: () async {
              final r = await nrPickRestaurant(context);
              if (r != null) setState(() => _rest = r.key);
            },
          ),
        ],
        if (has('photos')) ...[
          TrackerLabel(nrL(context, 'Photos', 'Fotos')),
          MediaAttachRow(
            ids: _media,
            allowVideo: false,
            allowAudio: false,
            owner: _member,
            onChanged: (v) => setState(() => _media = v),
          ),
        ],
        if (has('nutrition') && s.showNutrition) _nutrition(context, s),
        for (final c in customFields) _customField(context, c),
        if (has('notes'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(
              controller: _notes,
              labelText: nrL(context, 'Notes', 'Notas'),
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
        if (has('tags'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PrismTextField(controller: _tags, labelText: nrL(context, 'Tags', 'Etiquetas')),
          ),
        if (has('price')) ...[
          const SizedBox(height: 12),
          NrPurchaseSection(
            initial: e == null ? null : NrPurchase.fromRecord(e!),
            kind: _rest != null || _prep == 'dinein' || _prep == 'takeout' || _prep == 'delivery'
                ? NrPurchaseKind.dining
                : _prep == 'homemade'
                ? NrPurchaseKind.homemade
                : NrPurchaseKind.dining,
            merchant: _rest == null ? null : restaurants[_rest]?.name,
            date: _at,
            memberId: _member,
            suggestedSubtotal: _suggestedPrice,
            startOpen: _suggestedPrice != null,
            onChanged: (d) => _draft = d,
          ),
        ],
        const SizedBox(height: 8),
        if (!_more)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _more = true),
              icon: const Icon(Icons.unfold_more),
              label: Text(nrL(context, 'Show every field', 'Mostrar todos los campos')),
            ),
          ),
        PrismSwitchRow(
          padding: const EdgeInsets.symmetric(vertical: 6),
          title: nrL(context, 'Private', 'Privado'),
          value: _private,
          onChanged: (v) => setState(() => _private = v),
        ),
        if (_tpl == null)
          PrismSwitchRow(
            padding: const EdgeInsets.symmetric(vertical: 6),
            title: nrL(context, 'Also save to the Food Library', 'Guardar también en la Biblioteca'),
            value: _saveTemplate,
            onChanged: (v) => setState(() => _saveTemplate = v),
          ),
      ],
    );
  }

  Widget _nutrition(BuildContext context, NrSettings s) {
    final t = Theme.of(context);
    final keys = [
      for (final n in nrNutrients)
        if ((n.$1 != 'kcal' || s.showEnergy) && (s.metrics.contains(n.$1) || n.$1 == 'kcal' || (_n[n.$1]?.text.isNotEmpty ?? false)))
          n,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(nrL(context, 'Nutrition (optional)', 'Nutrición (opcional)')),
        subtitle: Text(
          _nSource?.startsWith('off') == true
              ? nrL(context, 'From Open Food Facts · check the package', 'De Open Food Facts · revisa el envase')
              : nrL(context, 'Leave blank if unknown', 'Déjalo en blanco si no lo sabes'),
          style: t.textTheme.bodySmall,
        ),
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth >= 480 ? (c.maxWidth - 16) / 3 : (c.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (k, en, es, unit) in keys)
                    SizedBox(
                      width: w,
                      child: PrismTextField(
                        controller: _ctl(k),
                        isDense: true,
                        labelText: '${nrL(context, en, es)} ($unit)',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _customField(BuildContext context, NrCustomField c) {
    final v = _custom[c.id];
    final Widget input = switch (c.type) {
      'scale' => NrDots(value: (v as num?)?.toInt(), onChanged: (x) => setState(() => _custom[c.id] = x)),
      'toggle' => Switch(value: v == true, onChanged: (x) => setState(() => _custom[c.id] = x)),
      'choice' => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in c.options)
            PrismChip(
              label: o,
              selected: v == o,
              onTap: () => setState(() => _custom[c.id] = v == o ? null : o),
            ),
        ],
      ),
      _ => PrismTextField(
        initialValue: v?.toString(),
        isDense: true,
        keyboardType: c.type == 'number' ? const TextInputType.numberWithOptions(decimal: true) : null,
        onChanged: (x) => _custom[c.id] = c.type == 'number' ? num.tryParse(x.replaceAll(',', '.')) : (x.trim().isEmpty ? null : x),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [TrackerLabel(c.label), input],
    );
  }

  Future<void> _pickTime() async {
    final d = await showPrismDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _at,
    );
    if (d == null || !mounted) return;
    final tm = await showPrismTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    setState(() => _at = DateTime(d.year, d.month, d.day, tm?.hour ?? _at.hour, tm?.minute ?? _at.minute));
  }

  Map<String, Object?> _collect() {
    final n = <String, num>{};
    _n.forEach((k, c) {
      final v = num.tryParse(c.text.replaceAll(',', '.'));
      if (v != null) n[k] = v;
    });
    List<String>? nn(List<String> l) => l.isEmpty ? null : l;
    String? ns(String s) => s.trim().isEmpty ? null : s.trim();
    final custom = {
      for (final e in _custom.entries)
        if (e.value != null) e.key: e.value,
    };
    return {
      'cat': _cat,
      'tpl': _tpl,
      'serving': ns(_serving.text),
      'ingredients': nn(parseTagInput(_ingredients.text)),
      'prep': _prep,
      'temp': _temp,
      'texture': _texture,
      'taste': nn(_taste.toList()),
      'enjoy': _enjoy,
      'appetite': _appetite,
      'diet': nn(_diet.toList()),
      'allergens': nn(_allergens.toList()),
      'sens': nn(parseTagInput(_sens.text)),
      'comfort': _comfort,
      'moodBefore': _moodBefore,
      'moodAfter': _moodAfter,
      'location': ns(_location.text),
      'rest': _rest,
      'recipe': _recipe,
      'barcode': _barcode,
      'cuisine': _cuisine,
      'media': _media,
      'n': n.isEmpty ? null : n,
      'nSource': n.isEmpty ? null : _nSource,
      'members': nn([for (final m in _shared) if (m != _member) m]),
      'custom': custom.isEmpty ? null : custom,
      'form': _form,
    };
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      var draft = _draft;
      final s = ref.read(nrSettingsProvider);
      // "Ask" mode: a new priced purchase is confirmed before it reaches
      // Finances.
      if (e == null && draft.record && draft.linkTxnId == null && s.finMode == NrFinMode.ask) {
        final p = draft.purchase!;
        final ok = await nrAsk(
          context,
          title: nrL(context, 'Add to Finances?', '¿Añadir a Finanzas?'),
          message: nrL(
            context,
            'Record ${nrMoney(ref, p.paid ?? 0)} as an expense${p.account == null ? '' : ' from this account'}.',
            'Registrar ${nrMoney(ref, p.paid ?? 0)} como gasto${p.account == null ? '' : ' de esta cuenta'}.',
          ),
          yes: nrL(context, 'Add expense', 'Añadir gasto'),
          no: nrL(context, 'Not now', 'Ahora no'),
        );
        if (ok == null) return;
        if (!ok) draft = NrPurchaseDraft(purchase: p);
      }
      final fields = _collect();
      final title = _title.text.trim();
      final tags = parseTagInput(_tags.text);
      if (e == null) {
        await nrCreateWithPurchase(
          ref,
          kind: NrKind.meal,
          title: title,
          body: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          memberId: _member,
          at: _at,
          tags: tags,
          isPrivate: _private,
          fields: fields,
          draft: draft,
        );
      } else {
        final edited = e!
            .copyWith(
              title: title,
              body: _notes.text.trim(),
              memberId: _member,
              occurredAt: _at,
              tags: tags,
              isPrivate: _private,
            )
            .withFields(fields);
        var remove = false;
        final before = NrPurchase.fromRecord(e!);
        if (before?.status == NrLinkStatus.linked && !draft.record && mounted) {
          remove =
              await nrAsk(
                context,
                title: nrL(context, 'Remove the linked expense?', '¿Quitar el gasto vinculado?'),
                message: nrL(
                  context,
                  'This no longer needs an expense. Remove it from Finances, or keep it as a separate record?',
                  'Ya no necesita un gasto. ¿Quitarlo de Finanzas o conservarlo como registro aparte?',
                ),
                yes: nrL(context, 'Remove', 'Quitar'),
                no: nrL(context, 'Keep', 'Conservar'),
                destructive: true,
              ) ??
              false;
        }
        await nrSaveWithPurchase(ref, edited, draft: draft, removeExpenseIfUnrecorded: remove);
      }
      await _bumpTemplate(fields, title);
      if (e == null && _recipe != null && s.pantryDeduct) await _deductPantry();
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      if (mounted) PrismToast.error(context, message: '$err');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Uses one of each matching pantry item (only when turned on in settings).
  Future<void> _deductPantry() async {
    final r = ref.read(nrRecipesProvider).where((x) => x.id == _recipe).firstOrNull;
    if (r == null) return;
    final pantry = ref.read(nrPantryProvider);
    final n = ref.read(trackerNotifierProvider.notifier);
    final used = <String>{};
    for (final i in nrRecipeIngredients(r)) {
      final p = pantry.where((x) => !used.contains(x.id) && nrPantryMatches(x, i.name) && (x.number('qty') ?? 1) > 0).firstOrNull;
      if (p == null) continue;
      used.add(p.id);
      final same = i.qty != null && i.unit != null && i.unit == p.str('unit');
      final q = (p.number('qty') ?? 1) - (same ? i.qty! : 1);
      await n.save(p.withFields({'qty': q < 0 ? 0 : q}));
    }
  }

  /// Counts template use, and saves a new template when asked.
  Future<void> _bumpTemplate(Map<String, Object?> f, String title) async {
    final notifier = ref.read(trackerNotifierProvider.notifier);
    if (_tpl != null && e == null) {
      final t = ref.read(nrTemplateByKeyProvider)[_tpl];
      if (t?.record != null) {
        await notifier.save(t!.record!.withFields({'uses': t.uses + 1}));
      } else if (t?.seed != null) {
        await notifier.create(kind: NrKind.food, fields: {'builtin': t!.key, 'uses': 1});
      }
    }
    if (_saveTemplate && _tpl == null) {
      await notifier.create(
        kind: NrKind.food,
        title: title,
        body: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        fields: {
          'meal': _cat,
          'group': _rest != null ? 'restaurant' : (_prep == 'homemade' ? 'homemade' : 'convenience'),
          'serving': f['serving'],
          'ingredients': f['ingredients'],
          'diet': f['diet'],
          'allergens': f['allergens'],
          'cuisine': _cuisine,
          'n': f['n'],
          'nSource': f['nSource'],
          'media': _media.take(1).toList(),
          'barcode': _barcode,
          'favorite': true,
          'uses': 1,
        },
      );
    }
  }
}

// ── Detail ───────────────────────────────────────────────────────────────────

Future<void> showNrMealDetail(BuildContext context, String id) => PrismSheet.show(
  context: context,
  builder: (ctx) => _MealDetail(id: id),
);

class _MealDetail extends ConsumerWidget {
  const _MealDetail({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(nrMealsProvider).where((m) => m.id == id).firstOrNull;
    if (r == null) return NrEmpty(nrL(context, 'This meal was removed.', 'Esta comida se eliminó.'));
    final t = Theme.of(context);
    final s = ref.watch(nrSettingsProvider);
    final members = ref.watch(nrMembersByIdProvider);
    final restaurants = ref.watch(nrRestaurantByKeyProvider);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    final p = NrPurchase.fromRecord(r);
    final items = nrOrderItems(r);
    final n = nrNutrition(r);
    final who = nrMembersOf(r).map((m) => nrMemberName(members, m)).where((x) => x.isNotEmpty).join(', ');
    String? label(List<(String, String, String)> l, String? k) {
      final x = l.where((e) => e.$1 == k).firstOrNull;
      return x == null ? null : nrL(context, x.$2, x.$3);
    }

    final facts = <(String, String)>[
      (nrL(context, 'Meal', 'Comida'), cats.where((c) => c.id == r.str('cat')).firstOrNull?.name ?? '—'),
      (nrL(context, 'When', 'Cuándo'), '${nrDate(context, nrWhen(r))} · ${nrTime(context, nrWhen(r))}'),
      if (who.isNotEmpty) (nrL(context, 'Who', 'Quién'), who),
      if (r.str('rest') != null) (nrL(context, 'Restaurant', 'Restaurante'), restaurants[r.str('rest')]?.name ?? '—'),
      if (r.str('serving') != null) (nrL(context, 'Serving', 'Ración'), r.str('serving')!),
      if (label(nrPrep, r.str('prep')) != null) (nrL(context, 'Preparation', 'Preparación'), label(nrPrep, r.str('prep'))!),
      if (label(nrTemps, r.str('temp')) != null) (nrL(context, 'Temperature', 'Temperatura'), label(nrTemps, r.str('temp'))!),
      if (label(nrTextures, r.str('texture')) != null) (nrL(context, 'Texture', 'Textura'), label(nrTextures, r.str('texture'))!),
      if (r.strings('taste').isNotEmpty)
        (nrL(context, 'Taste', 'Sabor'), r.strings('taste').map((x) => label(nrTastes, x) ?? x).join(', ')),
      if (label(nrAppetite, r.str('appetite')) != null) (nrL(context, 'Appetite', 'Apetito'), label(nrAppetite, r.str('appetite'))!),
      if (r.integer('enjoy') != null) (nrL(context, 'Enjoyment', 'Disfrute'), '${r.integer('enjoy')} / 5'),
      if (r.integer('comfort') != null) (nrL(context, 'Comfort', 'Comodidad'), '${r.integer('comfort')} / 5'),
      if (r.integer('moodBefore') != null || r.integer('moodAfter') != null)
        (nrL(context, 'Mood', 'Ánimo'), '${r.integer('moodBefore') ?? '–'} → ${r.integer('moodAfter') ?? '–'}'),
      if (r.str('location') != null) (nrL(context, 'Where', 'Dónde'), r.str('location')!),
      if (r.strings('ingredients').isNotEmpty) (nrL(context, 'Ingredients', 'Ingredientes'), r.strings('ingredients').join(', ')),
      if (r.strings('diet').isNotEmpty) (nrL(context, 'Dietary', 'Dieta'), r.strings('diet').map((d) => nrDietName(context, d)).join(', ')),
      if (r.strings('allergens').isNotEmpty)
        (nrL(context, 'Allergens', 'Alérgenos'), r.strings('allergens').map((d) => nrAllergenName(context, d)).join(', ')),
      if (r.strings('sens').isNotEmpty) (nrL(context, 'Sensitivities', 'Sensibilidades'), r.strings('sens').join(', ')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (r.strings('media').isNotEmpty)
          SizedBox(
            height: 160,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final m in r.strings('media'))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(14)),
                      child: PrismMediaView(id: m, width: 200, height: 160),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Text(r.title, style: t.textTheme.titleLarge),
        if ((r.body ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.body!)),
        const SizedBox(height: 8),
        for (final (k, v) in facts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: Text(k, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ),
                Expanded(child: Text(v)),
              ],
            ),
          ),
        if (items.isNotEmpty) ...[
          NrHeading(nrL(context, 'Order', 'Pedido')),
          for (final i in items)
            Row(
              children: [
                Expanded(child: Text(i.describe())),
                if (i.memberId != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(nrMemberName(members, i.memberId), style: t.textTheme.bodySmall),
                  ),
                if (i.lineTotal != null && !s.hidePrices) Text(nrMoney(ref, i.lineTotal!)),
              ],
            ),
        ],
        if (n.isNotEmpty && s.showNutrition) ...[
          NrHeading(nrL(context, 'Nutrition (recorded values)', 'Nutrición (valores registrados)')),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (k, en, es, unit) in nrNutrients)
                if (n[k] != null && (k != 'kcal' || s.showEnergy)) Text('${nrL(context, en, es)}: ${n[k]} $unit'),
            ],
          ),
        ],
        if (p != null && !s.hidePrices) _PurchaseSummary(record: r, p: p),
        RelatedRecordsSection(self: RecordRef(RecordRef.rec, r.id)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.edit_outlined,
              label: nrL(context, 'Edit', 'Editar'),
              onPressed: () {
                Navigator.of(context).pop();
                showNrLogSheet(context, editing: r);
              },
            ),
            PrismButton(
              icon: Icons.replay,
              label: nrL(context, 'Log again', 'Registrar de nuevo'),
              onPressed: () {
                Navigator.of(context).pop();
                showNrLogSheet(context, copyFrom: r);
              },
            ),
            PrismButton(
              icon: Icons.bookmark_add_outlined,
              label: nrL(context, 'Save to library', 'Guardar en biblioteca'),
              onPressed: () async {
                await nrSaveMealAsTemplate(ref, r);
                if (context.mounted) {
                  PrismToast.show(context, message: nrL(context, 'Saved to the Food Library', 'Guardado en la Biblioteca'));
                }
              },
            ),
            PrismButton(
              icon: Icons.delete_outline,
              tone: PrismButtonTone.destructive,
              label: nrL(context, 'Delete', 'Eliminar'),
              onPressed: () async {
                final done = await nrDeleteWithPurchase(context, ref, r);
                if (done && context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ],
    );
  }
}

Future<TrackerRecord> nrSaveMealAsTemplate(WidgetRef ref, TrackerRecord r) =>
    ref.read(trackerNotifierProvider.notifier).create(
      kind: NrKind.food,
      title: r.title,
      body: r.body,
      fields: {
        'meal': r.str('cat'),
        'group': r.str('rest') != null ? 'restaurant' : 'homemade',
        'serving': r.str('serving'),
        'ingredients': r.strings('ingredients'),
        'diet': r.strings('diet'),
        'allergens': r.strings('allergens'),
        'cuisine': r.str('cuisine'),
        'n': r.fields['n'],
        'nSource': r.str('nSource'),
        'media': r.strings('media').take(1).toList(),
        'favorite': true,
      },
    );

class _PurchaseSummary extends ConsumerWidget {
  const _PurchaseSummary({required this.record, required this.p});
  final TrackerRecord record;
  final NrPurchase p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    String money(int c) => nrMoney(ref, c);
    final payer = switch (p.payer) {
      NrPayer.shared => nrL(context, 'Shared bill', 'Cuenta compartida'),
      NrPayer.other => nrL(context, 'Someone else paid', 'Pagó otra persona'),
      NrPayer.gift => nrL(context, 'Gift', 'Regalo'),
      NrPayer.recorded => nrL(context, 'Recorded in Finances separately', 'Registrado aparte en Finanzas'),
      NrPayer.none => nrL(context, 'Not recorded', 'Sin registrar'),
      _ => nrL(context, 'Paid by me', 'Pagado por mí'),
    };
    final status = switch (p.status) {
      NrLinkStatus.linked => nrL(context, 'Linked expense in Finances', 'Gasto vinculado en Finanzas'),
      NrLinkStatus.pending => nrL(context, 'Finishing the Finances record…', 'Terminando el registro en Finanzas…'),
      NrLinkStatus.missing => nrL(
        context,
        'The expense was deleted in Finances. The meal is kept.',
        'El gasto se eliminó en Finanzas. La comida se conserva.',
      ),
      _ => null,
    };
    final refunded = p.refunds.fold(0, (a, x) => a + x.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NrHeading(nrL(context, 'Payment', 'Pago')),
        if (p.paid != null)
          Text('${money(p.paid!)} · $payer', style: t.textTheme.titleSmall)
        else
          Text(payer),
        if (p.total != null && p.total != p.paid)
          Text(nrL(context, 'Bill total ${money(p.total!)}', 'Total de la cuenta ${money(p.total!)}'), style: t.textTheme.bodySmall),
        if (status != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(
                  p.status == NrLinkStatus.missing ? Icons.link_off : Icons.link,
                  size: 16,
                  color: p.status == NrLinkStatus.missing ? t.colorScheme.error : t.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(status, style: t.textTheme.bodySmall)),
              ],
            ),
          ),
        if (refunded > 0)
          Text(nrL(context, 'Refunded ${money(refunded)}', 'Reembolsado ${money(refunded)}'), style: t.textTheme.bodySmall),
        if (p.status == NrLinkStatus.linked)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.undo, size: 18),
              label: Text(nrL(context, 'Record a refund or repayment', 'Registrar reembolso o devolución')),
              onPressed: () => _refund(context, ref),
            ),
          ),
      ],
    );
  }

  Future<void> _refund(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController();
    var type = 'refund';
    final ok = await PrismDialog.show<bool>(
      context: context,
      title: nrL(context, 'Money back', 'Dinero devuelto'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrismSegmentedControl<String>(
              segments: [
                PrismSegment(value: 'refund', label: nrL(ctx, 'Refund', 'Reembolso')),
                PrismSegment(value: 'reimbursement', label: nrL(ctx, 'Someone paid me back', 'Me devolvieron')),
              ],
              selected: type,
              onChanged: (v) => set(() => type = v),
            ),
            const SizedBox(height: 10),
            PrismTextField(
              controller: c,
              autofocus: true,
              labelText: nrL(ctx, 'Amount', 'Importe'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
      ),
      actions: [
        Builder(
          builder: (c) => PrismButton(label: nrL(c, 'Cancel', 'Cancelar'), onPressed: () => Navigator.of(c).pop(false)),
        ),
        Builder(
          builder: (c) => PrismButton(
            label: nrL(c, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(c).pop(true),
          ),
        ),
      ],
    );
    final cents = nrParseMoney(c.text);
    c.dispose();
    if (ok != true || cents == null || cents <= 0) return;
    await ref.read(nrLedgerProvider).addRefund(record, amount: cents, date: DateTime.now(), type: type);
  }
}
