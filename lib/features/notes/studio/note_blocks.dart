/// The block model behind the Notes editor.
///
/// A note's body stays plain Markdown in the notes table, so every note
/// written before the editor existed opens unchanged, and anything that
/// reads note bodies elsewhere in Prism (previews, chat cards, widgets,
/// exports, sync) keeps working. The editor splits the body into blocks,
/// and joins them back into Markdown on save.
///
/// Extra block settings (alignment, indent, author, image width, due date,
/// assignee…) ride along in an HTML comment on the line before the block,
/// `<!--b align=center who=abc-->`, which Markdown renderers ignore.
library;

import 'dart:convert';

enum BlockType {
  paragraph,
  heading,
  bullet,
  numbered,
  todo,
  quote,
  callout,
  divider,
  code,
  math,
  table,
  toggle,
  image,
  video,
  audio,
  file,
  sketch,
}

/// Block types that sit in a list and join with single newlines.
const listBlockTypes = {BlockType.bullet, BlockType.numbered, BlockType.todo};

/// Callout styles: `> [!kind] title`.
const calloutKinds = ['note', 'tip', 'info', 'warning', 'important', 'success', 'question'];

int _idSeed = 0;
String newBlockId() => 'b${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_idSeed++).toRadixString(36)}';

class NoteBlock {
  NoteBlock({
    String? id,
    required this.type,
    this.text = '',
    this.level = 1,
    this.indent = 0,
    this.checked = false,
    this.lang = '',
    this.kind = 'note',
    this.title = '',
    this.src = '',
    this.rows,
    Map<String, String>? attrs,
  }) : id = id ?? newBlockId(),
       attrs = attrs ?? {};

  final String id;
  BlockType type;

  /// Main text (paragraph text, list item text, code, math source, callout
  /// body, toggle body, image caption, file name, sketch JSON).
  String text;

  /// Heading level 1–6.
  int level;

  /// Nesting for list items (0–6).
  int indent;
  bool checked;

  /// Code language.
  String lang;

  /// Callout kind.
  String kind;

  /// Callout / toggle title.
  String title;

  /// Media reference for image / video / audio / file blocks.
  String src;

  /// Table cells, first row is the header.
  List<List<String>>? rows;

  /// Extra settings: align, who (author), due, assignee, desc, width, size,
  /// color, open (toggle).
  final Map<String, String> attrs;

  String? get align => attrs['align'];
  String? get author => attrs['who'];
  DateTime? get due => DateTime.tryParse(attrs['due'] ?? '');
  String? get assignee => attrs['for'];
  String? get description => attrs['desc'];
  double? get width => double.tryParse(attrs['width'] ?? '');
  double? get size => double.tryParse(attrs['size'] ?? '');

  NoteBlock copy({bool newId = true}) => NoteBlock(
    id: newId ? null : id,
    type: type,
    text: text,
    level: level,
    indent: indent,
    checked: checked,
    lang: lang,
    kind: kind,
    title: title,
    src: src,
    rows: rows == null ? null : [for (final r in rows!) [...r]],
    attrs: {...attrs},
  );

  /// Whether the block is edited as one line of inline text.
  bool get isTextual => switch (type) {
    BlockType.paragraph || BlockType.heading || BlockType.bullet || BlockType.numbered || BlockType.todo || BlockType.quote => true,
    _ => false,
  };

  bool get isEmptyText => isTextual && text.trim().isEmpty;

  @override
  String toString() => 'NoteBlock($type, ${jsonEncode(text)})';
}

// ─────────────────────────────── Parsing ───────────────────────────────

final _attrRe = RegExp(r'^<!--b ([^>]*)-->\s*$');
final _headingRe = RegExp(r'^(#{1,6})\s+(.*)$');
final _todoRe = RegExp(r'^(\s*)[-*+]\s+\[([ xX])\]\s?(.*)$');
final _bulletRe = RegExp(r'^(\s*)[-*+]\s+(.*)$');
final _numberRe = RegExp(r'^(\s*)\d{1,4}[.)]\s+(.*)$');
final _dividerRe = RegExp(r'^\s*(?:-{3,}|\*{3,}|_{3,})\s*$');
final _fenceRe = RegExp(r'^\s*(`{3,}|~{3,})\s*([\w+#.-]*)\s*$');
final _calloutRe = RegExp(r'^>\s*\[!(\w+)\]\s*(.*)$');
final _imageLineRe = RegExp(r'^!\[([^\]]*)\]\(([^)\s]+)\)\s*$');
final _fileLineRe = RegExp(r'^\[📎\s*([^\]]*)\]\(([^)\s]+)\)\s*$');
final _tableRowRe = RegExp(r'^\s*\|.*\|\s*$');
final _tableSepRe = RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$');

