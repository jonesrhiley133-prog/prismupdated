import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart' show HmLabel, HmSheetBar;
import 'package:prism_plurality/features/lost_found/lost_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/social/widgets/post_card.dart' show askText;
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

Map<String, Member> _membersById(WidgetRef ref) => {for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m};

/// "5m ago", "3h ago", "yesterday", or a date.
String lostWhen(BuildContext c, DateTime at, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = n.difference(at);
  if (d.inMinutes < 1) return tr(c, 'just now', 'ahora mismo');
  if (d.inMinutes < 60) return tr(c, '${d.inMinutes}m ago', 'hace ${d.inMinutes} min');
  if (d.inHours < 24) return tr(c, '${d.inHours}h ago', 'hace ${d.inHours} h');
  if (d.inDays < 2) return tr(c, 'yesterday', 'ayer');
  if (d.inDays < 7) return tr(c, '${d.inDays} days ago', 'hace ${d.inDays} días');
  return DateFormat.MMMd(c.dateLocale).format(at);
}

/// The Lost & found page, as a nav tab or pushed.
class LostFoundScreen extends ConsumerWidget {
  const LostFoundScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Lost & found', 'Objetos perdidos'),
        subtitle: tr(context, 'Where did we put it?', '¿Dónde lo dejamos?'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: const ClampedBody(child: LostFoundView()),
    );
  }
}

Future<void> openLostFound(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const LostFoundScreen()));

class LostFoundView extends ConsumerStatefulWidget {
  const LostFoundView({super.key});
  @override
  ConsumerState<LostFoundView> createState() => _LostFoundViewState();
}

