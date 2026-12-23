import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/chat/providers/media_state_providers.dart';
import 'package:prism_plurality/features/media_hub/media_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/social/services/social_media.dart';
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

/// Loads the bytes of an entry, wherever it is stored. Null when the file
/// isn't on this device (yet).
Future<Uint8List?> loadMediaBytes(WidgetRef ref, MediaEntry e) =>
    _loadBytes(ref.read, e);

/// [loadMediaBytes] for code that holds a [ProviderContainer].
Future<Uint8List?> loadMediaBytesFrom(ProviderContainer c, MediaEntry e) =>
    _loadBytes(c.read, e);

Future<Uint8List?> _loadBytes(
  T Function<T>(ProviderListenable<T> provider) read,
  MediaEntry e,
) async {
  switch (e.source) {
    case MediaSource.image:
      return read(socialImageProvider(e.src));
    case MediaSource.library:
    case MediaSource.chat:
      final a = e.attachment;
      if (a == null) return null;
      try {
        return await read(
          mediaFileProvider((
            mediaId: a.mediaId,
            encryptionKeyB64: a.encryptionKeyB64,
            ciphertextHash: a.contentHash,
            plaintextHash: a.plaintextHash,
          )).future,
        );
      } catch (_) {
        return null;
      }
    case MediaSource.avatar:
    case MediaSource.banner:
      final id = e.src.substring(e.src.indexOf(':') + 1);
      final members = read(allMembersProvider).value ?? const <Member>[];
      for (final m in members) {
        if (m.id == id) {
          return e.source == MediaSource.avatar
              ? m.avatarImageData
              : m.pkBannerImageData;
        }
      }
      return null;
    case MediaSource.video:
    case MediaSource.audio:
    case MediaSource.file:
      final path = await localPathOf(e.src);
      if (path == null) return null;
      return File(path).readAsBytes();
  }
}

IconData mediaIcon(MediaEntry e) => switch (e.cls) {
  MediaClass.video => Icons.movie_outlined,
  MediaClass.audio => Icons.graphic_eq,
  MediaClass.music => Icons.music_note_outlined,
  MediaClass.document => Icons.description_outlined,
  MediaClass.svg => Icons.polyline_outlined,
  MediaClass.other => Icons.insert_drive_file_outlined,
  _ => Icons.image_outlined,
};

/// A thumbnail for any library entry. Decodes at display size only.
class MediaThumb extends ConsumerWidget {
  const MediaThumb({
    super.key,
    required this.entry,
    this.size = 110,
    this.radius = 12,
    this.fit = BoxFit.cover,
    this.showType = true,
  });

  final MediaEntry entry;
  final double size;
  final double radius;
  final BoxFit fit;
  final bool showType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cache = (size * dpr).round().clamp(48, 1600);
    // A chosen thumbnail for videos, audio and documents.
    final poster = entry.meta?.str('poster');
    final posterEntry = poster == null || poster == entry.src
        ? null
        : ref.watch(mediaEntryProvider(poster));
    Widget child = posterEntry != null
        ? MediaThumb(
            entry: posterEntry,
            size: size,
            radius: 0,
            fit: fit,
            showType: false,
          )
        : switch (entry.source) {
            MediaSource.image => _memory(
              ref.watch(socialImageProvider(entry.src)),
              cache,
            ),
            MediaSource.library || MediaSource.chat =>
              entry.cls == MediaClass.audio
                  ? _placeholder(context)
                  : _AttachmentThumb(entry: entry, cache: cache, fit: fit),
            MediaSource.avatar ||
            MediaSource.banner => _memberImage(ref, cache),
            MediaSource.file =>
              isImageFileName(entry.name) || isImageFileName(entry.src)
                  ? _FileThumb(src: entry.src, cache: cache, fit: fit)
                  : _placeholder(context),
            MediaSource.video || MediaSource.audio => _placeholder(context),
          };
    if (showType && (entry.source == MediaSource.video || entry.isAnimated)) {
      child = Stack(
        fit: StackFit.expand,
        children: [
          child,
          Positioned(
            right: 6,
            bottom: 6,
            child: _Badge(
              entry.source == MediaSource.video ? Icons.play_arrow : Icons.gif,
            ),
          ),
        ],
      );
    }
    return Semantics(
      image: true,
      label: entry.alt.isNotEmpty ? entry.alt : entry.displayName,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }

  Widget _memory(Uint8List? bytes, int cache) {
    if (bytes == null) return const _Loading();
    return Image.memory(
      bytes,
      fit: fit,
      cacheWidth: cache,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (c, _, _) => _placeholder(c),
    );
  }

  Widget _memberImage(WidgetRef ref, int cache) {
    final id = entry.src.substring(entry.src.indexOf(':') + 1);
    final m = ref.watch(
      allMembersProvider.select(
        (v) => v.value?.where((x) => x.id == id).firstOrNull,
      ),
    );
    final bytes = entry.source == MediaSource.avatar
        ? m?.avatarImageData
        : m?.pkBannerImageData;
    return _memory(bytes, cache);
  }

