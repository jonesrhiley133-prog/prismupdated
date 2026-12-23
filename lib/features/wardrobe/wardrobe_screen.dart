import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/headmates/headmate_tools.dart' show HmLabel, HmSheetBar;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/wardrobe/wardrobe_data.dart';
import 'package:prism_plurality/shared/media/prism_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_dropdown.dart';
import 'package:prism_plurality/shared/widgets/prism_hub_kit.dart';

String _categoryEmoji(String k) => wardrobeCategories.where((c) => c.$1 == k).firstOrNull?.$4 ?? '🧦';
String _categoryLabel(BuildContext c, String k) {
  final x = wardrobeCategories.where((e) => e.$1 == k).firstOrNull;
  return x == null ? k : tr(c, x.$2, x.$3);
}

Map<String, Member> _members(WidgetRef ref) => {for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) m.id: m};

String _who(BuildContext c, List<String> ids, Map<String, Member> members) {
  if (ids.isEmpty) return tr(c, 'Everyone', 'Todos');
  return [for (final id in ids) if (members[id] != null) members[id]!.name].join(', ');
}

/// The Wardrobe page, as a nav tab or pushed.
class WardrobeScreen extends ConsumerWidget {
  const WardrobeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Wardrobe', 'Armario'),
        subtitle: tr(context, 'Clothes and outfits for everyone', 'Ropa y conjuntos para todos'),
        showBackButton: Navigator.of(context).canPop(),
      ),
      topBarMaxWidth: PrismTokens.contentMaxWidth,
      bodyPadding: EdgeInsets.zero,
      body: const ClampedBody(child: WardrobeView()),
    );
  }
}

class WardrobeView extends ConsumerStatefulWidget {
  const WardrobeView({super.key});
  @override
  ConsumerState<WardrobeView> createState() => _WardrobeViewState();
}

