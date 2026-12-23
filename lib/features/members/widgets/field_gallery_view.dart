import 'package:prism_plurality/shared/theme/look_theme.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/media_attachment.dart';
import 'package:prism_plurality/features/chat/providers/media_state_providers.dart';
import 'package:prism_plurality/features/chat/widgets/media/image_viewer.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/providers/bio_image_providers.dart';
import 'package:prism_plurality/shared/l10n/tr.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/theme/app_icons.dart';

/// Returns bytes for a tag that is not in the library yet (an unsaved Studio
/// tray image), or null to fall back to the library.
typedef GalleryBytesOverride = Uint8List? Function(String tag);

/// Renders a field's image references as a gallery using [config].
///
/// Images resolve against the shared encrypted library exactly like inline
/// markdown images do, so a gallery shows the same files the profile always
/// showed — only the arrangement changes.
class FieldGalleryView extends ConsumerStatefulWidget {
  const FieldGalleryView({
    super.key,
    required this.refs,
    required this.config,
    this.bytesOverride,
  });

  final List<FieldImageRef> refs;
  final FieldGalleryConfig config;
  final GalleryBytesOverride? bytesOverride;

  @override
  ConsumerState<FieldGalleryView> createState() => _FieldGalleryViewState();
}

class _FieldGalleryViewState extends ConsumerState<FieldGalleryView> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final library = ref.watch(imageLibraryProvider).value ?? const [];
    final byTag = {for (final a in library) a.tag: a};

    final all = [
      for (final r in widget.refs)
        _GalleryItem(
          tag: r.tag,
          alt: r.alt,
          attachment: byTag[r.tag],
          override: widget.bytesOverride?.call(r.tag),
        ),
    ].where((i) => i.attachment != null || i.override != null).toList();
    if (all.isEmpty) return const SizedBox.shrink();

    final limit = config.collapsedCount;
    final collapsed = !_expanded && limit != null && all.length > limit;
    final items = collapsed ? all.take(limit).toList() : all;

    final theme = Theme.of(context);
    Widget gallery = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return _buildStyle(context, items, width);
      },
    );

    final bg = _hex(config.backgroundColorHex);
    if (bg != null) {
      gallery = DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(config.cornerRadius + 4),
        ),
        child: Padding(padding: const EdgeInsets.all(8), child: gallery),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        gallery,
        if (limit != null && all.length > limit)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(
                _expanded ? AppIcons.expandLess : AppIcons.expandMore,
                size: 18,
              ),
              label: Text(
                _expanded
                    ? tr(context, 'Show less', 'Mostrar menos')
                    : tr(
                        context,
                        'Show all ${all.length}',
                        'Mostrar las ${all.length}',
                      ),
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStyle(
    BuildContext context,
    List<_GalleryItem> items,
    double width,
  ) {
    final c = widget.config;
    final gap = c.spacing;
    final cols = c.columns.clamp(1, 6);
    double cell(int columns) =>
        ((width - gap * (columns - 1)) / columns).clamp(24.0, width);

    Widget tile(_GalleryItem item, {double? ratio, bool caption = true}) =>
        _GalleryTile(
          item: item,
          config: c,
          aspectRatio: ratio ?? c.aspectRatio ?? item.naturalRatio,
          showCaption: caption && c.showCaptions,
          onOpen: c.allowFullscreen ? () => _open(context, item) : null,
        );

    switch (c.style) {
      case FieldGalleryStyle.inline:
      case FieldGalleryStyle.grid:
        final w = cell(cols);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: _wrapAlign(c.alignment),
          children: [
            for (final i in items)
              SizedBox(
                width: w,
                child: tile(i, ratio: c.aspectRatio ?? 1),
              ),
          ],
        );
      case FieldGalleryStyle.thumbnails:
        final side = c.rowHeight * 0.5;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: _wrapAlign(c.alignment),
          children: [
            for (final i in items)
              SizedBox(width: side, child: tile(i, ratio: 1, caption: false)),
          ],
        );
      case FieldGalleryStyle.polaroid:
        final w = cell(cols);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: _wrapAlign(c.alignment),
          children: [
            for (final i in items)
              SizedBox(
                width: w,
                child: _Polaroid(
                  item: i,
                  config: c,
                  onOpen: c.allowFullscreen ? () => _open(context, i) : null,
                ),
              ),
          ],
        );
      case FieldGalleryStyle.masonry:
        return MasonryGridView.count(
          crossAxisCount: cols,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: items.length,
          itemBuilder: (_, index) =>
              tile(items[index], ratio: items[index].naturalRatio),
        );
      case FieldGalleryStyle.collage:
        final first = items.first;
        final rest = items.skip(1).toList();
        final w = cell(cols);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            tile(first, ratio: c.aspectRatio ?? 16 / 9),
            if (rest.isNotEmpty) ...[
              SizedBox(height: gap),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final i in rest)
                    SizedBox(width: w, child: tile(i, ratio: 1)),
                ],
              ),
            ],
          ],
        );
      case FieldGalleryStyle.horizontal:
        final h = c.rowHeight + (c.showCaptions ? 24 : 0);
        return SizedBox(
          height: h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => SizedBox(width: gap),
            itemBuilder: (_, index) {
              final ratio = c.aspectRatio ?? items[index].naturalRatio;
              return SizedBox(
                width: c.rowHeight * ratio,
                child: tile(items[index], ratio: ratio),
              );
            },
          ),
        );
      case FieldGalleryStyle.carousel:
        return _Carousel(
          height: c.rowHeight * 1.5 + (c.showCaptions ? 24 : 0),
          gap: gap,
          count: items.length,
          builder: (index) => tile(items[index], ratio: null),
        );
      case FieldGalleryStyle.stack:
        final fraction = switch (c.imageSize) {
          FieldGalleryImageSize.small => 0.5,
          FieldGalleryImageSize.medium => 0.75,
          FieldGalleryImageSize.large => 1.0,
        };
        return Column(
          crossAxisAlignment: _crossAlign(c.alignment),
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              SizedBox(width: width * fraction, child: tile(items[i])),
            ],
          ],
        );
      case FieldGalleryStyle.fullWidth:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              tile(items[i]),
            ],
          ],
        );
      case FieldGalleryStyle.compact:
        const shown = 4;
        final side = ((width - gap * (shown - 1)) / shown).clamp(24.0, 72.0);
        final visible = items.take(shown).toList();
        final extra = items.length - visible.length;
        return Row(
          children: [
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              SizedBox(
                width: side,
                child: Stack(
                  children: [
                    tile(visible[i], ratio: 1, caption: false),
                    if (extra > 0 && i == visible.length - 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(
                                c.cornerRadius,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '+$extra',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
    }
  }

  Future<void> _open(BuildContext context, _GalleryItem item) async {
    var bytes = item.override;
    final a = item.attachment;
    if (bytes == null && a != null) {
      bytes = await ref.read(mediaFileProvider(a.params).future);
    }
    if (bytes == null || !context.mounted) return;
    ImageViewer.show(
      context,
      imageBytes: bytes,
      caption: item.alt.isEmpty ? null : item.alt,
    );
  }

  static WrapAlignment _wrapAlign(FieldGalleryAlignment a) => switch (a) {
    FieldGalleryAlignment.start => WrapAlignment.start,
    FieldGalleryAlignment.center => WrapAlignment.center,
    FieldGalleryAlignment.end => WrapAlignment.end,
  };

  static CrossAxisAlignment _crossAlign(FieldGalleryAlignment a) => switch (a) {
    FieldGalleryAlignment.start => CrossAxisAlignment.start,
    FieldGalleryAlignment.center => CrossAxisAlignment.center,
    FieldGalleryAlignment.end => CrossAxisAlignment.end,
  };
}

Color? _hex(String? hex) {
  if (hex == null) return null;
  try {
    return AppColors.fromHex(hex);
  } catch (_) {
    return null;
  }
}

extension on MediaAttachment {
  MediaFileParams get params => (
    mediaId: mediaId,
    encryptionKeyB64: encryptionKeyB64,
    ciphertextHash: contentHash,
    plaintextHash: plaintextHash,
  );
}

class _GalleryItem {
  const _GalleryItem({
    required this.tag,
    required this.alt,
    this.attachment,
    this.override,
  });

  final String tag;
  final String alt;
  final MediaAttachment? attachment;
  final Uint8List? override;

  double get naturalRatio {
    final a = attachment;
    if (a != null && a.width > 0 && a.height > 0) return a.width / a.height;
    return 1;
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.item,
    required this.config,
    required this.aspectRatio,
    required this.showCaption,
    this.onOpen,
  });

  final _GalleryItem item;
  final FieldGalleryConfig config;
  final double? aspectRatio;
  final bool showCaption;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(config.cornerRadius);
    Widget image = ClipRRect(
      borderRadius: radius,
      child: AspectRatio(
        aspectRatio: aspectRatio ?? item.naturalRatio,
        child: GalleryImage(
          attachment: item.attachment,
          overrideBytes: item.override,
          semanticLabel: item.alt.isEmpty ? null : item.alt,
        ),
      ),
    );
    if (config.showBorder) {
      image = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color:
                _hex(config.borderColorHex) ?? theme.colorScheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: image,
      );
    }
    if (onOpen != null) {
      image = GestureDetector(onTap: onOpen, child: image);
    }
    if (!showCaption || item.alt.isEmpty) return image;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        image,
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            item.alt,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _Polaroid extends StatelessWidget {
  const _Polaroid({required this.item, required this.config, this.onOpen});

  final _GalleryItem item;
  final FieldGalleryConfig config;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final frame = theme.brightness == Brightness.dark
        ? const Color(0xFFF4F1EA)
        : Colors.white;
    return GestureDetector(
      onTap: onOpen,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: frame,
          borderRadius: BorderRadius.circular(config.cornerRadius / 3),
          border: Border.all(
            color: config.showBorder
                ? (_hex(config.borderColorHex) ??
                      theme.colorScheme.outlineVariant)
                : Colors.black12,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: config.aspectRatio ?? 1,
                child: GalleryImage(
                  attachment: item.attachment,
                  overrideBytes: item.override,
                  semanticLabel: item.alt.isEmpty ? null : item.alt,
                ),
              ),
              SizedBox(
                height: 24,
                child: Center(
                  child: Text(
                    config.showCaptions ? item.alt : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel({
    required this.height,
    required this.gap,
    required this.count,
    required this.builder,
  });

  final double height;
  final double gap;
  final int count;
  final Widget Function(int index) builder;

  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  final _controller = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.count,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (_, index) => Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.gap / 2),
              child: Center(child: widget.builder(index)),
            ),
          ),
        ),
        if (widget.count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.count; i++)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _page
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One library image (or unsaved bytes) decoded at display size. Shared by
/// gallery tiles and the Studio's thumbnails.
class GalleryImage extends ConsumerWidget {
  const GalleryImage({
    super.key,
    this.attachment,
    this.overrideBytes,
    this.semanticLabel,
    this.fit = BoxFit.cover,
  });

  final MediaAttachment? attachment;
  final Uint8List? overrideBytes;
  final String? semanticLabel;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final placeholder = ColoredBox(
      color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
        // Decode near display size instead of the full stored bitmap.
        final cacheWidth = (w * dpr).clamp(64, 2048).round();
        final override = overrideBytes;
        if (override != null) {
          return Image.memory(
            override,
            fit: fit,
            cacheWidth: cacheWidth,
            gaplessPlayback: true,
            semanticLabel: semanticLabel,
            errorBuilder: (_, _, _) => placeholder,
          );
        }
        final a = attachment;
        if (a == null) return placeholder;
        final bytes = ref.watch(mediaFileProvider(a.params));
        return bytes.when(
          loading: () => placeholder,
          error: (_, _) => ColoredBox(
            color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
            child: Icon(
              AppIcons.imageBroken,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          data: (data) => data == null
              ? placeholder
              : Image.memory(
                  data,
                  fit: fit,
                  cacheWidth: cacheWidth,
                  gaplessPlayback: true,
                  semanticLabel: semanticLabel,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        );
      },
    );
  }
}
