import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';

import 'package:prism_plurality/features/media_hub/emoji_data.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/media_hub/views/media_widgets.dart';
import 'package:prism_plurality/features/media_hub/views/whatsapp_import.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';
import 'package:prism_plurality/shared/widgets/prism_emoji_picker.dart';

/// Whether custom emoji should animate here (setting + system reduced motion).
bool emojiAnimates(BuildContext context, WidgetRef ref) =>
    ref.watch(emojiSettingsProvider.select((s) => s.animate)) &&
    !MediaQuery.disableAnimationsOf(context);

/// Renders a custom emoji or sticker image. Deleted emojis fall back to their
/// shortcode so old messages still read correctly.
class CustomEmojiImage extends ConsumerWidget {
  const CustomEmojiImage({
    super.key,
    required this.id,
    required this.code,
    this.size = 22,
    this.semanticLabel,
  });

  final String id;
  final String code;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(customEmojiByIdProvider.select((m) => m[id]));
    if (e == null) {
      return Text(
        ':$code:',
        style: TextStyle(
          fontSize: size * 0.62,
          color: Theme.of(context).hintColor,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    final bytes = ref.watch(socialImageProvider(e.image));
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final child = bytes == null
        ? SizedBox.square(dimension: size)
        : Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.contain,
            cacheWidth: (size * dpr).round().clamp(16, 512),
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (c, _, _) => Text(':${e.shortcode}:'),
          );
    return Semantics(
      label: semanticLabel ?? ':${e.shortcode}:',
      image: true,
      child: TickerMode(enabled: emojiAnimates(context, ref), child: child),
    );
  }
}

/// Renders a Unicode emoji or a custom token at a size.
class AnyEmoji extends StatelessWidget {
  const AnyEmoji(this.value, {super.key, this.size = 22});
  final String value;
  final double size;
  @override
  Widget build(BuildContext context) {
    final m = customEmojiTokenRe.matchAsPrefix(value);
    if (m != null) {
      return CustomEmojiImage(id: m.group(3)!, code: m.group(2)!, size: size);
    }
    return Text(value, style: TextStyle(fontSize: size * 0.9));
  }
}

/// Text with custom emoji tokens drawn inline as images.
class CustomEmojiText extends StatelessWidget {
  const CustomEmojiText(
    this.text, {
    super.key,
    this.style,
    this.emojiSize,
    this.maxLines,
  });
  final String text;
  final TextStyle? style;
  final double? emojiSize;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final size = emojiSize ?? (base.fontSize ?? 14) * 1.35;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in customEmojiTokenRe.allMatches(text)) {
      if (m.start > last)
        spans.add(TextSpan(text: text.substring(last, m.start)));
      final sticker = m.group(1) != null;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: CustomEmojiImage(
            id: m.group(3)!,
            code: m.group(2)!,
            size: sticker ? size * 3 : size,
          ),
        ),
      );
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// What the chat emoji picker returned.
sealed class EmojiPick {
  const EmojiPick();

  /// The text to insert or react with.
  String get text;
}

class UnicodePick extends EmojiPick {
  const UnicodePick(this.text);
  @override
  final String text;
}

class CustomPick extends EmojiPick {
  const CustomPick(this.emoji);
  final CustomEmoji emoji;
  @override
  String get text => emoji.token;
}

/// A GIF from the library; attached rather than inserted as text.
class GifPick extends EmojiPick {
  const GifPick(this.src);
  final String src;
  @override
  String get text => '';
}

enum _EmojiTab { recent, custom, stickers, gifs, unicode }

/// The chat emoji picker: recent & frequent, favourites, custom emojis,
/// stickers, GIFs from the library and the full Unicode set.
Future<EmojiPick?> showChatEmojiPicker(
  BuildContext context, {
  String? conversationId,
  String? memberId,
  bool allowStickers = true,
  bool allowGifs = false,
}) {
  return PrismSheet.showFullScreen<EmojiPick>(
    context: context,
    builder: (ctx, scroll) => _ChatEmojiPicker(
      conversationId: conversationId,
      memberId: memberId,
      allowStickers: allowStickers,
      allowGifs: allowGifs,
      scroll: scroll,
    ),
  );
}