Map<String, String> parseBlockAttrs(String s) {
  final out = <String, String>{};
  for (final m in RegExp(r'(\w+)=("(?:[^"\\]|\\.)*"|\S+)').allMatches(s)) {
    var v = m.group(2)!;
    if (v.startsWith('"')) {
      try {
        v = jsonDecode(v) as String;
      } catch (_) {
        v = v.substring(1, v.length - 1);
      }
    }
    out[m.group(1)!] = v;
  }
  return out;
}

String _encodeAttrs(Map<String, String> attrs) => attrs.entries
    .where((e) => e.value.isNotEmpty)
    .map((e) => '${e.key}=${RegExp(r'^[\w:./#+-]+$').hasMatch(e.value) ? e.value : jsonEncode(e.value)}')
    .join(' ');

int _indentOf(String ws) => (ws.replaceAll('\t', '  ').length / 2).floor().clamp(0, 6);

String mediaSrcFromUrl(String url) => url.startsWith('media:') ? url.substring(6) : url;
String mediaUrl(String src) => src.contains(':') && !src.startsWith('media:') && !RegExp(r'^[a-z]+://').hasMatch(src) ? 'media:$src' : src;

BlockType _mediaTypeFor(String src) {
  final s = mediaSrcFromUrl(src);
  if (s.startsWith('video:')) return BlockType.video;
  if (s.startsWith('audio:')) return BlockType.audio;
  return BlockType.image;
}

/// Splits Markdown into blocks. Never loses text: anything it doesn't
/// recognise becomes a paragraph holding the original lines.
List<NoteBlock> parseBlocks(String markdown) {
  final lines = const LineSplitter().convert(markdown.replaceAll('\r\n', '\n'));
  final out = <NoteBlock>[];
  var pending = <String, String>{};
  var i = 0;

  void add(NoteBlock b) {
    b.attrs.addAll(pending);
    pending = {};
    out.add(b);
  }

  while (i < lines.length) {
    final line = lines[i];
    if (line.trim().isEmpty) {
      i++;
      continue;
    }
    final am = _attrRe.firstMatch(line);
    if (am != null) {
      pending = parseBlockAttrs(am.group(1)!);
      i++;
      continue;
    }
    // Fenced code / math / sketch.
    final fm = _fenceRe.firstMatch(line);
    if (fm != null) {
      final fence = fm.group(1)!;
      final lang = fm.group(2) ?? '';
      final body = <String>[];
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith(fence)) {
        body.add(lines[i]);
        i++;
      }
      i++; // closing fence (or end)
      final text = body.join('\n');
      if (lang == 'prism-sketch') {
        add(NoteBlock(type: BlockType.sketch, text: text));
      } else if (lang == 'math') {
        add(NoteBlock(type: BlockType.math, text: text));
      } else {
        add(NoteBlock(type: BlockType.code, text: text, lang: lang));
      }
      continue;
    }
    if (line.trim() == r'$$') {
      final body = <String>[];
      i++;
      while (i < lines.length && lines[i].trim() != r'$$') {
        body.add(lines[i]);
        i++;
      }
      i++;
      add(NoteBlock(type: BlockType.math, text: body.join('\n')));
      continue;
    }
    // Collapsible section.
    if (line.trim().startsWith('<details')) {
      var title = '';
      final body = <String>[];
      final open = line.contains(' open');
      var j = i;
      final sm = RegExp(r'<summary>(.*?)</summary>').firstMatch(line);
      if (sm != null) title = sm.group(1)!;
      j++;
      if (sm == null && j < lines.length) {
        final sm2 = RegExp(r'<summary>(.*?)</summary>').firstMatch(lines[j]);
        if (sm2 != null) {
          title = sm2.group(1)!;
          j++;
        }
      }
      var closed = false;
      while (j < lines.length) {
        if (lines[j].trim() == '</details>') {
          closed = true;
          break;
        }
        body.add(lines[j]);
        j++;
      }
      if (closed) {
        final b = NoteBlock(type: BlockType.toggle, title: title, text: body.join('\n').trim());
        if (open) b.attrs['open'] = '1';
        add(b);
        i = j + 1;
        continue;
      }
    }
    if (_dividerRe.hasMatch(line)) {
      add(NoteBlock(type: BlockType.divider));
      i++;
      continue;
    }
    final hm = _headingRe.firstMatch(line);
    if (hm != null) {
      add(NoteBlock(type: BlockType.heading, level: hm.group(1)!.length, text: hm.group(2)!.trim()));
      i++;
      continue;
    }
    final cm = _calloutRe.firstMatch(line);
    if (cm != null) {
      final body = <String>[];
      i++;
      while (i < lines.length && lines[i].startsWith('>')) {
        body.add(lines[i].replaceFirst(RegExp(r'^>\s?'), ''));
        i++;
      }
      final k = cm.group(1)!.toLowerCase();
      add(NoteBlock(type: BlockType.callout, kind: calloutKinds.contains(k) ? k : 'note', title: cm.group(2)!.trim(), text: body.join('\n')));
      continue;
    }
    if (line.startsWith('>')) {
      final body = <String>[];
      while (i < lines.length && lines[i].startsWith('>')) {
        body.add(lines[i].replaceFirst(RegExp(r'^>\s?'), ''));
        i++;
      }
      add(NoteBlock(type: BlockType.quote, text: body.join('\n')));
      continue;
    }
    // Tables need a header row followed by a separator.
    if (_tableRowRe.hasMatch(line) && i + 1 < lines.length && _tableSepRe.hasMatch(lines[i + 1])) {
      final rows = <List<String>>[_cells(line)];
      i += 2;
      while (i < lines.length && _tableRowRe.hasMatch(lines[i])) {
        rows.add(_cells(lines[i]));
        i++;
      }
      final w = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
      add(NoteBlock(type: BlockType.table, rows: [for (final r in rows) [...r, for (var k = r.length; k < w; k++) '']]));
      continue;
    }
    final tm = _todoRe.firstMatch(line);
    if (tm != null) {
      add(NoteBlock(type: BlockType.todo, indent: _indentOf(tm.group(1)!), checked: tm.group(2) != ' ', text: tm.group(3)!));
      i++;
      continue;
    }
    final bm = _bulletRe.firstMatch(line);
    if (bm != null) {
      add(NoteBlock(type: BlockType.bullet, indent: _indentOf(bm.group(1)!), text: bm.group(2)!));
      i++;
      continue;
    }
    final nm = _numberRe.firstMatch(line);
    if (nm != null) {
      add(NoteBlock(type: BlockType.numbered, indent: _indentOf(nm.group(1)!), text: nm.group(2)!));
      i++;
      continue;
    }
    final im = _imageLineRe.firstMatch(line);
    if (im != null) {
      add(NoteBlock(type: _mediaTypeFor(im.group(2)!), text: im.group(1)!, src: mediaSrcFromUrl(im.group(2)!)));
      i++;
      continue;
    }
    final flm = _fileLineRe.firstMatch(line);
    if (flm != null) {
      add(NoteBlock(type: BlockType.file, text: flm.group(1)!.trim(), src: mediaSrcFromUrl(flm.group(2)!)));
      i++;
      continue;
    }
    // Paragraph: lines until a blank line or another block starts.
    final para = <String>[line];
    i++;
    while (i < lines.length && lines[i].trim().isNotEmpty && !_startsBlock(lines, i)) {
      para.add(lines[i]);
      i++;
    }
    add(NoteBlock(type: BlockType.paragraph, text: para.join('\n')));
  }
  return out;
}

bool _startsBlock(List<String> lines, int i) {
  final l = lines[i];
  return _attrRe.hasMatch(l) ||
      _fenceRe.hasMatch(l) ||
      l.trim() == r'$$' ||
      _headingRe.hasMatch(l) ||
      l.startsWith('>') ||
      _todoRe.hasMatch(l) ||
      _bulletRe.hasMatch(l) ||
      _numberRe.hasMatch(l) ||
      _dividerRe.hasMatch(l) ||
      _imageLineRe.hasMatch(l) ||
      l.trim().startsWith('<details') ||
      (_tableRowRe.hasMatch(l) && i + 1 < lines.length && _tableSepRe.hasMatch(lines[i + 1]));
}

List<String> _cells(String row) {
  var r = row.trim();
  if (r.startsWith('|')) r = r.substring(1);
  if (r.endsWith('|')) r = r.substring(0, r.length - 1);
  final out = <String>[];
  final buf = StringBuffer();
  for (var k = 0; k < r.length; k++) {
    final c = r[k];
    if (c == '\\' && k + 1 < r.length && r[k + 1] == '|') {
      buf.write('|');
      k++;
    } else if (c == '|') {
      out.add(buf.toString().trim());
      buf.clear();
    } else {
      buf.write(c);
    }
  }
  out.add(buf.toString().trim());
  return out;
}

// ───────────────────────────── Serialising ─────────────────────────────

String _cell(String s) => s.replaceAll('|', r'\|').replaceAll('\n', ' ');

String blockToMarkdown(NoteBlock b, {int number = 1}) {
  final pad = '  ' * b.indent;
  final body = switch (b.type) {
    BlockType.paragraph => b.text,
    BlockType.heading => '${'#' * b.level.clamp(1, 6)} ${b.text}',
    BlockType.bullet => '$pad- ${b.text}',
    BlockType.numbered => '$pad$number. ${b.text}',
    BlockType.todo => '$pad- [${b.checked ? 'x' : ' '}] ${b.text}',
    BlockType.quote => b.text.split('\n').map((l) => '> $l').join('\n'),
    BlockType.callout => [
      '> [!${b.kind}]${b.title.isEmpty ? '' : ' ${b.title}'}',
      if (b.text.isNotEmpty) ...b.text.split('\n').map((l) => '> $l'),
    ].join('\n'),
    BlockType.divider => '---',
    BlockType.code => '```${b.lang}\n${b.text}\n```',
    BlockType.math => '\$\$\n${b.text}\n\$\$',
    BlockType.table => _tableMd(b.rows ?? const [['', '']]),
    BlockType.toggle => '<details${b.attrs['open'] == '1' ? ' open' : ''}><summary>${b.title}</summary>\n\n${b.text}\n\n</details>',
    BlockType.image || BlockType.video || BlockType.audio => '![${b.text}](${mediaUrl(b.src)})',
    BlockType.file => '[📎 ${b.text}](${mediaUrl(b.src)})',
    BlockType.sketch => '```prism-sketch\n${b.text}\n```',
  };
  final attrs = {...b.attrs}..remove(b.type == BlockType.toggle ? 'open' : '');
  if (attrs.isEmpty || attrs.values.every((v) => v.isEmpty)) return body;
  return '<!--b ${_encodeAttrs(attrs)}-->\n$body';
}

String _tableMd(List<List<String>> rows) {
  if (rows.isEmpty) return '';
  final w = rows.fold<int>(1, (m, r) => r.length > m ? r.length : m);
  List<String> norm(List<String> r) => [for (var k = 0; k < w; k++) k < r.length ? _cell(r[k]) : ''];
  return [
    '| ${norm(rows.first).join(' | ')} |',
    '|${List.filled(w, '---').join('|')}|',
    for (final r in rows.skip(1)) '| ${norm(r).join(' | ')} |',
  ].join('\n');
}

/// Joins blocks back into Markdown. Neighbouring list items stay in one
/// list; numbered items are renumbered per level.
String blocksToMarkdown(List<NoteBlock> blocks) {
  final b = StringBuffer();
  NoteBlock? prev;
  final counters = <int, int>{};
  for (final x in blocks) {
    if (x.type == BlockType.numbered) {
      final cont = prev != null && listBlockTypes.contains(prev.type);
      if (!cont) counters.clear();
      counters.removeWhere((lvl, _) => lvl > x.indent);
      if (prev?.type != BlockType.numbered && (prev == null || prev.indent >= x.indent)) counters.remove(x.indent);
      counters[x.indent] = (counters[x.indent] ?? 0) + 1;
    } else if (!listBlockTypes.contains(x.type)) {
      counters.clear();
    }
    final md = blockToMarkdown(x, number: counters[x.indent] ?? 1);
    if (prev != null) {
      final tight = listBlockTypes.contains(prev.type) && listBlockTypes.contains(x.type) && x.attrs.isEmpty;
      b.write(tight ? '\n' : '\n\n');
    }
    b.write(md);
    prev = x;
  }
  return b.toString();
}

// ─────────────────────────── Inline formatting ───────────────────────────

/// One run of inline text with the styles that apply to it.
class InlineRun {
  const InlineRun(this.text, {this.styles = const {}, this.href, this.color, this.marker = false, this.mention, this.wiki, this.emoji});
  final String text;
  final Set<String> styles; // bold italic underline strike code highlight sup sub
  final String? href;
  final String? color;
  final String? mention;
  final String? wiki;

  /// Custom emoji (code, id) for `<:code:uuid>` tokens.
  final (String, String)? emoji;

  /// True for the formatting characters themselves (shown dimmed while
  /// editing so the cursor keeps its place, hidden when reading).
  final bool marker;
}

final _inlineRe = RegExp(
  r'(\*\*(.+?)\*\*)' // 1,2 bold
  r'|(<u>(.+?)</u>)' // 3,4 underline
  r'|(~~(.+?)~~)' // 5,6 strike
  r'|(==(.+?)==)' // 7,8 highlight
  r'|(`([^`]+)`)' // 9,10 code
  r'|(\^([^\^\s][^\^]*)\^)' // 11,12 sup
  r'|((?<![~\w])~([^~\s][^~]*)~(?!~))' // 13,14 sub
  r'|(<span style="color:(#[0-9a-fA-F]{6})">(.+?)</span>)' // 15,16,17 colour
  r'|(\[\[([^\[\]\n]+)\]\])' // 18,19 wiki link
  r'|(\[([^\]\n]+)\]\(([^)\s]+)\))' // 20,21,22 link
  r'|(@\[([0-9a-f-]{36})\])' // 23,24 mention
  r'|((?<![\w*])\*(?!\s)([^*\n]+?)\*(?!\*))' // 25,26 italic *
  r'|((?<![\w_])_(?!\s)([^_\n]+?)_(?![\w_]))' // 27,28 italic _
  r'|(<(?:sticker)?:([a-z0-9_]{2,32}):([0-9a-f-]{36})>)', // 29,30,31 custom emoji
);

/// Splits inline Markdown into styled runs. Concatenating every run's text
/// gives back [src] exactly, which keeps editing cursors stable.
List<InlineRun> parseInline(String src, {Set<String> outer = const {}, String? color}) {
  final out = <InlineRun>[];
  var pos = 0;
  for (final m in _inlineRe.allMatches(src)) {
    if (m.start > pos) out.add(InlineRun(src.substring(pos, m.start), styles: outer, color: color));
    void wrap(String open, String inner, String close, String style, {String? c}) {
      out.add(InlineRun(open, styles: outer, marker: true));
      out.addAll(parseInline(inner, outer: {...outer, style}, color: c ?? color));
      out.add(InlineRun(close, styles: outer, marker: true));
    }

    if (m.group(1) != null) {
      wrap('**', m.group(2)!, '**', 'bold');
    } else if (m.group(3) != null) {
      wrap('<u>', m.group(4)!, '</u>', 'underline');
    } else if (m.group(5) != null) {
      wrap('~~', m.group(6)!, '~~', 'strike');
    } else if (m.group(7) != null) {
      wrap('==', m.group(8)!, '==', 'highlight');
    } else if (m.group(9) != null) {
      out.add(InlineRun('`', styles: outer, marker: true));
      out.add(InlineRun(m.group(10)!, styles: {...outer, 'code'}, color: color));
      out.add(InlineRun('`', styles: outer, marker: true));
    } else if (m.group(11) != null) {
      wrap('^', m.group(12)!, '^', 'sup');
    } else if (m.group(13) != null) {
      wrap('~', m.group(14)!, '~', 'sub');
    } else if (m.group(15) != null) {
      final c = m.group(16)!;
      out.add(InlineRun('<span style="color:$c">', styles: outer, marker: true));
      out.addAll(parseInline(m.group(17)!, outer: outer, color: c));
      out.add(InlineRun('</span>', styles: outer, marker: true));
    } else if (m.group(18) != null) {
      out.add(InlineRun('[[', styles: outer, marker: true));
      out.add(InlineRun(m.group(19)!, styles: {...outer, 'link'}, wiki: m.group(19)!.trim(), color: color));
      out.add(InlineRun(']]', styles: outer, marker: true));
    } else if (m.group(20) != null) {
      out.add(InlineRun('[', styles: outer, marker: true));
      out.add(InlineRun(m.group(21)!, styles: {...outer, 'link'}, href: m.group(22), color: color));
      out.add(InlineRun('](${m.group(22)})', styles: outer, marker: true));
    } else if (m.group(23) != null) {
      out.add(InlineRun(m.group(23)!, styles: {...outer, 'mention'}, mention: m.group(24)));
    } else if (m.group(25) != null) {
      wrap('*', m.group(26)!, '*', 'italic');
    } else if (m.group(27) != null) {
      wrap('_', m.group(28)!, '_', 'italic');
    } else if (m.group(29) != null) {
      out.add(InlineRun(m.group(29)!, styles: outer, emoji: (m.group(30)!, m.group(31)!)));
    }
    pos = m.end;
  }
  if (pos < src.length) out.add(InlineRun(src.substring(pos), styles: outer, color: color));
  return out;
}

/// Plain text of inline Markdown (markers dropped, links reduced to text).
String inlinePlain(String src) => parseInline(src).where((r) => !r.marker && r.mention == null).map((r) => r.emoji != null ? ':${r.emoji!.$1}:' : r.text).join();

// ───────────────────────────── Selection edits ─────────────────────────────

/// Wraps text[start, end) in [open]/[close], or unwraps it if it is
/// already wrapped. Returns the new text and selection.
({String text, int start, int end}) toggleWrap(String text, int start, int end, String open, String close) {
  start = start.clamp(0, text.length);
  end = end.clamp(start, text.length);
  final before = text.substring(0, start);
  final sel = text.substring(start, end);
  final after = text.substring(end);
  if (before.endsWith(open) && after.startsWith(close)) {
    return (
      text: before.substring(0, before.length - open.length) + sel + after.substring(close.length),
      start: start - open.length,
      end: end - open.length,
    );
  }
  if (sel.startsWith(open) && sel.endsWith(close) && sel.length >= open.length + close.length) {
    final inner = sel.substring(open.length, sel.length - close.length);
    return (text: before + inner + after, start: start, end: start + inner.length);
  }
  return (text: before + open + sel + close + after, start: start + open.length, end: end + open.length);
}

// ──────────────────────────── Sketch strokes ────────────────────────────

class SketchStroke {
  SketchStroke({required this.tool, required this.color, required this.width, required this.points, this.pressures, this.shape});
  final String tool; // pen, marker, highlighter, eraser, line, rect, ellipse, arrow
  final int color;
  final double width;
  final List<(double, double)> points;

  /// Real stylus pressure per point (0–1), only when the device reports it.
  final List<double>? pressures;
  final String? shape;

  Map<String, Object?> toJson() => {
    't': tool,
    'c': color,
    'w': width,
    'p': [for (final (x, y) in points) ...[double.parse(x.toStringAsFixed(1)), double.parse(y.toStringAsFixed(1))]],
    if (pressures != null) 'pr': [for (final p in pressures!) double.parse(p.toStringAsFixed(2))],
  };

  static SketchStroke? fromJson(Object? j) {
    if (j is! Map) return null;
    final p = j['p'];
    if (p is! List) return null;
    final pts = <(double, double)>[];
    for (var k = 0; k + 1 < p.length; k += 2) {
      pts.add(((p[k] as num).toDouble(), (p[k + 1] as num).toDouble()));
    }
    final pr = j['pr'];
    return SketchStroke(
      tool: j['t'] as String? ?? 'pen',
      color: (j['c'] as num?)?.toInt() ?? 0xFF000000,
      width: (j['w'] as num?)?.toDouble() ?? 3,
      points: pts,
      pressures: pr is List ? [for (final x in pr) (x as num).toDouble()] : null,
    );
  }
}

class SketchData {
  SketchData({this.width = 800, this.height = 500, List<SketchStroke>? strokes, this.background = 'blank'})
    : strokes = strokes ?? [];
  final double width;
  final double height;
  final List<SketchStroke> strokes;
  final String background;

  String encode() => jsonEncode({'w': width, 'h': height, 'bg': background, 's': [for (final s in strokes) s.toJson()]});

  static SketchData decode(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map) return SketchData();
      return SketchData(
        width: (j['w'] as num?)?.toDouble() ?? 800,
        height: (j['h'] as num?)?.toDouble() ?? 500,
        background: j['bg'] as String? ?? 'blank',
        strokes: [for (final s in (j['s'] as List? ?? const [])) ?SketchStroke.fromJson(s)],
      );
    } catch (_) {
      return SketchData();
    }
  }
}

