import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:prism_plurality/core/constants/app_constants.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/emoji_widgets.dart';
import 'package:prism_plurality/features/media_hub/views/media_ops.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/media_hub/views/whatsapp_import.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/utils/prism_image_picker.dart';

enum _StudioTab { emojis, stickers, packs, settings }

/// Emoji & sticker studio: create, organise, pack, import and export.
class EmojiStudioScreen extends ConsumerStatefulWidget {
  const EmojiStudioScreen({super.key});
  @override
  ConsumerState<EmojiStudioScreen> createState() => _EmojiStudioScreenState();
}

class _EmojiStudioScreenState extends ConsumerState<EmojiStudioScreen> {
  _StudioTab _tab = _StudioTab.emojis;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = isSpanish(context);
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: tr(context, 'Emojis & stickers', 'Emojis y stickers'),
        showBackButton: true,
        actions: [
          PrismTopBarAction(
            icon: Icons.add,
            tooltip: tr(context, 'Create', 'Crear'),
            onPressed: _create,
          ),
          PrismPopupMenu<String>(
            icon: Icons.more_vert,
            items: [
              PrismMenuItem(
                value: 'pack',
                label: tr(context, 'New pack', 'Nuevo paquete'),
                icon: Icons.inventory_2_outlined,
              ),
              PrismMenuItem(
                value: 'import',
                label: tr(context, 'Import pack', 'Importar paquete'),
                icon: Icons.file_download_outlined,
              ),
              PrismMenuItem(
                value: 'whatsapp',
                label: tr(
                  context,
                  'Import WhatsApp stickers',
                  'Importar stickers de WhatsApp',
                ),
                icon: Icons.sticky_note_2_outlined,
              ),
              PrismMenuItem(
                value: 'bulk',
                label: tr(
                  context,
                  'Bulk create from images',
                  'Crear varios desde imágenes',
                ),
                icon: Icons.collections_outlined,
              ),
            ],
            onSelected: (v) async {
              switch (v) {
                case 'pack':
                  await editPackSheet(
                    context,
                    ref,
                    stickers: _tab == _StudioTab.stickers,
                  );
                case 'import':
                  await _importPack();
                case 'whatsapp':
                  if (await importWhatsAppStickersFlow(context, ref) > 0 &&
                      mounted) {
                    setState(() => _tab = _StudioTab.stickers);
                  }
                case 'bulk':
                  await _bulk();
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PrismSegmentedControl<_StudioTab>(
              segments: [
                PrismSegment(
                  value: _StudioTab.emojis,
                  label: tr(context, 'Emojis', 'Emojis'),
                ),
                PrismSegment(
                  value: _StudioTab.stickers,
                  label: tr(context, 'Stickers', 'Stickers'),
                ),
                PrismSegment(
                  value: _StudioTab.packs,
                  label: tr(context, 'Packs', 'Paquetes'),
                ),
                PrismSegment(
                  value: _StudioTab.settings,
                  label: tr(context, 'Settings', 'Ajustes'),
                ),
              ],
              selected: _tab,
              onChanged: (t) => setState(() => _tab = t),
            ),
          ),
          Expanded(
            child: SectionSwitcher(
 id: _tab,
 child: switch (_tab) {
              _StudioTab.emojis => _grid(stickers: false, es: es),
              _StudioTab.stickers => _grid(stickers: true, es: es),
              _StudioTab.packs => const _PacksView(),
              _StudioTab.settings => const _EmojiSettingsView(),
            },
),
          ),
        ],
      ),
    );
  }

  Widget _grid({required bool stickers, required bool es}) {
    final all = ref
        .watch(customEmojisProvider)
        .where((e) => e.isSticker == stickers && e.matches(_search.text))
        .toList();
    final packs = {for (final p in ref.watch(emojiPacksProvider)) p.id: p};
    if (all.isEmpty && _search.text.isEmpty) {
      return EmptyState(
        icon: Icon(
          stickers
              ? Icons.sticky_note_2_outlined
              : Icons.emoji_emotions_outlined,
        ),
        title: stickers
            ? tr(context, 'No stickers yet', 'Aún no hay stickers')
            : tr(context, 'No custom emoji yet', 'Aún no hay emoji propios'),
        subtitle: tr(
          context,
          'Upload an image, use one from your library, or import a pack.',
          'Sube una imagen, usa una de tu biblioteca o importa un paquete.',
        ),
        actionLabel: tr(context, 'Create', 'Crear'),
        onAction: _create,
      );
    }
    final groups = <String, List<CustomEmoji>>{};
    for (final e in all) {
      (groups[e.category] ??= []).add(e);
    }
    final size = stickers ? 96.0 : 64.0;
    Widget tile(CustomEmoji e) => GestureDetector(
      onTap: () => openEmojiEditor(context, ref, e),
      child: Column(
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: lookFillOf(context, Theme.of(context).colorScheme.surfaceContainerHigh),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomEmojiImage(id: e.id, code: e.shortcode, size: size - 16),
                if (e.favorite)
                  const Align(
                    alignment: Alignment.topRight,
                    child: Icon(Icons.star, size: 14, color: Colors.amber),
                  ),
                if (e.packId != null && packs[e.packId]?.enabled == false)
                  const Align(
                    alignment: Alignment.bottomRight,
                    child: Icon(Icons.visibility_off, size: 14),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ':${e.shortcode}:',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
    // A lazy grid: only the tiles on screen are built and decoded, and
    // animations stay paused here so a large pack of GIFs can't exhaust
    // memory. Tap a tile to see it animate in the editor.
    return TickerMode(
      enabled: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            sliver: SliverToBoxAdapter(
              child: PrismTextField(
                controller: _search,
                hintText: tr(
                  context,
                  'Search :shortcode:, names, tags',
                  'Buscar :código:, nombres, etiquetas',
                ),
                prefixIcon: const Icon(Icons.search),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          for (final g in groups.entries) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '${emojiCategoryLabel(g.key, es)} · ${g.value.length}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: size + 14,
                  mainAxisExtent: size + 24,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 4,
                ),
                itemCount: g.value.length,
                itemBuilder: (context, i) => tile(g.value[i]),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: NavBarInset.of(context) + 32),
          ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final sticker = _tab == _StudioTab.stickers;
    final how = await mediaChoose<String>(
      context,
      title: sticker
          ? tr(context, 'New sticker', 'Nuevo sticker')
          : tr(context, 'New emoji', 'Nuevo emoji'),
      options: [
        (
          'upload',
          tr(
            context,
            'Upload and crop an image',
            'Subir y recortar una imagen',
          ),
          Icons.upload_outlined,
        ),
        (
          'library',
          tr(
            context,
            'Use an image from your library',
            'Usar una imagen de tu biblioteca',
          ),
          Icons.photo_library_outlined,
        ),
        (
          'gif',
          tr(
            context,
            'Animated GIF from your library',
            'GIF animado de tu biblioteca',
          ),
          Icons.gif_box_outlined,
        ),
        if (!sticker)
          (
            'fromSticker',
            tr(context, 'From an existing sticker', 'Desde un sticker'),
            Icons.sticky_note_2_outlined,
          ),
      ],
    );
    if (how == null || !mounted) return;
    String? image;
    var animated = false;
    switch (how) {
      case 'upload':
        final picked = await PrismImageCrop.pick(
          context,
          spec: sticker ? PrismCropSpec.free : PrismCropSpec.square,
        );
        if (picked == null) return;
        image = picked.librarySrc != null && !picked.librarySrc!.contains(':')
            ? picked.librarySrc
            : await ref
                  .read(socialMediaStoreProvider)
                  .addImage(picked.bytes, original: picked.originalId);
        animated = picked.animated;
      case 'library':
      case 'gif':
        final r = await pickFromLibrary(
          context,
          ref,
          title: tr(context, 'Choose image', 'Elegir imagen'),
          groups: emojiImageGroups,
        );
        if (r == null || r.isEmpty || !mounted) return;
        final e = ref.read(mediaEntryProvider(r.first));
        if (e == null) return;
        image = await _asSocialImage(e);
        animated = e.isAnimated;
      case 'fromSticker':
        final stickers = ref
            .read(customEmojisProvider)
            .where((e) => e.isSticker)
            .toList();
        final id = await mediaChoose<String>(
          context,
          title: tr(context, 'Choose sticker', 'Elegir sticker'),
          options: [
            for (final s in stickers)
              (s.id, ':${s.shortcode}:', Icons.sticky_note_2_outlined),
          ],
        );
        final s = stickers.where((x) => x.id == id).firstOrNull;
        if (s == null) return;
        final r = await ref
            .read(emojiActionsProvider)
            .duplicateAs(s, sticker: false);
        if (!mounted) return;
        final created = ref.read(customEmojiByIdProvider)[r.id];
        if (created != null) await openEmojiEditor(context, ref, created);
        return;
    }
    if (image == null || !mounted) {
      if (mounted)
        PrismToast.error(
          context,
          message: tr(
            context,
            'That image couldn\'t be used.',
            'No se pudo usar esa imagen.',
          ),
        );
      return;
    }
    await openEmojiEditor(
      context,
      ref,
      null,
      image: image,
      sticker: sticker,
      animated: animated,
    );
  }

  /// Emojis use synced Prism images so they show on every device; other
  /// library files are converted once (identical images are deduplicated).
  Future<String?> _asSocialImage(MediaEntry e) async {
    if (e.source == MediaSource.image) return e.src;
    final bytes = await loadMediaBytes(ref, e);
    if (bytes == null) return null;
    return ref.read(socialMediaStoreProvider).addImage(bytes);
  }

  Future<void> _bulk() async {
    final sticker = _tab == _StudioTab.stickers;
    final r = await pickFromLibrary(
      context,
      ref,
      title: tr(context, 'Choose images', 'Elegir imágenes'),
      multiple: true,
      groups: emojiImageGroups,
    );
    if (r == null || r.isEmpty || !mounted) return;
    final actions = ref.read(emojiActionsProvider);
    var n = 0;
    for (final src in r) {
      final e = ref.read(mediaEntryProvider(src));
      if (e == null) continue;
      final img = await _asSocialImage(e);
      if (img == null) continue;
      final existing = ref.read(customEmojisProvider);
      final base = suggestShortcode(e.displayName);
      var code = base;
      var i = 2;
      while (validateShortcode(code, existing) != null) {
        code = '${base.length > 28 ? base.substring(0, 28) : base}_$i';
        i++;
      }
      await actions.createEmoji(
        name: e.displayName,
        shortcode: code,
        image: img,
        sticker: sticker,
        animated: e.isAnimated,
        tags: e.tags,
      );
      n++;
    }
    if (mounted)
      PrismToast.show(
        context,
        message: tr(context, 'Created $n', 'Creados $n'),
      );
  }

  Future<void> _importPack() async {
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'prismemoji'],
    );
    final path = res?.files.single.path;
    if (path == null) return;
    try {
      final n = await ref
          .read(emojiActionsProvider)
          .importPack(await File(path).readAsString());
      if (mounted)
        PrismToast.show(
          context,
          message: tr(context, 'Imported $n', 'Importados $n'),
        );
    } catch (_) {
      if (mounted)
        PrismToast.error(
          context,
          message: tr(
            context,
            'That isn\'t a Prism emoji pack.',
            'No es un paquete de emoji de Prism.',
          ),
        );
    }
  }
}

/// Creates or edits an emoji / sticker, with live previews at the sizes it
/// appears in Prism.
Future<void> openEmojiEditor(
  BuildContext context,
  WidgetRef ref,
  CustomEmoji? emoji, {
  String? image,
  bool sticker = false,
  bool animated = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => EmojiEditorScreen(
      emoji: emoji,
      image: image,
      sticker: sticker,
      animated: animated,
    ),
  ),
);

class EmojiEditorScreen extends ConsumerStatefulWidget {
  const EmojiEditorScreen({
    super.key,
    this.emoji,
    this.image,
    this.sticker = false,
    this.animated = false,
  });
  final CustomEmoji? emoji;
  final String? image;
  final bool sticker;
  final bool animated;
  @override
  ConsumerState<EmojiEditorScreen> createState() => _EmojiEditorScreenState();
}

class _EmojiEditorScreenState extends ConsumerState<EmojiEditorScreen> {
  late final _name = TextEditingController(text: widget.emoji?.name ?? '');
  late final _code = TextEditingController(text: widget.emoji?.shortcode ?? '');
  late final _tags = TextEditingController(
    text: widget.emoji?.tags.join(', ') ?? '',
  );
  late final _aliases = TextEditingController(
    text: widget.emoji?.aliases.join(', ') ?? '',
  );
  late String _image = widget.emoji?.image ?? widget.image ?? '';
  late bool _sticker = widget.emoji?.isSticker ?? widget.sticker;
  late bool _animated = widget.emoji?.animated ?? widget.animated;
  late String _category =
      widget.emoji?.category ?? (widget.animated ? 'animated' : 'misc');
  late EmojiScope _scope = widget.emoji?.scope ?? EmojiScope.system;
  late List<String> _owners = [...?widget.emoji?.owners];
  late String? _creator = widget.emoji?.creator;
  late String? _pack = widget.emoji?.packId;
  late String? _conv = widget.emoji?.conversationId;
  late bool _favorite = widget.emoji?.favorite ?? false;
  late double _size = widget.emoji?.stickerSize ?? 140;
  bool _codeTouched = false;

  @override
  void initState() {
    super.initState();
    _codeTouched = widget.emoji != null;
    _name.addListener(() {
      if (!_codeTouched) _code.text = suggestShortcode(_name.text);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _tags.dispose();
    _aliases.dispose();
    super.dispose();
  }

  String? get _error => validateShortcode(
    _code.text.trim(),
    ref.read(customEmojisProvider),
    exceptId: widget.emoji?.id,
    scope: _scope,
    owners: _owners,
    conversationId: _conv,
    spanish: isSpanish(context),
  );

  Widget _img(double size) {
    final bytes = ref.watch(socialImageProvider(_image));
    if (bytes == null) return SizedBox.square(dimension: size);
    return TickerMode(
      enabled: emojiAnimates(context, ref),
      child: Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.contain,
        cacheWidth: (size * 3).round().clamp(16, 600),
        gaplessPlayback: true,
      ),
    );
  }

  Widget _previews() {
    final theme = Theme.of(context);
    Widget bubble(Brightness b) {
      final dark = b == Brightness.dark;
      final bg = dark ? const Color(0xFF1E1F24) : const Color(0xFFF3F1F7);
      final fg = dark ? Colors.white : Colors.black87;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: _sticker
            ? Align(
                alignment: Alignment.centerLeft,
                child: _img(_size.clamp(80, 200)),
              )
            : Text.rich(
                TextSpan(
                  style: TextStyle(color: fg, fontSize: 15),
                  children: [
                    TextSpan(text: tr(context, 'That\'s so ', 'Eso es tan ')),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: _img(20),
                    ),
                    TextSpan(text: tr(context, ' good', ' bueno')),
                  ],
                ),
              ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 140,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: lookFillOf(context, theme.colorScheme.surfaceContainerHigh),
          ),
          child: _img(_sticker ? 120 : 96),
        ),
        const SizedBox(height: 10),
        if (!_sticker)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (s, label) in [
                (16.0, tr(context, 'Inline', 'En línea')),
                (22.0, tr(context, 'Message', 'Mensaje')),
                (32.0, tr(context, 'Reaction', 'Reacción')),
                (48.0, tr(context, 'Emoji-only', 'Solo emoji')),
              ])
                Column(
                  children: [
                    _img(s),
                    const SizedBox(height: 4),
                    Text(label, style: theme.textTheme.labelSmall),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: bubble(Brightness.light)),
            const SizedBox(width: 8),
            Expanded(child: bubble(Brightness.dark)),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final es = isSpanish(context);
    final members =
        ref.watch(userVisibleMembersProvider).value ?? const <Member>[];
    final packs = ref.watch(emojiPacksProvider);
    final convs = ref.watch(conversationsProvider).value ?? const [];
    final err = _code.text.isEmpty ? null : _error;
    return PrismPageScaffold(
      topBar: PrismTopBar(
        title: widget.emoji == null
            ? (_sticker
                  ? tr(context, 'New sticker', 'Nuevo sticker')
                  : tr(context, 'New emoji', 'Nuevo emoji'))
            : ':${widget.emoji!.shortcode}:',
        showBackButton: true,
        actions: [
          if (widget.emoji != null)
            PrismPopupMenu<String>(
              icon: Icons.more_vert,
              items: [
                PrismMenuItem(
                  value: 'convert',
                  label: _sticker
                      ? tr(
                          context,
                          'Make an emoji copy',
                          'Crear copia como emoji',
                        )
                      : tr(
                          context,
                          'Make a sticker copy',
                          'Crear copia como sticker',
                        ),
                  icon: Icons.swap_horiz,
                ),
                PrismMenuItem(
                  value: 'delete',
                  label: tr(context, 'Delete', 'Eliminar'),
                  icon: Icons.delete_outline,
                  destructive: true,
                ),
              ],
              onSelected: (v) async {
                final a = ref.read(emojiActionsProvider);
                if (v == 'convert') {
                  await a.duplicateAs(widget.emoji!, sticker: !_sticker);
                  if (context.mounted)
                    PrismToast.show(
                      context,
                      message: tr(context, 'Copy created', 'Copia creada'),
                    );
                } else {
                  final ok = await PrismDialog.confirm(
                    context: context,
                    title: tr(
                      context,
                      'Delete :${widget.emoji!.shortcode}:?',
                      '¿Eliminar :${widget.emoji!.shortcode}:?',
                    ),
                    message: tr(
                      context,
                      'Messages that used it will show :${widget.emoji!.shortcode}: as text. The image stays in your library.',
                      'Los mensajes que lo usaban mostrarán :${widget.emoji!.shortcode}: como texto. La imagen se queda en tu biblioteca.',
                    ),
                    confirmLabel: tr(context, 'Delete', 'Eliminar'),
                    destructive: true,
                  );
                  if (!ok) return;
                  await a.delete(widget.emoji!.id);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, NavBarInset.of(context) + 32),
        children: [
          _previews(),
          const SizedBox(height: 8),
          Row(
            children: [
              PrismButton(
                label: tr(context, 'Replace image', 'Cambiar imagen'),
                icon: Icons.image_outlined,
                density: PrismControlDensity.compact,
                onPressed: () async {
                  final picked = await PrismImageCrop.pick(
                    context,
                    spec: _sticker ? PrismCropSpec.free : PrismCropSpec.square,
                  );
                  if (picked == null) return;
                  final id =
                      picked.librarySrc != null &&
                          !picked.librarySrc!.contains(':')
                      ? picked.librarySrc
                      : await ref
                            .read(socialMediaStoreProvider)
                            .addImage(
                              picked.bytes,
                              original: picked.originalId,
                            );
                  if (id != null)
                    setState(() {
                      _image = id;
                      _animated = picked.animated;
                    });
                },
              ),
              const SizedBox(width: 8),
              PrismButton(
                label: tr(context, 'Re-crop', 'Recortar'),
                icon: Icons.crop,
                density: PrismControlDensity.compact,
                enabled: !_animated,
                onPressed: () async {
                  final bytes = ref.read(socialImageProvider(_image));
                  if (bytes == null) return;
                  final orig = ref
                      .read(socialMediaStoreProvider)
                      .originalOf(_image);
                  final picked = orig != null
                      ? await PrismImageCrop.recrop(
                          context,
                          orig,
                          spec: _sticker
                              ? PrismCropSpec.free
                              : PrismCropSpec.square,
                        )
                      : await PrismImageCrop.fromBytes(
                          context,
                          bytes,
                          spec: _sticker
                              ? PrismCropSpec.free
                              : PrismCropSpec.square,
                        );
                  if (picked == null) return;
                  final id = await ref
                      .read(socialMediaStoreProvider)
                      .addImage(
                        picked.bytes,
                        original: picked.originalId ?? orig,
                      );
                  if (id != null) setState(() => _image = id);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          PrismTextField(
            controller: _name,
            labelText: tr(context, 'Name', 'Nombre'),
            autofocus: widget.emoji == null,
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: _code,
            labelText: tr(context, 'Shortcode', 'Código'),
            prefixIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: Text(':'),
            ),
            errorText: err,
            helperText: err == null && _code.text.isNotEmpty
                ? tr(
                    context,
                    'Type :${_code.text}: in chat',
                    'Escribe :${_code.text}: en el chat',
                  )
                : null,
            onChanged: (_) => setState(() => _codeTouched = true),
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: _tags,
            labelText: tr(
              context,
              'Tags (comma separated)',
              'Etiquetas (separadas por comas)',
            ),
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: _aliases,
            labelText: tr(context, 'Search aliases', 'Alias de búsqueda'),
          ),
          const SizedBox(height: 10),
          PrismSelect<String>(
            labelText: tr(context, 'Category', 'Categoría'),
            value: _category,
            items: [
              for (final c in emojiCategories)
                PrismSelectItem(value: c.$1, label: es ? c.$3 : c.$2),
            ],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 10),
          PrismSelect<String?>(
            labelText: tr(context, 'Pack', 'Paquete'),
            value: packs.any((x) => x.id == _pack) ? _pack : null,
            items: [
              PrismSelectItem(
                value: null,
                label: tr(context, 'No pack', 'Sin paquete'),
              ),
              for (final pk in packs)
                PrismSelectItem(value: pk.id, label: pk.name),
            ],
            onChanged: (v) => setState(() => _pack = v),
          ),
          const SizedBox(height: 10),
          PrismSelect<EmojiScope>(
            labelText: tr(context, 'Who can use it', 'Quién puede usarlo'),
            value: _scope,
            items: [
              for (final s in EmojiScope.values)
                PrismSelectItem(value: s, label: s.label(es)),
            ],
            onChanged: (v) => setState(() => _scope = v ?? _scope),
          ),
          if (_scope == EmojiScope.conversation ||
              _scope == EmojiScope.shared) ...[
            const SizedBox(height: 10),
            PrismSelect<String>(
              labelText: tr(context, 'Conversation', 'Conversación'),
              value: convs.any((c) => c.id == _conv) ? _conv : null,
              items: [
                for (final c in convs)
                  PrismSelectItem(
                    value: c.id,
                    label: (c.title ?? '').isEmpty
                        ? tr(context, 'Conversation', 'Conversación')
                        : c.title!,
                  ),
              ],
              onChanged: (v) => setState(() => _conv = v),
            ),
          ],
          PrismListRow(
            dense: true,
            leading: const Icon(Icons.person_outline),
            title: Text(tr(context, 'Alters', 'Alters')),
            subtitle: Text(
              _owners.isEmpty
                  ? tr(context, 'Not tied to anyone', 'Sin asignar')
                  : [
                      for (final m in members)
                        if (_owners.contains(m.id)) m.name,
                    ].join(', '),
            ),
            onTap: () async {
              final r = await mediaPickMembers(context, ref, initial: _owners);
              if (r != null) setState(() => _owners = r);
            },
          ),
          PrismSelect<String?>(
            labelText: tr(context, 'Created by', 'Creado por'),
            value: members.any((m) => m.id == _creator) ? _creator : null,
            items: [
              PrismSelectItem(
                value: null,
                label: tr(context, 'Unknown', 'Desconocido'),
              ),
              for (final m in members)
                PrismSelectItem(value: m.id, label: m.name),
            ],
            onChanged: (v) => setState(() => _creator = v),
          ),
          PrismSwitchRow(
            title: tr(context, 'Favorite', 'Favorito'),
            value: _favorite,
            onChanged: (v) => setState(() => _favorite = v),
          ),
          PrismSwitchRow(
            title: tr(context, 'Animated', 'Animado'),
            subtitle: tr(
              context,
              'Respects reduced motion and the animation setting.',
              'Respeta el movimiento reducido y el ajuste de animación.',
            ),
            value: _animated,
            onChanged: (v) => setState(() => _animated = v),
          ),
          if (_sticker)
            Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(tr(context, 'Sticker size', 'Tamaño')),
                ),
                Expanded(
                  child: Slider(
                    value: _size.clamp(80, 220),
                    min: 80,
                    max: 220,
                    onChanged: (v) => setState(() => _size = v),
                  ),
                ),
                Text('${_size.round()}'),
              ],
            ),
          const SizedBox(height: 16),
          PrismButton(
            label: tr(context, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            expanded: true,
            enabled: _image.isNotEmpty && _code.text.isNotEmpty && err == null,
            onPressed: _save,
          ),
          if (widget.emoji != null) ...[
            const SizedBox(height: 10),
            Text(
              tr(
                context,
                'Messages store the emoji\'s ID, so renaming it or changing its shortcode never breaks old messages.',
                'Los mensajes guardan el ID del emoji, así que cambiar su nombre o código no rompe mensajes antiguos.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final a = ref.read(emojiActionsProvider);
    final code = _code.text.trim();
    final name = _name.text.trim().isEmpty ? code : _name.text.trim();
    final tags = parseTagInput(_tags.text);
    final aliases = [
      for (final x in _aliases.text.split(','))
        if (x.trim().isNotEmpty) x.trim(),
    ];
    final old = widget.emoji;
    if (old == null) {
      final r = await a.createEmoji(
        name: name,
        shortcode: code,
        image: _image,
        sticker: _sticker,
        animated: _animated,
        category: _category,
        tags: tags,
        aliases: aliases,
        creator: _creator,
        owners: _owners,
        packId: _pack,
        scope: _scope,
        conversationId: _conv,
        stickerSize: _sticker ? _size.round() : null,
      );
      if (_favorite) await a.save(r.copyWith(isPinned: true));
    } else {
      final fields = {...old.record.fields};
      fields['code'] = code;
      fields['img'] = _image;
      fields['cat'] = _category;
      fields['aliases'] = aliases;
      fields['owners'] = _owners;
      fields['scope'] = _scope.name;
      if (_animated) {
        fields['animated'] = true;
      } else {
        fields.remove('animated');
      }
      if (_conv != null &&
          (_scope == EmojiScope.conversation || _scope == EmojiScope.shared)) {
        fields['conv'] = _conv;
      } else {
        fields.remove('conv');
      }
      if (_sticker) fields['size'] = _size.round();
      await a.save(
        old.record
            .copyWith(
              title: name,
              tags: tags,
              parentId: _pack,
              memberId: _creator,
              isPinned: _favorite,
              isPrivate: _scope == EmojiScope.private,
            )
            .withFields(fields),
      );
    }
    // Tag the image in the library so it shows under Emojis / Stickers.
    await ref
        .read(mediaHubActionsProvider)
        .setClass(_image, _sticker ? MediaClass.sticker : MediaClass.emoji);
    if (mounted) Navigator.of(context).pop();
  }
}

/// Creates or edits a pack.
Future<void> editPackSheet(
  BuildContext context,
  WidgetRef ref, {
  EmojiPack? pack,
  bool stickers = false,
}) {
  final name = TextEditingController(text: pack?.name ?? '');
  final desc = TextEditingController(text: pack?.description ?? '');
  int? color = pack?.color;
  var isStickers = pack?.isStickerPack ?? stickers;
  return PrismSheet.show<void>(
    context: context,
    title: pack == null
        ? tr(context, 'New pack', 'Nuevo paquete')
        : tr(context, 'Edit pack', 'Editar paquete'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          PrismTextField(
            controller: name,
            labelText: tr(ctx, 'Name', 'Nombre'),
            autofocus: true,
          ),
          const SizedBox(height: 10),
          PrismTextField(
            controller: desc,
            labelText: tr(ctx, 'Description', 'Descripción'),
            maxLines: 3,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final c in mediaColorLabels)
                GestureDetector(
                  onTap: () => set(() => color = color == c ? null : c),
                  child: CircleAvatar(
                    radius: 13,
                    backgroundColor: Color(c),
                    child: color == c
                        ? const Icon(Icons.check, size: 13, color: Colors.white)
                        : null,
                  ),
                ),
            ],
          ),
          if (pack == null)
            PrismSwitchRow(
              title: tr(ctx, 'Sticker pack', 'Paquete de stickers'),
              value: isStickers,
              onChanged: (v) => set(() => isStickers = v),
            ),
          const SizedBox(height: 12),
          PrismButton(
            label: tr(ctx, 'Save', 'Guardar'),
            tone: PrismButtonTone.filled,
            onPressed: () async {
              final n = name.text.trim();
              if (n.isEmpty) return;
              final a = ref.read(emojiActionsProvider);
              if (pack == null) {
                await a.createPack(
                  name: n,
                  description: desc.text.trim(),
                  stickers: isStickers,
                  color: color,
                );
              } else {
                final f = {...pack.record.fields};
                color == null ? f.remove('color') : f['color'] = color;
                await a.save(
                  pack.record
                      .copyWith(title: n, body: desc.text.trim())
                      .withFields(f),
                );
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}

class _PacksView extends ConsumerWidget {
  const _PacksView();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(emojiPacksProvider);
    final emojis = ref.watch(customEmojisProvider);
    final a = ref.read(emojiActionsProvider);
    if (packs.isEmpty) {
      return EmptyState(
        icon: const Icon(Icons.inventory_2_outlined),
        title: tr(context, 'No packs yet', 'Aún no hay paquetes'),
        subtitle: tr(
          context,
          'Group emojis and stickers into packs you can turn on and off, share and back up.',
          'Agrupa emojis y stickers en paquetes que puedes activar, compartir y respaldar.',
        ),
        actionLabel: tr(context, 'New pack', 'Nuevo paquete'),
        onAction: () => editPackSheet(context, ref),
      );
    }
    return ReorderableListView.builder(
      padding: EdgeInsets.fromLTRB(8, 0, 8, NavBarInset.of(context) + 32),
      itemCount: packs.length,
      onReorder: (from, to) async {
        final list = [...packs];
        final moved = list.removeAt(from);
        list.insert(to > from ? to - 1 : to, moved);
        for (var i = 0; i < list.length; i++) {
          if (list[i].sortOrder != i)
            await a.save(list[i].record.copyWith(sortOrder: i));
        }
      },
      itemBuilder: (c, i) {
        final pk = packs[i];
        final items = emojis.where((e) => e.packId == pk.id).toList();
        return PrismListRow(
          key: ValueKey(pk.id),
          leading: SizedBox(
            width: 44,
            height: 44,
            child: items.isEmpty
                ? Icon(
                    pk.isStickerPack
                        ? Icons.sticky_note_2_outlined
                        : Icons.emoji_emotions_outlined,
                    color: pk.color == null ? null : Color(pk.color!),
                  )
                : CustomEmojiImage(
                    id: items.first.id,
                    code: items.first.shortcode,
                    size: 40,
                  ),
          ),
          title: Text(pk.name),
          subtitle: Text(
            '${items.length} · ${pk.isStickerPack ? tr(context, 'stickers', 'stickers') : tr(context, 'emojis', 'emojis')}'
            '${pk.description.isEmpty ? '' : ' · ${pk.description}'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                value: pk.enabled,
                onChanged: (v) => a.setPackEnabled(pk, v),
              ),
              PrismPopupMenu<String>(
                icon: Icons.more_vert,
                items: [
                  PrismMenuItem(
                    value: 'edit',
                    label: tr(context, 'Edit', 'Editar'),
                    icon: Icons.edit_outlined,
                  ),
                  PrismMenuItem(
                    value: 'export',
                    label: tr(context, 'Export', 'Exportar'),
                    icon: Icons.ios_share,
                  ),
                  PrismMenuItem(
                    value: 'delete',
                    label: tr(context, 'Delete pack', 'Eliminar paquete'),
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ],
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      await editPackSheet(context, ref, pack: pk);
                    case 'export':
                      final dir = await getTemporaryDirectory();
                      final safe = pk.name.replaceAll(
                        RegExp(r'[^\w\- ]+'),
                        '_',
                      );
                      final f = File(
                        p.join(dir.path, 'prism-$safe.prismemoji'),
                      );
                      await f.writeAsString(a.exportPack(pk));
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [XFile(f.path, mimeType: 'application/json')],
                          subject: pk.name,
                        ),
                      );
                    case 'delete':
                      final keep = await mediaChoose<bool>(
                        context,
                        title: tr(
                          context,
                          'Delete ${pk.name}?',
                          '¿Eliminar ${pk.name}?',
                        ),
                        options: [
                          (
                            true,
                            tr(
                              context,
                              'Delete the pack, keep its emojis',
                              'Eliminar el paquete y conservar sus emojis',
                            ),
                            Icons.inventory_2_outlined,
                          ),
                          (
                            false,
                            tr(
                              context,
                              'Delete the pack and its emojis',
                              'Eliminar el paquete y sus emojis',
                            ),
                            Icons.delete_forever_outlined,
                          ),
                        ],
                      );
                      if (keep == null) return;
                      await a.deletePack(pk.id, withEmojis: !keep);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmojiSettingsView extends ConsumerWidget {
  const _EmojiSettingsView();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(emojiSettingsProvider);
    final a = ref.read(emojiActionsProvider);
    final quick = s.quickReactions ?? AppConstants.quickReactions;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, NavBarInset.of(context) + 32),
      children: [
        PrismSwitchRow(
          title: tr(
            context,
            'Show the sender\'s own emojis first',
            'Mostrar primero los emojis del remitente',
          ),
          value: s.prioritizeSender,
          onChanged: (v) => a.saveSettings({'prioritize': v}),
        ),
        PrismSwitchRow(
          title: tr(
            context,
            'Animate emojis and stickers',
            'Animar emojis y stickers',
          ),
          subtitle: tr(
            context,
            'Also paused whenever the system asks for reduced motion.',
            'También se pausan si el sistema pide menos movimiento.',
          ),
          value: s.animate,
          onChanged: (v) => a.saveSettings({'animate': v}),
        ),
        PrismSwitchRow(
          title: tr(
            context,
            'Suggest emojis when typing :',
            'Sugerir emojis al escribir :',
          ),
          value: s.autocomplete,
          onChanged: (v) => a.saveSettings({'autocomplete': v}),
        ),
        PrismSwitchRow(
          title: tr(
            context,
            'Turn typed :shortcodes: into emojis',
            'Convertir :códigos: escritos en emojis',
          ),
          value: s.autoConvert,
          onChanged: (v) => a.saveSettings({'convert': v}),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                tr(context, 'Picker density', 'Densidad del selector'),
              ),
            ),
            SizedBox(
              width: 180,
              child: Slider(
                value: s.density.toDouble().clamp(5, 12),
                min: 5,
                max: 12,
                divisions: 7,
                label: '${s.density}',
                onChanged: (v) => a.saveSettings({'density': v.round()}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tr(context, 'Quick reactions', 'Reacciones rápidas'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < quick.length; i++)
              GestureDetector(
                onTap: () async {
                  final pick = await showChatEmojiPicker(
                    context,
                    allowStickers: false,
                  );
                  if (pick == null || pick is GifPick) return;
                  final next = [...quick]..[i] = pick.text;
                  await a.saveSettings({'quick': next});
                },
                onLongPress: quick.length <= 1
                    ? null
                    : () => a.saveSettings({
                        'quick': [...quick]..removeAt(i),
                      }),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: lookFillOf(context, Theme.of(context).colorScheme.surfaceContainerHigh),
                    shape: BoxShape.circle,
                  ),
                  child: AnyEmoji(quick[i], size: 28),
                ),
              ),
            if (quick.length < 8)
              PrismIconButton(
                icon: Icons.add,
                tooltip: tr(context, 'Add', 'Añadir'),
                onPressed: () async {
                  final pick = await showChatEmojiPicker(
                    context,
                    allowStickers: false,
                  );
                  if (pick == null || pick is GifPick) return;
                  await a.saveSettings({
                    'quick': [...quick, pick.text],
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            'Tap to change, long-press to remove. Custom emojis work too.',
            'Toca para cambiar, mantén pulsado para quitar. También sirven emojis propios.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        PrismButton(
          label: tr(context, 'Reset quick reactions', 'Restablecer reacciones'),
          density: PrismControlDensity.compact,
          onPressed: () => a.saveSettings({'quick': null}),
        ),
      ],
    );
  }
}