class _ChatEmojiPicker extends ConsumerStatefulWidget {
  const _ChatEmojiPicker({
    required this.conversationId,
    required this.memberId,
    required this.allowStickers,
    required this.allowGifs,
    required this.scroll,
  });
  final String? conversationId;
  final String? memberId;
  final bool allowStickers;
  final bool allowGifs;
  final ScrollController scroll;
  @override
  ConsumerState<_ChatEmojiPicker> createState() => _ChatEmojiPickerState();
}

class _ChatEmojiPickerState extends ConsumerState<_ChatEmojiPicker> {
  final _search = TextEditingController();
  _EmojiTab _tab = _EmojiTab.recent;
  String? _pack;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(EmojiPick p) {
    if (p is! GifPick) ref.read(emojiActionsProvider).noteUse(p.text);
    Navigator.of(context).pop(p);
  }

  List<CustomEmoji> _custom({required bool stickers}) {
    final s = ref.watch(emojiSettingsProvider);
    var list = visibleEmojis(
      ref.watch(customEmojisProvider),
      ref.watch(emojiPacksProvider),
      stickers: stickers,
      memberId: widget.memberId,
      conversationId: widget.conversationId,
    );
    if (_pack != null) list = list.where((e) => e.packId == _pack).toList();
    final q = _search.text;
    if (q.isNotEmpty) list = list.where((e) => e.matches(q)).toList();
    // The current sender's own emojis come first when that's turned on.
    if (s.prioritizeSender && widget.memberId != null) {
      final mine = list
          .where(
            (e) =>
                e.creator == widget.memberId ||
                e.owners.contains(widget.memberId),
          )
          .toList();
      list = [...mine, ...list.where((e) => !mine.contains(e))];
    }
    return list;
  }

