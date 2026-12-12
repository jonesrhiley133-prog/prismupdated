// Food Library: starter and personal food templates, nested collections
// with banners, online search (when turned on), import and export, and the
// template picker used by the logger.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_off.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/share_file.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// Reads a picked JSON file (works on web too).
Future<String?> nrPickJsonText() async {
  final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: kIsWeb);
  final f = res?.files.firstOrNull;
  if (f == null) return null;
  if (f.bytes != null) return utf8.decode(f.bytes!);
  if (f.path == null) return null;
  return File(f.path!).readAsString();
}

bool _matches(NrTemplate t, String q) {
  if (q.isEmpty) return true;
  final s = q.toLowerCase();
  return t.name.toLowerCase().contains(s) || t.ingredients.any((i) => i.toLowerCase().contains(s)) || (t.cuisine ?? '').contains(s);
}

List<NrTemplate> _sorted(Iterable<NrTemplate> l) => l.toList()
  ..sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    if (a.uses != b.uses) return b.uses.compareTo(a.uses);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

// ── Tab ──────────────────────────────────────────────────────────────────────

class NrLibraryTab extends ConsumerStatefulWidget {
  const NrLibraryTab({super.key});
  @override
  ConsumerState<NrLibraryTab> createState() => _NrLibraryTabState();
}

