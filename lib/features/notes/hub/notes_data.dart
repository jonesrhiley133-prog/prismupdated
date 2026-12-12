import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/note.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Extra information about a note (folder, pins, tags, reminder, look,
/// authors…). Notes themselves stay in the notes table untouched; this
/// lives beside them in a `note.meta` record keyed by the note id, so the
/// existing notes, ids and member links are never rewritten.
abstract final class NoteField {
  static const noteId = 'noteId';
  static const folder = 'folder';
  static const notebook = 'notebook';
  static const pinned = 'pinned';
  static const favorite = 'favorite';
  static const archived = 'archived';
  static const trashed = 'trashed';
  static const tags = 'tags';
  static const reminder = 'reminder';
  static const reminderDone = 'reminderDone';
  static const cover = 'cover';
  static const icon = 'icon';
  static const color = 'color';
  static const paper = 'paper';
  static const font = 'font';
  static const authors = 'authors';
  static const shared = 'shared';
  static const personalFor = 'personalFor';
  static const lat = 'lat';
  static const lon = 'lon';
  static const place = 'place';
}

/// Paper styles for a note.
abstract final class NotePaper {
  static const plain = 'plain';
  static const lined = 'lined';
  static const grid = 'grid';
  static const dots = 'dots';
  static const graph = 'graph';
  static const values = [plain, lined, grid, dots, graph];
}

/// A note joined with its meta.
class NoteView {
  const NoteView(this.note, this.meta);
  final Note note;
  final TrackerRecord? meta;

  String get id => note.id;
  Map<String, dynamic> get _f => meta?.fields ?? const {};

  @override
  bool operator ==(Object other) => other is NoteView && other.note == note && (identical(other.meta, meta) || other.meta == meta);

  @override
  int get hashCode => Object.hash(note, meta?.id);
  bool _b(String k) => _f[k] == true;
  String? _s(String k) => _f[k] is String ? _f[k] as String : null;
  List<String> _l(String k) => _f[k] is List ? [for (final x in _f[k] as List) if (x is String) x] : const [];

  String? get folder => _s(NoteField.folder);
  String? get notebook => _s(NoteField.notebook);
  bool get pinned => _b(NoteField.pinned);
  bool get favorite => _b(NoteField.favorite);
  bool get archived => _b(NoteField.archived);
  DateTime? get trashedAt => DateTime.tryParse(_s(NoteField.trashed) ?? '');
  bool get inTrash => trashedAt != null;
  List<String> get tags => _l(NoteField.tags);
  DateTime? get reminder => DateTime.tryParse(_s(NoteField.reminder) ?? '');
  bool get reminderDone => _b(NoteField.reminderDone);
  String? get cover => _s(NoteField.cover);
  String? get icon => _s(NoteField.icon);
  int? get color => (_f[NoteField.color] as num?)?.toInt();
  String get paper => _s(NoteField.paper) ?? NotePaper.plain;
  String? get font => _s(NoteField.font);

  /// Everyone who wrote in this note: the original author first.
  List<String> get authors {
    final out = <String>[?note.memberId];
    for (final a in _l(NoteField.authors)) {
      if (!out.contains(a)) out.add(a);
    }
    return out;
  }

  /// Shared with the whole system (the default is shared unless personal).
  bool get shared => _f[NoteField.shared] is bool ? _f[NoteField.shared] as bool : personalFor == null;

  /// A personal note belongs to one alter.
  String? get personalFor => _s(NoteField.personalFor);
  double? get lat => (_f[NoteField.lat] as num?)?.toDouble();
  double? get lon => (_f[NoteField.lon] as num?)?.toDouble();
  String? get place => _s(NoteField.place);

  DateTime get updated => note.modifiedAt;
  String get title => note.title.trim().isEmpty ? firstLine(note.body) : note.title;

  ChecklistProgress get checklist => checklistOf(note.body);
  List<String> get links => wikiLinks(note.body);
}

String firstLine(String body) {
  for (final l in const LineSplitter().convert(body)) {
    if (l.startsWith('<!--') || l.startsWith('```') || l.startsWith('<details')) continue;
    final t = l.replaceAll(RegExp(r'^[#>\-\*\s\[\]x]+'), '').replaceAll(RegExp(r'^!\w+\]\s*'), '').trim();
    if (t.isNotEmpty) return t.length > 60 ? '${t.substring(0, 60)}…' : t;
  }
  return '';
}

/// Markdown stripped to a short preview line.
String notePreview(String body, {int max = 140}) {
  final text = body
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
      .replaceAll(RegExp(r'```prism-sketch[\s\S]*?```'), '')
      .replaceAll(RegExp(r'</?(details|summary|u|span[^>]*)>'), ' ')
      .replaceAll(RegExp(r'^>\s*\[!\w+\]', multiLine: true), '')
      .replaceAll(RegExp(r'\[📎\s*([^\]]*)\]\([^)]*\)'), '')
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
      .replaceAllMapped(RegExp(r'\[\[([^\]]+)\]\]'), (m) => m[1]!)
      .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
      .replaceAll(RegExp(r'^\s*[-*]\s+\[[ xX]\]\s*', multiLine: true), '')
      .replaceAll(RegExp(r'[#>*_`~]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return text.length > max ? '${text.substring(0, max)}…' : text;
}

class ChecklistProgress {
  const ChecklistProgress(this.done, this.total);
  final int done;
  final int total;
  bool get any => total > 0;
}

final _checkRe = RegExp(r'^\s*[-*]\s+\[([ xX])\]\s*(.*)$', multiLine: true);

ChecklistProgress checklistOf(String body) {
  var done = 0, total = 0;
  for (final m in _checkRe.allMatches(body)) {
    total++;
    if (m.group(1) != ' ') done++;
  }
  return ChecklistProgress(done, total);
}

/// The checklist items of [body], in order: (text, checked).
List<(String, bool)> checklistItems(String body) => [
  for (final m in _checkRe.allMatches(body)) (m.group(2)!.trim(), m.group(1) != ' '),
];

/// Flips the [index]th checklist item in [body].
String toggleChecklistItem(String body, int index) {
  var i = 0;
  return body.replaceAllMapped(_checkRe, (m) {
    final whole = m.group(0)!;
    if (i++ != index) return whole;
    final open = whole.indexOf('[');
    final mark = m.group(1) == ' ' ? 'x' : ' ';
    return '${whole.substring(0, open + 1)}$mark${whole.substring(open + 2)}';
  });
}

final _wikiRe = RegExp(r'\[\[([^\[\]\n]{1,120})\]\]');

/// Titles linked from [body] with `[[Title]]`.
List<String> wikiLinks(String body) => {
  for (final m in _wikiRe.allMatches(body)) m.group(1)!.trim(),
}.toList();

/// Inline `#tags` written in [body] (letters, digits, - and _).
List<String> inlineTags(String body) => {
  for (final m in RegExp(r'(?:^|\s)#([\p{L}\p{N}_-]{2,40})', unicode: true).allMatches(body)) m.group(1)!.toLowerCase(),
}.toList();

// ─────────────────────────── Folders & notebooks ───────────────────────────

class NoteFolder {
  const NoteFolder(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String? get parent => record.str('parent');
  String? get icon => record.str('icon');
  int? get color => record.integer('color');
  String? get cover => record.str('cover');
  int get sort => record.sortOrder;

  /// Smart folders hold no notes of their own; they show notes matching a
  /// rule ({tag, member, reminder, pinned, days}).
  Map<String, dynamic>? get smart => record.fields['smart'] is Map ? Map<String, dynamic>.from(record.fields['smart'] as Map) : null;
  bool get isSmart => smart != null;
}

class NoteNotebook {
  const NoteNotebook(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title;
  String get description => record.body ?? '';
  String? get icon => record.str('icon');
  int? get color => record.integer('color');
  String? get cover => record.str('cover');
}

bool matchesSmart(NoteView v, Map<String, dynamic> rule, DateTime now) {
  final tag = rule['tag'] as String?;
  if (tag != null && !v.tags.contains(tag)) return false;
  final member = rule['member'] as String?;
  if (member != null && !v.authors.contains(member)) return false;
  if (rule['reminder'] == true && v.reminder == null) return false;
  if (rule['pinned'] == true && !v.pinned) return false;
  if (rule['checklist'] == true && !v.checklist.any) return false;
  final days = (rule['days'] as num?)?.toInt();
  if (days != null && now.difference(v.updated).inDays > days) return false;
  return true;
}

/// Ids of [folderId] and every folder nested inside it.
Set<String> folderSubtree(List<NoteFolder> all, String folderId) {
  final out = {folderId};
  var grew = true;
  while (grew) {
    grew = false;
    for (final f in all) {
      if (f.parent != null && out.contains(f.parent) && out.add(f.id)) grew = true;
    }
  }
  return out;
}

/// Folder path names from the root, e.g. ["School", "Biology"].
List<String> folderPath(List<NoteFolder> all, String? id) {
  final byId = {for (final f in all) f.id: f};
  final out = <String>[];
  var cur = id == null ? null : byId[id];
  var guard = 0;
  while (cur != null && guard++ < 32) {
    out.insert(0, cur.name);
    cur = cur.parent == null ? null : byId[cur.parent];
  }
  return out;
}

// ─────────────────────────────── Settings ───────────────────────────────

/// Library layouts.
abstract final class NoteLayout {
  static const list = 'list';
  static const compact = 'compact';
  static const grid = 'grid';
  static const cards = 'cards';
  static const gallery = 'gallery';
  static const masonry = 'masonry';
  static const timeline = 'timeline';
  static const table = 'table';
  static const board = 'board';
  static const checklist = 'checklist';
  static const values = [list, compact, grid, cards, gallery, masonry, timeline, table, board, checklist];
}

abstract final class NoteSort {
  static const updated = 'updated';
  static const created = 'created';
  static const title = 'title';
  static const date = 'date';
  static const values = [updated, created, title, date];
}

class NotesSettings {
  const NotesSettings(this.record);
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  String get sort => NoteSort.values.contains(_f['sort']) ? _f['sort'] as String : NoteSort.updated;

  /// Layout per place ("all", "pinned", a folder id…), remembered.
  String layoutFor(String place) {
    final m = _f['layouts'];
    final v = m is Map ? m[place] : null;
    return NoteLayout.values.contains(v) ? v as String : NoteLayout.list;
  }

  Map<String, dynamic> get layouts => _f['layouts'] is Map ? Map<String, dynamic>.from(_f['layouts'] as Map) : {};
  bool get showMap => _f['showMap'] == true;
  int get trashDays => (_f['trashDays'] as num?)?.toInt() ?? 30;
  int get keepVersions => (_f['keepVersions'] as num?)?.toInt() ?? 30;
}

final notesSettingsProvider = Provider<NotesSettings>((ref) {
  final list = ref.watch(trackerKindProvider(TrackerKind.notesSettings)).value ?? const <TrackerRecord>[];
  return NotesSettings(list.isEmpty ? null : list.first);
});

// ─────────────────────────────── Providers ───────────────────────────────

List<TrackerRecord> _kind(Ref ref, String k) => ref.watch(trackerKindProvider(k)).value ?? const [];

/// noteId → meta record.
final noteMetaProvider = Provider<Map<String, TrackerRecord>>((ref) {
  final out = <String, TrackerRecord>{};
  for (final r in _kind(ref, TrackerKind.noteMeta)) {
    final id = r.str(NoteField.noteId);
    if (id != null && !out.containsKey(id)) out[id] = r;
  }
  return out;
});

/// Every note with its meta, newest first.
final noteViewsProvider = Provider<List<NoteView>>((ref) {
  final notes = ref.watch(allNotesProvider).value ?? const <Note>[];
  final meta = ref.watch(noteMetaProvider);
  return [for (final n in notes) NoteView(n, meta[n.id])]..sort((a, b) => b.updated.compareTo(a.updated));
});

final noteFoldersProvider = Provider<List<NoteFolder>>(
  (ref) => [for (final r in _kind(ref, TrackerKind.noteFolder)) NoteFolder(r)]
    ..sort((a, b) => a.sort != b.sort ? a.sort.compareTo(b.sort) : a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

final noteNotebooksProvider = Provider<List<NoteNotebook>>(
  (ref) => [for (final r in _kind(ref, TrackerKind.noteNotebook)) NoteNotebook(r)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
);

/// Saved versions of [noteId], newest first.
final noteVersionsProvider = Provider.family<List<TrackerRecord>, String>((ref, noteId) => [
  for (final r in _kind(ref, TrackerKind.noteVersion))
    if (r.str(NoteField.noteId) == noteId) r,
]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

final customNoteTemplatesProvider = Provider<List<TrackerRecord>>((ref) => _kind(ref, TrackerKind.noteTemplate));

/// Notes that link to [title] with `[[title]]`.
List<NoteView> backlinksTo(List<NoteView> all, NoteView target) {
  final t = target.title.toLowerCase().trim();
  if (t.isEmpty) return const [];
  return [
    for (final v in all)
      if (v.id != target.id && !v.inTrash && v.links.any((l) => l.toLowerCase() == t)) v,
  ];
}

NoteView? resolveLink(List<NoteView> all, String title) {
  final t = title.toLowerCase().trim();
  for (final v in all) {
    if (!v.inTrash && v.title.toLowerCase().trim() == t) return v;
  }
  return null;
}

// ─────────────────────────────── Actions ───────────────────────────────

class NoteActions {
  NoteActions(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  /// Merges [changes] into the note's meta (null removes a key).
  Future<void> setMeta(String noteId, Map<String, Object?> changes) async {
    final meta = ref.read(noteMetaProvider)[noteId];
    if (meta == null) {
      await _t.create(
        kind: TrackerKind.noteMeta,
        title: '',
        fields: {NoteField.noteId: noteId, for (final e in changes.entries) if (e.value != null) e.key: e.value},
      );
    } else {
      await _t.save(meta.withFields(changes));
    }
  }

  Future<void> trash(String noteId) => setMeta(noteId, {
    NoteField.trashed: DateTime.now().toIso8601String(),
    NoteField.pinned: null,
  });

  Future<void> restore(String noteId) => setMeta(noteId, {NoteField.trashed: null});

  /// Deletes the note, its meta and its saved versions for good.
  Future<void> deleteForever(String noteId) async {
    await ref.read(noteNotifierProvider.notifier).deleteNote(noteId);
    final meta = ref.read(noteMetaProvider)[noteId];
    if (meta != null) await _t.delete(meta.id);
    for (final v in ref.read(noteVersionsProvider(noteId))) {
      await _t.delete(v.id);
    }
  }

  /// Keeps the text of [before] as a version (when it actually changed),
  /// trimming the oldest beyond the keep limit.
  Future<void> snapshot(Note before, {String reason = 'edit'}) async {
    final versions = ref.read(noteVersionsProvider(before.id));
    final last = versions.firstOrNull;
    if (last != null && last.body == before.body && last.title == before.title) return;
    await _t.create(
      kind: TrackerKind.noteVersion,
      title: before.title,
      body: before.body,
      occurredAt: before.modifiedAt,
      memberId: before.memberId,
      fields: {NoteField.noteId: before.id, 'reason': reason, if (before.colorHex != null) 'color': before.colorHex},
    );
    final keep = ref.read(notesSettingsProvider).keepVersions;
    if (versions.length + 1 > keep) {
      for (final old in versions.skip(keep - 1)) {
        await _t.delete(old.id);
      }
    }
  }

  /// Puts a saved version back (the current text is kept as a version first).
  Future<void> restoreVersion(Note current, TrackerRecord version) async {
    await snapshot(current, reason: 'before-restore');
    await ref.read(noteNotifierProvider.notifier).updateNote(
      current.copyWith(title: version.title, body: version.body ?? ''),
    );
  }

  /// Empties notes trashed longer than the trash limit. Returns how many.
  Future<int> purgeTrash({DateTime? now}) async {
    final days = ref.read(notesSettingsProvider).trashDays;
    // 0 means "keep until emptied by hand".
    if (days <= 0) return 0;
    final t = now ?? DateTime.now();
    var n = 0;
    for (final v in ref.read(noteViewsProvider)) {
      final at = v.trashedAt;
      if (at != null && t.difference(at).inDays >= days) {
        await deleteForever(v.id);
        n++;
      }
    }
    return n;
  }

  Future<String?> createNote({
    required String title,
    required String body,
    String? memberId,
    Map<String, Object?> meta = const {},
  }) async {
    final n = await ref.read(noteNotifierProvider.notifier).createNote(title: title, body: body, memberId: memberId);
    if (n == null) return null;
    final m = {for (final e in meta.entries) if (e.value != null) e.key: e.value};
    if (m.isNotEmpty) await setMeta(n.id, m);
    return n.id;
  }

  Future<void> toggleChecklist(Note note, int index) =>
      ref.read(noteNotifierProvider.notifier).updateNote(note.copyWith(body: toggleChecklistItem(note.body, index)));

  Future<String?> saveFolder({
    TrackerRecord? editing,
    required String name,
    String? parent,
    String? icon,
    int? color,
    String? cover,
    Map<String, Object?>? smart,
  }) async {
    final fields = <String, Object?>{'parent': parent, 'icon': icon, 'color': color, 'cover': cover, 'smart': smart};
    if (editing != null) {
      await _t.save(editing.copyWith(title: name).withFields(fields));
      return editing.id;
    }
    final r = await _t.create(
      kind: TrackerKind.noteFolder,
      title: name,
      fields: {for (final e in fields.entries) if (e.value != null) e.key: e.value},
    );
    return r.id;
  }

  /// Deletes a folder. Its notes and sub-folders move up to its parent, so
  /// nothing is lost.
  Future<void> deleteFolder(NoteFolder f) async {
    for (final sub in ref.read(noteFoldersProvider)) {
      if (sub.parent == f.id) await _t.save(sub.record.withFields({'parent': f.parent}));
    }
    for (final v in ref.read(noteViewsProvider)) {
      if (v.folder == f.id) await setMeta(v.id, {NoteField.folder: f.parent});
    }
    await _t.delete(f.id);
  }

  Future<String?> saveNotebook({TrackerRecord? editing, required String name, String? description, String? icon, int? color, String? cover}) async {
    final fields = <String, Object?>{'icon': icon, 'color': color, 'cover': cover};
    if (editing != null) {
      await _t.save(editing.copyWith(title: name, body: description).withFields(fields));
      return editing.id;
    }
    final r = await _t.create(
      kind: TrackerKind.noteNotebook,
      title: name,
      body: description,
      fields: {for (final e in fields.entries) if (e.value != null) e.key: e.value},
    );
    return r.id;
  }

  Future<void> deleteNotebook(NoteNotebook b) async {
    for (final v in ref.read(noteViewsProvider)) {
      if (v.notebook == b.id) await setMeta(v.id, {NoteField.notebook: null});
    }
    await _t.delete(b.id);
  }

  Future<void> updateSettings(Map<String, Object?> changes) async {
    final rec = ref.read(notesSettingsProvider).record;
    if (rec == null) {
      await _t.create(kind: TrackerKind.notesSettings, title: 'Notes settings', fields: changes);
    } else {
      await _t.save(rec.withFields(changes));
    }
  }

  Future<void> rememberLayout(String place, String layout) =>
      updateSettings({'layouts': {...ref.read(notesSettingsProvider).layouts, place: layout}});

  Future<void> saveTemplate({required String title, required String body, String category = 'custom'}) =>
      _t.create(kind: TrackerKind.noteTemplate, title: title, body: body, fields: {'category': category});
}

final noteActionsProvider = Provider<NoteActions>(NoteActions.new);

// ─────────────────────────────── Export ───────────────────────────────

String noteToMarkdown(NoteView v, {String? author}) {
  final b = StringBuffer('# ${v.title}\n\n');
  final meta = [
    if (author != null) 'By $author',
    'Updated ${v.updated.toIso8601String().substring(0, 16).replaceFirst('T', ' ')}',
    if (v.tags.isNotEmpty) v.tags.map((t) => '#$t').join(' '),
  ];
  b.writeln('_${meta.join(' · ')}_\n');
  b.writeln(v.note.body);
  return b.toString();
}

String noteToText(NoteView v) => '${v.title}\n\n${notePreview(v.note.body, max: 1 << 20).isEmpty ? '' : v.note.body.replaceAll(RegExp(r'[#*_`>]'), '')}';

Map<String, Object?> noteToJson(NoteView v) => {
  'id': v.id,
  'title': v.note.title,
  'body': v.note.body,
  'memberId': v.note.memberId,
  'color': v.note.colorHex,
  'date': v.note.date.toIso8601String(),
  'createdAt': v.note.createdAt.toIso8601String(),
  'modifiedAt': v.note.modifiedAt.toIso8601String(),
  if (v.meta != null) 'meta': v.meta!.fields,
};