  void _preview(CustomEmoji e) => PrismSheet.show<void>(
    context: context,
    title: ':${e.shortcode}:',
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomEmojiImage(
            id: e.id,
            code: e.shortcode,
            size: e.isSticker ? 160 : 96,
          ),
          const SizedBox(height: 8),
          Text(e.name, style: Theme.of(ctx).textTheme.titleMedium),
          if (e.tags.isNotEmpty)
            Text(
              e.tags.map((t) => '#$t').join(' '),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PrismButton(
                label: e.favorite
                    ? tr(ctx, 'Unfavorite', 'Quitar favorito')
                    : tr(ctx, 'Favorite', 'Favorito'),
                icon: e.favorite ? Icons.star : Icons.star_border,
                density: PrismControlDensity.compact,
                onPressed: () {
                  ref.read(emojiActionsProvider).setFavorite(e, !e.favorite);
                  Navigator.of(ctx).pop();
                },
              ),
              if (widget.conversationId != null) ...[
                const SizedBox(width: 8),
                PrismButton(
                  label: tr(ctx, 'Pin to this chat', 'Fijar en este chat'),
                  icon: Icons.push_pin_outlined,
                  density: PrismControlDensity.compact,
                  onPressed: () {
                    ref
                        .read(emojiActionsProvider)
                        .toggleConversationFavorite(
                          widget.conversationId!,
                          e.token,
                        );
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
              const SizedBox(width: 8),
              PrismButton(
                label: tr(ctx, 'Use', 'Usar'),
                tone: PrismButtonTone.filled,
                density: PrismControlDensity.compact,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _pick(CustomPick(e));
                },
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _grid(List<String> values, {double cell = 44}) {
    final byId = ref.watch(customEmojiByIdProvider);
    return Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        for (final v in values)
          _cell(
            cell,
            AnyEmoji(v, size: cell * .62),
            onTap: () {
              final m = customEmojiTokenRe.matchAsPrefix(v);
              final e = m == null ? null : byId[m.group(3)];
              _pick(e != null ? CustomPick(e) : UnicodePick(v));
            },
            onLongPress: () {
              final m = customEmojiTokenRe.matchAsPrefix(v);
              final e = m == null ? null : byId[m.group(3)];
              if (e != null) _preview(e);
            },
            label: v,
          ),
      ],
    );
  }

  Widget _cell(
    double size,
    Widget child, {
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    required String label,
  }) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      onLongPress: onLongPress,
      radius: size / 2,
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    ),
  );

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
    child: Text(title, style: Theme.of(context).textTheme.labelLarge),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(emojiSettingsProvider);
    final es = isSpanish(context);
    final width = MediaQuery.sizeOf(context).width - 24;
    final cell = (width / s.density.clamp(5, 12)).floorToDouble().clamp(
      32.0,
      64.0,
    );
    final packs = ref
        .watch(emojiPacksProvider)
        .where((p) => p.enabled)
        .toList();
    final tabs = [
      (_EmojiTab.recent, tr(context, 'Recent', 'Recientes'), Icons.history),
      (
        _EmojiTab.custom,
        tr(context, 'Custom', 'Propios'),
        Icons.emoji_emotions_outlined,
      ),
      if (widget.allowStickers)
        (
          _EmojiTab.stickers,
          tr(context, 'Stickers', 'Stickers'),
          Icons.sticky_note_2_outlined,
        ),
      if (widget.allowGifs) (_EmojiTab.gifs, 'GIF', Icons.gif_box_outlined),
      (_EmojiTab.unicode, tr(context, 'All emoji', 'Todos'), Icons.mood),
    ];

    Widget body;
    switch (_tab) {
      case _EmojiTab.recent:
        final favs = widget.conversationId == null
            ? const <String>[]
            : s.favoritesFor(widget.conversationId!);
        final starred = [
          for (final e in _custom(stickers: false))
            if (e.favorite) e.token,
        ];
        final recent = s.recent;
        final frequent = frequentEmoji(
          s,
        ).where((x) => !recent.take(12).contains(x)).toList();
        body = ListView(
          controller: widget.scroll,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            if (favs.isNotEmpty) ...[
              _section(
                tr(context, 'Pinned in this chat', 'Fijados en este chat'),
              ),
              _grid(favs, cell: cell),
            ],
            if (starred.isNotEmpty) ...[
              _section(tr(context, 'Favorites', 'Favoritos')),
              _grid(starred, cell: cell),
            ],
            if (recent.isNotEmpty) ...[
              _section(tr(context, 'Recently used', 'Usados recientemente')),
              _grid(recent, cell: cell),
            ],
            if (frequent.isNotEmpty) ...[
              _section(tr(context, 'Frequently used', 'Más usados')),
              _grid(frequent, cell: cell),
            ],
            if (favs.isEmpty && starred.isEmpty && recent.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(
                    context,
                    'Emoji you use show up here.',
                    'Aquí aparecen los emoji que uses.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        );
      case _EmojiTab.custom:
      case _EmojiTab.stickers:
        final stickers = _tab == _EmojiTab.stickers;
        final list = _custom(stickers: stickers);
        final groups = <String, List<CustomEmoji>>{};
        for (final e in list) {
          (groups[e.category] ??= []).add(e);
        }
        final size = stickers ? cell * 2 : cell;
        body = list.isEmpty
            ? EmptyState(
                icon: Icon(
                  stickers
                      ? Icons.sticky_note_2_outlined
                      : Icons.emoji_emotions_outlined,
                ),
                title: stickers
                    ? tr(context, 'No stickers yet', 'Aún no hay stickers')
                    : tr(
                        context,
                        'No custom emoji yet',
                        'Aún no hay emoji propios',
                      ),
                subtitle: tr(
                  context,
                  'Make them in Media › Emojis & stickers.',
                  'Créalos en Medios › Emojis y stickers.',
                ),
                actionLabel: stickers
                    ? tr(
                        context,
                        'Import WhatsApp stickers',
                        'Importar stickers de WhatsApp',
                      )
                    : null,
                onAction: stickers
                    ? () => importWhatsAppStickersFlow(
                        context,
                        ref,
                        creator: widget.memberId,
                      )
                    : null,
              )
            : ListView(
                controller: widget.scroll,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  if (stickers)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PrismButton(
                        label: tr(
                          context,
                          'Import WhatsApp stickers',
                          'Importar stickers de WhatsApp',
                        ),
                        icon: Icons.file_download_outlined,
                        density: PrismControlDensity.compact,
                        onPressed: () => importWhatsAppStickersFlow(
                          context,
                          ref,
                          creator: widget.memberId,
                        ),
                      ),
                    ),
                  for (final g in groups.entries) ...[
                    _section(emojiCategoryLabel(g.key, es)),
                    Wrap(
                      spacing: 2,
                      runSpacing: 2,
                      children: [
                        for (final e in g.value)
                          _cell(
                            size,
                            CustomEmojiImage(
                              id: e.id,
                              code: e.shortcode,
                              size: size * .78,
                            ),
                            onTap: () => _pick(CustomPick(e)),
                            onLongPress: () => _preview(e),
                            label: ':${e.shortcode}:',
                          ),
                      ],
                    ),
                  ],
                ],
              );
      case _EmojiTab.gifs:
        final gifs = ref
            .watch(liveMediaProvider)
            .where((e) => e.isAnimated)
            .where(
              (e) =>
                  _search.text.isEmpty ||
                  e.displayName.toLowerCase().contains(
                    _search.text.toLowerCase(),
                  ),
            )
            .toList();
        body = gifs.isEmpty
            ? EmptyState(
                icon: const Icon(Icons.gif_box_outlined),
                title: tr(
                  context,
                  'No GIFs in your library',
                  'No hay GIF en tu biblioteca',
                ),
                subtitle: tr(
                  context,
                  'GIFs you add to Media show up here. Prism doesn\'t search the web for GIFs.',
                  'Los GIF que añadas a Medios aparecen aquí. Prism no busca GIF en internet.',
                ),
              )
            : GridView.builder(
                controller: widget.scroll,
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 140,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemCount: gifs.length,
                itemBuilder: (c, i) => GestureDetector(
                  onTap: () => _pick(GifPick(gifs[i].src)),
                  child: TickerMode(
                    enabled: emojiAnimates(context, ref),
                    child: MediaThumb(
                      entry: gifs[i],
                      size: 140,
                      radius: 10,
                      showType: false,
                    ),
                  ),
                ),
              );
      case _EmojiTab.unicode:
        body = EmojiPicker(
          onEmojiSelected: (_, e) => _pick(UnicodePick(e.emoji)),
          config: PrismIconPicker.emojiConfig(
            theme,
            hintText: tr(context, 'Search emoji', 'Buscar emoji'),
          ),
        );
    }

    final showSearch =
        _tab == _EmojiTab.custom ||
        _tab == _EmojiTab.stickers ||
        _tab == _EmojiTab.gifs;
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: [
              for (final (t, label, icon) in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: label,
                    avatar: Icon(icon, size: 16),
                    selected: _tab == t,
                    onTap: () => setState(() => _tab = t),
                  ),
                ),
            ],
          ),
        ),
        if (showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: PrismTextField(
              controller: _search,
              hintText: tr(
                context,
                'Search by name, :shortcode: or tag',
                'Buscar por nombre, :código: o etiqueta',
              ),
              prefixIcon: const Icon(Icons.search),
              onChanged: (_) => setState(() {}),
            ),
          ),
        if ((_tab == _EmojiTab.custom || _tab == _EmojiTab.stickers) &&
            packs.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PrismChip(
                    label: tr(context, 'All packs', 'Todos'),
                    selected: _pack == null,
                    variant: PrismChipVariant.inline,
                    onTap: () => setState(() => _pack = null),
                  ),
                ),
                for (final p in packs.where(
                  (p) => p.isStickerPack == (_tab == _EmojiTab.stickers),
                ))
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PrismChip(
                      label: p.name,
                      selected: _pack == p.id,
                      variant: PrismChipVariant.inline,
                      onTap: () => setState(() => _pack = p.id),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(child: SectionSwitcher(id: _tab, child: body)),
      ],
    );
  }
}