class _NrLibraryTabState extends ConsumerState<NrLibraryTab> {
  final _q = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _group;
  String? _cuisine;
  bool _archived = false;
  bool _mine = false;
  int _limit = 40;
  List<NrOffProduct> _online = const [];
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _query = v.trim();
        _limit = 40;
        _online = const [];
      });
    });
  }

  Future<void> _searchOnline() async {
    setState(() => _searching = true);
    final r = await NrOff.search(_query);
    if (mounted) {
      setState(() {
        _online = r;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final all = ref.watch(nrTemplatesProvider);
    final cols = [
      for (final c in ref.watch(nrCollectionsProvider))
        if (nrCollectionScope(c) == 'food' && c.parentId == null) c,
    ];
    final list = _sorted(
      all.where(
        (t) =>
            t.archived == _archived &&
            (!_mine || !t.isStarter || t.record != null) &&
            (_group == null || t.group == _group) &&
            (_cuisine == null || t.cuisine == _cuisine) &&
            _matches(t, _query),
      ),
    );
    final usedCuisines = {for (final t in all) ?t.cuisine}.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          controller: _q,
          hintText: nrL(context, 'Search ${all.length} foods', 'Buscar entre ${all.length} comidas'),
          prefixIcon: const Icon(Icons.search),
          onChanged: _onQuery,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.add,
              label: nrL(context, 'New template', 'Nueva plantilla'),
              density: PrismControlDensity.compact,
              tone: PrismButtonTone.filled,
              onPressed: () => showNrTemplateEditor(context),
            ),
            PrismButton(
              icon: Icons.create_new_folder_outlined,
              label: nrL(context, 'New collection', 'Nueva colección'),
              density: PrismControlDensity.compact,
              onPressed: () => showNrCollectionEditor(context, scope: 'food'),
            ),
            PrismButton(
              icon: Icons.file_download_outlined,
              label: nrL(context, 'Import', 'Importar'),
              density: PrismControlDensity.compact,
              onPressed: () => _import(context),
            ),
            PrismButton(
              icon: Icons.ios_share,
              label: nrL(context, 'Export', 'Exportar'),
              density: PrismControlDensity.compact,
              onPressed: () => _export(context, list.where((t) => t.record != null && !t.isStarter).toList()),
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
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(label: nrL(context, 'Mine', 'Mías'), selected: _mine, onTap: () => setState(() => _mine = !_mine)),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrismChip(label: nrL(context, 'Archived', 'Archivadas'), selected: _archived, onTap: () => setState(() => _archived = !_archived)),
              ),
              for (final g in nrFoodGroups.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    avatar: Icon(g.value.$3, size: 15),
                    label: nrL(context, g.value.$1, g.value.$2),
                    selected: _group == g.key,
                    onTap: () => setState(() => _group = _group == g.key ? null : g.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in usedCuisines)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    variant: PrismChipVariant.inline,
                    label: nrCuisineName(context, c),
                    selected: _cuisine == c,
                    onTap: () => setState(() => _cuisine = _cuisine == c ? null : c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SectionSwitcher(
          id: (_group, _cuisine, _mine, _archived),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (list.isEmpty)
                NrEmpty(
                  nrL(context, 'No templates match.', 'Ninguna plantilla coincide.'),
                  icon: Icons.search_off,
                  action: _query.isEmpty ? null : nrL(context, 'Create "$_query"', 'Crear "$_query"'),
                  onAction: () => showNrTemplateEditor(context, name: _query),
                )
              else ...[
                for (final t in list.take(_limit)) NrTemplateRow(template: t),
                if (list.length > _limit)
                  Center(
                    child: PrismButton(
                      label: nrL(context, 'Show more (${list.length - _limit})', 'Mostrar más (${list.length - _limit})'),
                      onPressed: () => setState(() => _limit += 60),
                      density: PrismControlDensity.compact,
                    ),
                  ),
              ],
              if (s.onlineLookup && _query.length >= 3) ...[
                NrHeading(
                  nrL(context, 'Open Food Facts', 'Open Food Facts'),
                  action: _searching ? null : nrL(context, 'Search online', 'Buscar en línea'),
                  onAction: _searchOnline,
                ),
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: PrismLoadingState()),
                  ),
                for (final p in _online)
                  PrismListRow(
                    dense: true,
                    leading: const Icon(Icons.public),
                    title: Text(p.displayName),
                    subtitle: Text(
                      [
                        if (p.serving != null) p.serving!,
                        if (p.nutrition.isNotEmpty) nrL(context, 'values per ${p.basis}', 'valores por ${p.basis}'),
                      ].join(' · '),
                    ),
                    trailing: PrismIconButton(
                      icon: Icons.bookmark_add_outlined,
                      tooltip: nrL(context, 'Save to library', 'Guardar en biblioteca'),
                      onPressed: () => _saveOff(context, p),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _saveOff(BuildContext context, NrOffProduct p) async {
    await ref
        .read(trackerNotifierProvider.notifier)
        .create(
          kind: NrKind.food,
          title: p.displayName,
          fields: {
            'group': 'convenience',
            'serving': p.serving,
            'ingredients': p.ingredients,
            'allergens': p.allergens,
            'n': p.nutrition.isEmpty ? null : p.nutrition,
            'nSource': p.nutrition.isEmpty ? null : 'off:${p.basis}',
            'barcode': p.code.isEmpty ? null : p.code,
            'source': 'off',
          },
        );
    if (context.mounted) PrismToast.show(context, message: nrL(context, 'Saved', 'Guardado'));
  }

  Future<void> _export(BuildContext context, List<NrTemplate> list) async {
    if (list.isEmpty) {
      PrismToast.show(context, message: nrL(context, 'No personal templates to export yet.', 'Aún no hay plantillas propias.'));
      return;
    }
    await shareTextFile(context, 'nourish-templates.json', nrExportTemplates(list));
  }

  Future<void> _import(BuildContext context) async {
    final text = await nrPickJsonText();
    if (text == null || !context.mounted) return;
    final n = await nrImportTemplates(ref, text);
    if (context.mounted) {
      PrismToast.show(
        context,
        message: n < 0
            ? nrL(context, "That file isn't a Nourish template export.", 'Ese archivo no es una exportación de Nourish.')
            : nrL(context, 'Imported $n templates', 'Importadas $n plantillas'),
      );
    }
  }
}

String nrExportTemplates(List<NrTemplate> list) => const JsonEncoder.withIndent('  ').convert({
  'type': 'prism.nourish.templates',
  'version': 1,
  'templates': [
    for (final t in list)
      {
        'name': t.name,
        'group': t.group,
        'meal': ?t.meal,
        'cuisine': ?t.cuisine,
        'serving': ?t.serving,
        if (t.ingredients.isNotEmpty) 'ingredients': t.ingredients,
        if (t.diet.isNotEmpty) 'diet': t.diet,
        if (t.allergens.isNotEmpty) 'allergens': t.allergens,
        if ((t.prep ?? '').isNotEmpty) 'prep': t.prep,
        if (t.nutrition.isNotEmpty) 'n': t.nutrition,
        'nSource': ?t.nutritionSource,
        'price': ?t.price,
        'barcode': ?t.barcode,
      },
  ],
});

/// Imports a template export. Returns how many were added, or -1 when the
/// file is not one. Templates with the same name as an existing personal
/// one are skipped.
Future<int> nrImportTemplates(WidgetRef ref, String text) async {
  Object? j;
  try {
    j = jsonDecode(text);
  } catch (_) {
    return -1;
  }
  if (j is! Map || j['type'] != 'prism.nourish.templates' || j['templates'] is! List) return -1;
  final have = {
    for (final t in ref.read(nrTemplatesProvider))
      if (!t.isStarter) t.name.toLowerCase(),
  };
  final notifier = ref.read(trackerNotifierProvider.notifier);
  var n = 0;
  for (final x in j['templates'] as List) {
    if (x is! Map || x['name'] is! String) continue;
    final name = (x['name'] as String).trim();
    if (name.isEmpty || !have.add(name.toLowerCase())) continue;
    List<String> ls(String k) => [
      for (final v in (x[k] as List? ?? const []))
        if (v is String) v,
    ];
    await notifier.create(
      kind: NrKind.food,
      title: name,
      body: x['prep'] as String?,
      fields: {
        'group': x['group'] is String ? x['group'] : 'homemade',
        'meal': x['meal'],
        'cuisine': x['cuisine'],
        'serving': x['serving'],
        'ingredients': ls('ingredients'),
        'diet': ls('diet'),
        'allergens': ls('allergens'),
        'n': x['n'] is Map ? x['n'] : null,
        'nSource': x['nSource'],
        'price': x['price'] is num ? x['price'] : null,
        'barcode': x['barcode'],
      },
    );
    n++;
  }
  return n;
}

class NrTemplateRow extends ConsumerWidget {
  const NrTemplateRow({super.key, required this.template, this.onTap});
  final NrTemplate template;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = template;
    final cs = Theme.of(context).colorScheme;
    final sub = [nrGroupName(context, t.group), if (t.cuisine != null && t.cuisine != 'other') nrCuisineName(context, t.cuisine!), ?t.serving].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PrismSurface(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: onTap ?? () => showNrTemplateDetail(context, t.key),
        child: Row(
          children: [
            NrThumb(media: t.image, icon: nrGroupIcon(t.group), size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            PrismIconButton(
              icon: t.favorite ? Icons.star : Icons.star_outline,
              color: t.favorite ? cs.primary : null,
              size: 36,
              tooltip: nrL(context, 'Favourite', 'Favorita'),
              onPressed: () => nrSaveTemplateFields(ref, t, {'favorite': !t.favorite}),
            ),
            PrismIconButton(
              icon: Icons.add_circle_outline,
              size: 36,
              tooltip: nrL(context, 'Log this', 'Registrar'),
              onPressed: () => showNrLogSheet(context, template: t),
            ),
          ],
        ),
      ),
    );
  }
}

/// Writes [fields] onto a template, creating the personal copy of a
/// starter template the first time it is changed.
Future<void> nrSaveTemplateFields(WidgetRef ref, NrTemplate t, Map<String, Object?> fields, {String? title}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  if (t.record != null) {
    var r = t.record!.withFields(fields);
    if (title != null) r = r.copyWith(title: title);
    await n.save(r);
  } else {
    await n.create(kind: NrKind.food, title: title ?? '', fields: {'builtin': t.key, ...fields});
  }
}

// ── Detail ───────────────────────────────────────────────────────────────────

Future<void> showNrTemplateDetail(BuildContext context, String key) => PrismSheet.show(
  context: context,
  builder: (ctx) => _TemplateDetail(keyId: key),
);

class _TemplateDetail extends ConsumerWidget {
  const _TemplateDetail({required this.keyId});
  final String keyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(nrTemplateByKeyProvider)[keyId];
    if (t == null) return NrEmpty(nrL(context, 'Removed.', 'Eliminada.'));
    final s = ref.watch(nrSettingsProvider);
    final th = Theme.of(context);
    final cols = [
      for (final c in ref.watch(nrCollectionsProvider))
        if (nrCollectionScope(c) == 'food') c,
    ];
    final mealsCount = ref.watch(nrMealsProvider).where((m) => m.str('tpl') == t.key).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            NrThumb(media: t.image, icon: nrGroupIcon(t.group), size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: th.textTheme.titleLarge),
                  Text(
                    [
                      nrGroupName(context, t.group),
                      if (t.cuisine != null) nrCuisineName(context, t.cuisine!),
                      if (t.isStarter) nrL(context, 'Starter template', 'Plantilla inicial'),
                    ].join(' · '),
                    style: th.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (t.serving != null) Text('${nrL(context, 'Serving', 'Ración')}: ${t.serving}'),
        if (t.ingredients.isNotEmpty) Text('${nrL(context, 'Ingredients', 'Ingredientes')}: ${t.ingredients.join(', ')}'),
        if (t.diet.isNotEmpty) Text('${nrL(context, 'Dietary', 'Dieta')}: ${t.diet.map((d) => nrDietName(context, d)).join(', ')}'),
        if (t.allergens.isNotEmpty)
          Text(
            '${t.isStarter && t.record?.fields['allergens'] == null ? nrL(context, 'Often contains', 'Suele contener') : nrL(context, 'Contains', 'Contiene')}: '
            '${t.allergens.map((d) => nrAllergenName(context, d)).join(', ')}',
          ),
        if ((t.prep ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.prep!)),
        if (t.nutrition.isNotEmpty && s.showNutrition)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                for (final (k, en, es, unit) in nrNutrients)
                  if (t.nutrition[k] != null && (k != 'kcal' || s.showEnergy)) '${nrL(context, en, es)} ${t.nutrition[k]} $unit',
              ].join(' · '),
              style: th.textTheme.bodySmall,
            ),
          ),
        if (t.isStarter && t.nutrition.isEmpty && s.showNutrition)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              nrL(
                context,
                'Starter templates carry no nutrition numbers. Add your own from a label if you want them.',
                'Las plantillas iniciales no traen valores nutricionales. Añade los tuyos si quieres.',
              ),
              style: th.textTheme.bodySmall,
            ),
          ),
        if (mealsCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(nrL(context, 'Logged $mealsCount times', 'Registrada $mealsCount veces'), style: th.textTheme.bodySmall),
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
                  selected: c.strings('items').contains(t.key),
                  onTap: () {
                    final items = c.strings('items');
                    ref
                        .read(trackerNotifierProvider.notifier)
                        .save(
                          c.withFields({
                            'items': items.contains(t.key) ? ([...items]..remove(t.key)) : [...items, t.key],
                          }),
                        );
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PrismButton(
              icon: Icons.add,
              tone: PrismButtonTone.filled,
              label: nrL(context, 'Log it', 'Registrar'),
              onPressed: () {
                Navigator.of(context).pop();
                showNrLogSheet(context, template: t);
              },
            ),
            PrismButton(
              icon: Icons.edit_outlined,
              label: nrL(context, 'Edit', 'Editar'),
              onPressed: () {
                Navigator.of(context).pop();
                showNrTemplateEditor(context, template: t);
              },
            ),
            PrismButton(
              icon: Icons.copy,
              label: nrL(context, 'Duplicate', 'Duplicar'),
              onPressed: () {
                Navigator.of(context).pop();
                showNrTemplateEditor(context, template: t, duplicate: true);
              },
            ),
            PrismButton(
              icon: t.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
              label: t.archived ? nrL(context, 'Unarchive', 'Desarchivar') : nrL(context, 'Archive', 'Archivar'),
              onPressed: () {
                nrSaveTemplateFields(ref, t, {'archived': !t.archived});
                Navigator.of(context).pop();
              },
            ),
            if (t.isStarter && t.record != null)
              PrismButton(
                icon: Icons.restart_alt,
                label: nrL(context, 'Reset to starter', 'Restablecer'),
                onPressed: () {
                  ref.read(trackerNotifierProvider.notifier).delete(t.record!.id);
                  Navigator.of(context).pop();
                },
              ),
            if (!t.isStarter)
              PrismButton(
                icon: Icons.delete_outline,
                tone: PrismButtonTone.destructive,
                label: nrL(context, 'Delete', 'Eliminar'),
                onPressed: () async {
                  final ok = await PrismDialog.confirm(
                    context: context,
                    title: nrL(context, 'Delete template?', '¿Eliminar plantilla?'),
                    message: nrL(context, 'Meals already logged stay as they are.', 'Las comidas ya registradas no cambian.'),
                    confirmLabel: nrL(context, 'Delete', 'Eliminar'),
                    destructive: true,
                  );
                  if (!ok) return;
                  await ref.read(trackerNotifierProvider.notifier).delete(t.record!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ],
    );
  }
}

// ── Editor ───────────────────────────────────────────────────────────────────

Future<void> showNrTemplateEditor(BuildContext context, {NrTemplate? template, bool duplicate = false, String? name}) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _TemplateEditor(template: template, duplicate: duplicate, name: name, scroll: scroll),
);

class _TemplateEditor extends ConsumerStatefulWidget {
  const _TemplateEditor({this.template, required this.duplicate, this.name, required this.scroll});
  final NrTemplate? template;
  final bool duplicate;
  final String? name;
  final ScrollController scroll;
  @override
  ConsumerState<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends ConsumerState<_TemplateEditor> {
  late final NrTemplate? t = widget.template;
  late final _name = TextEditingController(text: widget.duplicate ? '${t?.name ?? ''} (2)' : (t?.name ?? widget.name ?? ''));
  late final _serving = TextEditingController(text: t?.serving);
  late final _ingredients = TextEditingController(text: t?.ingredients.join(', '));
  late final _prep = TextEditingController(text: t?.prep);
  late final _price = TextEditingController(text: nrCentsText(t?.price));
  late final _barcode = TextEditingController(text: t?.barcode);
  late final Map<String, TextEditingController> _n = {for (final x in nrNutrients) x.$1: TextEditingController(text: t?.nutrition[x.$1]?.toString() ?? '')};
  late String _group = t?.group ?? 'homemade';
  late String? _meal = t?.meal;
  late String? _cuisine = t?.cuisine;
  late Set<String> _diet = {...?t?.diet};
  late Set<String> _allergens = {...?t?.allergens};
  late Set<String> _members = {...?t?.members};
  late List<String> _media = t?.image == null ? [] : [t!.image!];
  late bool _favorite = t?.favorite ?? true;

  @override
  void dispose() {
    for (final c in [_name, _serving, _ingredients, _prep, _price, _barcode, ..._n.values]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(nrSettingsProvider);
    final cats = ref.watch(nrMealCatsProvider(Localizations.localeOf(context).languageCode));
    return TrackerEditorScaffold(
      title: t == null || widget.duplicate ? nrL(context, 'New food template', 'Nueva plantilla') : nrL(context, 'Edit template', 'Editar plantilla'),
      canSave: _name.text.trim().isNotEmpty,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        PrismTextField(
          controller: _name,
          labelText: nrL(context, 'Name', 'Nombre'),
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        TrackerLabel(nrL(context, 'Group', 'Grupo')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final g in nrFoodGroups.entries)
              PrismChip(
                avatar: Icon(g.value.$3, size: 15),
                label: nrL(context, g.value.$1, g.value.$2),
                selected: _group == g.key,
                onTap: () => setState(() => _group = g.key),
              ),
          ],
        ),
        TrackerLabel(nrL(context, 'Usually eaten as', 'Se suele comer como')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final c in cats) PrismChip(label: c.name, selected: _meal == c.id, onTap: () => setState(() => _meal = _meal == c.id ? null : c.id))],
        ),
        TrackerLabel(nrL(context, 'Cuisine', 'Cocina')),
        NrChoice(options: nrCuisines, value: _cuisine, onChanged: (v) => setState(() => _cuisine = v)),
        const SizedBox(height: 8),
        PrismTextField(controller: _serving, labelText: nrL(context, 'Serving', 'Ración')),
        const SizedBox(height: 8),
        PrismTextField(
          controller: _ingredients,
          labelText: nrL(context, 'Ingredients (comma separated)', 'Ingredientes (separados por comas)'),
          minLines: 1,
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        PrismTextField(controller: _prep, labelText: nrL(context, 'Preparation notes', 'Notas de preparación'), minLines: 1, maxLines: 4),
        TrackerLabel(nrL(context, 'Dietary tags', 'Etiquetas dietéticas')),
        NrTagPicker(options: nrDietTags, selected: _diet, onChanged: (v) => setState(() => _diet = v)),
        TrackerLabel(nrL(context, 'Allergens', 'Alérgenos')),
        NrTagPicker(options: nrAllergens, selected: _allergens, onChanged: (v) => setState(() => _allergens = v)),
        TrackerLabel(nrL(context, 'Photo', 'Foto')),
        MediaAttachRow(ids: _media, allowVideo: false, allowAudio: false, onChanged: (v) => setState(() => _media = v.take(1).toList())),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PrismTextField(
                controller: _price,
                labelText: nrL(context, 'Usual price (optional)', 'Precio habitual (opcional)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrismTextField(controller: _barcode, labelText: nrL(context, 'Barcode', 'Código de barras'), keyboardType: TextInputType.number),
            ),
          ],
        ),
        if (s.showNutrition)
          PrismExpandableSection(
            title: Text(nrL(context, 'Nutrition per serving (optional)', 'Nutrición por ración (opcional)')),
            subtitle: Text(nrL(context, 'Leave blank if unknown', 'Déjalo en blanco si no lo sabes')),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (k, en, es, unit) in nrNutrients)
                    if (k != 'kcal' || s.showEnergy)
                      SizedBox(
                        width: 150,
                        child: PrismTextField(
                          controller: _n[k],
                          isDense: true,
                          labelText: '${nrL(context, en, es)} ($unit)',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        TrackerLabel(nrL(context, 'Headmates who like this', 'Integrantes a quienes les gusta')),
        _MemberMulti(selected: _members, onChanged: (v) => setState(() => _members = v)),
        PrismSwitchRow(
          padding: const EdgeInsets.symmetric(vertical: 6),
          title: nrL(context, 'Favourite', 'Favorita'),
          value: _favorite,
          onChanged: (v) => setState(() => _favorite = v),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final n = <String, num>{};
    _n.forEach((k, c) {
      final v = num.tryParse(c.text.replaceAll(',', '.'));
      if (v != null) n[k] = v;
    });
    final fields = <String, Object?>{
      'group': _group,
      'meal': _meal,
      'cuisine': _cuisine,
      'serving': _serving.text.trim().isEmpty ? null : _serving.text.trim(),
      'ingredients': parseTagInput(_ingredients.text),
      'diet': _diet.toList(),
      'allergens': _allergens.toList(),
      'media': _media,
      'price': nrParseMoney(_price.text),
      'barcode': _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
      'n': n.isEmpty ? null : n,
      'nSource': n.isEmpty ? null : (t?.nutritionSource ?? 'user'),
      'members': _members.toList(),
      'favorite': _favorite,
    };
    final notifier = ref.read(trackerNotifierProvider.notifier);
    if (t == null || widget.duplicate) {
      await notifier.create(kind: NrKind.food, title: _name.text.trim(), body: _prep.text.trim(), fields: fields);
    } else if (t!.record != null) {
      await notifier.save(t!.record!.copyWith(title: _name.text.trim(), body: _prep.text.trim()).withFields(fields));
    } else {
      await notifier.create(kind: NrKind.food, title: _name.text.trim(), body: _prep.text.trim(), fields: {'builtin': t!.key, ...fields});
    }
    if (mounted) Navigator.of(context).pop();
  }
}

class _MemberMulti extends ConsumerWidget {
  const _MemberMulti({required this.selected, required this.onChanged});
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(nrMembersByIdProvider).values.where((x) => x.isActive).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final x in m)
          PrismChip(
            label: memberLabel(x),
            selected: selected.contains(x.id),
            onTap: () => onChanged(selected.contains(x.id) ? ({...selected}..remove(x.id)) : {...selected, x.id}),
          ),
      ],
    );
  }
}

// ── Collections ─────────────────────────────────────────────────────────────

class NrCollectionCard extends ConsumerWidget {
  const NrCollectionCard({super.key, required this.collection, this.width = 150});
  final TrackerRecord collection;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = collection;
    final cs = Theme.of(context).colorScheme;
    final banner = c.str('banner');
    final color = c.integer('color') != null ? Color(c.integer('color')!) : cs.primary;
    final count = c.strings('items').length;
    return SizedBox(
      width: width,
      child: PrismSurface(
        padding: EdgeInsets.zero,
        onTap: () => showNrCollection(context, c.id),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(PrismTokens.radiusMedium)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 52,
                child: banner != null
                    ? PrismMediaView(id: banner)
                    : ColoredBox(
                        color: color.withValues(alpha: 0.18),
                        child: Icon(Icons.folder_outlined, color: color),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                    Text('$count', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showNrCollection(BuildContext context, String id) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _CollectionView(id: id, scroll: scroll),
);

class _CollectionView extends ConsumerWidget {
  const _CollectionView({required this.id, required this.scroll});
  final String id;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(nrCollectionsProvider);
    final c = all.where((x) => x.id == id).firstOrNull;
    if (c == null) return NrEmpty(nrL(context, 'Removed.', 'Eliminada.'));
    final children = [
      for (final x in all)
        if (x.parentId == id) x,
    ];
    final scope = nrCollectionScope(c);
    final tpls = ref.watch(nrTemplateByKeyProvider);
    final drinks = {for (final d in ref.watch(nrDrinkTplsProvider)) d.key: d};
    final recipes = {for (final r in ref.watch(nrRecipesProvider)) r.id: r};
    final items = c.strings('items');
    final banner = c.str('banner');
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: c.title,
            trailing: PrismIconButton(
              icon: Icons.more_horiz,
              tooltip: nrL(context, 'Options', 'Opciones'),
              onPressed: () => showNrCollectionEditor(context, scope: scope, editing: c),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (banner != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PrismShapes.of(context).radius(16)),
                    child: SizedBox(height: 140, child: PrismMediaView(id: banner)),
                  ),
                if ((c.body ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.body!)),
                if (children.isNotEmpty) ...[
                  NrHeading(nrL(context, 'Inside', 'Dentro')),
                  Wrap(spacing: 8, runSpacing: 8, children: [for (final x in children) NrCollectionCard(collection: x)]),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: PrismButton(
                    label: nrL(context, 'Add a collection inside', 'Añadir colección dentro'),
                    onPressed: () => showNrCollectionEditor(context, scope: scope, parent: id),
                    icon: Icons.create_new_folder_outlined,
                    density: PrismControlDensity.compact,
                  ),
                ),
                NrHeading(nrL(context, 'Items', 'Elementos')),
                if (items.isEmpty)
                  NrEmpty(nrL(context, 'Add items from their detail page in the library.', 'Añade elementos desde su página en la biblioteca.')),
                for (final k in items)
                  if (scope == 'food' && tpls[k] != null)
                    NrTemplateRow(template: tpls[k]!)
                  else if (scope == 'drink' && drinks[k] != null)
                    PrismListRow(dense: true, leading: Icon(nrDrinkIcon(drinks[k]!.group)), title: Text(drinks[k]!.name))
                  else if (scope == 'recipe' && recipes[k] != null)
                    PrismListRow(dense: true, leading: const Icon(Icons.receipt_long_outlined), title: Text(recipes[k]!.title)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showNrCollectionEditor(BuildContext context, {required String scope, TrackerRecord? editing, String? parent}) => PrismSheet.show(
  context: context,
  title: editing == null ? nrL(context, 'New collection', 'Nueva colección') : nrL(context, 'Collection', 'Colección'),
  builder: (ctx) => _CollectionEditor(scope: scope, editing: editing, parent: parent),
);

class _CollectionEditor extends ConsumerStatefulWidget {
  const _CollectionEditor({required this.scope, this.editing, this.parent});
  final String scope;
  final TrackerRecord? editing;
  final String? parent;
  @override
  ConsumerState<_CollectionEditor> createState() => _CollectionEditorState();
}

class _CollectionEditorState extends ConsumerState<_CollectionEditor> {
  late final _name = TextEditingController(text: widget.editing?.title);
  late final _desc = TextEditingController(text: widget.editing?.body);
  late List<String> _banner = [?widget.editing?.str('banner')];

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      PrismTextField(controller: _name, autofocus: widget.editing == null, labelText: nrL(context, 'Name', 'Nombre')),
      const SizedBox(height: 8),
      PrismTextField(controller: _desc, labelText: nrL(context, 'Description', 'Descripción'), maxLines: 3, minLines: 1),
      TrackerLabel(nrL(context, 'Banner', 'Portada')),
      MediaAttachRow(ids: _banner, allowVideo: false, allowAudio: false, onChanged: (v) => setState(() => _banner = v.take(1).toList())),
      const SizedBox(height: 12),
      Row(
        children: [
          if (widget.editing != null)
            PrismButton(
              label: nrL(context, 'Delete', 'Eliminar'),
              tone: PrismButtonTone.destructive,
              onPressed: () async {
                final ok = await PrismDialog.confirm(
                  context: context,
                  title: nrL(context, 'Delete collection?', '¿Eliminar colección?'),
                  message: nrL(context, 'Items inside are not deleted.', 'Los elementos no se eliminan.'),
                  confirmLabel: nrL(context, 'Delete', 'Eliminar'),
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(trackerNotifierProvider.notifier).delete(widget.editing!.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          const Spacer(),
          PrismButton(
            label: nrL(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () async {
              if (_name.text.trim().isEmpty) return;
              final n = ref.read(trackerNotifierProvider.notifier);
              final f = {'scope': widget.scope, 'banner': _banner.firstOrNull};
              if (widget.editing == null) {
                await n.create(
                  kind: NrKind.collection,
                  title: _name.text.trim(),
                  body: _desc.text.trim(),
                  parentId: widget.parent,
                  fields: {...f, 'items': <String>[]},
                );
              } else {
                await n.save(widget.editing!.copyWith(title: _name.text.trim(), body: _desc.text.trim()).withFields(f));
              }
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    ],
  );
}

// ── Picker ───────────────────────────────────────────────────────────────────

Future<NrTemplate?> nrPickTemplate(BuildContext context) => PrismSheet.showFullScreen<NrTemplate>(
  context: context,
  builder: (ctx, scroll) => _Picker(scroll: scroll),
);

class _Picker extends ConsumerStatefulWidget {
  const _Picker({required this.scroll});
  final ScrollController scroll;
  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  String _q = '';
  Timer? _d;

  @override
  void dispose() {
    _d?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = _sorted(ref.watch(nrTemplatesProvider).where((t) => !t.archived && _matches(t, _q))).take(80).toList();
    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(title: nrL(context, 'Food Library', 'Biblioteca')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PrismTextField(
              autofocus: true,
              hintText: nrL(context, 'Search', 'Buscar'),
              prefixIcon: const Icon(Icons.search),
              onChanged: (v) {
                _d?.cancel();
                _d = Timer(const Duration(milliseconds: 200), () => mounted ? setState(() => _q = v.trim()) : null);
              },
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: widget.scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: list.length,
              itemBuilder: (ctx, i) => NrTemplateRow(template: list[i], onTap: () => Navigator.of(context).pop(list[i])),
            ),
          ),
        ],
      ),
    );
  }
}
