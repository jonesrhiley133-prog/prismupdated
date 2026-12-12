// Recipes: create, import from links that publish schema.org recipe data,
// ingredients with optional prices, steps with timers, photos, collections,
// substitutions, headmate favourites, pantry matching, shopping and cost.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:prism_plurality/core/services/build_info.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_library.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_shopping.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

// ── Import ───────────────────────────────────────────────────────────────────

/// A recipe read from a web page.
class NrImportedRecipe {
  const NrImportedRecipe({
    required this.name,
    this.description,
    this.ingredients = const [],
    this.steps = const [],
    this.prepMin,
    this.cookMin,
    this.servings,
    this.cuisine,
  });
  final String name;
  final String? description;
  final List<NrIngredient> ingredients;
  final List<String> steps;
  final int? prepMin;
  final int? cookMin;
  final String? servings;
  final String? cuisine;
}

/// ISO-8601 duration ("PT1H20M") to minutes.
int? nrIsoMinutes(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?').firstMatch(v);
  if (m == null) return null;
  final d = int.tryParse(m.group(1) ?? '') ?? 0;
  final h = int.tryParse(m.group(2) ?? '') ?? 0;
  final mi = int.tryParse(m.group(3) ?? '') ?? 0;
  final total = d * 1440 + h * 60 + mi;
  return total == 0 ? null : total;
}

const _units = [
  'cups',
  'cup',
  'tbsp',
  'tablespoons',
  'tablespoon',
  'tsp',
  'teaspoons',
  'teaspoon',
  'g',
  'grams',
  'kg',
  'ml',
  'l',
  'oz',
  'ounces',
  'lb',
  'lbs',
  'pounds',
  'cloves',
  'clove',
  'cans',
  'can',
  'pinch',
  'slices',
  'slice',
];

/// Splits "2 1/2 cups flour" into quantity, unit and name.
NrIngredient nrParseIngredient(String raw) {
  var s = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  const fr = {'½': '1/2', '¼': '1/4', '¾': '3/4', '⅓': '1/3', '⅔': '2/3', '⅛': '1/8'};
  fr.forEach((k, v) => s = s.replaceAll(k, ' $v'));
  s = s.trim();
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)?\s*(\d+/\d+)?\s*(.*)$').firstMatch(s);
  double? q;
  var rest = s;
  if (m != null && (m.group(1) != null || m.group(2) != null)) {
    q = double.tryParse((m.group(1) ?? '0').replaceAll(',', '.')) ?? 0;
    if (m.group(2) != null) {
      final p = m.group(2)!.split('/');
      q += int.parse(p[0]) / int.parse(p[1]);
    }
    rest = m.group(3)!.trim();
  }
  String? unit;
  final first = rest.split(' ').first.toLowerCase().replaceAll('.', '');
  if (q != null && _units.contains(first)) {
    unit = first;
    rest = rest.contains(' ') ? rest.substring(rest.indexOf(' ')).trim() : '';
  }
  return NrIngredient(name: rest.isEmpty ? s : rest, qty: q == 0 ? null : q, unit: unit);
}

/// Reads schema.org Recipe JSON-LD from [html]; null when there is none.
NrImportedRecipe? nrParseRecipeHtml(String html) {
  final scripts = RegExp(
    r'<script[^>]*type=["'
    "'"
    r']application/ld\+json["'
    "'"
    r'][^>]*>([\s\S]*?)</script>',
    caseSensitive: false,
  ).allMatches(html);
  for (final s in scripts) {
    Object? j;
    try {
      j = jsonDecode(s.group(1)!.trim());
    } catch (_) {
      continue;
    }
    final r = _findRecipe(j);
    if (r != null) return _toRecipe(r);
  }
  return null;
}

