import 'dart:async';

// The page for one journal entry: text, details, versions, reflections and
// actions.
import 'package:flutter/services.dart';
import 'package:prism_plurality/features/health/hub/health_lock.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_settings.dart';
import 'package:prism_plurality/features/journal/jx/jx_share.dart';
import 'package:prism_plurality/features/journal/jx/jx_widgets.dart';
import 'package:prism_plurality/features/links/models/record_ref.dart';
import 'package:prism_plurality/features/links/widgets/related_records.dart';
import 'package:prism_plurality/features/mood/widgets/mood_level.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

Future<void> showJxEntry(BuildContext context, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => JxEntryPage(id: id, scroll: scroll),
);

class JxEntryPage extends ConsumerStatefulWidget {
  const JxEntryPage({super.key, required this.id, this.scroll});
  final String id;
  final ScrollController? scroll;

  @override
  ConsumerState<JxEntryPage> createState() => _JxEntryPageState();
}

class _JxEntryPageState extends ConsumerState<JxEntryPage> {
  bool _unlocked = false;
  bool _cwShown = false;

  @override
  Widget build(BuildContext context) {
    final es = jxEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final e = ref.watch(jxAllEntriesProvider).where((x) => x.id == widget.id).firstOrNull;
    if (e == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: EmptyState(
          icon: const Icon(Icons.menu_book_outlined),
          title: tr(context, 'This entry no longer exists', 'Esta entrada ya no existe'),
          subtitle: '',
        ),
      );
    }
    if (e.locked && !_unlocked) {
      return HealthLockGate(showBack: true, onUnlocked: () => setState(() => _unlocked = true));
    }
    final s = ref.watch(jxSettingsProvider);
    final type = ref.watch(jxTypesProvider).where((x) => x.id == e.type).firstOrNull;
    final members = ref.watch(jxMembersProvider);
    final cols = {for (final c in ref.watch(jxItemsProvider(JxKind.collection))) c.id: c};
    final reflections = [
      for (final r in ref.watch(jxReflectionsProvider))
        if (r.links.contains(e.id)) r,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final a = ref.read(jxActionsProvider);
    final font = e.f['font'] as String?;
    jxLoadFont(font);
    final chips = <String>[
      if (type != null) '${type.emoji} ${type.label(es)}',
      if (e.weather != null)
        '${jxWeather.where((w) => w.id == e.weather).firstOrNull?.emoji ?? ''} ${jxLabel(jxWeather, e.weather!, es)}',
      if (e.location != null) '📍 ${e.location}',
      if (e.intensity != null) '${tr(context, 'Intensity', 'Intensidad')} ${e.intensity}/5',
      if (e.energy != null) '⚡ ${e.energy}/5',
      for (final x in e.activities)
        '${jxActivities.where((o) => o.id == x).firstOrNull?.emoji ?? ''} ${jxLabel(jxActivities, x, es)}',
      for (final x in e.sensations)
        '${jxSensations.where((o) => o.id == x).firstOrNull?.emoji ?? ''} ${jxLabel(jxSensations, x, es)}',
      for (final x in e.wellbeing)
        '${jxWellbeing.where((o) => o.id == x).firstOrNull?.emoji ?? ''} ${jxLabel(jxWellbeing, x, es)}',
      for (final p in e.people) '👤 $p',
      for (final c in e.collections)
        if (cols[c] != null) '${cols[c]!.emoji ?? '📁'} ${cols[c]!.name}',
      for (final kv in e.custom.entries) '${kv.key}: ${kv.value}',
    ];
    final hideBody = e.cw != null && !_cwShown;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              PrismIconButton(
                icon: Icons.close,
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Spacer(),
              PrismIconButton(
                icon: e.favorite ? Icons.star : Icons.star_border,
                tooltip: tr(context, 'Favorite', 'Favorita'),
                onPressed: () => a.favorite(e.r, !e.favorite),
              ),
              PrismIconButton(
                icon: Icons.edit_outlined,
                tooltip: tr(context, 'Edit', 'Editar'),
                onPressed: () => showJxEditor(context, editing: e.r),
              ),
              PrismPopupMenu<String>(
                icon: Icons.more_vert,
                items: [
                  PrismMenuItem(
                    value: 'pin',
                    label: e.pinned
                        ? tr(context, 'Unpin', 'Desfijar')
                        : tr(context, 'Pin to top', 'Fijar arriba'),
                    icon: Icons.push_pin_outlined,
                  ),
                  PrismMenuItem(
                    value: 'collections',
                    label: tr(context, 'Collections…', 'Colecciones…'),
                    icon: Icons.folder_outlined,
                  ),
                  PrismMenuItem(
                    value: 'reflect',
                    label: tr(context, 'Add reflection', 'Añadir reflexión'),
                    icon: Icons.self_improvement,
                  ),
                  PrismMenuItem(
                    value: 'mood',
                    label: tr(context, 'Mood check-in…', 'Registro de ánimo…'),
                    icon: Icons.mood_outlined,
                  ),
                  PrismMenuItem(
                    value: 'versions',
                    label: tr(context, 'Versions', 'Versiones'),
                    icon: Icons.history,
                  ),
                  PrismMenuItem(
                    value: 'dup',
                    label: tr(context, 'Duplicate', 'Duplicar'),
                    icon: Icons.copy_outlined,
                  ),
                  PrismMenuItem(
                    value: 'copy',
                    label: tr(context, 'Copy text', 'Copiar texto'),
                    icon: Icons.content_copy,
                  ),
                  PrismMenuItem(
                    value: 'share',
                    label: tr(context, 'Export / share…', 'Exportar / compartir…'),
                    icon: Icons.ios_share,
                  ),
                  PrismMenuItem(
                    value: 'private',
                    label: e.isPrivate
                        ? tr(context, 'Make not private', 'Quitar privada')
                        : tr(context, 'Make private', 'Hacer privada'),
                    icon: Icons.lock_outline,
                  ),
                  PrismMenuItem(
                    value: 'resurface',
                    label: e.noResurface
                        ? tr(context, 'Allow resurfacing', 'Permitir que reaparezca')
                        : tr(context, 'Never resurface', 'No volver a mostrar'),
                    icon: Icons.history_toggle_off,
                  ),
                  PrismMenuItem(
                    value: 'archive',
                    label: e.archived
                        ? tr(context, 'Unarchive', 'Desarchivar')
                        : tr(context, 'Archive', 'Archivar'),
                    icon: Icons.archive_outlined,
                  ),
                  PrismMenuItem(
                    value: 'delete',
                    label: tr(context, 'Move to Recently Deleted', 'Mover a Eliminadas'),
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ],
                onSelected: (v) async {
                  switch (v) {
                    case 'pin':
                      await a.pin(e.r, !e.pinned);
                    case 'collections':
                      if (context.mounted) await jxPickCollections(context, ref, e);
                    case 'reflect':
                      if (context.mounted) await jxAddReflection(context, ref, kind: 'entry', links: [e.id]);
                    case 'mood':
                      if (context.mounted) await jxLinkMood(context, ref, e.r);
                    case 'versions':
                      if (context.mounted) await _versions(context, e);
                    case 'dup':
                      await a.duplicate(e.r);
                      if (context.mounted) {
                        PrismToast.show(context, message: tr(context, 'Duplicated', 'Duplicada'));
                      }
                    case 'copy':
                      await Clipboard.setData(ClipboardData(text: '${e.title}\n\n${e.plain}'.trim()));
                      if (context.mounted) {
                        PrismToast.show(context, message: tr(context, 'Copied', 'Copiado'));
                      }
                    case 'share':
                      if (context.mounted) await jxShareEntries(context, ref, [e]);
                    case 'private':
                      await a.setPrivate(e.r, !e.isPrivate);
                    case 'resurface':
                      await a.setFlags(e.r, {'noResurface': e.noResurface ? null : true});
                    case 'archive':
                      await a.archive(e.r, !e.archived);
                    case 'delete':
                      await a.trash(e.r);
                      if (context.mounted) {
                        unawaited(Navigator.of(context).maybePop());
                        PrismToast.show(
                          context,
                          message: tr(context, 'Moved to Recently Deleted', 'Movida a Eliminadas'),
                        );
                      }
                  }
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              if (e.cover != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(height: 200, child: PrismMediaView(id: e.cover!)),
                  ),
                ),
              Row(
                children: [
                  JxAuthors(ids: e.authors, anonymous: e.anonymous, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.anonymous
                              ? tr(context, 'Anonymous', 'Anónimo')
                              : e.authors.isEmpty
                              ? tr(context, 'No author', 'Sin autor')
                              : e.authors.map((id) => jxMemberName(members, id, es)).join(', '),
                          style: theme.textTheme.labelLarge,
                        ),
                        Text(
                          jxDateLabel(context, e.at),
                          style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (e.mood != null) MoodFace(level: e.mood!, size: 34),
                ],
              ),
              const SizedBox(height: 14),
              if (e.title.isNotEmpty)
                Text(
                  e.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFamily: font,
                  ),
                ),
              if (e.prompt != null) ...[
                const SizedBox(height: 8),
                Text(
                  '💡 ${e.prompt}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (hideBody)
                PrismSurface(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('⚠️ ${e.cw}', style: theme.textTheme.titleSmall, textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      PrismButton(
                        label: tr(context, 'Show entry', 'Mostrar entrada'),
                        onPressed: () => setState(() => _cwShown = true),
                      ),
                    ],
                  ),
                )
              else
                JxRichBody(body: e.body, scale: s.editorScale, font: font),
              if (!hideBody && e.attached.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in e.attached)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: m.startsWith('audio:') ? 260 : 140,
                          height: m.startsWith('audio:') ? null : 140,
                          child: PrismMediaView(id: m),
                        ),
                      ),
                  ],
                ),
              ],
              if (chips.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final c in chips) PrismChip(label: c, selected: false, onTap: () {})],
                ),
              ],
              if (e.fronting.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  '${tr(context, 'Fronting', 'Al frente')}: ${e.fronting.map((id) => jxMemberName(members, id, es)).join(', ')}',
                  style: theme.textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
              if (e.tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  e.tags.map((t) => '#$t').join('  '),
                  style: theme.textTheme.labelLarge?.copyWith(color: cs.primary),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                tr(
                  context,
                  '${e.words} words · edited ${jxDateLabel(context, e.edited)}',
                  '${e.words} palabras · editada ${jxDateLabel(context, e.edited)}',
                ),
                style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              JxSectionTitle(
                tr(context, 'Reflections', 'Reflexiones'),
                trailing: PrismButton(
                  label: tr(context, 'Add', 'Añadir'),
                  icon: Icons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => jxAddReflection(context, ref, kind: 'entry', links: [e.id]),
                ),
              ),
              if (reflections.isEmpty)
                Text(
                  tr(
                    context,
                    'Revisit this later and add a reflection. The entry itself stays unchanged.',
                    'Vuelve más tarde y añade una reflexión. La entrada no cambia.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              for (final r in reflections) JxReflectionCard(reflection: r),
              RelatedRecordsSection(self: RecordRef(RecordRef.rec, e.id)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _versions(BuildContext context, JxEntry e) => PrismSheet.show<void>(
    context: context,
    title: tr(context, 'Versions', 'Versiones'),
    subtitle: tr(
      context,
      'Restoring keeps the current text as a version too.',
      'Restaurar guarda también el texto actual como versión.',
    ),
    builder: (ctx) {
      final h = e.history;
      if (h.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Text(tr(ctx, 'No earlier versions yet.', 'Aún no hay versiones anteriores.')),
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final v in h)
            PrismListRow(
              title: Text(v.title.isEmpty ? tr(ctx, 'Untitled', 'Sin título') : v.title),
              subtitle: Text(
                '${jxDateLabel(ctx, v.at)}\n${jxPlain(v.body ?? '').replaceAll('\n', ' ')}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: PrismButton(
                label: tr(ctx, 'Restore', 'Restaurar'),
                density: PrismControlDensity.compact,
                onPressed: () async {
                  await ref.read(jxActionsProvider).restoreVersion(e.r, v);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ),
        ],
      );
    },
  );
}

/// Lets the user put an entry in any number of collections.
Future<void> jxPickCollections(BuildContext context, WidgetRef ref, JxEntry e) => PrismSheet.show<void>(
  context: context,
  title: tr(context, 'Collections', 'Colecciones'),
  subtitle: tr(
    context,
    'An entry can be in several collections at once.',
    'Una entrada puede estar en varias colecciones a la vez.',
  ),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) {
      final cols = ref.watch(jxItemsProvider(JxKind.collection));
      final current = ref.watch(jxAllEntriesProvider).where((x) => x.id == e.id).firstOrNull ?? e;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in cols)
            PrismListRow(
              leading: Text(c.emoji ?? '📁', style: const TextStyle(fontSize: 22)),
              title: Text(c.name),
              trailing: Icon(current.collections.contains(c.id) ? Icons.check_circle : Icons.circle_outlined),
              onTap: () => ref.read(jxActionsProvider).toggleCollection(current.r, c.id),
            ),
          PrismListRow(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: Text(tr(ctx, 'New collection', 'Nueva colección')),
            onTap: () async {
              final id = await jxEditCollection(ctx, ref);
              if (id != null) await ref.read(jxActionsProvider).toggleCollection(current.r, id);
            },
          ),
        ],
      );
    },
  ),
);