  Widget _placeholder(BuildContext context) {
    final theme = Theme.of(context);
    final ext = entry.name.contains('.')
        ? entry.name.split('.').last.toUpperCase()
        : '';
    return Container(
      color: lookFillOf(context, theme.colorScheme.surfaceContainerHighest),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            mediaIcon(entry),
            size: size * 0.3,
            color: theme.colorScheme.primary,
          ),
          if (ext.isNotEmpty && size > 70) ...[
            const SizedBox(height: 4),
            Text(ext, style: theme.textTheme.labelSmall),
          ],
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: Icon(icon, size: 16, color: Colors.white),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: lookFillOf(context, Theme.of(context).colorScheme.surfaceContainerHighest));
}

class _AttachmentThumb extends ConsumerWidget {
  const _AttachmentThumb({
    required this.entry,
    required this.cache,
    required this.fit,
  });
  final MediaEntry entry;
  final int cache;
  final BoxFit fit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = entry.attachment;
    if (a == null) return const _Loading();
    final bytes = ref
        .watch(
          mediaFileProvider((
            mediaId: a.mediaId,
            encryptionKeyB64: a.encryptionKeyB64,
            ciphertextHash: a.contentHash,
            plaintextHash: a.plaintextHash,
          )),
        )
        .value;
    if (bytes == null) return const _Loading();
    return Image.memory(
      bytes,
      fit: fit,
      cacheWidth: cache,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const _Loading(),
    );
  }
}

final _pathProvider = FutureProvider.family<String?, String>(
  (ref, src) => localPathOf(src),
);

class _FileThumb extends ConsumerWidget {
  const _FileThumb({required this.src, required this.cache, required this.fit});
  final String src;
  final int cache;
  final BoxFit fit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(_pathProvider(src)).value;
    if (path == null) return const _Loading();
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: cache,
      errorBuilder: (_, _, _) => const _Loading(),
    );
  }
}

/// A selectable gallery tile with optional name and badges.
class MediaTile extends StatelessWidget {
  const MediaTile({
    super.key,
    required this.entry,
    required this.size,
    required this.radius,
    this.selected = false,
    this.selecting = false,
    this.showName = false,
    this.showBadges = true,
    this.onTap,
    this.onLongPress,
  });

  final MediaEntry entry;
  final double size;
  final double radius;
  final bool selected;
  final bool selecting;
  final bool showName;
  final bool showBadges;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = entry.colorLabel;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MediaThumb(entry: entry, size: size, radius: radius),
                if (showBadges && entry.favorite)
                  const Positioned(
                    left: 6,
                    top: 6,
                    child: Icon(
                      Icons.favorite,
                      size: 16,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 4)],
                    ),
                  ),
                if (showBadges &&
                    color != null &&
                    color < mediaColorLabels.length)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Color(mediaColorLabels[color]),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                if (selecting)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(radius),
                        border: selected
                            ? Border.all(
                                color: theme.colorScheme.primary,
                                width: 3,
                              )
                            : null,
                        color: selected
                            ? theme.colorScheme.primary.withValues(alpha: 0.18)
                            : null,
                      ),
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            selected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: selected
                                ? theme.colorScheme.primary
                                : Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (showName)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                entry.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

// ── Prompts ──────────────────────────────────────────────────────────────────

Future<String?> mediaAskText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  int maxLines = 1,
}) {
  final c = TextEditingController(text: initial);
  return PrismDialog.show<String>(
    context: context,
    title: title,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrismTextField(
          controller: c,
          autofocus: true,
          hintText: hint,
          maxLines: maxLines,
          onSubmitted: maxLines == 1 ? (v) => Navigator.of(ctx).pop(v) : null,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            PrismButton(
              label: ctx.l10n.cancel,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            const SizedBox(width: 8),
            PrismButton(
              label: tr(ctx, 'Save', 'Guardar'),
              tone: PrismButtonTone.filled,
              onPressed: () => Navigator.of(ctx).pop(c.text),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Picks one value from a list of labelled options in a sheet.
Future<T?> mediaChoose<T>(
  BuildContext context, {
  required String title,
  required List<(T, String, IconData?)> options,
  T? selected,
}) {
  return PrismSheet.show<T>(
    context: context,
    title: title,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        for (final o in options)
          PrismListRow(
            leading: o.$3 == null ? null : Icon(o.$3),
            title: Text(o.$2),
            trailing: o.$1 == selected ? const Icon(Icons.check) : null,
            onTap: () => Navigator.of(ctx).pop(o.$1),
          ),
      ],
    ),
  );
}

/// Picks any number of alters.
Future<List<String>?> mediaPickMembers(
  BuildContext context,
  WidgetRef ref, {
  required List<String> initial,
  String? title,
}) {
  final members =
      ref.read(userVisibleMembersProvider).value ?? const <Member>[];
  final chosen = {...initial};
  return PrismSheet.show<List<String>>(
    context: context,
    title: title ?? tr(context, 'Alters', 'Alters'),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final m in members)
                  PrismListRow(
                    leading: Text(
                      m.emoji,
                      style: const TextStyle(fontSize: 20),
                    ),
                    title: Text(m.name),
                    trailing: Icon(
                      chosen.contains(m.id)
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                    ),
                    onTap: () => set(() {
                      chosen.contains(m.id)
                          ? chosen.remove(m.id)
                          : chosen.add(m.id);
                    }),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: PrismButton(
              label: tr(ctx, 'Done', 'Listo'),
              tone: PrismButtonTone.filled,
              expanded: true,
              onPressed: () => Navigator.of(ctx).pop(chosen.toList()),
            ),
          ),
        ],
      ),
    ),
  );
}

bool isSpanish(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'es';