class _WardrobeViewState extends ConsumerState<WardrobeView> {
  String _tab = 'outfits';
  String? _member;
  bool _hardDay = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final members = _members(ref);
    final fronter = ref.watch(currentFronterProvider).value;
    final pieces = ref.watch(wardrobePiecesProvider);
    final outfits = ref.watch(wardrobeOutfitsProvider);
    final shownPieces = [for (final p in pieces) if (_member == null || p.isFor(_member)) p];
    final shownOutfits = [for (final o in outfits) if (_member == null || o.isFor(_member)) o];
    final byId = {for (final p in pieces) p.id: p};

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + NavBarInset.of(context)),
      children: [
        HubCard(
          title: tr(context, 'What should I wear?', '¿Qué me pongo?'),
          icon: PhosphorIcons.tShirt(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fronter == null
                    ? tr(context, 'Ideas from what everyone likes.', 'Ideas con lo que le gusta a todos.')
                    : tr(context, 'Ideas for ${fronter.name}, from what they like.', 'Ideas para ${fronter.name}, con lo que le gusta.'),
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PrismChip(
                    label: tr(context, '💛 Hard day — comfy please', '💛 Día difícil — algo cómodo'),
                    selected: _hardDay,
                    onTap: () => setState(() => _hardDay = !_hardDay),
                  ),
                  PrismButton(
                    label: tr(context, 'Suggest', 'Sugerir'),
                    icon: PhosphorIcons.sparkle(),
                    tone: PrismButtonTone.filled,
                    enabled: pieces.isNotEmpty || outfits.isNotEmpty,
                    onPressed: () => showWardrobeSuggest(context, member: fronter?.id, hardDay: _hardDay),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PrismSegmentedControl<String>(
          segments: [
            PrismSegment(value: 'outfits', label: tr(context, 'Outfits (${outfits.length})', 'Conjuntos (${outfits.length})')),
            PrismSegment(value: 'pieces', label: tr(context, 'Pieces (${pieces.length})', 'Prendas (${pieces.length})')),
          ],
          selected: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        const SizedBox(height: 10),
        MemberDropdown.single(
          value: _member,
          noneLabel: tr(context, 'Everyone’s', 'De todos'),
          compact: true,
          onChanged: (v) => setState(() => _member = v),
        ),
        const SizedBox(height: 12),
        if (_tab == 'outfits') ...[
          HubDashedButton(
            label: tr(context, 'New outfit', 'Nuevo conjunto'),
            icon: PhosphorIcons.plus(),
            onTap: () => showOutfitEditor(context, member: _member),
          ),
          const SizedBox(height: 10),
          if (shownOutfits.isEmpty)
            _Hint(tr(context, 'Save outfits that feel right, and who they’re for.', 'Guarda conjuntos que se sienten bien, y para quién son.'))
          else
            _Grid(
              children: [
                for (final o in shownOutfits)
                  _OutfitCard(outfit: o, pieces: [for (final id in o.pieces) ?byId[id]], members: members),
              ],
            ),
        ] else ...[
          HubDashedButton(
            label: tr(context, 'Add a piece', 'Añadir prenda'),
            icon: PhosphorIcons.plus(),
            onTap: () => showPieceEditor(context, member: _member),
          ),
          if (shownPieces.isEmpty)
            _Hint(tr(context, 'Add clothes and accessories with a photo, and who likes them.', 'Añade ropa y accesorios con foto, y a quién le gustan.')),
          for (final (k, _, _, _) in wardrobeCategories)
            if (shownPieces.any((p) => p.category == k)) ...[
              HmLabel('${_categoryEmoji(k)} ${_categoryLabel(context, k)}'),
              _Grid(
                cell: 118,
                children: [for (final p in shownPieces) if (p.category == k) _PieceCard(piece: p)],
              ),
            ],
        ],
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(text, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.cell = 170});
  final List<Widget> children;
  final double cell;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = (box.maxWidth / cell).floor().clamp(2, 6);
        final w = (box.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final c in children) SizedBox(width: w, child: c)],
        );
      },
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({this.photo, required this.emoji, this.radius = 12});
  final String? photo;
  final String emoji;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: lookFill(Theme.of(context), cs.surfaceContainerHighest),
        child: photo != null
            ? PrismMediaView(id: photo!)
            : Center(child: FittedBox(child: Padding(padding: const EdgeInsets.all(8), child: Text(emoji, style: const TextStyle(fontSize: 34))))),
      ),
    );
  }
}

