/// Importing and exporting notes: TXT, Markdown, HTML, Word documents
/// (.docx), PDF and Prism's own notes backup (.prismnotes).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';

/// A note read from a file, ready to create.
class ImportedNote {
  const ImportedNote({required this.title, required this.body, this.meta = const {}, this.createdAt, this.modifiedAt, this.memberId, this.sourceId});
  final String title;
  final String body;
  final Map<String, Object?> meta;
  final DateTime? createdAt;
  final DateTime? modifiedAt;
  final String? memberId;

  /// Id the note had in a Prism backup.
  final String? sourceId;
}

String _stem(String fileName) {
  final base = fileName.split(RegExp(r'[\\/]')).last;
  final dot = base.lastIndexOf('.');
  return dot > 0 ? base.substring(0, dot) : base;
}

String _ext(String fileName) {
  final dot = fileName.lastIndexOf('.');
  return dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
}

/// File types the importer understands.
const importableExtensions = ['txt', 'md', 'markdown', 'html', 'htm', 'docx', 'prismnotes', 'json'];

/// Reads notes from one file. Throws [FormatException] for files it can't
/// read.
List<ImportedNote> importNotesFromFile(String fileName, Uint8List bytes) {
  final ext = _ext(fileName);
  switch (ext) {
    case 'docx':
      return [docxToNote(fileName, bytes)];
    case 'prismnotes':
    case 'json':
      return readNotesBackup(utf8.decode(bytes, allowMalformed: true)).notes;
    case 'html':
    case 'htm':
      final html = utf8.decode(bytes, allowMalformed: true);
      final title = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html)?.group(1)?.trim();
      return [_titled(title?.isNotEmpty == true ? _decodeEntities(title!) : _stem(fileName), htmlToMarkdown(html))];
    case 'md':
    case 'markdown':
      return [_fromMarkdown(_stem(fileName), utf8.decode(bytes, allowMalformed: true))];
    case 'txt':
    case '':
      return [_titled(_stem(fileName), utf8.decode(bytes, allowMalformed: true).replaceAll('\r\n', '\n').trim())];
    default:
      throw FormatException('Unsupported file type: .$ext');
  }
}

ImportedNote _titled(String title, String body) => ImportedNote(title: title.trim(), body: body.trim());

/// A Markdown file's first `# Heading` becomes the title.
ImportedNote _fromMarkdown(String fallback, String text) {
  final t = text.replaceAll('\r\n', '\n').trimLeft();
  final m = RegExp(r'^# (.+)\n?').firstMatch(t);
  if (m != null) return _titled(m.group(1)!, t.substring(m.end));
  return _titled(fallback, t);
}

// ─────────────────────────────── HTML → Markdown ───────────────────────────────

String _decodeEntities(String s) => s
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&apos;', "'")
    .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)))
    .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)))
    .replaceAll('&amp;', '&');