class _LostFoundViewState extends ConsumerState<LostFoundView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final items = ref.watch(lostItemsProvider);
    final spots = ref.watch(lostSpotsByItemProvider);
    final members = _membersById(ref);
    final q = _search.text.trim();
    final shown = searchLost(items, spots, q, names: {for (final m in members.values) m.id: m.name});
    final missing = q.isEmpty ? [for (final i in shown) if (i.missing) i] : const <LostItem>[];
    final rest = q.isEmpty ? [for (final i in shown) if (!i.missing) i] : shown;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
      children: [
        HubSearchField(
          controller: _search,
          hint: tr(context, 'Search: keys, blue bag, Ivy…', 'Buscar: llaves, bolso azul, Ivy…'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        HubDashedButton(
          label: tr(context, 'Put something down', 'Dejé algo en un sitio'),
          icon: PhosphorIcons.mapPin(),
          onTap: () => showLostPut(context, name: q.isEmpty ? null : q),
        ),
        if (items.isEmpty) ...[
          const SizedBox(height: 24),
          Text(
            tr(
              context,
              'When someone puts something down — keys, meds, a charger — note where. Anyone can find it later, even after a switch.',
              'Cuando alguien deje algo —llaves, medicinas, un cargador— anota dónde. Cualquiera podrá encontrarlo luego, incluso después de un cambio.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
        if (missing.isNotEmpty) ...[
          HmLabel(tr(context, 'Still looking', 'Aún buscando')),
          for (final i in missing) _ItemTile(item: i, spots: spots[i.id] ?? const [], members: members),
        ],
        if (rest.isNotEmpty) ...[
          HmLabel(q.isEmpty ? tr(context, 'Everything', 'Todo') : tr(context, 'Found ${rest.length}', '${rest.length} resultados')),
          for (final i in rest) _ItemTile(item: i, spots: spots[i.id] ?? const [], members: members),
        ],
        if (q.isNotEmpty && shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              tr(context, 'Nothing matches “$q” yet.', 'Nada coincide con “$q”.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item, required this.spots, required this.members});
  final LostItem item;
  final List<LostSpot> spots;
  final Map<String, Member> members;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final last = spots.firstOrNull;
    final who = last?.by == null ? null : members[last!.by]?.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HubInset(
        onTap: () => showLostItem(context, item.id),
        child: Row(
          children: [
            _Badge(emoji: item.emoji, photo: item.photo ?? last?.photo, alert: item.missing),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  if (last == null)
                    Text(tr(context, 'No spot noted yet', 'Sin sitio anotado'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant))
                  else ...[
                    Text(
                      '${item.missing ? tr(context, 'Last seen: ', 'Visto por última vez: ') : '📍 '}${last.place.isEmpty ? '?' : last.place}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      [if (who != null) tr(context, 'by $who', 'por $who'), lostWhen(context, last.at)].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            Icon(PhosphorIcons.caretRight(), size: 16),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.emoji, this.photo, this.alert = false, this.size = 48});
  final String emoji;
  final String? photo;
  final bool alert;
  final double size;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: (alert ? cs.error : cs.primary).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: alert ? Border.all(color: cs.error, width: 1.5) : null,
      ),
      child: photo != null
          ? PrismMediaView(id: photo!, width: size, height: size)
          : Text(emoji, style: TextStyle(fontSize: size * 0.45)),
    );
  }
}

// ----------------------------------------------------------------- put it

/// Notes where something was put. With [itemId], it's that thing being
/// moved (or [found]); otherwise pick one or name something new.
Future<void> showLostPut(BuildContext context, {String? itemId, String? name, bool found = false}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _PutSheet(scroll: scroll, itemId: itemId, name: name, found: found),
    );

class _PutSheet extends ConsumerStatefulWidget {
  const _PutSheet({required this.scroll, this.itemId, this.name, this.found = false});
  final ScrollController scroll;
  final String? itemId;
  final String? name;
  final bool found;
  @override
  ConsumerState<_PutSheet> createState() => _PutSheetState();
}

class _PutSheetState extends ConsumerState<_PutSheet> {
  late final _name = TextEditingController(text: widget.name ?? '');
  final _place = TextEditingController();
  final _note = TextEditingController();
  String? _itemId;
  String _emoji = '📦';
  String? _by;
  bool _byTouched = false;
  String? _photo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _itemId = widget.itemId;
    final n = (widget.name ?? '').trim().toLowerCase();
    for (final (e, en, es) in lostCommonItems) {
      if (n == en.toLowerCase() || n == es.toLowerCase()) _emoji = e;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _canSave => !_saving && (_itemId != null || _name.text.trim().isNotEmpty) && (_place.text.trim().isNotEmpty || _photo != null);

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final n = ref.read(trackerNotifierProvider.notifier);
    var id = _itemId;
    if (id == null) {
      final item = await n.create(kind: LostKind.item, title: _name.text.trim(), fields: {'emoji': _emoji}, isPrivate: true);
      id = item.id;
    } else {
      final item = ref.read(lostItemsProvider).where((i) => i.id == id).firstOrNull;
      if (item != null && item.missing) await n.save(item.record.withFields({'missing': false}));
    }
    final by = _byTouched ? _by : (_by ?? ref.read(currentFronterProvider).value?.id);
    await n.create(
      kind: LostKind.spot,
      parentId: id,
      title: _place.text.trim(),
      body: _note.text.trim(),
      memberId: by,
      occurredAt: DateTime.now(),
      fields: {if (_photo != null) 'photo': _photo, if (widget.found) 'found': true},
      isPrivate: true,
    );
    if (!mounted) return;
    PrismToast.success(context, message: widget.found ? tr(context, 'Found it! 🎉', '¡Encontrado! 🎉') : tr(context, 'Noted', 'Anotado'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(lostItemsProvider);
    final places = knownLostPlaces(ref.watch(lostSpotsProvider));
    final fronter = ref.watch(currentFronterProvider).value;
    final typed = _name.text.trim().toLowerCase();
    final matches = [for (final i in items) if (typed.isEmpty || i.name.toLowerCase().contains(typed)) i].take(12).toList();
    final fixed = widget.itemId != null ? items.where((i) => i.id == widget.itemId).firstOrNull : null;

    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(
            title: widget.found
                ? tr(context, 'Where was it?', '¿Dónde estaba?')
                : fixed != null
                ? tr(context, 'Where is ${fixed.name} now?', '¿Dónde está ${fixed.name} ahora?')
                : tr(context, 'Put something down', 'Dejé algo en un sitio'),
            canSave: _canSave,
            onSave: _save,
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    if (fixed == null) ...[
                      HmLabel(tr(context, 'What', 'Qué'), top: 0),
                      PrismTextField(
                        controller: _name,
                        hintText: tr(context, 'Keys, meds, the green hoodie…', 'Llaves, medicinas, la sudadera verde…'),
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() => _itemId = null),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final i in matches)
                            PrismChip(
                              label: '${i.emoji} ${i.name}',
                              selected: _itemId == i.id,
                              onTap: () => setState(() {
                                _itemId = i.id;
                                _name.text = i.name;
                              }),
                            ),
                          if (items.isEmpty || typed.isEmpty)
                            for (final (e, en, es) in lostCommonItems)
                              if (!items.any((i) => i.name.toLowerCase() == tr(context, en, es).toLowerCase()))
                                PrismChip(
                                  label: '$e ${tr(context, en, es)}',
                                  selected: _itemId == null && _name.text == tr(context, en, es),
                                  onTap: () => setState(() {
                                    _itemId = null;
                                    _name.text = tr(context, en, es);
                                    _emoji = e;
                                  }),
                                ),
                        ],
                      ),
                      if (_itemId == null && _name.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final e in lostEmojis)
                              PrismChip(label: e, selected: _emoji == e, onTap: () => setState(() => _emoji = e)),
                          ],
                        ),
                      ],
                    ],
                    HmLabel(tr(context, 'Where', 'Dónde'), top: fixed == null ? 16 : 0),
                    PrismTextField(
                      controller: _place,
                      hintText: tr(context, 'Blue bag, front pocket', 'Bolso azul, bolsillo delantero'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (places.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in places)
                            PrismChip(
                              label: p,
                              selected: _place.text.trim().toLowerCase() == p.toLowerCase(),
                              onTap: () => setState(() => _place.text = p),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (_photo != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: PrismMediaView(id: _photo!, height: 180, width: double.infinity),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: PrismIconButton(
                              icon: PhosphorIcons.x(),
                              tooltip: tr(context, 'Remove photo', 'Quitar foto'),
                              onPressed: () => setState(() => _photo = null),
                            ),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        children: [
                          if (!kIsWeb)
                            PrismButton(
                              label: tr(context, 'Photo of the spot', 'Foto del sitio'),
                              icon: AppIcons.cameraAlt,
                              density: PrismControlDensity.compact,
                              onPressed: () async {
                                final id = await PrismMedia.pickImage(ref, camera: true, crop: false);
                                if (id != null && mounted) setState(() => _photo = id);
                              },
                            ),
                          PrismButton(
                            label: tr(context, 'From photos', 'De la galería'),
                            icon: AppIcons.imageOutlined,
                            density: PrismControlDensity.compact,
                            onPressed: () async {
                              final id = await PrismMedia.pickImage(ref);
                              if (id != null && mounted) setState(() => _photo = id);
                            },
                          ),
                        ],
                      ),
                    HmLabel(widget.found ? tr(context, 'Who found it', 'Quién lo encontró') : tr(context, 'Who put it there', 'Quién lo dejó ahí')),
                    MemberDropdown.single(
                      value: _byTouched ? _by : (_by ?? fronter?.id),
                      noneLabel: tr(context, 'Not sure', 'No sé'),
                      onChanged: (v) => setState(() {
                        _by = v;
                        _byTouched = true;
                      }),
                    ),
                    HmLabel(tr(context, 'Note (optional)', 'Nota (opcional)')),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'Under the scarf, so it doesn’t get seen', 'Debajo de la bufanda, para que no se vea'),
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 4,
                    ),
                    const SizedBox(height: 20),
                    PrismButton(
                      label: tr(context, 'Save', 'Guardar'),
                      icon: AppIcons.check,
                      tone: PrismButtonTone.filled,
                      expanded: true,
                      enabled: _canSave,
                      isLoading: _saving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- an item

Future<void> showLostItem(BuildContext context, String id) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _ItemSheet(scroll: scroll, id: id),
);

class _ItemSheet extends ConsumerWidget {
  const _ItemSheet({required this.scroll, required this.id});
  final ScrollController scroll;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final item = ref.watch(lostItemsProvider).where((i) => i.id == id).firstOrNull;
    if (item == null) return const SizedBox.shrink();
    final spots = ref.watch(lostSpotsByItemProvider)[id] ?? const <LostSpot>[];
    final members = _membersById(ref);
    final last = spots.firstOrNull;
    final n = ref.read(trackerNotifierProvider.notifier);

    Future<void> rename() async {
      final t = await askText(context, title: tr(context, 'Rename', 'Renombrar'), label: tr(context, 'Name', 'Nombre'), initial: item.name, maxLines: 1);
      if (t != null && t.trim().isNotEmpty) await n.save(item.record.copyWith(title: t.trim()));
    }

    return SafeArea(
      child: Column(
        children: [
          PrismSheetTopBar(
            title: item.name,
            trailing: PrismPopupMenu<String>(
              items: [
                PrismMenuItem(value: 'rename', label: tr(context, 'Rename', 'Renombrar'), icon: PhosphorIcons.pencilSimple()),
                PrismMenuItem(value: 'photo', label: tr(context, 'Photo of the thing', 'Foto del objeto'), icon: AppIcons.imageOutlined),
                PrismMenuItem(value: 'delete', label: tr(context, 'Delete', 'Eliminar'), icon: PhosphorIcons.trash(), destructive: true),
              ],
              onSelected: (v) async {
                switch (v) {
                  case 'rename':
                    await rename();
                  case 'photo':
                    final p = await PrismMedia.pickImage(ref);
                    if (p != null) await n.save(item.record.withFields({'photo': p}));
                  case 'delete':
                    final ok = await PrismDialog.confirm(
                      context: context,
                      title: tr(context, 'Delete ${item.name}?', '¿Eliminar ${item.name}?'),
                      message: tr(context, 'Its history goes too.', 'Su historial también se borra.'),
                      confirmLabel: tr(context, 'Delete', 'Eliminar'),
                      cancelLabel: tr(context, 'Cancel', 'Cancelar'),
                      destructive: true,
                    );
                    if (ok) {
                      await n.delete(item.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                }
              },
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    Row(
                      children: [
                        _Badge(emoji: item.emoji, photo: item.photo, alert: item.missing, size: 64),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (item.missing)
                                HubPill(tr(context, 'Can’t find it', 'No lo encontramos'), icon: PhosphorIcons.magnifyingGlass(), color: cs.error),
                              const SizedBox(height: 4),
                              Text(
                                last == null
                                    ? tr(context, 'No spot noted yet', 'Sin sitio anotado')
                                    : '${item.missing ? tr(context, 'Last seen: ', 'Visto por última vez: ') : '📍 '}${last.place.isEmpty ? '?' : last.place}',
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              if (last != null)
                                Text(
                                  [
                                    if (last.by != null && members[last.by] != null) tr(context, 'by ${members[last.by]!.name}', 'por ${members[last.by]!.name}'),
                                    lostWhen(context, last.at),
                                  ].join(' · '),
                                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (last?.photo != null) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: PrismMediaView(id: last!.photo!, height: 220, width: double.infinity),
                      ),
                    ],
                    if (last?.note != null) ...[
                      const SizedBox(height: 8),
                      Text(last!.note!, style: theme.textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: PrismButton(
                            label: item.missing ? tr(context, 'Found it!', '¡Encontrado!') : tr(context, 'Moved it', 'Lo moví'),
                            icon: item.missing ? PhosphorIcons.confetti() : PhosphorIcons.mapPin(),
                            tone: PrismButtonTone.filled,
                            expanded: true,
                            onPressed: () => showLostPut(context, itemId: item.id, found: item.missing),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PrismButton(
                            label: item.missing ? tr(context, 'Stop looking', 'Dejar de buscar') : tr(context, 'Can’t find it', 'No lo encuentro'),
                            icon: PhosphorIcons.magnifyingGlass(),
                            expanded: true,
                            onPressed: () => n.save(item.record.withFields({'missing': !item.missing})),
                          ),
                        ),
                      ],
                    ),
                    if (spots.length > 1) ...[
                      HmLabel(tr(context, 'Before that', 'Antes')),
                      for (final s in spots.skip(1))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: HubInset(
                            child: Row(
                              children: [
                                Text(s.found ? '🎉' : '📍', style: const TextStyle(fontSize: 18)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(s.place.isEmpty ? '?' : s.place, style: theme.textTheme.bodyMedium),
                                      Text(
                                        [
                                          if (s.by != null && members[s.by] != null) members[s.by]!.name,
                                          lostWhen(context, s.at),
                                        ].join(' · '),
                                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                                if (s.photo != null)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: PrismMediaView(id: s.photo!, width: 40, height: 40),
                                  ),
                                PrismIconButton(
                                  icon: PhosphorIcons.trash(),
                                  size: 32,
                                  iconSize: 16,
                                  tooltip: tr(context, 'Delete this entry', 'Eliminar esta entrada'),
                                  onPressed: () => n.delete(s.id),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
