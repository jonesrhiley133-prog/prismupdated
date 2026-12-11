// Headmate food profiles (likes, dislikes, sensory notes, usual orders),
// kept apart from the body-wide allergies and medical diets in settings,
// plus the daily food journal.
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_meals.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_restaurants.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_widgets.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// Free-text list fields on a profile (key, en, es).
const nrProfileLists = <(String, String, String)>[
  ('likes', 'Favourite foods', 'Comidas favoritas'),
  ('dislikes', 'Dislikes', 'No le gusta'),
  ('comfort', 'Comfort foods', 'Comidas reconfortantes'),
  ('drinks', 'Favourite drinks', 'Bebidas favoritas'),
  ('restaurants', 'Favourite places', 'Lugares favoritos'),
  ('cooking', 'Cooking interests', 'Intereses de cocina'),
];

Future<void> showNrProfiles(BuildContext context) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _ProfilesList(scroll: scroll),
);

class _ProfilesList extends ConsumerWidget {
  const _ProfilesList({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(activeMembersProvider).value ?? const <Member>[];
    final profiles = ref.watch(nrProfilesProvider);
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        PrismSheetTopBar(title: nrL(context, 'Headmate food profiles', 'Perfiles de comida')),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            nrL(
              context,
              'Each headmate’s tastes and comfort foods. Allergies and medical diets that affect the whole body live in Nourish settings.',
              'Los gustos de cada integrante. Las alergias y dietas médicas del cuerpo están en los ajustes.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (members.isEmpty) NrEmpty(nrL(context, 'Add headmates to give them food profiles.', 'Añade integrantes para crear perfiles.')),
        for (final m in members)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: PrismSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onTap: () => showNrProfile(context, m.id),
              child: Row(
                children: [
                  MemberAvatar(
                    avatarImageData: m.avatarImageData,
                    memberName: m.name,
                    emoji: m.emoji,
                    customColorEnabled: m.customColorEnabled,
                    customColorHex: m.customColorHex,
                    size: 36,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name),
                        Text(
                          profiles[m.id] == null
                              ? nrL(context, 'No profile yet', 'Sin perfil')
                              : profiles[m.id]!.strings('likes').take(3).join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> showNrProfile(BuildContext context, String memberId) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _Profile(memberId: memberId, scroll: scroll),
);

class _Profile extends ConsumerWidget {
  const _Profile({required this.memberId, required this.scroll});
  final String memberId;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(nrProfilesProvider)[memberId];
    final members = ref.watch(nrMembersByIdProvider);
    final m = members[memberId];
    final t = Theme.of(context);
    final usual = [
      for (final o in ref.watch(nrSavedOrdersProvider))
        if (o.strings('usualFor').contains(memberId)) o,
    ];
    final restaurants = ref.watch(nrRestaurantByKeyProvider);
    final meals = [for (final x in ref.watch(nrMealsProvider)) if (nrMembersOf(x).contains(memberId)) x];
    final top = nrTopFoods(meals, n: 6);
    final enjoyed = nrMostEnjoyed(meals, n: 5);
    String names(List<(String, String, String)> l, List<String> keys) =>
        keys.map((k) => l.where((e) => e.$1 == k).map((e) => nrL(context, e.$2, e.$3)).firstOrNull ?? k).join(', ');
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        PrismSheetTopBar(
          title: m?.name ?? nrL(context, 'Profile', 'Perfil'),
          trailing: PrismIconButton(
            icon: Icons.edit_outlined,
            tooltip: nrL(context, 'Edit', 'Editar'),
            onPressed: () => showNrProfileEditor(context, memberId),
          ),
        ),
        if (p == null)
          NrEmpty(
            nrL(context, 'No food profile yet.', 'Aún no hay perfil.'),
            icon: Icons.person_outline,
            action: nrL(context, 'Create profile', 'Crear perfil'),
            onAction: () => showNrProfileEditor(context, memberId),
          )
        else ...[
          for (final (k, en, es) in nrProfileLists)
            if (p.strings(k).isNotEmpty) ...[
              NrHeading(nrL(context, en, es)),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final v in p.strings(k)) Chip(label: Text(v), visualDensity: VisualDensity.compact)]),
            ],
          if (p.strings('cuisines').isNotEmpty) ...[
            NrHeading(nrL(context, 'Cuisines', 'Cocinas')),
            Text(p.strings('cuisines').map((c) => nrCuisineName(context, c)).join(', ')),
          ],
          if (p.strings('diet').isNotEmpty) ...[
            NrHeading(nrL(context, 'Personal food choices', 'Elecciones personales')),
            Text(p.strings('diet').map((c) => nrDietName(context, c)).join(', ')),
          ],
          if (p.strings('allergens').isNotEmpty) ...[
            NrHeading(nrL(context, 'Avoids', 'Evita')),
            Text(p.strings('allergens').map((c) => nrAllergenName(context, c)).join(', ')),
          ],
          if (p.strings('texture').isNotEmpty || p.strings('temp').isNotEmpty) ...[
            NrHeading(nrL(context, 'Sensory', 'Sensorial')),
            Text(
              [
                if (p.strings('texture').isNotEmpty) names(_textures, p.strings('texture')),
                if (p.strings('temp').isNotEmpty) names(_temps, p.strings('temp')),
              ].join(' · '),
            ),
          ],
          if ((p.str('sensory') ?? '').isNotEmpty) ...[NrHeading(nrL(context, 'Sensory notes', 'Notas sensoriales')), Text(p.str('sensory')!)],
          if ((p.body ?? '').isNotEmpty) ...[NrHeading(nrL(context, 'Notes', 'Notas')), Text(p.body!)],
        ],
        if (usual.isNotEmpty) ...[
          NrHeading(nrL(context, 'Usual orders', 'Pedidos habituales'), icon: Icons.storefront_outlined),
          for (final o in usual)
            PrismListRow(
              dense: true,
              title: Text(o.title),
              subtitle: Text(restaurants[o.str('rest')]?.name ?? ''),
              onTap: () => showNrOrderSheet(context, restaurantKey: o.str('rest'), savedOrder: o),
            ),
        ],
        if (top.isNotEmpty) ...[
          NrHeading(nrL(context, 'Often logged', 'Registrado a menudo'), icon: Icons.history),
          Text(top.map((x) => '${x.$1} ×${x.$2}').join(', '), style: t.textTheme.bodyMedium),
        ],
        if (enjoyed.isNotEmpty) ...[
          NrHeading(nrL(context, 'Enjoyed most', 'Lo más disfrutado'), icon: Icons.favorite_outline),
          Text(enjoyed.map((x) => x.$1).join(', ')),
        ],
        if (meals.isNotEmpty) ...[
          NrHeading(nrL(context, 'Recent meals', 'Comidas recientes')),
          for (final x in (meals..sort((a, b) => nrWhen(b).compareTo(nrWhen(a)))).take(5)) NrMealTile(meal: x, showDate: true),
        ],
      ],
    );
  }
}