/// `:` autocomplete suggestions for a composer: emojis whose shortcode
/// starts with what's typed after the last colon.
List<CustomEmoji> emojiSuggestions(
  String text,
  int cursor,
  List<CustomEmoji> available,
) {
  final q = currentShortcodeQuery(text, cursor);
  if (q == null) return const [];
  final starts = available.where((e) => e.shortcode.startsWith(q));
  final contains = available.where(
    (e) => !e.shortcode.startsWith(q) && e.matches(q),
  );
  return [...starts, ...contains].take(8).toList();
}

/// The partial shortcode being typed (`:hap` → `hap`), or null.
String? currentShortcodeQuery(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  final before = text.substring(0, cursor);
  final m = RegExp(r'(?:^|[\s(]):([a-z0-9_]{2,32})$').firstMatch(before);
  return m?.group(1);
}

/// Replaces the partial `:code` before [cursor] with [token] plus a space.
({String text, int cursor}) applyShortcode(
  String text,
  int cursor,
  String token,
) {
  final before = text.substring(0, cursor);
  final start = before.lastIndexOf(':');
  final out = '${text.substring(0, start)}$token ${text.substring(cursor)}';
  return (text: out, cursor: start + token.length + 1);
}

/// For [MediaGroup] filters in pickers that create emojis.
const emojiImageGroups = {
  MediaGroup.images,
  MediaGroup.emojis,
  MediaGroup.stickers,
};