Map? _findRecipe(Object? j) {
  if (j is List) {
    for (final x in j) {
      final r = _findRecipe(x);
      if (r != null) return r;
    }
  } else if (j is Map) {
    final t = j['@type'];
    if (t == 'Recipe' || (t is List && t.contains('Recipe'))) return j;
    if (j['@graph'] != null) return _findRecipe(j['@graph']);
  }
  return null;
}

String _clean(String s) =>
    s.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&amp;', '&').replaceAll('&#39;', "'").replaceAll('&quot;', '"').replaceAll('&nbsp;', ' ').trim();

NrImportedRecipe? _toRecipe(Map r) {
  final name = r['name'];
  if (name is! String || name.trim().isEmpty) return null;
  final steps = <String>[];
  void addSteps(Object? x) {
    if (x is String) {
      for (final line in x.split(RegExp(r'\n+'))) {
        if (line.trim().isNotEmpty) steps.add(_clean(line));
      }
    } else if (x is List) {
      for (final y in x) {
        addSteps(y);
      }
    } else if (x is Map) {
      if (x['itemListElement'] != null) {
        addSteps(x['itemListElement']);
      } else if (x['text'] is String) {
        steps.add(_clean(x['text'] as String));
      }
    }
  }

  addSteps(r['recipeInstructions']);
  final y = r['recipeYield'];
  final cuisine = r['recipeCuisine'];
  return NrImportedRecipe(
    name: _clean(name),
    description: r['description'] is String ? _clean(r['description'] as String) : null,
    ingredients: [
      for (final i in (r['recipeIngredient'] as List? ?? const []))
        if (i is String && i.trim().isNotEmpty) nrParseIngredient(_clean(i)),
    ],
    steps: steps,
    prepMin: nrIsoMinutes(r['prepTime']),
    cookMin: nrIsoMinutes(r['cookTime']),
    servings: y is List ? '${y.first}' : (y == null ? null : '$y'),
    cuisine: cuisine is String ? cuisine : (cuisine is List && cuisine.isNotEmpty ? '${cuisine.first}' : null),
  );
}

Future<NrImportedRecipe?> nrFetchRecipe(String url) async {
  final u = Uri.tryParse(url.trim());
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return null;
  try {
    final r = await http.get(u, headers: {'User-Agent': BuildInfo.userAgent, 'Accept': 'text/html'}).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    return nrParseRecipeHtml(utf8.decode(r.bodyBytes, allowMalformed: true));
  } catch (_) {
    return null;
  }
}

// ── Tab ──────────────────────────────────────────────────────────────────────

class NrRecipesTab extends ConsumerStatefulWidget {
  const NrRecipesTab({super.key});
  @override
  ConsumerState<NrRecipesTab> createState() => _NrRecipesTabState();
}