/// Creates or edits a collection (journal or dream). Returns its id.
Future<String?> jxEditCollection(
  BuildContext context,
  WidgetRef ref, {
  JxItem? editing,
  String kind = JxKind.collection,
  String? parentId,
}) async {
  final name = TextEditingController(text: editing?.name ?? '');
  final notes = TextEditingController(text: editing?.notes ?? '');
  final emoji = TextEditingController(text: editing?.emoji ?? '📁');
  var isPrivate = editing?.isPrivate ?? false;
  var parent = editing?.parent ?? parentId;
  String? cover = editing?.cover;
  final all = ref.read(jxItemsProvider(kind)).where((c) => c.id != editing?.id).toList();
  final ok = await PrismSheet.show<bool>(
    context: context,
    title: editing == null
        ? tr(context, 'New collection', 'Nueva colección')
        : tr(context, 'Edit collection', 'Editar colección'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                child: PrismTextField(controller: emoji, labelText: 'Emoji', textAlign: TextAlign.center),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrismTextField(
                  controller: name,
                  labelText: tr(ctx, 'Name', 'Nombre'),
                  autofocus: editing == null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          PrismTextField(controller: notes, labelText: tr(ctx, 'Description', 'Descripción'), maxLines: 3),
          const SizedBox(height: 8),
          PrismSelect<String>(
            labelText: tr(ctx, 'Inside folder', 'Dentro de la carpeta'),
            value: parent ?? '',
            items: [
              PrismSelectItem(value: '', label: tr(ctx, 'Top level', 'Nivel superior')),
              for (final c in all) PrismSelectItem(value: c.id, label: '${c.emoji ?? '📁'} ${c.name}'),
            ],
            onChanged: (v) => set(() => parent = (v ?? '').isEmpty ? null : v),
          ),
          PrismSwitchRow(
            title: tr(ctx, 'Private', 'Privada'),
            value: isPrivate,
            onChanged: (v) => set(() => isPrivate = v),
          ),
          Row(
            children: [
              PrismButton(
                label: cover == null
                    ? tr(ctx, 'Cover image', 'Portada')
                    : tr(ctx, 'Change cover', 'Cambiar portada'),
                icon: Icons.image_outlined,
                onPressed: () async {
                  final id = await PrismMedia.pickImage(ref);
                  if (id != null) set(() => cover = id);
                },
              ),
              if (cover != null) ...[
                const SizedBox(width: 8),
                PrismButton(label: tr(ctx, 'Remove', 'Quitar'), onPressed: () => set(() => cover = null)),
              ],
            ],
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
  String? id;
  if (ok == true && name.text.trim().isNotEmpty) {
    final a = ref.read(jxActionsProvider);
    final fields = {'emoji': emoji.text.trim().isEmpty ? null : emoji.text.trim(), 'cover': cover};
    if (editing == null) {
      id = (await a.createItem(
        kind,
        name.text,
        notes: notes.text,
        parentId: parent,
        isPrivate: isPrivate,
        fields: fields,
        sortOrder: all.length,
      )).id;
    } else {
      await a.save(
        editing.r
            .copyWith(title: name.text.trim(), body: notes.text, parentId: parent, isPrivate: isPrivate)
            .withFields(fields),
      );
      id = editing.id;
    }
  }
  name.dispose();
  notes.dispose();
  emoji.dispose();
  return id;
}

/// Writes a reflection. [links] are the entries or dreams it is about;
/// they are never changed.
Future<void> jxAddReflection(
  BuildContext context,
  WidgetRef ref, {
  required String kind,
  List<String> links = const [],
  JxReflection? editing,
}) async {
  final text = TextEditingController(text: editing?.body ?? '');
  final title = TextEditingController(text: editing?.title ?? '');
  var k = editing?.kind ?? kind;
  var isPrivate = editing?.isPrivate ?? false;
  final qs = jxReflectionQuestions[k] ?? const [];
  final ok = await PrismSheet.show<bool>(
    context: context,
    title: editing == null
        ? tr(context, 'New reflection', 'Nueva reflexión')
        : tr(context, 'Edit reflection', 'Editar reflexión'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in jxReflectionKinds)
                PrismChip(
                  label: '${o.emoji} ${o.label(jxEs(ctx))}',
                  selected: k == o.id,
                  onTap: () => set(() => k = o.id),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final q in (jxReflectionQuestions[k] ?? qs))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: InkWell(
                onTap: () => text.text = '${text.text}${text.text.isEmpty ? '' : '\n\n'}**$q**\n',
                child: Text('💭 $q', style: Theme.of(ctx).textTheme.bodySmall),
              ),
            ),
          const SizedBox(height: 6),
          PrismTextField(controller: title, labelText: tr(ctx, 'Title (optional)', 'Título (opcional)')),
          const SizedBox(height: 8),
          PrismTextField(
            controller: text,
            labelText: tr(ctx, 'Reflection', 'Reflexión'),
            minLines: 4,
            maxLines: 10,
            autofocus: true,
          ),
          PrismSwitchRow(
            title: tr(ctx, 'Private', 'Privada'),
            value: isPrivate,
            onChanged: (v) => set(() => isPrivate = v),
          ),
          const SizedBox(height: 8),
          PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    ),
  );
  if (ok == true && text.text.trim().isNotEmpty) {
    final a = ref.read(jxActionsProvider);
    if (editing == null) {
      final now = DateTime.now();
      final (from, to) = switch (k) {
        'weekly' => (now.subtract(Duration(days: now.weekday - 1)), now),
        'monthly' => (DateTime(now.year, now.month), now),
        'yearly' => (DateTime(now.year), now),
        _ => (null, null),
      };
      await a.addReflection(
        kind: k,
        body: text.text,
        title: title.text,
        links: links,
        author: currentFronterId(ref),
        isPrivate: isPrivate,
        from: from,
        to: to,
      );
    } else {
      await a.save(
        editing.r.copyWith(title: title.text.trim(), body: text.text, isPrivate: isPrivate).withFields({
          'rk': k,
        }),
      );
    }
  }
  text.dispose();
  title.dispose();
}

class JxReflectionCard extends ConsumerWidget {
  const JxReflectionCard({super.key, required this.reflection, this.showLinks = false});
  final JxReflection reflection;
  final bool showLinks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = reflection;
    final es = jxEs(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final members = ref.watch(jxMembersProvider);
    final kind = jxReflectionKinds.where((k) => k.id == r.kind).firstOrNull;
    final a = ref.read(jxActionsProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PrismSurface(
        padding: const EdgeInsets.all(12),
        onTap: () => jxAddReflection(context, ref, kind: r.kind, editing: r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                JxAuthors(ids: [?r.author], size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [
                      if (kind != null) '${kind.emoji} ${kind.label(es)}',
                      if (r.author != null) jxMemberName(members, r.author!, es),
                      jxDateLabel(context, r.at),
                    ].join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                if (r.isPrivate) Icon(Icons.lock_outline, size: 14, color: cs.onSurfaceVariant),
                PrismPopupMenu<String>(
                  icon: Icons.more_horiz,
                  items: [
                    PrismMenuItem(
                      value: 'fav',
                      label: r.favorite
                          ? tr(context, 'Unfavorite', 'Quitar favorita')
                          : tr(context, 'Favorite', 'Favorita'),
                      icon: Icons.star_border,
                    ),
                    PrismMenuItem(
                      value: 'resurface',
                      label: r.noResurface
                          ? tr(context, 'Allow resurfacing', 'Permitir que reaparezca')
                          : tr(context, 'Never resurface', 'No volver a mostrar'),
                      icon: Icons.history_toggle_off,
                    ),
                    PrismMenuItem(
                      value: 'delete',
                      label: tr(context, 'Delete', 'Eliminar'),
                      icon: Icons.delete_outline,
                      destructive: true,
                    ),
                  ],
                  onSelected: (v) async {
                    switch (v) {
                      case 'fav':
                        await a.setFlags(r.r, {'fav': r.favorite ? null : true});
                      case 'resurface':
                        await a.setFlags(r.r, {'noResurface': r.noResurface ? null : true});
                      case 'delete':
                        final ok = await PrismDialog.confirm(
                          context: context,
                          title: tr(context, 'Delete this reflection?', '¿Eliminar esta reflexión?'),
                          confirmLabel: tr(context, 'Delete', 'Eliminar'),
                          cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                          destructive: true,
                        );
                        if (ok) await a.purge(r.id);
                    }
                  },
                ),
              ],
            ),
            if (r.title.isNotEmpty)
              Text(r.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            JxRichBody(body: r.body),
            if (showLinks && r.links.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr(context, 'About ${r.links.length} item(s)', 'Sobre ${r.links.length} elemento(s)'),
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