// ──────────────────────────── Maths (light TeX) ────────────────────────────

const _texSymbols = {
  r'\alpha': 'α', r'\beta': 'β', r'\gamma': 'γ', r'\delta': 'δ', r'\epsilon': 'ε', r'\theta': 'θ',
  r'\lambda': 'λ', r'\mu': 'μ', r'\pi': 'π', r'\sigma': 'σ', r'\phi': 'φ', r'\omega': 'ω',
  r'\Delta': 'Δ', r'\Sigma': 'Σ', r'\Omega': 'Ω', r'\Pi': 'Π', r'\infty': '∞', r'\pm': '±',
  r'\times': '×', r'\div': '÷', r'\cdot': '·', r'\leq': '≤', r'\geq': '≥', r'\neq': '≠',
  r'\approx': '≈', r'\to': '→', r'\rightarrow': '→', r'\leftarrow': '←', r'\Rightarrow': '⇒',
  r'\sum': '∑', r'\prod': '∏', r'\int': '∫', r'\partial': '∂', r'\nabla': '∇', r'\in': '∈',
  r'\notin': '∉', r'\subset': '⊂', r'\cup': '∪', r'\cap': '∩', r'\forall': '∀', r'\exists': '∃',
  r'\degree': '°', r'\sqrt': '√', r'\ldots': '…', r'\cdots': '⋯', r'\emptyset': '∅', r'\equiv': '≡',
};
const _sup = {'0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹',
  '+': '⁺', '-': '⁻', '=': '⁼', '(': '⁽', ')': '⁾', 'n': 'ⁿ', 'i': 'ⁱ', 'x': 'ˣ', 'y': 'ʸ', 'a': 'ᵃ', 'b': 'ᵇ', 'k': 'ᵏ', 'm': 'ᵐ', 't': 'ᵗ'};