class _NrRecipesTabState extends ConsumerState<NrRecipesTab> {
  String _q = '';
  bool _ready = false;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(nrRecipesProvider);
    final pantry = ref.watch(nrPantryProvider);
    final cols = [
      for (final c in ref.watch(nrCollectionsProvider))
        if (nrCollectionScope(c) == 'recipe' && c.parentId == null) c,
    ];
    final q = _q.toLowerCase();
    final list =
        all
            .where(
              (r) =>
                  (q.isEmpty || r.title.toLowerCase().contains(q) || nrRecipeIngredients(r).any((i) => i.name.toLowerCase().contains(q))) &&
                  (!_ready || nrMissingIngredients(r, pantry).isEmpty),
            )
            .toList()
          ..sort((a, b) {
            if (a.flag('favorite') != b.flag('favorite')) return a.flag('favorite') ? -1 : 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          hintText: nrL(context, 'Search recipes or ingredients', 'Buscar recetas o ingredientes'),
          prefixIcon: const Icon(Icons.search),
          onChanged: (v) => setState(() => _q = v.trim()),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.add,
              tone: PrismButtonTone.filled,
              density: PrismControlDensity.compact,
              label: nrL(context, 'New recipe', 'Nueva receta'),
              onPressed: () => showNrRecipeEditor(context),
            ),
            PrismButton(
              icon: Icons.link,
              density: PrismControlDensity.compact,
              label: nrL(context, 'Import from link', 'Importar de un enlace'),
              onPressed: () => _import(context),
            ),
            PrismButton(
              icon: Icons.create_new_folder_outlined,
              density: PrismControlDensity.compact,
              label: nrL(context, 'New collection', 'Nueva colección'),
              onPressed: () => showNrCollectionEditor(context, scope: 'recipe'),
            ),
            PrismChip(
              avatar: const Icon(Icons.kitchen_outlined, size: 15),
              label: nrL(context, 'Can make now', 'Puedo hacer ya'),
              selected: _ready,
              onTap: () => setState(() => _ready = !_ready),
            ),
          ],
        ),
        if (cols.isNotEmpty) ...[
          NrHeading(nrL(context, 'Collections', 'Colecciones')),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: cols.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) => NrCollectionCard(collection: cols[i]),
            ),
          ),
        ],
        const SizedBox(height: 8),
        SectionSwitcher(
          id: _ready,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (list.isEmpty)
                NrEmpty(
                  all.isEmpty
                      ? nrL(context, 'Save the recipes you make here.', 'Guarda aquí las recetas que preparas.')
                      : nrL(context, 'No recipes match.', 'Ninguna receta coincide.'),
                  icon: Icons.receipt_long_outlined,
                ),
              for (final r in list) _RecipeRow(recipe: r, pantry: pantry),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _import(BuildContext context) async {
    final c = TextEditingController();
    final url = await PrismDialog.show<String>(
      context: context,
      title: nrL(context, 'Import a recipe', 'Importar receta'),
      message: nrL(
        context,
        'Works with pages that publish recipe data (most recipe sites). Nothing else is sent.',
        'Funciona con páginas que publican datos de receta (la mayoría). No se envía nada más.',
      ),
      builder: (ctx) => PrismTextField(controller: c, autofocus: true, hintText: 'https://', keyboardType: TextInputType.url),
      actions: [
        Builder(
          builder: (c2) =>
              PrismButton(label: nrL(c2, 'Import', 'Importar'), tone: PrismButtonTone.filled, onPressed: () => Navigator.of(c2).pop(c.text.trim())),
        ),
      ],
    );
    c.dispose();
    if (url == null || url.isEmpty || !context.mounted) return;
    PrismToast.show(context, message: nrL(context, 'Reading the page…', 'Leyendo la página…'));
    final r = await nrFetchRecipe(url);
    if (!context.mounted) return;
    if (r == null) {
      PrismToast.show(
        context,
        message: nrL(context, "Couldn't find recipe data on that page. You can type it in instead.", 'No se encontraron datos de receta. Puedes escribirla.'),
      );
      return;
    }
    await showNrRecipeEditor(context, imported: r, sourceUrl: url);
  }
}

