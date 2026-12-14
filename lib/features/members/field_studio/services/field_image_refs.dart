/// Pure helpers for reading and editing the image references stored inside a
/// custom field's markdown value.
///
/// Prism custom fields do not have a separate "image" column: an image in a
/// long-text field is a `![alt](tag)` (or legacy `![alt](prism-media://id)`)
/// reference into the shared encrypted image library. Custom Field Studio
/// therefore never invents a new storage shape — every bulk image operation is
/// expressed as an edit of those references in the field's existing value, so
/// profiles, the regular member editor, exports, backups and sync all keep
/// working unchanged.
///
/// Because the reference only *points at* a library image, assigning one image
/// to thirty alters stores one encrypted file and thirty short references, and
/// removing a reference never deletes the underlying library image.
library;

/// Same token shape as the profile renderer (`bio_image_layout.dart`):
/// group 1 = alt text, group 2 = src (tag plus optional `#size` fragment).
final RegExp _imageToken = RegExp(r'!\[([^\]]*)\]\(([^)\s]*)\)');

/// One image reference found in a markdown value.
class FieldImageRef {
  const FieldImageRef({
    required this.start,
    required this.end,
    required this.alt,
    required this.src,
  });

  /// Offset of the `!` that opens the token.
  final int start;

  /// Offset just past the closing `)`.
  final int end;

  final String alt;

  /// Raw src, e.g. `moodboard-1#50%` or `prism-media://uuid`.
  final String src;

  /// The library reference without the sizing fragment.
  String get tag {
    final hash = src.indexOf('#');
    return hash >= 0 ? src.substring(0, hash) : src;
  }

  /// The sizing fragment (without `#`), or null when unsized.
  String? get fragment {
    final hash = src.indexOf('#');
    return hash >= 0 ? src.substring(hash + 1) : null;
  }

  String get token => buildImageToken(tag: tag, alt: alt, fragment: fragment);

  @override
  String toString() => 'FieldImageRef($token @ $start..$end)';
}

/// Builds `![alt](tag#fragment)`. Square brackets are stripped from [alt]
/// because they would terminate the token early.
String buildImageToken({
  required String tag,
  String alt = '',
  String? fragment,
}) {
  final safeAlt = alt.replaceAll(RegExp(r'[\[\]\n\r]'), ' ').trim();
  final src = (fragment == null || fragment.isEmpty) ? tag : '$tag#$fragment';
  return '![$safeAlt]($src)';
}

/// Every image reference in [markdown], in document order. External
/// http(s)/data refs are skipped because the profile renderer drops them too.
List<FieldImageRef> parseImageRefs(String markdown) {
  if (!markdown.contains('![')) return const [];
  final out = <FieldImageRef>[];
  for (final m in _imageToken.allMatches(markdown)) {
    final src = m.group(2) ?? '';
    if (src.isEmpty || _isExternal(src)) continue;
    out.add(
      FieldImageRef(
        start: m.start,
        end: m.end,
        alt: m.group(1) ?? '',
        src: src,
      ),
    );
  }
  return out;
}

bool _isExternal(String src) {
  final lower = src.toLowerCase();
  return lower.startsWith('http:') ||
      lower.startsWith('https:') ||
      lower.startsWith('data:') ||
      lower.startsWith('javascript:');
}

/// Tags referenced by [markdown], in order (duplicates preserved).
List<String> imageTagsIn(String markdown) =>
    parseImageRefs(markdown).map((r) => r.tag).toList();

/// Appends [tokens] to the end of [markdown], each as its own paragraph so the
/// profile renderer treats them as block images. Existing content is kept
/// untouched — append is the Studio's default, non-destructive behaviour.
String appendImageTokens(String markdown, List<String> tokens) {
  if (tokens.isEmpty) return markdown;
  final body = markdown.trimRight();
  final joined = tokens.join('\n\n');
  if (body.isEmpty) return joined;
  return '$body\n\n$joined';
}

/// Removes every image reference, keeping all text. Used by "replace existing
/// images" (after explicit confirmation) and by gallery layouts that render the
/// text and the images separately.
String stripImageRefs(String markdown) {
  final refs = parseImageRefs(markdown);
  if (refs.isEmpty) return markdown;
  final buffer = StringBuffer();
  var cursor = 0;
  for (final r in refs) {
    buffer.write(markdown.substring(cursor, r.start));
    cursor = r.end;
  }
  buffer.write(markdown.substring(cursor));
  return _tidy(buffer.toString());
}

