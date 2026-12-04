import 'package:collection/collection.dart';
import 'package:go_router/go_router.dart';

import 'package:prism_plurality/domain/models/habit.dart';
import 'package:prism_plurality/domain/models/location.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/habits/providers/habit_providers.dart';
import 'package:prism_plurality/features/locations/hub/location_map.dart';
import 'package:prism_plurality/features/locations/hub/location_meta.dart';
import 'package:prism_plurality/features/locations/hub/location_timeline.dart';
import 'package:prism_plurality/features/locations/hub/location_widgets.dart';
import 'package:prism_plurality/features/locations/providers/location_providers.dart';
import 'package:prism_plurality/features/locations/views/location_editor_sheet.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/relationships/hub/rel_model.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/core/features/feature_state.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';
import 'package:prism_plurality/shared/widgets/prism_expandable_section.dart';

/// A saved place's own page: appearance, details, visits, headmates,
/// comfort, memories, automation and privacy.
class LocationProfileScreen extends ConsumerWidget {
  const LocationProfileScreen({super.key, required this.placeId});
  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(savedLocationsProvider);
    final place = places.value?.firstWhereOrNull((p) => p.id == placeId);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: place?.name ?? tr(context, 'Place', 'Lugar'),
        showBackButton: true,
        actions: [
          if (place != null)
            PrismTopBarAction(
              icon: PhosphorIcons.pencilSimple(),
              tooltip: tr(context, 'Edit', 'Editar'),
              onPressed: () => showLocationEditor(context, editing: place),
            ),
        ],
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: !places.hasValue
          ? const PrismLoadingState()
          : place == null
          ? Center(
              child: Text(
                tr(
                  context,
                  'This place was deleted.',
                  'Este lugar se eliminó.',
                ),
              ),
            )
          : ClampedBody(child: _ProfileBody(place: place)),
    );
  }
}