const _textures = <(String, String, String)>[
  ('crunchy', 'Crunchy', 'Crujiente'),
  ('soft', 'Soft', 'Suave'),
  ('smooth', 'Smooth', 'Liso'),
  ('chewy', 'Chewy', 'Masticable'),
  ('mixed', 'Mixed textures', 'Texturas mezcladas'),
  ('no_mixed', 'Avoids mixed textures', 'Evita texturas mezcladas'),
];

const _temps = <(String, String, String)>[
  ('hot', 'Hot food', 'Comida caliente'),
  ('warm', 'Warm food', 'Comida tibia'),
  ('room', 'Room temperature', 'A temperatura ambiente'),
  ('cold', 'Cold food', 'Comida fría'),
];

Future<void> showNrProfileEditor(BuildContext context, String memberId) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _ProfileEditor(memberId: memberId, scroll: scroll),
);

class _ProfileEditor extends ConsumerStatefulWidget {
  const _ProfileEditor({required this.memberId, required this.scroll});
  final String memberId;
  final ScrollController scroll;
  @override
  ConsumerState<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends ConsumerState<_ProfileEditor> {
  late final TrackerRecord? e = ref.read(nrProfilesProvider)[widget.memberId];
  late final _lists = {
    for (final (k, _, _) in nrProfileLists) k: TextEditingController(text: e?.strings(k).join(', ')),
  };
  late final _sensory = TextEditingController(text: e?.str('sensory'));
  late final _notes = TextEditingController(text: e?.body);
  late Set<String> _cuisines = {...?e?.strings('cuisines')};
  late Set<String> _diet = {...?e?.strings('diet')};
  late Set<String> _allergens = {...?e?.strings('allergens')};
  late Set<String> _texture = {...?e?.strings('texture')};
  late Set<String> _temp = {...?e?.strings('temp')};

  @override
  void dispose() {
    for (final c in [..._lists.values, _sensory, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _split(String s) => [for (final x in s.split(',')) if (x.trim().isNotEmpty) x.trim()];

  Future<void> _save() async {
    final fields = <String, Object?>{
      for (final e in _lists.entries) e.key: _split(e.value.text),
      'cuisines': _cuisines.toList(),
      'diet': _diet.toList(),
      'allergens': _allergens.toList(),
      'texture': _texture.toList(),
      'temp': _temp.toList(),
      'sensory': _sensory.text.trim().isEmpty ? null : _sensory.text.trim(),
    };
    final body = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      await n.create(
        kind: NrKind.profile,
        title: ref.read(nrMembersByIdProvider)[widget.memberId]?.name ?? '',
        body: body,
        memberId: widget.memberId,
        fields: {
          for (final x in fields.entries)
            if (x.value != null) x.key: x.value,
        },
      );
    } else {
      await n.save(e!.copyWith(body: body).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => TrackerEditorScaffold(
    title: nrL(context, 'Food profile', 'Perfil de comida'),
    canSave: true,
    scrollController: widget.scroll,
    onSave: _save,
    children: [
      for (final (k, en, es) in nrProfileLists) ...[
        PrismTextField(
          controller: _lists[k],
          labelText: nrL(context, en, es),
          hintText: nrL(context, 'Separate with commas', 'Separa con comas'),
        ),
        const SizedBox(height: 8),
      ],
      TrackerLabel(nrL(context, 'Cuisines they love', 'Cocinas que le encantan')),
      NrTagPicker(options: nrCuisines, selected: _cuisines, onChanged: (v) => setState(() => _cuisines = v)),
      TrackerLabel(nrL(context, 'Personal food choices', 'Elecciones personales')),
      NrTagPicker(options: nrDietTags, selected: _diet, onChanged: (v) => setState(() => _diet = v)),
      TrackerLabel(nrL(context, 'Prefers to avoid', 'Prefiere evitar')),
      NrTagPicker(options: nrAllergens, selected: _allergens, onChanged: (v) => setState(() => _allergens = v)),
      TrackerLabel(nrL(context, 'Textures', 'Texturas')),
      NrTagPicker(options: _textures, selected: _texture, onChanged: (v) => setState(() => _texture = v)),
      TrackerLabel(nrL(context, 'Temperature', 'Temperatura')),
      NrTagPicker(options: _temps, selected: _temp, onChanged: (v) => setState(() => _temp = v)),
      const SizedBox(height: 8),
      PrismTextField(controller: _sensory, labelText: nrL(context, 'Sensory notes', 'Notas sensoriales'), maxLines: 2),
      const SizedBox(height: 8),
      PrismTextField(controller: _notes, labelText: nrL(context, 'Notes', 'Notas'), maxLines: 4),
    ],
  );
}

// ── Journal ──────────────────────────────────────────────────────────────────

/// The journal entry for [day], if any.
TrackerRecord? nrJournalOn(List<TrackerRecord> entries, DateTime day) =>
    entries.where((j) => nrDay(nrWhen(j)) == nrDay(day)).firstOrNull;

Future<void> showNrJournal(BuildContext context, DateTime day) => PrismSheet.showFullScreen(
  context: context,
  builder: (ctx, scroll) => _JournalEditor(day: nrDay(day), scroll: scroll),
);

class _JournalEditor extends ConsumerStatefulWidget {
  const _JournalEditor({required this.day, required this.scroll});
  final DateTime day;
  final ScrollController scroll;
  @override
  ConsumerState<_JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends ConsumerState<_JournalEditor> {
  late final TrackerRecord? e = nrJournalOn(ref.read(nrJournalProvider), widget.day);
  late final _text = TextEditingController(text: e?.body);
  late int _prompt = widget.day.day % nrJournalPrompts.length;
  late List<String> _media = [...?e?.strings('media')];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final body = _text.text.trim();
    final n = ref.read(trackerNotifierProvider.notifier);
    if (e == null) {
      if (body.isEmpty && _media.isEmpty) return Navigator.of(context).pop();
      await n.create(
        kind: NrKind.journal,
        title: nrDate(context, widget.day),
        body: body,
        occurredAt: DateTime(widget.day.year, widget.day.month, widget.day.day, 12),
        memberId: currentFronterId(ref),
        fields: {if (_media.isNotEmpty) 'media': _media},
      );
    } else if (body.isEmpty && _media.isEmpty) {
      await n.delete(e!.id);
    } else {
      await n.save(e!.copyWith(body: body).withFields({'media': _media.isEmpty ? null : _media}));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final (en, es) = nrJournalPrompts[_prompt];
    return TrackerEditorScaffold(
      title: nrL(context, 'Food journal', 'Diario de comida'),
      canSave: true,
      scrollController: widget.scroll,
      onSave: _save,
      children: [
        Text(nrDate(context, widget.day), style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Text(nrL(context, en, es), style: t.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic))),
            PrismIconButton(
              icon: Icons.shuffle,
              tooltip: nrL(context, 'Another prompt', 'Otra pregunta'),
              onPressed: () => setState(() => _prompt = (_prompt + 1) % nrJournalPrompts.length),
            ),
          ],
        ),
        const SizedBox(height: 6),
        PrismTextField(controller: _text, maxLines: 10, minLines: 5, hintText: nrL(context, 'Write as much or as little as you like', 'Escribe lo que quieras')),
        TrackerLabel(nrL(context, 'Photos', 'Fotos')),
        MediaAttachRow(ids: _media, allowVideo: false, allowAudio: false, onChanged: (v) => setState(() => _media = v)),
      ],
    );
  }
}