/// Replaces all existing image references with [tokens], keeping the text.
String replaceImageTokens(String markdown, List<String> tokens) =>
    appendImageTokens(stripImageRefs(markdown), tokens);

/// Removes only the [index]th image reference. Text and other images stay.
String removeImageRefAt(String markdown, int index) {
  final refs = parseImageRefs(markdown);
  if (index < 0 || index >= refs.length) return markdown;
  final r = refs[index];
  return _tidy(markdown.substring(0, r.start) + markdown.substring(r.end));
}

/// Moves the image at [from] to position [to] (both in image order). The
/// image tokens swap places in the document; surrounding text never moves.
String reorderImageRefs(String markdown, int from, int to) {
  final refs = parseImageRefs(markdown);
  if (from < 0 || from >= refs.length) return markdown;
  final clampedTo = to.clamp(0, refs.length - 1);
  if (from == clampedTo) return markdown;
  final tokens = [for (final r in refs) markdown.substring(r.start, r.end)];
  final moved = tokens.removeAt(from);
  tokens.insert(clampedTo, moved);
  return _rewriteTokens(markdown, refs, tokens);
}

/// Rewrites the alt text (used as caption / alternative text) of image [index].
String setImageAltAt(String markdown, int index, String alt) {
  final refs = parseImageRefs(markdown);
  if (index < 0 || index >= refs.length) return markdown;
  final tokens = [for (final r in refs) markdown.substring(r.start, r.end)];
  final r = refs[index];
  tokens[index] = buildImageToken(tag: r.tag, alt: alt, fragment: r.fragment);
  return _rewriteTokens(markdown, refs, tokens);
}

/// Points every reference to [oldTag] at [newTag] instead (sizing and alt
/// preserved). Used when an unsaved tray image is renamed after assignment.
String renameImageTag(String markdown, String oldTag, String newTag) {
  final refs = parseImageRefs(markdown);
  if (refs.isEmpty || oldTag == newTag) return markdown;
  var changed = false;
  final tokens = <String>[];
  for (final r in refs) {
    if (r.tag == oldTag) {
      changed = true;
      tokens.add(
        buildImageToken(tag: newTag, alt: r.alt, fragment: r.fragment),
      );
    } else {
      tokens.add(markdown.substring(r.start, r.end));
    }
  }
  return changed ? _rewriteTokens(markdown, refs, tokens) : markdown;
}

/// Removes every reference to [tag] (e.g. the user dropped an unsaved tray
/// image that had already been assigned).
String removeImageTag(String markdown, String tag) {
  var out = markdown;
  while (true) {
    final refs = parseImageRefs(out);
    final idx = refs.indexWhere((r) => r.tag == tag);
    if (idx < 0) return out;
    out = removeImageRefAt(out, idx);
  }
}

String _rewriteTokens(
  String markdown,
  List<FieldImageRef> refs,
  List<String> tokens,
) {
  final buffer = StringBuffer();
  var cursor = 0;
  for (var i = 0; i < refs.length; i++) {
    buffer
      ..write(markdown.substring(cursor, refs[i].start))
      ..write(tokens[i]);
    cursor = refs[i].end;
  }
  buffer.write(markdown.substring(cursor));
  return buffer.toString();
}

/// Collapses the blank-line runs left behind by removed tokens and trims
/// trailing whitespace, without touching intentional single blank lines.
String _tidy(String markdown) => markdown
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

/// Number of references gained per tag between [before] and [after]
/// (multiset difference). Used by the change summary.
int addedImageCount(String before, String after) {
  final counts = <String, int>{};
  for (final t in imageTagsIn(before)) {
    counts[t] = (counts[t] ?? 0) + 1;
  }
  var added = 0;
  for (final t in imageTagsIn(after)) {
    final c = counts[t] ?? 0;
    if (c > 0) {
      counts[t] = c - 1;
    } else {
      added++;
    }
  }
  return added;
}

/// Number of references lost between [before] and [after].
int removedImageCount(String before, String after) =>
    addedImageCount(after, before);