const _sub = {'0': '₀', '1': '₁', '2': '₂', '3': '₃', '4': '₄', '5': '₅', '6': '₆', '7': '₇', '8': '₈', '9': '₉',
  '+': '₊', '-': '₋', '=': '₌', '(': '₍', ')': '₎', 'a': 'ₐ', 'e': 'ₑ', 'i': 'ᵢ', 'n': 'ₙ', 'x': 'ₓ', 'k': 'ₖ', 'm': 'ₘ', 't': 'ₜ'};

String _script(String s, Map<String, String> table, String fallback) {
  if (s.split('').every(table.containsKey)) return s.split('').map((c) => table[c]).join();
  return '$fallback($s)';
}

/// Renders common TeX to readable Unicode: Greek letters, operators,
/// `\frac{a}{b}`, `\sqrt{x}`, `x^{2}`, `x_{i}`. Not a full TeX engine.
String texToUnicode(String tex) {
  var s = tex;
  for (var k = 0; k < 4; k++) {
    s = s.replaceAllMapped(RegExp(r'\\frac\{([^{}]*)\}\{([^{}]*)\}'), (m) => '(${m[1]})⁄(${m[2]})');
    s = s.replaceAllMapped(RegExp(r'\\sqrt\{([^{}]*)\}'), (m) => '√(${m[1]})');
  }
  final keys = _texSymbols.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final key in keys) {
    s = s.replaceAll(RegExp('${RegExp.escape(key)}(?![a-zA-Z])'), _texSymbols[key]!);
  }
  s = s.replaceAllMapped(RegExp(r'\^\{([^{}]*)\}'), (m) => _script(m[1]!, _sup, '^'));
  s = s.replaceAllMapped(RegExp(r'\^(\w)'), (m) => _script(m[1]!, _sup, '^'));
  s = s.replaceAllMapped(RegExp(r'_\{([^{}]*)\}'), (m) => _script(m[1]!, _sub, '_'));
  s = s.replaceAllMapped(RegExp(r'_(\w)'), (m) => _script(m[1]!, _sub, '_'));
  s = s.replaceAll(RegExp(r'\\(left|right|,|;|!|quad|qquad)'), ' ').replaceAll(RegExp(r'[{}]'), '');
  return s.replaceAll(RegExp(r'  +'), ' ').trim();
}