class _RecipeRow extends ConsumerWidget {
  const _RecipeRow({required this.recipe, required this.pantry});
  final TrackerRecord recipe;
  final List<TrackerRecord> pantry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recipe;
    final missing = nrMissingIngredients(r, pantry).length;
    final total = (r.integer('prepMin') ?? 0) + (r.integer('cookMin') ?? 0);
    final cost = nrRecipeCost(r);
    final s = ref.watch(nrSettingsProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => showNrRecipeDetail(context, r.id),
        child: Row(
          children: [
            NrThumb(media: r.strings('media').firstOrNull, icon: Icons.receipt_long_outlined, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge),
                  Text(
                    [
                      if (total > 0) nrL(context, '$total min', '$total min'),
                      if (r.str('servings') != null) nrL(context, 'serves ${r.str('servings')}', 'para ${r.str('servings')}'),
                      if (nrRecipeIngredients(r).isNotEmpty)
                        missing == 0 ? nrL(context, 'all at home', 'todo en casa') : nrL(context, '$missing to buy', '$missing por comprar'),
                      if (cost.cents > 0 && !s.hidePrices) '≈ ${nrMoney(ref, cost.cents)}',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (r.flag('favorite')) Icon(Icons.star, size: 18, color: Theme.of(context).colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

// ── Detail ───────────────────────────────────────────────────────────────────

Future<void> showNrRecipeDetail(BuildContext context, String id) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _RecipeDetail(id: id, scroll: scroll),
);

class _RecipeDetail extends ConsumerStatefulWidget {
  const _RecipeDetail({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;
  @override
  ConsumerState<_RecipeDetail> createState() => _RecipeDetailState();
}

class _RecipeDetailState extends ConsumerState<_RecipeDetail> {
  double _scale = 1;

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(nrRecipesProvider).where((x) => x.id == widget.id).firstOrNull;
    if (r == null) return NrEmpty(nrL(context, 'Removed.', 'Eliminada.'));
    final pantry = ref.watch(nrPantryProvider);
    final members = ref.watch(nrMembersByIdProvider);
    final s = ref.watch(nrSettingsProvider);
    final ing = nrRecipeIngredients(r);
    final missing = nrMissingIngredients(r, pantry);
    final steps = nrRecipeSteps(r);
    final cost = nrRecipeCost(r);
    final t = Theme.of(context);
    final cols = [
      for (final c in ref.watch(nrCollectionsProvider))
        if (nrCollectionScope(c) == 'recipe') c,
    ];
    final cooked = ref.watch(nrMealsProvider).where((m) => m.str('recipe') == r.id).length;
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: r.title,
            trailing: PrismIconButton(
              icon: Icons.edit_outlined,
              tooltip: nrL(context, 'Edit', 'Editar'),
              onPressed: () => showNrRecipeEditor(context, editing: r),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (r.strings('media').isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
                    child: SizedBox(height: 180, child: PrismMediaView(id: r.strings('media').first)),
                  ),
                if ((r.body ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.body!)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (r.integer('prepMin') != null) Text(nrL(context, 'Prep ${r.integer('prepMin')} min', 'Prep. ${r.integer('prepMin')} min')),
                    if (r.integer('cookMin') != null) Text(nrL(context, 'Cook ${r.integer('cookMin')} min', 'Cocción ${r.integer('cookMin')} min')),
                    if (r.str('servings') != null) Text(nrL(context, 'Serves ${r.str('servings')}', 'Para ${r.str('servings')}')),
                    if (cooked > 0) Text(nrL(context, 'Made $cooked times', 'Hecha $cooked veces')),
                    if (cost.cents > 0 && !s.hidePrices)
                      Text(
                        cost.unpriced > 0
                            ? nrL(
                                context,
                                '≈ ${nrMoney(ref, (cost.cents * _scale).round())} (+${cost.unpriced} unpriced)',
                                '≈ ${nrMoney(ref, (cost.cents * _scale).round())} (+${cost.unpriced} sin precio)',
                              )
                            : '≈ ${nrMoney(ref, (cost.cents * _scale).round())}',
                      ),
                  ],
                ),
                if (r.strings('favs').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      nrL(
                        context,
                        'Favourite of ${r.strings('favs').map((m) => nrMemberName(members, m)).join(', ')}',
                        'Favorita de ${r.strings('favs').map((m) => nrMemberName(members, m)).join(', ')}',
                      ),
                      style: t.textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PrismButton(
                      icon: Icons.add,
                      tone: PrismButtonTone.filled,
                      label: nrL(context, 'Log this recipe', 'Registrar esta receta'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        showNrLogSheet(context, recipe: r);
                      },
                    ),
                    if (missing.isNotEmpty)
                      PrismButton(
                        icon: Icons.add_shopping_cart,
                        label: nrL(context, 'Add ${missing.length} missing to shopping', 'Añadir ${missing.length} a compras'),
                        onPressed: () async {
                          final n = await nrAddToShopping(ref, [for (final i in missing) i.name], recipeId: r.id);
                          if (context.mounted) PrismToast.show(context, message: nrL(context, 'Added $n', 'Añadidos $n'));
                        },
                      ),
                    PrismButton(
                      icon: r.flag('favorite') ? Icons.star : Icons.star_outline,
                      label: nrL(context, 'Favourite', 'Favorita'),
                      onPressed: () => ref.read(trackerNotifierProvider.notifier).save(r.withFields({'favorite': !r.flag('favorite')})),
                    ),
                  ],
                ),
                NrHeading(nrL(context, 'Ingredients', 'Ingredientes')),
                PrismSegmentedControl<double>(
                  segments: const [
                    PrismSegment(value: 0.5, label: '½×'),
                    PrismSegment(value: 1, label: '1×'),
                    PrismSegment(value: 2, label: '2×'),
                    PrismSegment(value: 3, label: '3×'),
                  ],
                  selected: _scale,
                  onChanged: (v) => setState(() => _scale = v),
                ),
                const SizedBox(height: 6),
                for (final i in ing)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(
                          missing.contains(i) ? Icons.radio_button_unchecked : Icons.check_circle,
                          size: 18,
                          color: missing.contains(i) ? t.colorScheme.onSurfaceVariant : t.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            NrIngredient(
                                  name: i.name,
                                  qty: i.qty == null ? null : double.parse((i.qty! * _scale).toStringAsFixed(2)),
                                  unit: i.unit,
                                ).describe() +
                                (i.optional ? nrL(context, ' (optional)', ' (opcional)') : '') +
                                (i.note == null ? '' : ' — ${i.note}'),
                          ),
                        ),
                      ],
                    ),
                  ),
                if ((r.str('subs') ?? '').isNotEmpty) ...[NrHeading(nrL(context, 'Substitutions', 'Sustituciones')), Text(r.str('subs')!)],
                NrHeading(nrL(context, 'Steps', 'Pasos')),
                for (final (k, st) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(radius: 12, child: Text('${k + 1}', style: t.textTheme.labelSmall)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(st.text),
                              if (st.timer != null) NrStepTimer(seconds: st.timer!),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if ((r.str('notes') ?? '').isNotEmpty) ...[NrHeading(nrL(context, 'Notes', 'Notas')), Text(r.str('notes')!)],
                if (r.str('source') != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SelectableText(nrL(context, 'Source: ${r.str('source')}', 'Fuente: ${r.str('source')}'), style: t.textTheme.bodySmall),
                  ),
                if (cols.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Collections', 'Colecciones')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in cols)
                        PrismChip(
                          label: c.title,
                          selected: c.strings('items').contains(r.id),
                          onTap: () {
                            final items = c.strings('items');
                            ref
                                .read(trackerNotifierProvider.notifier)
                                .save(
                                  c.withFields({
                                    'items': items.contains(r.id) ? ([...items]..remove(r.id)) : [...items, r.id],
                                  }),
                                );
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                PrismButton(
                  icon: Icons.delete_outline,
                  tone: PrismButtonTone.destructive,
                  label: nrL(context, 'Delete recipe', 'Eliminar receta'),
                  onPressed: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: nrL(context, 'Delete recipe?', '¿Eliminar receta?'),
                      message: nrL(context, 'Meals already logged stay.', 'Las comidas registradas se conservan.'),
                      confirmLabel: nrL(context, 'Delete', 'Eliminar'),
                      destructive: true,
                    );
                    if (!ok) return;
                    await ref.read(trackerNotifierProvider.notifier).delete(r.id);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A countdown for one recipe step.
class NrStepTimer extends StatefulWidget {
  const NrStepTimer({super.key, required this.seconds});
  final int seconds;
  @override
  State<NrStepTimer> createState() => _NrStepTimerState();
}

class _NrStepTimerState extends State<NrStepTimer> {
  Timer? _t;
  late int _left = widget.seconds;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_t != null) {
      _t!.cancel();
      setState(() => _t = null);
      return;
    }
    if (_left <= 0) _left = widget.seconds;
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) {
        _t?.cancel();
        _t = null;
        PrismToast.show(context, message: nrL(context, 'Timer done', 'Temporizador terminado'), icon: Icons.alarm);
      }
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final m = (_left.clamp(0, 1 << 30) ~/ 60).toString().padLeft(2, '0');
    final s = (_left.clamp(0, 1 << 30) % 60).toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          PrismButton(icon: _t == null ? Icons.timer_outlined : Icons.pause, density: PrismControlDensity.compact, label: '$m:$s', onPressed: _toggle),
          if (_left != widget.seconds && _t == null)
            PrismButton(
              label: nrL(context, 'Reset', 'Reiniciar'),
              onPressed: () => setState(() => _left = widget.seconds),
              density: PrismControlDensity.compact,
            ),
        ],
      ),
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

Future<void> showNrRecipeEditor(BuildContext context, {TrackerRecord? editing, NrImportedRecipe? imported, String? sourceUrl}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _RecipeEditor(editing: editing, imported: imported, sourceUrl: sourceUrl, scroll: scroll),
);

class _IngRow {
  _IngRow(NrIngredient? i)
    : name = TextEditingController(text: i?.name),
      qty = TextEditingController(text: i?.qty == null ? '' : '${i!.qty! % 1 == 0 ? i.qty!.toInt() : i.qty}'),
      unit = TextEditingController(text: i?.unit),
      price = TextEditingController(text: nrCentsText(i?.price)),
      optional = i?.optional ?? false;
  final TextEditingController name, qty, unit, price;
  bool optional;
  void dispose() {
    for (final c in [name, qty, unit, price]) {
      c.dispose();
    }
  }

  NrIngredient? get value => name.text.trim().isEmpty
      ? null
      : NrIngredient(
          name: name.text.trim(),
          qty: double.tryParse(qty.text.replaceAll(',', '.')),
          unit: unit.text.trim().isEmpty ? null : unit.text.trim(),
          price: nrParseMoney(price.text),
          optional: optional,
        );
}

class _StepRow {
  _StepRow(NrStep? s)
    : text = TextEditingController(text: s?.text),
      minutes = TextEditingController(text: s?.timer == null ? '' : '${(s!.timer! / 60).round()}');
  final TextEditingController text, minutes;
  void dispose() {
    text.dispose();
    minutes.dispose();
  }
}

class _RecipeEditor extends ConsumerStatefulWidget {
  const _RecipeEditor({this.editing, this.imported, this.sourceUrl, required this.scroll});
  final TrackerRecord? editing;
  final NrImportedRecipe? imported;
  final String? sourceUrl;
  final ScrollController scroll;
  @override
  ConsumerState<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends ConsumerState<_RecipeEditor> {
  late final e = widget.editing;
  late final im = widget.imported;
  late final _title = TextEditingController(text: e?.title ?? im?.name);
  late final _desc = TextEditingController(text: e?.body ?? im?.description);
  late final _servings = TextEditingController(text: e?.str('servings') ?? im?.servings);
  late final _prep = TextEditingController(text: '${e?.integer('prepMin') ?? im?.prepMin ?? ''}');
  late final _cook = TextEditingController(text: '${e?.integer('cookMin') ?? im?.cookMin ?? ''}');
  late final _subs = TextEditingController(text: e?.str('subs'));
  late final _notes = TextEditingController(text: e?.str('notes'));
  late final _source = TextEditingController(text: e?.str('source') ?? widget.sourceUrl);
  late final List<_IngRow> _ing = [for (final i in e == null ? (im?.ingredients ?? const <NrIngredient>[]) : nrRecipeIngredients(e!)) _IngRow(i)];
  late final List<_StepRow> _steps = [
    for (final s in e == null ? [for (final x in im?.steps ?? const <String>[]) NrStep(x)] : nrRecipeSteps(e!)) _StepRow(s),
  ];
  late List<String> _media = [...?e?.strings('media')];
  late Set<String> _diet = {...?e?.strings('diet')};
  late Set<String> _allergens = {...?e?.strings('allergens')};
  late final Set<String> _favs = {...?e?.strings('favs')};
  late String? _cuisine = e?.str('cuisine') ?? _matchCuisine(im?.cuisine);

  static String? _matchCuisine(String? c) {
    if (c == null) return null;
    final l = c.toLowerCase();
    return nrCuisines.where((x) => x.$2.toLowerCase() == l || x.$1 == l).firstOrNull?.$1;
  }

  @override
  void initState() {
    super.initState();
    if (_ing.isEmpty) _ing.add(_IngRow(null));
    if (_steps.isEmpty) _steps.add(_StepRow(null));
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _servings, _prep, _cook, _subs, _notes, _source]) {
      c.dispose();
    }
    for (final r in _ing) {
      r.dispose();
    }
    for (final r in _steps) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(nrMembersByIdProvider).values.where((m) => m.isActive).toList();
    return TrackerEditorScaffold(
      title: e == null ? nrL(context, 'New recipe', 'Nueva receta') : nrL(context, 'Edit recipe', 'Editar receta'),
      canSave: _title.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismTextField(controller: _title, labelText: nrL(context, 'Name', 'Nombre'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        PrismTextField(controller: _desc, labelText: nrL(context, 'Description', 'Descripción'), minLines: 1, maxLines: 3),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(controller: _servings, labelText: nrL(context, 'Serves', 'Raciones')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(controller: _prep, labelText: nrL(context, 'Prep (min)', 'Prep. (min)'), keyboardType: TextInputType.number),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(controller: _cook, labelText: nrL(context, 'Cook (min)', 'Cocción (min)'), keyboardType: TextInputType.number),
            ),
          ],
        ),
        NrHeading(nrL(context, 'Ingredients', 'Ingredientes')),
        for (final (k, row) in _ing.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: PrismTextField(controller: row.qty, isDense: true, hintText: '1', keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 64,
                  child: PrismTextField(controller: row.unit, isDense: true, hintText: nrL(context, 'unit', 'ud.')),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: PrismTextField(controller: row.name, isDense: true, hintText: nrL(context, 'ingredient', 'ingrediente')),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 68,
                  child: PrismTextField(
                    controller: row.price,
                    isDense: true,
                    hintText: nrL(context, 'price', 'precio'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                PrismIconButton(
                  icon: row.optional ? Icons.help : Icons.help_outline,
                  size: 32,
                  tooltip: nrL(context, 'Optional', 'Opcional'),
                  onPressed: () => setState(() => row.optional = !row.optional),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  size: 32,
                  tooltip: nrL(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(() => _ing.removeAt(k).dispose()),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: nrL(context, 'Add ingredient', 'Añadir ingrediente'),
            onPressed: () => setState(() => _ing.add(_IngRow(null))),
            icon: Icons.add,
            density: PrismControlDensity.compact,
          ),
        ),
        NrHeading(nrL(context, 'Steps', 'Pasos')),
        for (final (k, row) in _steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 12, right: 6), child: Text('${k + 1}.')),
                Expanded(child: PrismTextField(controller: row.text, isDense: true, minLines: 1, maxLines: 4)),
                const SizedBox(width: 4),
                SizedBox(
                  width: 72,
                  child: PrismTextField(controller: row.minutes, isDense: true, hintText: nrL(context, 'timer min', 'min'), keyboardType: TextInputType.number),
                ),
                PrismIconButton(
                  icon: Icons.close,
                  size: 32,
                  tooltip: nrL(context, 'Remove', 'Quitar'),
                  onPressed: () => setState(() => _steps.removeAt(k).dispose()),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PrismButton(
            label: nrL(context, 'Add step', 'Añadir paso'),
            onPressed: () => setState(() => _steps.add(_StepRow(null))),
            icon: Icons.add,
            density: PrismControlDensity.compact,
          ),
        ),
        TrackerLabel(nrL(context, 'Photos', 'Fotos')),
        MediaAttachRow(ids: _media, allowVideo: false, allowAudio: false, onChanged: (v) => setState(() => _media = v)),
        TrackerLabel(nrL(context, 'Cuisine', 'Cocina')),
        NrChoice(options: nrCuisines, value: _cuisine, onChanged: (v) => setState(() => _cuisine = v)),
        TrackerLabel(nrL(context, 'Dietary tags', 'Etiquetas dietéticas')),
        NrTagPicker(options: nrDietTags, selected: _diet, onChanged: (v) => setState(() => _diet = v)),
        TrackerLabel(nrL(context, 'Allergens', 'Alérgenos')),
        NrTagPicker(options: nrAllergens, selected: _allergens, onChanged: (v) => setState(() => _allergens = v)),
        const SizedBox(height: 8),
        PrismTextField(controller: _subs, labelText: nrL(context, 'Substitutions', 'Sustituciones'), minLines: 1, maxLines: 3),
        const SizedBox(height: 8),
        PrismTextField(controller: _notes, labelText: nrL(context, 'Notes', 'Notas'), minLines: 1, maxLines: 3),
        const SizedBox(height: 8),
        PrismTextField(controller: _source, labelText: nrL(context, 'Source link', 'Enlace de origen'), keyboardType: TextInputType.url),
        if (members.isNotEmpty) ...[
          TrackerLabel(nrL(context, 'Headmate favourites', 'Favorita de')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in members)
                PrismChip(
                  label: memberLabel(m),
                  selected: _favs.contains(m.id),
                  onTap: () => setState(() => _favs.contains(m.id) ? _favs.remove(m.id) : _favs.add(m.id)),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _save() async {
    final f = <String, Object?>{
      'servings': _servings.text.trim().isEmpty ? null : _servings.text.trim(),
      'prepMin': int.tryParse(_prep.text.trim()),
      'cookMin': int.tryParse(_cook.text.trim()),
      'ingredients': [for (final r in _ing) ?r.value?.toJson()],
      'steps': [
        for (final s in _steps)
          if (s.text.text.trim().isNotEmpty)
            NrStep(s.text.text.trim(), timer: int.tryParse(s.minutes.text.trim()) == null ? null : int.parse(s.minutes.text.trim()) * 60).toJson(),
      ],
      'media': _media,
      'cuisine': _cuisine,
      'diet': _diet.toList(),
      'allergens': _allergens.toList(),
      'favs': _favs.toList(),
      'subs': _subs.text.trim().isEmpty ? null : _subs.text.trim(),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'source': _source.text.trim().isEmpty ? null : _source.text.trim(),
    };
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(kind: NrKind.recipe, title: _title.text.trim(), body: _desc.text.trim(), fields: f);
    } else {
      await n.save(e!.copyWith(title: _title.text.trim(), body: _desc.text.trim()).withFields(f));
    }
    if (mounted) Navigator.of(context).pop();
  }
}

// ── Picker ───────────────────────────────────────────────────────────────────

Future<TrackerRecord?> nrPickRecipe(BuildContext context) => PrismSheet.show<TrackerRecord>(
  context: context,
  title: nrL(context, 'Recipes', 'Recetas'),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final list = [...ref.watch(nrRecipesProvider)]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      if (list.isEmpty) return NrEmpty(nrL(ctx, 'No recipes yet.', 'Aún no hay recetas.'));
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in list)
            PrismListRow(dense: true, leading: const Icon(Icons.receipt_long_outlined), title: Text(r.title), onTap: () => Navigator.of(ctx).pop(r)),
        ],
      );
    },
  ),
);