/// Converts common HTML to Markdown. Scripts, styles and remote images are
/// dropped; unknown tags keep their text.
String htmlToMarkdown(String html) {
  var s = html.replaceAll('\r\n', '\n');
  final body = RegExp(r'<body[^>]*>([\s\S]*)</body>', caseSensitive: false).firstMatch(s);
  if (body != null) s = body.group(1)!;
  s = s.replaceAll(RegExp(r'<(script|style|head|noscript)[^>]*>[\s\S]*?</\1>', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
  // Preformatted code keeps its text exactly.
  final pres = <String>[];
  s = s.replaceAllMapped(RegExp(r'<pre[^>]*>([\s\S]*?)</pre>', caseSensitive: false), (m) {
    final code = _decodeEntities(m[1]!.replaceAll(RegExp(r'<[^>]+>'), ''));
    pres.add('```\n${code.trimRight()}\n```');
    return '\n\n\u0000PRE${pres.length - 1}\u0000\n\n';
  });
  s = s.replaceAll(RegExp(r'\s*\n\s*'), ' ');
  // Tables.
  s = s.replaceAllMapped(RegExp(r'<table[^>]*>([\s\S]*?)</table>', caseSensitive: false), (m) {
    final rows = <List<String>>[];
    for (final r in RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false).allMatches(m[1]!)) {
      rows.add([
        for (final c in RegExp(r'<t[hd][^>]*>([\s\S]*?)</t[hd]>', caseSensitive: false).allMatches(r[1]!))
          _decodeEntities(_inlineHtml(c[1]!)).trim(),
      ]);
    }
    if (rows.isEmpty) return '';
    return '\n\n${blockToMarkdown(NoteBlock(type: BlockType.table, rows: rows))}\n\n';
  });
  // Lists, with nesting.
  var depth = -1;
  final ordered = <bool>[];
  s = s.replaceAllMapped(RegExp(r'<(/?)(ul|ol|li)\b([^>]*)>', caseSensitive: false), (m) {
    final close = m[1] == '/';
    final tag = m[2]!.toLowerCase();
    if (tag == 'ul' || tag == 'ol') {
      if (close) {
        depth--;
        if (ordered.isNotEmpty) ordered.removeLast();
        return depth < 0 ? '\n\n' : '';
      }
      depth++;
      ordered.add(tag == 'ol');
      return depth == 0 ? '\n\n' : '';
    }
    if (close) return '';
    final pad = '  ' * (depth < 0 ? 0 : depth);
    return '\n$pad${ordered.isNotEmpty && ordered.last ? '1.' : '-'} ';
  });
  s = s.replaceAllMapped(RegExp(r'<input[^>]*type="?checkbox"?[^>]*>', caseSensitive: false), (m) => m[0]!.contains('checked') ? '[x] ' : '[ ] ');
  s = s.replaceAllMapped(RegExp(r'<h([1-6])[^>]*>([\s\S]*?)</h\1>', caseSensitive: false), (m) => '\n\n${'#' * int.parse(m[1]!)} ${_inlineHtml(m[2]!).trim()}\n\n');
  s = s.replaceAllMapped(RegExp(r'<blockquote[^>]*>([\s\S]*?)</blockquote>', caseSensitive: false), (m) {
    final inner = _inlineHtml(m[1]!.replaceAll(RegExp(r'</?p[^>]*>', caseSensitive: false), '\n')).trim();
    return '\n\n${inner.split('\n').map((l) => '> ${l.trim()}').join('\n')}\n\n';
  });
  s = s.replaceAll(RegExp(r'<hr[^>]*>', caseSensitive: false), '\n\n---\n\n');
  s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  s = s.replaceAll(RegExp(r'</?(p|div|section|article|header|footer|main|figure|figcaption)[^>]*>', caseSensitive: false), '\n\n');
  s = _inlineHtml(s);
  s = _decodeEntities(s.replaceAll(RegExp(r'<[^>]+>'), ''));
  s = s.replaceAllMapped(RegExp('\u0000PRE(\\d+)\u0000'), (m) => pres[int.parse(m[1]!)]);
  s = s.split('\n').map((l) => l.trimRight()).join('\n');
  s = s.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.split('\n').map((l) => l.startsWith(' ') && !RegExp(r'^\s+([-*]|\d+\.) ').hasMatch(l) ? l.trimLeft() : l).join('\n').trim();
}

String _inlineHtml(String s) => s
    .replaceAllMapped(RegExp(r'<(strong|b)\b[^>]*>([\s\S]*?)</\1>', caseSensitive: false), (m) => '**${m[2]}**')
    .replaceAllMapped(RegExp(r'<(em|i)\b[^>]*>([\s\S]*?)</\1>', caseSensitive: false), (m) => '*${m[2]}*')
    .replaceAllMapped(RegExp(r'<u\b[^>]*>([\s\S]*?)</u>', caseSensitive: false), (m) => '<u>${m[1]}</u>')
    .replaceAllMapped(RegExp(r'<(s|del|strike)\b[^>]*>([\s\S]*?)</\1>', caseSensitive: false), (m) => '~~${m[2]}~~')
    .replaceAllMapped(RegExp(r'<mark\b[^>]*>([\s\S]*?)</mark>', caseSensitive: false), (m) => '==${m[1]}==')
    .replaceAllMapped(RegExp(r'<sup\b[^>]*>([\s\S]*?)</sup>', caseSensitive: false), (m) => '^${m[1]}^')
    .replaceAllMapped(RegExp(r'<sub\b[^>]*>([\s\S]*?)</sub>', caseSensitive: false), (m) => '~${m[1]}~')
    .replaceAllMapped(RegExp(r'<code\b[^>]*>([\s\S]*?)</code>', caseSensitive: false), (m) => '`${m[1]}`')
    .replaceAllMapped(RegExp(r'<a\b[^>]*href="([^"]*)"[^>]*>([\s\S]*?)</a>', caseSensitive: false), (m) {
      final href = m[1]!;
      final text = m[2]!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
      if (!href.startsWith('http') && !href.startsWith('mailto:')) return text;
      return '[${text.isEmpty ? href : text}]($href)';
    })
    .replaceAllMapped(RegExp(r'<img\b[^>]*alt="([^"]*)"[^>]*>', caseSensitive: false), (m) => m[1]!.isEmpty ? '' : '[image: ${m[1]}]');

// ─────────────────────────────── DOCX ───────────────────────────────

/// Reads the text of a Word document: headings, paragraphs, lists, bold,
/// italic, underline and tables. Embedded images are not imported.
ImportedNote docxToNote(String fileName, Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('Not a Word document');
  }
  final doc = zip.findFile('word/document.xml');
  if (doc == null) throw const FormatException('Not a Word document');
  final xml = utf8.decode(doc.content as List<int>, allowMalformed: true);
  String? title;
  final title0 = zip.findFile('docProps/core.xml');
  if (title0 != null) {
    final t = RegExp(r'<dc:title>(.*?)</dc:title>').firstMatch(utf8.decode(title0.content as List<int>, allowMalformed: true));
    if (t != null && t.group(1)!.trim().isNotEmpty) title = _decodeEntities(t.group(1)!.trim());
  }
  final out = <String>[];
  final bodyXml = RegExp(r'<w:body>([\s\S]*)</w:body>').firstMatch(xml)?.group(1) ?? xml;
  final blockRe = RegExp(r'<w:tbl>[\s\S]*?</w:tbl>|<w:p[ >][\s\S]*?</w:p>');
  for (final b in blockRe.allMatches(bodyXml)) {
    final x = b.group(0)!;
    if (x.startsWith('<w:tbl>')) {
      final rows = [
        for (final r in RegExp(r'<w:tr[ >][\s\S]*?</w:tr>').allMatches(x))
          [for (final c in RegExp(r'<w:tc>[\s\S]*?</w:tc>').allMatches(r.group(0)!)) _docxRuns(c.group(0)!).trim()],
      ];
      if (rows.isNotEmpty) out.add(blockToMarkdown(NoteBlock(type: BlockType.table, rows: rows)));
      continue;
    }
    final text = _docxRuns(x);
    final style = RegExp(r'<w:pStyle w:val="([^"]+)"').firstMatch(x)?.group(1) ?? '';
    final isList = x.contains('<w:numPr>');
    final lvl = int.tryParse(RegExp(r'<w:ilvl w:val="(\d+)"').firstMatch(x)?.group(1) ?? '0') ?? 0;
    final h = RegExp(r'^(?:Heading|heading)\s?(\d)$').firstMatch(style);
    if (text.trim().isEmpty) {
      out.add('');
    } else if (style == 'Title') {
      title ??= text.trim();
    } else if (h != null) {
      out.add('${'#' * int.parse(h.group(1)!).clamp(1, 6)} ${text.trim()}');
    } else if (isList) {
      out.add('${'  ' * lvl}- ${text.trim()}');
    } else if (style.toLowerCase().contains('quote')) {
      out.add('> ${text.trim()}');
    } else {
      out.add(text.trim());
    }
  }
  // Join: list items tight, everything else separated by blank lines.
  final b = StringBuffer();
  String? prev;
  for (final l in out) {
    if (l.isEmpty) continue;
    final isList = RegExp(r'^\s*- ').hasMatch(l);
    if (prev != null) b.write(isList && RegExp(r'^\s*- ').hasMatch(prev) ? '\n' : '\n\n');
    b.write(l);
    prev = l;
  }
  return _titled(title ?? _stem(fileName), b.toString());
}

String _docxRuns(String paraXml) {
  final b = StringBuffer();
  for (final r in RegExp(r'<w:r[ >][\s\S]*?</w:r>|<w:hyperlink[\s\S]*?</w:hyperlink>').allMatches(paraXml)) {
    final x = r.group(0)!;
    if (x.startsWith('<w:hyperlink')) {
      b.write(_docxRuns(x.replaceFirst(RegExp(r'^<w:hyperlink[^>]*>'), '')));
      continue;
    }
    final t = [
      for (final m in RegExp(r'<w:t(?: [^>]*)?>([\s\S]*?)</w:t>|<w:tab/>|<w:br/>').allMatches(x))
        m.group(0) == '<w:tab/>' ? '\t' : (m.group(0) == '<w:br/>' ? '\n' : _decodeEntities(m.group(1) ?? '')),
    ].join();
    if (t.isEmpty) continue;
    var s = t;
    final bold = RegExp(r'<w:b/>|<w:b w:val="(true|1)"/>').hasMatch(x);
    final ital = RegExp(r'<w:i/>|<w:i w:val="(true|1)"/>').hasMatch(x);
    final und = RegExp(r'<w:u w:val="(?!none)[^"]+"/>').hasMatch(x);
    final strike = x.contains('<w:strike/>');
    if (s.trim().isNotEmpty) {
      if (und) s = '<u>$s</u>';
      if (ital) s = '*$s*';
      if (bold) s = '**$s**';
      if (strike) s = '~~$s~~';
    }
    b.write(s);
  }
  return b.toString();
}

// ─────────────────────────────── Export ───────────────────────────────

String _iso(DateTime d) => d.toIso8601String();

/// Markdown with a small front-matter block naming the author and dates.
String exportMarkdown(NoteView v, {String? author}) {
  final head = StringBuffer('---\n')
    ..writeln('title: ${jsonEncode(v.title)}')
    ..writeln('created: ${_iso(v.note.createdAt)}')
    ..writeln('modified: ${_iso(v.note.modifiedAt)}');
  if (author != null) head.writeln('author: ${jsonEncode(author)}');
  if (v.tags.isNotEmpty) head.writeln('tags: [${v.tags.map(jsonEncode).join(', ')}]');
  head.writeln('---\n');
  return '$head# ${v.title}\n\n${v.note.body}\n';
}

/// Plain text: formatting markers removed, lists and checkboxes kept.
String exportText(NoteView v) {
  final b = StringBuffer('${v.title}\n${'=' * v.title.length.clamp(3, 80)}\n\n');
  for (final x in parseBlocks(v.note.body)) {
    final t = inlinePlain(x.text);
    final pad = '  ' * x.indent;
    b.writeln(switch (x.type) {
      BlockType.heading => '${t.toUpperCase()}\n',
      BlockType.bullet => '$pad• $t',
      BlockType.numbered => '$pad- $t',
      BlockType.todo => '$pad[${x.checked ? 'x' : ' '}] $t',
      BlockType.quote => '  "$t"\n',
      BlockType.callout => '[${x.kind.toUpperCase()}] ${x.title}\n${inlinePlain(x.text)}\n',
      BlockType.divider => '----------\n',
      BlockType.code => '${x.text}\n',
      BlockType.math => '${texToUnicode(x.text)}\n',
      BlockType.table => '${(x.rows ?? const []).map((r) => r.map(inlinePlain).join('\t')).join('\n')}\n',
      BlockType.toggle => '${x.title}\n${inlinePlain(x.text)}\n',
      BlockType.image || BlockType.video || BlockType.audio => '[${x.type.name}: ${x.text}]\n',
      BlockType.file => '[file: ${x.text}]\n',
      BlockType.sketch => '[drawing]\n',
      BlockType.paragraph => '$t\n',
    });
  }
  return b.toString();
}

String _esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

/// A standalone HTML page.
String exportHtml(NoteView v, {String? author}) {
  // Prism-only syntax the Markdown renderer doesn't know is converted first.
  final prepared = blocksToMarkdown([
    for (final b in parseBlocks(v.note.body))
      if (b.type == BlockType.sketch)
        NoteBlock(type: BlockType.paragraph, text: '*[drawing]*')
      else if (b.type == BlockType.math)
        NoteBlock(type: BlockType.code, text: texToUnicode(b.text), lang: 'math')
      else if (b.type == BlockType.image || b.type == BlockType.video || b.type == BlockType.audio || b.type == BlockType.file)
        NoteBlock(type: BlockType.paragraph, text: '*[${b.type.name}: ${b.text}]*')
      else
        (b..attrs.clear()),
  ]);
  var html = md.markdownToHtml(
    prepared.replaceAllMapped(RegExp(r'==(.+?)=='), (m) => '<mark>${m[1]}</mark>').replaceAllMapped(RegExp(r'\[\[([^\]]+)\]\]'), (m) => '<em>${m[1]}</em>'),
    extensionSet: md.ExtensionSet.gitHubWeb,
  );
  html = html.replaceAllMapped(RegExp(r'<blockquote>\s*<p>\[!(\w+)\]\s*'), (m) => '<blockquote class="callout ${m[1]}"><p><strong>${m[1]!.toUpperCase()}</strong> ');
  final meta = [
    if (author != null) 'By ${_esc(author)}',
    'Updated ${_esc(v.updated.toIso8601String().substring(0, 16).replaceFirst('T', ' '))}',
    if (v.tags.isNotEmpty) v.tags.map((t) => '#${_esc(t)}').join(' '),
  ].join(' · ');
  return '<!doctype html>\n<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>${_esc(v.title)}</title><style>'
      'body{font-family:system-ui,sans-serif;max-width:760px;margin:2rem auto;padding:0 1rem;line-height:1.6;color:#222}'
      'table{border-collapse:collapse}td,th{border:1px solid #ccc;padding:.3rem .6rem}'
      'blockquote{border-left:3px solid #999;margin:0;padding:.2rem 1rem;color:#444}'
      'pre{background:#f4f4f4;padding:.8rem;overflow:auto}mark{background:#fff3a3}.meta{color:#777;font-size:.9rem}'
      '</style></head><body>\n<h1>${_esc(v.title)}</h1>\n<p class="meta">$meta</p>\n$html\n</body></html>\n';
}

/// A PDF of the note, block by block.
Future<Uint8List> exportPdf(NoteView v, {String? author}) async {
  final doc = pw.Document(title: v.title, author: author);
  final blocks = parseBlocks(v.note.body);
  pw.Widget text(String s, {double size = 11, bool bold = false, bool italic = false}) => pw.Text(
    inlinePlain(s),
    style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : null, fontStyle: italic ? pw.FontStyle.italic : null, lineSpacing: 2),
  );
  final widgets = <pw.Widget>[
    pw.Text(v.title.isEmpty ? 'Note' : v.title, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
    pw.SizedBox(height: 4),
    pw.Text(
      [?author, v.updated.toIso8601String().substring(0, 10), if (v.tags.isNotEmpty) v.tags.map((t) => '#$t').join(' ')].join(' · '),
      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
    ),
    pw.SizedBox(height: 14),
  ];
  for (final b in blocks) {
    final pad = 14.0 * b.indent;
    widgets.add(switch (b.type) {
      BlockType.heading => pw.Padding(padding: const pw.EdgeInsets.only(top: 8, bottom: 4), child: text(b.text, size: (20 - b.level * 2).toDouble().clamp(11, 18), bold: true)),
      BlockType.bullet => pw.Padding(padding: pw.EdgeInsets.only(left: pad), child: pw.Bullet(text: inlinePlain(b.text))),
      BlockType.numbered => pw.Padding(padding: pw.EdgeInsets.only(left: pad), child: text('• ${b.text}')),
      BlockType.todo => pw.Padding(padding: pw.EdgeInsets.only(left: pad), child: text('${b.checked ? '☑' : '☐'}  ${b.text}')),
      BlockType.quote || BlockType.callout => pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 4),
        padding: const pw.EdgeInsets.all(8),
        decoration: const pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: PdfColors.grey600, width: 2))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          if (b.type == BlockType.callout) text('${b.kind.toUpperCase()}${b.title.isEmpty ? '' : ': ${b.title}'}', bold: true),
          text(b.text, italic: b.type == BlockType.quote),
        ]),
      ),
      BlockType.divider => pw.Divider(color: PdfColors.grey400),
      BlockType.code => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(8),
        color: PdfColors.grey200,
        child: pw.Text(b.text, style: pw.TextStyle(font: pw.Font.courier(), fontSize: 9)),
      ),
      BlockType.math => pw.Center(child: text(texToUnicode(b.text), size: 12, italic: true)),
      BlockType.table => pw.TableHelper.fromTextArray(
        data: [for (final r in b.rows ?? const <List<String>>[]) [for (final c in r) inlinePlain(c)]],
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
      BlockType.toggle => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [text('▸ ${b.title}', bold: true), text(b.text)]),
      BlockType.image || BlockType.video || BlockType.audio || BlockType.file => text('[${b.type.name}: ${b.text}]', italic: true),
      BlockType.sketch => text('[drawing]', italic: true),
      BlockType.paragraph => text(b.text),
    });
    widgets.add(pw.SizedBox(height: 4));
  }
  doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(40), build: (_) => widgets));
  return doc.save();
}