// ──────────────────────────── Code highlighting ────────────────────────────

/// Token kinds for code highlighting.
enum CodeTok { plain, keyword, string, comment, number, type }

const _keywords = {
  'abstract', 'as', 'async', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue', 'def', 'default',
  'do', 'elif', 'else', 'enum', 'export', 'extends', 'false', 'final', 'finally', 'fn', 'for', 'from', 'func',
  'function', 'if', 'impl', 'import', 'in', 'interface', 'is', 'let', 'match', 'mut', 'new', 'nil', 'none',
  'None', 'not', 'null', 'or', 'and', 'package', 'pass', 'private', 'protected', 'pub', 'public', 'return',
  'self', 'static', 'struct', 'super', 'switch', 'this', 'throw', 'true', 'True', 'False', 'try', 'type',
  'typeof', 'use', 'val', 'var', 'void', 'while', 'with', 'yield', 'lambda', 'late', 'required', 'select',
  'where', 'insert', 'update', 'delete', 'into', 'values', 'create', 'table', 'SELECT', 'FROM', 'WHERE',
  'INSERT', 'UPDATE', 'DELETE', 'CREATE', 'TABLE', 'JOIN', 'ON', 'AND', 'OR', 'NOT', 'NULL',
};

final _codeRe = RegExp(
  r'(//[^\n]*|#(?![{\[])[^\n]*|/\*[\s\S]*?\*/|--[^\n]*)' // comment
  r'|("(?:[^"\\\n]|\\.)*"|' "'(?:[^'\\\\\\n]|\\\\.)*'" r'|`[^`]*`)' // string
  r'|(\b\d+(?:\.\d+)?\b)' // number
  r'|(\b[A-Za-z_]\w*\b)', // word
);