class _ProfileBody extends ConsumerStatefulWidget {
  const _ProfileBody({required this.place});
  final SavedLocation place;
  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody> {
  SavedLocation get place => widget.place;
  LocationHubActions get _hub => ref.read(locationHubActionsProvider);
  Future<void> _save(Map<String, Object?> c) => _hub.savePlace(place.id, c);

  Future<void> _editText({
    required String title,
    required String key,
    String? current,
    int maxLines = 4,
  }) async {
    final c = TextEditingController(text: current ?? '');
    final ok = await PrismSheet.show<bool>(
      context: context,
      title: title,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrismTextField(
              controller: c,
              autofocus: true,
              minLines: 1,
              maxLines: maxLines,
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    final v = c.text.trim();
    c.dispose();
    if (ok == true) await _save({key: v.isEmpty ? null : v});
  }

  List<String> _toggle(List<String> list, String v) {
    final s = [...list];
    s.contains(v) ? s.remove(v) : s.add(v);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = ref.watch(placeMetaProvider(place.id));
    final settings = ref.watch(locationSettingsProvider);
    final active = ref.watch(activeLocationSessionProvider);
    final here = active?.locationId == place.id;
    final accent = placeAccent(context, place, meta);
    final sessions =
        (ref.watch(locationSessionsProvider).value ?? const <LocationSession>[])
            .where((s) => s.locationId == place.id)
            .toList();
    final visitMetas = ref.watch(visitMetaMapProvider);
    final links = ref.watch(visitLinksProvider);
    final members =
        ref.watch(userVisibleAllMemberListProvider).value ?? const <Member>[];
    final byMember = {for (final m in members) m.id: m};
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final now = DateTime.now();
    final total = sessions.fold<Duration>(
      Duration.zero,
      (a, s) => a + s.durationAt(now),
    );
    final avg = sessions.isEmpty ? Duration.zero : total ~/ sessions.length;

    // Headmates linked by hand, and those with overlapping fronting records.
    final linked = <String, int>{};
    final overlapped = <String, int>{};
    for (final s in sessions) {
      for (final id in visitMetas[s.id]?.headmates ?? const <String>[]) {
        linked[id] = (linked[id] ?? 0) + 1;
      }
      for (final id in links[s.id]?.fronters ?? const <String>{}) {
        overlapped[id] = (overlapped[id] ?? 0) + 1;
      }
    }

    final banner = meta.banner;
    final rels = ref.watch(relsProvider);
    final habits = ref.watch(habitsProvider).value ?? const <Habit>[];
    final books =
        ref.watch(trackerKindProvider(TrackerKind.scrapBook)).value ??
        const <TrackerRecord>[];
    final scrapbook = books.firstWhereOrNull((b) => b.id == meta.scrapbookId);
    final scrapOn = ref.watch(featureEnabledProvider('scrapbook'));

    Widget section(
      String title,
      IconData icon,
      List<Widget> children, {
      bool open = false,
    }) => PrismExpandableSection(
      title: Text(title),
      leading: Icon(icon, size: 20),
      initiallyExpanded: open,
      margin: const EdgeInsets.only(bottom: 8),
      contentSpacing: 0,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ],
    );

    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(t, style: theme.textTheme.labelLarge),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + NavBarInset.of(context)),
      children: [
        // ── Header ──
        PrismSurface(
          padding: EdgeInsets.zero,
          accentColor: here ? accent : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(PrismTokens.radiusMedium),
                ),
                child: SizedBox(
                  height: banner != null ? 150 : 56,
                  child: banner != null
                      ? PrismMediaView(id: banner)
                      : ColoredBox(color: accent.withValues(alpha: 0.18)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Row(
                  children: [
                    PlaceGlyph(place: place, meta: meta, size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              CategoryChip(categoryId: meta.categoryId),
                              if (here)
                                Text(
                                  tr(context, '● You’re here', '● Estás aquí'),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: accent,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    PrismIconButton(
                      icon: place.isFavorite
                          ? PhosphorIcons.star(PhosphorIconsStyle.fill)
                          : PhosphorIcons.star(),
                      color: place.isFavorite ? accent : null,
                      tooltip: tr(context, 'Favourite', 'Favorito'),
                      onPressed: () => ref
                          .read(locationsNotifierProvider.notifier)
                          .saveLocation(
                            place.copyWith(isFavorite: !place.isFavorite),
                          ),
                    ),
                  ],
                ),
              ),
              if (meta.description != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(
                    meta.description!,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: PrismButton(
                        label: here
                            ? tr(context, 'End visit', 'Terminar visita')
                            : tr(context, 'I’m here now', 'Estoy aquí'),
                        icon: here
                            ? PhosphorIcons.stop()
                            : PhosphorIcons.mapPin(),
                        tone: PrismButtonTone.filled,
                        expanded: true,
                        onPressed: () {
                          final n = ref.read(
                            locationsNotifierProvider.notifier,
                          );
                          here ? n.stopSession() : n.startSession(place.id);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (sessions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              tr(
                context,
                '${sessions.length} ${sessions.length == 1 ? 'visit' : 'visits'} · ${shortDuration(total)} in total · usually ${shortDuration(avg)}',
                '${sessions.length} ${sessions.length == 1 ? 'visita' : 'visitas'} · ${shortDuration(total)} en total · normalmente ${shortDuration(avg)}',
              ),
              style: muted,
            ),
          ),
        if (meta.hasCoords)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LocationMapView(
              height: 170,
              focusPlaceId: place.id,
              onOpenPlace: (_) {},
            ),
          ),

        // ── Appearance ──
        section(
          tr(context, 'Appearance', 'Apariencia'),
          PhosphorIcons.palette(),
          [
            label(tr(context, 'Banner', 'Banner')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: banner == null
                      ? tr(context, 'Add banner', 'Añadir banner')
                      : tr(context, 'Change', 'Cambiar'),
                  icon: PhosphorIcons.image(),
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final id = await PrismMedia.pickImage(
                      ref,
                      spec: PrismCropSpec.banner,
                    );
                    if (id != null) await _save({'banner': id});
                  },
                ),
                if (banner != null) ...[
                  PrismButton(
                    label: tr(context, 'Adjust crop', 'Ajustar recorte'),
                    icon: PhosphorIcons.crop(),
                    density: PrismControlDensity.compact,
                    onPressed: () async {
                      final id = await PrismMedia.recropImage(
                        ref,
                        banner,
                        spec: PrismCropSpec.banner,
                      );
                      if (id != null) await _save({'banner': id});
                    },
                  ),
                  PrismButton(
                    label: tr(context, 'Remove', 'Quitar'),
                    density: PrismControlDensity.compact,
                    onPressed: () => _save({'banner': null}),
                  ),
                ],
              ],
            ),
            label(tr(context, 'Icon', 'Icono')),
            Text(
              tr(
                context,
                'Pick an icon, or keep the emoji (change it in Edit).',
                'Elige un icono o deja el emoji (cámbialo en Editar).',
              ),
              style: muted,
            ),
            const SizedBox(height: 6),
            IconChoiceGrid(
              value: meta.icon,
              color: accent,
              onChanged: (k) => _save({'icon': meta.icon == k ? null : k}),
            ),
            label(tr(context, 'Accent colour', 'Color de acento')),
            ColorChoiceRow(
              value: parseAccent(meta.accentHex),
              onChanged: (v) => _save({
                'accent':
                    '#${(v & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
              }),
            ),
            label(tr(context, 'Description', 'Descripción')),
            PrismListRow(
              padding: EdgeInsets.zero,
              title: Text(
                meta.description ??
                    tr(context, 'Add a description', 'Añadir una descripción'),
                style: meta.description == null ? muted : null,
              ),
              trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
              onTap: () => _editText(
                title: tr(context, 'Description', 'Descripción'),
                key: 'description',
                current: meta.description,
              ),
            ),
          ],
          open: banner == null && meta.description == null,
        ),

        // ── Details ──
        section(tr(context, 'Details', 'Detalles'), PhosphorIcons.info(), [
          label(tr(context, 'Category', 'Categoría')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in settings.allCategories)
                PrismChip(
                  label: '${c.emoji} ${c.label(context)}',
                  selected: meta.categoryId == c.id,
                  onTap: () => _save({'category': c.id, 'folder': null}),
                ),
            ],
          ),
          label(tr(context, 'Folder', 'Carpeta')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PrismChip(
                label: tr(context, 'None', 'Ninguna'),
                selected: meta.folderId == null,
                onTap: () => _save({'folder': null}),
              ),
              for (final f in settings.folders.where(
                (f) => f.categoryId == meta.categoryId,
              ))
                PrismChip(
                  label: '🗂 ${f.name}',
                  selected: meta.folderId == f.id,
                  onTap: () => _save({'folder': f.id}),
                ),
            ],
          ),
          label(tr(context, 'Address', 'Dirección')),
          Text(
            place.address ??
                tr(
                  context,
                  'No address (optional)',
                  'Sin dirección (opcional)',
                ),
            style: place.address == null ? muted : theme.textTheme.bodyMedium,
          ),
          label(tr(context, 'Map position & radius', 'Posición y radio')),
          Text(
            meta.hasCoords
                ? tr(
                    context,
                    'Saved · detection radius ${meta.radius.round()} m',
                    'Guardada · radio ${meta.radius.round()} m',
                  )
                : tr(
                    context,
                    'Not set. Add it in Edit to show this place on the map.',
                    'Sin definir. Añádela en Editar para verlo en el mapa.',
                  ),
            style: theme.textTheme.bodyMedium,
          ),
          if (meta.hasCoords)
            Slider(
              value: meta.radius.clamp(50, 1000),
              min: 50,
              max: 1000,
              divisions: 19,
              label: '${meta.radius.round()} m',
              onChanged: (v) => _save({'radius': v.roundToDouble()}),
            ),
          const SizedBox(height: 6),
          PrismButton(
            label: tr(
              context,
              'Edit name, address & position',
              'Editar nombre, dirección y posición',
            ),
            icon: PhosphorIcons.pencilSimple(),
            density: PrismControlDensity.compact,
            onPressed: () => showLocationEditor(context, editing: place),
          ),
        ]),

        // ── Visits ──
        section(
          tr(context, 'Visit history', 'Historial de visitas'),
          PhosphorIcons.clockCounterClockwise(),
          [LocationTimelineView(placeId: place.id, embedded: true)],
          open: true,
        ),

        // ── Headmates ──
        section(tr(context, 'Headmates', 'Headmates'), PhosphorIcons.users(), [
          Text(
            tr(
              context,
              'From visits you linked by hand and fronting records that overlap visits here. Nothing is guessed.',
              'De visitas vinculadas a mano y registros de frente que coinciden. Nada se adivina.',
            ),
            style: muted,
          ),
          const SizedBox(height: 8),
          if (linked.isEmpty && overlapped.isEmpty)
            Text(tr(context, 'Nobody linked yet.', 'Nadie vinculado aún.')),
          for (final id in {...linked.keys, ...overlapped.keys})
            if (byMember[id] != null)
              PrismListRow(
                dense: true,
                padding: EdgeInsets.zero,
                leading: Text(
                  byMember[id]!.emoji,
                  style: const TextStyle(fontSize: 20),
                ),
                title: Text(locMemberName(ref, byMember[id]!)),
                subtitle: Text(
                  [
                    if (linked[id] != null)
                      tr(
                        context,
                        'linked to ${linked[id]} visits',
                        'vinculado a ${linked[id]} visitas',
                      ),
                    if (overlapped[id] != null)
                      tr(
                        context,
                        'fronting during ${overlapped[id]}',
                        'al frente en ${overlapped[id]}',
                      ),
                  ].join(' · '),
                ),
              ),
        ]),

        // ── Comfort ──
        section(tr(context, 'Comfort', 'Comodidad'), PhosphorIcons.heart(), [
          label(
            tr(context, 'How comfortable it feels', 'Qué tan cómodo se siente'),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 1; i <= 5; i++)
                PrismChip(
                  label: ['😣', '😕', '😐', '🙂', '😌'][i - 1],
                  selected: meta.comfort == i,
                  onTap: () => _save({'comfort': meta.comfort == i ? null : i}),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              context,
              'Your own rating, if you want one. Tap again to clear.',
              'Tu propia valoración, si quieres. Toca otra vez para quitarla.',
            ),
            style: muted,
          ),
          label(tr(context, 'Sensory notes', 'Notas sensoriales')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, en, es) in locationSensoryTags)
                PrismChip(
                  label: tr(context, en, es),
                  selected: meta.sensory.contains(k),
                  onTap: () {
                    final l = _toggle(meta.sensory, k);
                    _save({'sensory': l.isEmpty ? null : l});
                  },
                ),
            ],
          ),
          label(tr(context, 'Notes', 'Notas')),
          PrismListRow(
            padding: EdgeInsets.zero,
            title: Text(
              meta.comfortNotes ??
                  tr(context, 'What helps here?', '¿Qué ayuda aquí?'),
              style: meta.comfortNotes == null ? muted : null,
            ),
            trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
            onTap: () => _editText(
              title: tr(context, 'Comfort notes', 'Notas de comodidad'),
              key: 'comfortNotes',
              current: meta.comfortNotes,
            ),
          ),
        ]),

        // ── Memories ──
        section(tr(context, 'Memories', 'Recuerdos'), PhosphorIcons.images(), [
          label(tr(context, 'Photos', 'Fotos')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in meta.photos)
                GestureDetector(
                  onLongPress: () async {
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(
                        context,
                        'Remove this photo?',
                        '¿Quitar esta foto?',
                      ),
                      confirmLabel: tr(context, 'Remove', 'Quitar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) {
                      final l = [...meta.photos]..remove(id);
                      await _save({'photos': l.isEmpty ? null : l});
                    }
                  },
                  child: ClipRRect(
                    borderRadius: prismCorners(context, 12),
                    child: PrismMediaView(id: id, width: 92, height: 92),
                  ),
                ),
              InkWell(
                borderRadius: prismCorners(context, 12),
                onTap: () async {
                  final ids = await PrismMedia.pickImages(ref);
                  if (ids.isNotEmpty) {
                    await _save({
                      'photos': [...meta.photos, ...ids],
                    });
                  }
                },
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    borderRadius: prismCorners(context, 12),
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                  ),
                  child: Icon(PhosphorIcons.plus()),
                ),
              ),
            ],
          ),
          if (meta.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(
                  context,
                  'Long-press a photo to remove it.',
                  'Mantén pulsada una foto para quitarla.',
                ),
                style: muted,
              ),
            ),
          if (scrapOn) ...[
            label(tr(context, 'Scrapbook', 'Álbum')),
            if (scrapbook != null)
              PrismListRow(
                padding: EdgeInsets.zero,
                leading: Icon(PhosphorIcons.book()),
                title: Text(
                  scrapbook.title.isEmpty
                      ? tr(context, 'Scrapbook', 'Álbum')
                      : scrapbook.title,
                ),
                showChevron: true,
                onTap: () => context.push('/scrapbook/book/${scrapbook.id}'),
              ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in books.take(12))
                  PrismChip(
                    label: b.title.isEmpty
                        ? tr(context, 'Untitled', 'Sin título')
                        : b.title,
                    selected: meta.scrapbookId == b.id,
                    onTap: () => _save({
                      'scrapbook': meta.scrapbookId == b.id ? null : b.id,
                    }),
                  ),
                if (books.isEmpty)
                  Text(
                    tr(context, 'No scrapbooks yet.', 'Aún no hay álbumes.'),
                    style: muted,
                  ),
              ],
            ),
          ],
          label(tr(context, 'Journal', 'Diario')),
          PrismListRow(
            padding: EdgeInsets.zero,
            title: Text(
              meta.journal ??
                  tr(
                    context,
                    'Write about this place',
                    'Escribe sobre este lugar',
                  ),
              style: meta.journal == null ? muted : null,
            ),
            trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
            onTap: () => _editText(
              title: tr(context, 'Place journal', 'Diario del lugar'),
              key: 'journal',
              current: meta.journal,
              maxLines: 12,
            ),
          ),
        ]),

        // ── People ──
        if (rels.isNotEmpty)
          section(
            tr(context, 'People', 'Personas'),
            PhosphorIcons.handshake(),
            [
              Text(
                tr(
                  context,
                  'People you associate with this place.',
                  'Personas que asocias con este lugar.',
                ),
                style: muted,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in rels.where((r) => !r.internal).take(40))
                    PrismChip(
                      label: r.otherName ?? r.title,
                      selected: meta.people.contains(r.id),
                      onTap: () {
                        final l = _toggle(meta.people, r.id);
                        _save({'people': l.isEmpty ? null : l});
                      },
                    ),
                ],
              ),
            ],
          ),

        // ── Automation ──
        section(
          tr(context, 'Automation', 'Automatización'),
          PhosphorIcons.lightning(),
          [
            PrismSwitchRow(
              padding: EdgeInsets.zero,
              title: tr(
                context,
                'Auto-detect this place',
                'Detectar este lugar',
              ),
              subtitle: meta.hasCoords
                  ? tr(
                      context,
                      'Used when automatic logging is on in Settings.',
                      'Se usa con el registro automático activado.',
                    )
                  : tr(
                      context,
                      'Needs a map position first.',
                      'Necesita una posición primero.',
                    ),
              value: meta.autoDetect && meta.hasCoords,
              enabled: meta.hasCoords,
              onChanged: (v) => _save({'autoDetect': v}),
            ),
            label(tr(context, 'Minimum stay here', 'Estancia mínima aquí')),
            Wrap(
              spacing: 6,
              children: [
                PrismChip(
                  label: tr(context, 'Default', 'Por defecto'),
                  selected: meta.minStayMinutes == null,
                  onTap: () => _save({'minStay': null}),
                ),
                for (final m in const [0, 2, 5, 10, 20, 30])
                  PrismChip(
                    label: '$m min',
                    selected: meta.minStayMinutes == m,
                    onTap: () => _save({'minStay': m}),
                  ),
              ],
            ),
            label(
              tr(
                context,
                'Confirm before saving',
                'Confirmar antes de guardar',
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                PrismChip(
                  label: tr(context, 'Default', 'Por defecto'),
                  selected: meta.confirm == null,
                  onTap: () => _save({'confirm': null}),
                ),
                PrismChip(
                  label: tr(context, 'Always ask', 'Preguntar siempre'),
                  selected: meta.confirm == true,
                  onTap: () => _save({'confirm': true}),
                ),
                PrismChip(
                  label: tr(context, 'Never ask', 'No preguntar'),
                  selected: meta.confirm == false,
                  onTap: () => _save({'confirm': false}),
                ),
              ],
            ),
            label(tr(context, 'When you arrive', 'Al llegar')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es) in locationAutomationActions)
                  PrismChip(
                    label: tr(context, en, es),
                    selected: meta.arriveActions.contains(k),
                    onTap: () {
                      final l = _toggle(meta.arriveActions, k);
                      _save({'arrive': l.isEmpty ? null : l});
                    },
                  ),
              ],
            ),
            label(tr(context, 'When you leave', 'Al salir')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, en, es) in locationAutomationActions.where(
                  (a) => a.$1 != 'welcome',
                ))
                  PrismChip(
                    label: tr(context, en, es),
                    selected: meta.leaveActions.contains(k),
                    onTap: () {
                      final l = _toggle(meta.leaveActions, k);
                      _save({'leave': l.isEmpty ? null : l});
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                context,
                'These show up as shortcuts when a visit starts or ends. They never assume a switch or a feeling.',
                'Aparecen como atajos al empezar o terminar una visita. Nunca suponen un cambio ni un sentimiento.',
              ),
              style: muted,
            ),
            label(tr(context, 'Welcome message', 'Mensaje de bienvenida')),
            PrismListRow(
              padding: EdgeInsets.zero,
              title: Text(
                meta.greeting ??
                    tr(
                      context,
                      'e.g. “Welcome back. Water’s in the kitchen.”',
                      'p. ej. «Bienvenide. El agua está en la cocina.»',
                    ),
                style: meta.greeting == null ? muted : null,
              ),
              trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
              onTap: () => _editText(
                title: tr(context, 'Welcome message', 'Mensaje de bienvenida'),
                key: 'greeting',
                current: meta.greeting,
                maxLines: 3,
              ),
            ),
            label(tr(context, 'Arrival reminder', 'Recordatorio al llegar')),
            PrismListRow(
              padding: EdgeInsets.zero,
              title: Text(
                meta.arrivalReminder ??
                    tr(
                      context,
                      'e.g. “Take meds”, “Charge headphones”',
                      'p. ej. «Tomar medicación»',
                    ),
                style: meta.arrivalReminder == null ? muted : null,
              ),
              trailing: Icon(PhosphorIcons.pencilSimple(), size: 18),
              onTap: () => _editText(
                title: tr(
                  context,
                  'Arrival reminder',
                  'Recordatorio al llegar',
                ),
                key: 'reminder',
                current: meta.arrivalReminder,
                maxLines: 3,
              ),
            ),
            if (habits.isNotEmpty) ...[
              label(
                tr(
                  context,
                  'Habits to remind you of here',
                  'Hábitos que recordar aquí',
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final h in habits.take(30))
                    PrismChip(
                      label: '${h.icon ?? ''} ${h.name}'.trim(),
                      selected: meta.habitIds.contains(h.id),
                      onTap: () {
                        final l = _toggle(meta.habitIds, h.id);
                        _save({'habits': l.isEmpty ? null : l});
                      },
                    ),
                ],
              ),
            ],
          ],
        ),

        // ── Privacy ──
        section(tr(context, 'Privacy', 'Privacidad'), PhosphorIcons.lock(), [
          PrismSwitchRow(
            padding: EdgeInsets.zero,
            title: tr(context, 'Hide address', 'Ocultar dirección'),
            subtitle: tr(
              context,
              'Keeps it off cards and lists.',
              'No aparece en tarjetas ni listas.',
            ),
            value: meta.hideAddress,
            onChanged: (v) => _save({'hideAddress': v ? true : null}),
          ),
          PrismSwitchRow(
            padding: EdgeInsets.zero,
            title: tr(
              context,
              'Never track this place',
              'No rastrear nunca este lugar',
            ),
            subtitle: tr(
              context,
              'No geofence, even when automatic logging is on.',
              'Sin geocerca, aunque el registro automático esté activado.',
            ),
            value: meta.excludeTracking,
            onChanged: (v) => _save({'excludeTracking': v ? true : null}),
          ),
          label(tr(context, 'Keep visits here for', 'Conservar visitas aquí')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PrismChip(
                label: tr(context, 'Default', 'Por defecto'),
                selected: meta.retentionDays == null,
                onTap: () => _save({'retention': null}),
              ),
              for (final d in const [7, 30, 90, 365])
                PrismChip(
                  label: tr(context, '$d days', '$d días'),
                  selected: meta.retentionDays == d,
                  onTap: () => _save({'retention': d}),
                ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        PrismButton(
          label: tr(context, 'Delete place', 'Eliminar lugar'),
          icon: PhosphorIcons.trash(),
          tone: PrismButtonTone.destructive,
          onPressed: () async {
            final keep = await PrismDialog.confirm(
              context: context,
              title: tr(
                context,
                'Delete “${place.name}”?',
                '¿Eliminar «${place.name}»?',
              ),
              message: tr(
                context,
                'Keep its ${sessions.length} visits in your history (shown as “Deleted place”), or delete them too?',
                '¿Conservar sus ${sessions.length} visitas (como «Lugar eliminado») o borrarlas también?',
              ),
              confirmLabel: tr(context, 'Keep visits', 'Conservar visitas'),
              cancelLabel: tr(context, 'Cancel', 'Cancelar'),
            );
            if (!context.mounted) return;
            var history = false;
            if (!keep) {
              history = await PrismDialog.confirm(
                context: context,
                title: tr(
                  context,
                  'Delete place and its visits?',
                  '¿Eliminar lugar y visitas?',
                ),
                confirmLabel: tr(context, 'Delete all', 'Eliminar todo'),
                cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                destructive: true,
              );
              if (!history) return;
            }
            await _hub.deletePlace(place.id, history: history);
            if (context.mounted) context.pop();
          },
        ),
      ],
    );
  }
}

int? parseAccent(String? hex) {
  final h = (hex ?? '').replaceFirst('#', '');
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : 0xFF000000 | v;
}