// ─────────────────────────────── Backup ───────────────────────────────

const notesBackupFormat = 'prism-notes';
const notesBackupVersion = 1;

/// Everything needed to rebuild notes elsewhere: text, meta, notebooks,
/// folders, tags, smart collections and custom templates.
String writeNotesBackup({
  required List<NoteView> notes,
  List<TrackerRecord> extras = const [],
  DateTime? now,
}) => const JsonEncoder.withIndent(' ').convert({
  'format': notesBackupFormat,
  'version': notesBackupVersion,
  'exportedAt': (now ?? DateTime.now()).toIso8601String(),
  'notes': [for (final v in notes) noteToJson(v)],
  'records': [for (final r in extras) r.toJson()],
});

class NotesBackup {
  const NotesBackup(this.notes, this.records);
  final List<ImportedNote> notes;
  final List<TrackerRecord> records;
}

NotesBackup readNotesBackup(String text) {
  final Object? j;
  try {
    j = jsonDecode(text);
  } catch (_) {
    throw const FormatException('Not a Prism notes backup');
  }
  if (j is! Map || j['format'] != notesBackupFormat) throw const FormatException('Not a Prism notes backup');
  final notes = <ImportedNote>[];
  for (final n in (j['notes'] as List? ?? const [])) {
    if (n is! Map) continue;
    final meta = n['meta'] is Map ? Map<String, Object?>.from(n['meta'] as Map) : <String, Object?>{};
    meta.remove(NoteField.noteId);
    notes.add(ImportedNote(
      title: '${n['title'] ?? ''}',
      body: '${n['body'] ?? ''}',
      meta: meta,
      memberId: n['memberId'] as String?,
      createdAt: DateTime.tryParse('${n['createdAt']}'),
      modifiedAt: DateTime.tryParse('${n['modifiedAt']}'),
      sourceId: n['id'] as String?,
    ));
  }
  final records = <TrackerRecord>[];
  for (final r in (j['records'] as List? ?? const [])) {
    if (r is! Map) continue;
    try {
      records.add(TrackerRecord.fromJson(Map<String, dynamic>.from(r)));
    } catch (_) {}
  }
  return NotesBackup(notes, records);
}