/// Splits [code] into highlight tokens. Comment rules depend on [lang]
/// (`#` only counts as a comment for Python, shell, Ruby, YAML…).
List<(String, CodeTok)> highlightCode(String code, String lang) {
  final hashComments = const {'python', 'py', 'sh', 'bash', 'shell', 'ruby', 'rb', 'yaml', 'yml', 'r', 'toml', 'perl'}.contains(lang.toLowerCase());
  final dashComments = const {'sql', 'lua', 'haskell', 'hs'}.contains(lang.toLowerCase());
  final out = <(String, CodeTok)>[];
  var pos = 0;
  for (final m in _codeRe.allMatches(code)) {
    if (m.start > pos) out.add((code.substring(pos, m.start), CodeTok.plain));
    final t = m.group(0)!;
    if (m.group(1) != null) {
      final isHash = t.startsWith('#');
      final isDash = t.startsWith('--');
      if ((isHash && !hashComments) || (isDash && !dashComments)) {
        // Not a comment in this language: re-scan the rest normally.
        out.add((t.substring(0, 1), CodeTok.plain));
        out.addAll(highlightCode(t.substring(1), lang));
      } else {
        out.add((t, CodeTok.comment));
      }
    } else if (m.group(2) != null) {
      out.add((t, CodeTok.string));
    } else if (m.group(3) != null) {
      out.add((t, CodeTok.number));
    } else if (_keywords.contains(t)) {
      out.add((t, CodeTok.keyword));
    } else if (t[0].toUpperCase() == t[0] && t[0] != '_' && RegExp('[a-z]').hasMatch(t)) {
      out.add((t, CodeTok.type));
    } else {
      out.add((t, CodeTok.plain));
    }
    pos = m.end;
  }
  if (pos < code.length) out.add((code.substring(pos), CodeTok.plain));
  return out;
}

/// Headings of a body for a table of contents: (level, text, block index).
List<(int, String, int)> outlineOf(List<NoteBlock> blocks) => [
  for (final (i, b) in blocks.indexed)
    if (b.type == BlockType.heading) (b.level, inlinePlain(b.text), i),
];