class _PieceCard extends StatelessWidget {
  const _PieceCard({required this.piece});
  final WardrobePiece piece;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: piece.name,
      child: GestureDetector(
        onTap: () => showPieceEditor(context, piece: piece),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Thumb(photo: piece.photo, emoji: _categoryEmoji(piece.category), radius: 14),
                  if (piece.comfort) const Positioned(top: 6, right: 8, child: Text('💛', style: TextStyle(fontSize: 16))),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(piece.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Up to four pictures in a square.
class _Collage extends StatelessWidget {
  const _Collage({required this.pieces, this.photo});
  final List<WardrobePiece> pieces;
  final String? photo;
  @override
  Widget build(BuildContext context) {
    if (photo != null) return _Thumb(photo: photo, emoji: '👕', radius: 14);
    final p = pieces.take(4).toList();
    if (p.isEmpty) return const _Thumb(emoji: '👕', radius: 14);
    if (p.length == 1) return _Thumb(photo: p.first.photo, emoji: _categoryEmoji(p.first.category), radius: 14);
    Widget cell(WardrobePiece x) => Expanded(child: Padding(padding: const EdgeInsets.all(1.5), child: _Thumb(photo: x.photo, emoji: _categoryEmoji(x.category), radius: 8)));
    return Column(
      children: [
        Expanded(child: Row(children: [cell(p[0]), cell(p[1])])),
        if (p.length > 2) Expanded(child: Row(children: [cell(p[2]), if (p.length > 3) cell(p[3]) else const Expanded(child: SizedBox())])),
      ],
    );
  }
}

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({required this.outfit, required this.pieces, required this.members});
  final WardrobeOutfit outfit;
  final List<WardrobePiece> pieces;
  final Map<String, Member> members;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: outfit.name,
      child: GestureDetector(
        onTap: () => showOutfitEditor(context, outfit: outfit),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Collage(pieces: pieces, photo: outfit.photo),
                  if (outfit.comfort) const Positioned(top: 6, right: 8, child: Text('💛', style: TextStyle(fontSize: 16))),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(outfit.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text(
              _who(context, outfit.members, members),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photo picker row shared by the editors.
class _PhotoField extends ConsumerWidget {
  const _PhotoField({required this.photo, required this.onChanged, required this.emoji});
  final String? photo;
  final ValueChanged<String?> onChanged;
  final String emoji;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        SizedBox(width: 96, height: 96, child: _Thumb(photo: photo, emoji: emoji, radius: 16)),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!kIsWeb)
                PrismButton(
                  label: tr(context, 'Camera', 'Cámara'),
                  icon: AppIcons.cameraAlt,
                  density: PrismControlDensity.compact,
                  onPressed: () async {
                    final id = await PrismMedia.pickImage(ref, camera: true);
                    if (id != null) onChanged(id);
                  },
                ),
              PrismButton(
                label: tr(context, 'Photos', 'Fotos'),
                icon: AppIcons.imageOutlined,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final id = await PrismMedia.pickImage(ref);
                  if (id != null) onChanged(id);
                },
              ),
              if (photo != null)
                PrismButton(
                  label: tr(context, 'Remove', 'Quitar'),
                  icon: PhosphorIcons.x(),
                  density: PrismControlDensity.compact,
                  onPressed: () => onChanged(null),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, String name) => PrismDialog.confirm(
  context: context,
  title: tr(context, 'Delete $name?', '¿Eliminar $name?'),
  confirmLabel: tr(context, 'Delete', 'Eliminar'),
  cancelLabel: tr(context, 'Cancel', 'Cancelar'),
  destructive: true,
);

// ------------------------------------------------------------------ piece

Future<void> showPieceEditor(BuildContext context, {WardrobePiece? piece, String? member}) => PrismSheet.showFullScreen<void>(
  context: context,
  builder: (ctx, scroll) => _PieceSheet(scroll: scroll, piece: piece, member: member),
);

class _PieceSheet extends ConsumerStatefulWidget {
  const _PieceSheet({required this.scroll, this.piece, this.member});
  final ScrollController scroll;
  final WardrobePiece? piece;
  final String? member;
  @override
  ConsumerState<_PieceSheet> createState() => _PieceSheetState();
}

class _PieceSheetState extends ConsumerState<_PieceSheet> {
  late final _name = TextEditingController(text: widget.piece?.name ?? '');
  late final _note = TextEditingController(text: widget.piece?.note ?? '');
  late String _category = widget.piece?.category ?? 'top';
  late Set<String> _members = {...?widget.piece?.members, if (widget.piece == null && widget.member != null) widget.member!};
  late bool _comfort = widget.piece?.comfort ?? false;
  late String? _photo = widget.piece?.photo;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _canSave => _name.text.trim().isNotEmpty || _photo != null;

  Future<void> _save() async {
    if (!_canSave) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    final name = _name.text.trim().isEmpty ? _categoryLabel(context, _category) : _name.text.trim();
    final fields = {'category': _category, 'members': _members.toList(), 'comfort': _comfort, 'photo': _photo};
    final p = widget.piece;
    if (p == null) {
      await n.create(kind: WardrobeKind.piece, title: name, body: _note.text, fields: fields, isPrivate: true);
    } else {
      await n.save(p.record.copyWith(title: name, body: _note.text).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: widget.piece == null ? tr(context, 'Add a piece', 'Añadir prenda') : widget.piece!.name, canSave: _canSave, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    _PhotoField(photo: _photo, emoji: _categoryEmoji(_category), onChanged: (v) => setState(() => _photo = v)),
                    HmLabel(tr(context, 'Name', 'Nombre')),
                    PrismTextField(
                      controller: _name,
                      hintText: tr(context, 'Green hoodie, star earrings…', 'Sudadera verde, pendientes de estrella…'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    HmLabel(tr(context, 'Kind', 'Tipo')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es, e) in wardrobeCategories)
                          PrismChip(label: '$e ${tr(context, en, es)}', selected: _category == k, onTap: () => setState(() => _category = k)),
                      ],
                    ),
                    HmLabel(tr(context, 'Who likes or owns it', 'A quién le gusta o de quién es')),
                    MemberDropdown.multi(
                      selected: _members,
                      noneLabel: tr(context, 'Everyone', 'Todos'),
                      onChanged: (v) => setState(() => _members = v),
                    ),
                    const SizedBox(height: 8),
                    PrismSwitchRow(
                      title: tr(context, '💛 Comfort piece', '💛 Prenda de consuelo'),
                      subtitle: tr(context, 'Suggested first on hard days', 'Se sugiere primero en días difíciles'),
                      value: _comfort,
                      onChanged: (v) => setState(() => _comfort = v),
                    ),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(
                      controller: _note,
                      hintText: tr(context, 'Size, where it’s kept, wash cold…', 'Talla, dónde se guarda, lavar en frío…'),
                      minLines: 1,
                      maxLines: 4,
                    ),
                    if (widget.piece != null) ...[
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Delete', 'Eliminar'),
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          if (!await _confirmDelete(context, widget.piece!.name)) return;
                          await ref.read(trackerNotifierProvider.notifier).delete(widget.piece!.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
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

// ----------------------------------------------------------------- outfit

Future<void> showOutfitEditor(BuildContext context, {WardrobeOutfit? outfit, String? member, List<String>? pieces}) =>
    PrismSheet.showFullScreen<void>(
      context: context,
      builder: (ctx, scroll) => _OutfitSheet(scroll: scroll, outfit: outfit, member: member, pieces: pieces),
    );

class _OutfitSheet extends ConsumerStatefulWidget {
  const _OutfitSheet({required this.scroll, this.outfit, this.member, this.pieces});
  final ScrollController scroll;
  final WardrobeOutfit? outfit;
  final String? member;
  final List<String>? pieces;
  @override
  ConsumerState<_OutfitSheet> createState() => _OutfitSheetState();
}

class _OutfitSheetState extends ConsumerState<_OutfitSheet> {
  late final _name = TextEditingController(text: widget.outfit?.name ?? '');
  late final _note = TextEditingController(text: widget.outfit?.note ?? '');
  late List<String> _pieces = [...?widget.outfit?.pieces, ...?widget.pieces];
  late Set<String> _members = {...?widget.outfit?.members, if (widget.outfit == null && widget.member != null) widget.member!};
  late Set<String> _occasions = {...?widget.outfit?.occasions};
  late bool _comfort = widget.outfit?.comfort ?? false;
  late String? _photo = widget.outfit?.photo;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _canSave => _name.text.trim().isNotEmpty && (_pieces.isNotEmpty || _photo != null);

  Future<void> _save() async {
    if (!_canSave) return;
    final n = ref.read(trackerNotifierProvider.notifier);
    final fields = {'pieces': _pieces, 'members': _members.toList(), 'occasions': _occasions.toList(), 'comfort': _comfort, 'photo': _photo};
    final o = widget.outfit;
    if (o == null) {
      await n.create(kind: WardrobeKind.outfit, title: _name.text.trim(), body: _note.text, fields: fields, isPrivate: true);
    } else {
      await n.save(o.record.copyWith(title: _name.text.trim(), body: _note.text).withFields(fields));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ref.watch(wardrobePiecesProvider);
    final o = widget.outfit;
    return SafeArea(
      child: Column(
        children: [
          HmSheetBar(title: o == null ? tr(context, 'New outfit', 'Nuevo conjunto') : o.name, canSave: _canSave, onSave: _save),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 32),
                  children: [
                    PrismTextField(
                      controller: _name,
                      labelText: tr(context, 'Name', 'Nombre'),
                      hintText: tr(context, 'Cozy Sunday, interview day…', 'Domingo cómodo, día de entrevista…'),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (o != null) ...[
                      const SizedBox(height: 10),
                      PrismButton(
                        label: o.lastWorn != null && DateUtils.isSameDay(o.lastWorn, DateTime.now())
                            ? tr(context, 'Worn today ✓', 'Puesto hoy ✓')
                            : tr(context, 'Wearing it today', 'Me lo pongo hoy'),
                        icon: PhosphorIcons.tShirt(),
                        onPressed: () async {
                          await markWorn(ref, outfit: o, pieces: [for (final p in all) if (o.pieces.contains(p.id)) p]);
                          if (context.mounted) PrismToast.success(context, message: tr(context, 'Have a good day 💛', 'Que tengas un buen día 💛'));
                        },
                      ),
                    ],
                    HmLabel(tr(context, 'Pieces (${_pieces.length})', 'Prendas (${_pieces.length})')),
                    if (all.isEmpty)
                      Text(
                        tr(context, 'Add pieces first, or just add a photo of the whole outfit.', 'Añade prendas primero, o una foto del conjunto entero.'),
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in all)
                            Semantics(
                              button: true,
                              selected: _pieces.contains(p.id),
                              label: p.name,
                              child: GestureDetector(
                                onTap: () => setState(() => _pieces.contains(p.id) ? _pieces.remove(p.id) : _pieces.add(p.id)),
                                child: SizedBox(
                                  width: 76,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 76,
                                        height: 76,
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: _pieces.contains(p.id) ? cs.primary : Colors.transparent, width: 2.5),
                                        ),
                                        child: _Thumb(photo: p.photo, emoji: _categoryEmoji(p.category), radius: 11),
                                      ),
                                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    HmLabel(tr(context, 'Photo of the outfit (optional)', 'Foto del conjunto (opcional)')),
                    _PhotoField(photo: _photo, emoji: '👕', onChanged: (v) => setState(() => _photo = v)),
                    HmLabel(tr(context, 'Who it’s for', 'Para quién')),
                    MemberDropdown.multi(
                      selected: _members,
                      noneLabel: tr(context, 'Everyone', 'Todos'),
                      onChanged: (v) => setState(() => _members = v),
                    ),
                    HmLabel(tr(context, 'For', 'Para')),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (k, en, es) in wardrobeOccasions)
                          PrismChip(
                            label: tr(context, en, es),
                            selected: _occasions.contains(k),
                            onTap: () => setState(() => _occasions.contains(k) ? _occasions.remove(k) : _occasions.add(k)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    PrismSwitchRow(
                      title: tr(context, '💛 Comfort outfit', '💛 Conjunto de consuelo'),
                      subtitle: tr(context, 'Suggested first on hard days', 'Se sugiere primero en días difíciles'),
                      value: _comfort,
                      onChanged: (v) => setState(() => _comfort = v),
                    ),
                    HmLabel(tr(context, 'Notes', 'Notas')),
                    PrismTextField(controller: _note, minLines: 1, maxLines: 4),
                    if (o != null) ...[
                      const SizedBox(height: 20),
                      PrismButton(
                        label: tr(context, 'Delete outfit', 'Eliminar conjunto'),
                        icon: PhosphorIcons.trash(),
                        tone: PrismButtonTone.destructive,
                        onPressed: () async {
                          if (!await _confirmDelete(context, o.name)) return;
                          await ref.read(trackerNotifierProvider.notifier).delete(o.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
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

/// Notes that an outfit (and its pieces) was worn today, so suggestions
/// rotate.
Future<void> markWorn(WidgetRef ref, {WardrobeOutfit? outfit, List<WardrobePiece> pieces = const []}) async {
  final n = ref.read(trackerNotifierProvider.notifier);
  final now = DateTime.now().millisecondsSinceEpoch;
  if (outfit != null) await n.save(outfit.record.withFields({'worn': now}));
  for (final p in pieces) {
    await n.save(p.record.withFields({'worn': now}));
  }
}

// ---------------------------------------------------------------- suggest

Future<void> showWardrobeSuggest(BuildContext context, {String? member, bool hardDay = false}) => PrismSheet.show<void>(
  context: context,
  builder: (ctx) => _SuggestSheet(member: member, hardDay: hardDay),
);

class _SuggestSheet extends ConsumerStatefulWidget {
  const _SuggestSheet({this.member, this.hardDay = false});
  final String? member;
  final bool hardDay;
  @override
  ConsumerState<_SuggestSheet> createState() => _SuggestSheetState();
}

class _SuggestSheetState extends ConsumerState<_SuggestSheet> {
  int _i = 0;
  List<String>? _mixed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final pieces = ref.watch(wardrobePiecesProvider);
    final byId = {for (final p in pieces) p.id: p};
    final saved = suggestOutfits(ref.watch(wardrobeOutfitsProvider), widget.member, hardDay: widget.hardDay);
    final members = _members(ref);
    // Saved outfits first, then ones put together from pieces.
    final useSaved = _i < saved.length && saved.length > 0;
    final outfit = useSaved ? saved[_i] : null;
    final ids = outfit?.pieces ?? (_mixed ??= composeOutfit(pieces, widget.member, hardDay: widget.hardDay));
    final shown = [for (final id in ids) ?byId[id]];
    final name = widget.member == null ? null : members[widget.member]?.name;

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            name == null ? tr(context, 'How about…', '¿Qué tal…') : tr(context, 'For $name, how about…', 'Para $name, ¿qué tal…'),
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            outfit != null
                ? '${outfit.name}${outfit.comfort ? ' 💛' : ''}'
                : shown.isEmpty
                ? tr(context, 'Not enough pieces yet to put an outfit together. Add a top and bottom, or a dress.', 'Aún no hay prendas suficientes. Añade una parte de arriba y de abajo, o un vestido.')
                : tr(context, 'Put together from your pieces', 'Combinado con tus prendas'),
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          if (outfit?.photo != null)
            SizedBox(height: 220, child: _Thumb(photo: outfit!.photo, emoji: '👕', radius: 18))
          else if (shown.isNotEmpty)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final p in shown)
                  SizedBox(
                    width: 96,
                    child: Column(
                      children: [
                        SizedBox(width: 96, height: 96, child: _Thumb(photo: p.photo, emoji: _categoryEmoji(p.category), radius: 14)),
                        const SizedBox(height: 2),
                        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium),
                      ],
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (shown.isNotEmpty || outfit != null)
                PrismButton(
                  label: tr(context, 'Wear this', 'Me lo pongo'),
                  icon: PhosphorIcons.check(),
                  tone: PrismButtonTone.filled,
                  onPressed: () async {
                    await markWorn(ref, outfit: outfit, pieces: shown);
                    if (!context.mounted) return;
                    PrismToast.success(context, message: tr(context, 'Have a good day 💛', 'Que tengas un buen día 💛'));
                    Navigator.of(context).pop();
                  },
                ),
              PrismButton(
                label: tr(context, 'Another', 'Otra'),
                icon: PhosphorIcons.shuffle(),
                onPressed: () => setState(() {
                  _i++;
                  _mixed = null;
                  if (_i > saved.length + 4) _i = 0;
                }),
              ),
              if (outfit == null && shown.length > 1)
                PrismButton(
                  label: tr(context, 'Save as outfit', 'Guardar conjunto'),
                  icon: PhosphorIcons.bookmarkSimple(),
                  onPressed: () {
                    Navigator.of(context).pop();
                    showOutfitEditor(context, member: widget.member, pieces: ids);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