/// A reaction or quick-reaction glyph: custom emoji image or Unicode.
class ReactionGlyph extends StatelessWidget {
  const ReactionGlyph(this.emoji, {super.key, required this.fontSize});
  final String emoji;
  final double fontSize;
  @override
  Widget build(BuildContext context) {
    final m = customEmojiTokenRe.matchAsPrefix(emoji);
    if (m != null) {
      return CustomEmojiImage(
        id: m.group(3)!,
        code: m.group(2)!,
        size: fontSize * 1.25,
      );
    }
    return MemberAvatar.centeredEmoji(emoji, fontSize: fontSize);
  }
}

/// The user's quick reactions (custom ones allowed), or the defaults.
List<String> quickReactionsOf(WidgetRef ref, List<String> defaults) =>
    ref.watch(emojiSettingsProvider.select((s) => s.quickReactions)) ??
    defaults;

/// Suggestions shown above the composer while typing `:code`.
class EmojiSuggestionStrip extends StatelessWidget {
  const EmojiSuggestionStrip({
    super.key,
    required this.emojis,
    required this.onSelect,
    this.maxWidth = 320,
  });
  final List<CustomEmoji> emojis;
  final ValueChanged<CustomEmoji> onSelect;
  final double maxWidth;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: lookFillOf(context, theme.colorScheme.surfaceContainerHigh),
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 240),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 6),
          children: [
            for (final e in emojis)
              PrismListRow(
                dense: true,
                leading: CustomEmojiImage(
                  id: e.id,
                  code: e.shortcode,
                  size: 26,
                ),
                title: Text(':${e.shortcode}:'),
                subtitle: e.name == e.shortcode ? null : Text(e.name),
                onTap: () => onSelect(e),
              ),
          ],
        ),
      ),
    );
  }
}
