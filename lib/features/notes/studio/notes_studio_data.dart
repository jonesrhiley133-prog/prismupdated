/// Data for the Notes workspace: note types, built-in collections, the tag
/// registry, smart collections, filters and search, note styles, headmate
/// attribution, duplicates and storage figures.
///
/// Everything sits on top of the existing storage: notes stay in the notes
/// table and the extras live in the `note.meta` record beside each note
/// (see `notes_data.dart`), so nothing already saved is rewritten.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/note.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/note_card_art.dart';
import 'package:prism_plurality/features/notes/studio/notes_io.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

/// Extra tracker kinds used by the workspace.
abstract final class NoteKinds {
  static const tag = 'note.tag';
  static const smart = 'note.smart';
}

/// Extra meta keys (alongside [NoteField]).
abstract final class NoteX {
  static const type = 'type';
  static const inbox = 'inbox';
  static const style = 'style';
  static const view = 'view';
  static const blockAuthors = 'blockAuthors';
  static const editor = 'editor';
  static const history = 'history';
  static const group = 'group';
  static const hidden = 'hidden';
  static const links = 'links';
  static const order = 'order';
  static const templateCollection = 'collection';
  static const conflictOf = 'conflictOf';
}

// ─────────────────────────────── Note types ───────────────────────────────

class NoteType {
  const NoteType(this.id, this.en, this.es, this.icon, this.family, this.starter, {this.descEn = '', this.descEs = ''});
  final String id;
  final String en;
  final String es;

  /// Icon key from the shared icon choices.
  final String icon;

  /// Types in the same family convert into one another freely; every type
  /// can become a standard note.
  final String family;

  /// Starting body for a fresh note of this type.
  final String starter;
  final String descEn;
  final String descEs;
}

const noteTypes = <NoteType>[
  NoteType('standard', 'Note', 'Nota', 'notepad', 'text', '', descEn: 'A blank page', descEs: 'Una página en blanco'),
  NoteType('quick', 'Quick thought', 'Idea rápida', 'lightning', 'text', '', descEn: 'Just write; sort later', descEs: 'Escribe ya; ordena luego'),
  NoteType('checklist', 'Checklist', 'Lista de tareas', 'check', 'list', '- [ ] ', descEn: 'Tick things off', descEs: 'Marca lo hecho'),
  NoteType('study', 'Study notes', 'Apuntes de estudio', 'book', 'text', '## Topic\n\n### Key ideas\n- \n\n### Questions\n- \n\n### Summary\n'),
  NoteType('class', 'Class notes', 'Notas de clase', 'graduation', 'text', '## Class · {date}\n\n**Subject:** \n\n### Notes\n- \n\n### Homework\n- [ ] '),
  NoteType('meeting', 'Meeting notes', 'Notas de reunión', 'users', 'text', '## Meeting · {date}\n\n**Who:** \n\n### Notes\n- \n\n### Decisions\n- \n\n### Actions\n- [ ] '),
  NoteType('creative', 'Creative writing', 'Escritura creativa', 'feather', 'text', ''),
  NoteType('character', 'Character profile', 'Perfil de personaje', 'mask', 'text', '## Name\n\n**Pronouns:** \n**Age:** \n**Look:** \n\n### Personality\n\n### Wants\n\n### Fears\n\n### Relationships\n- '),
  NoteType('brainstorm', 'Brainstorm board', 'Lluvia de ideas', 'lightbulb', 'text', '## Topic\n\n> [!tip] Everything goes\n> No idea is too small.\n\n- \n- \n- \n\n### Best ideas\n- '),
  NoteType('research', 'Research document', 'Documento de investigación', 'magnifying', 'text', '## Question\n\n### Background\n\n### Findings\n- \n\n### Sources\n1. \n\n### Conclusion\n'),
  NoteType('project', 'Project plan', 'Plan de proyecto', 'flag', 'text', '## Goal\n\n**Due:** \n\n### Milestones\n- [ ] \n- [ ] \n\n### Risks\n- \n\n### Notes\n'),
  NoteType('letter', 'Letter', 'Carta', 'envelope', 'text', 'Dear ,\n\n\n\nWith love,\n'),
  NoteType('recipe', 'Recipe', 'Receta', 'fork', 'text', '## Recipe\n\n**Serves:** \n**Time:** \n\n### Ingredients\n- [ ] \n\n### Method\n1. \n\n### Notes\n'),
  NoteType('shopping', 'Shopping list', 'Lista de compras', 'cart', 'list', '- [ ] '),
  NoteType('media', 'Book & media', 'Libros y medios', 'film', 'text', '## Title\n\n**By:** \n**Started:** \n**Rating:** /5\n\n### Thoughts\n\n### Favourite moments\n- '),
  NoteType('reminder', 'Personal reminder', 'Recordatorio personal', 'bell', 'list', '- [ ] '),
  NoteType('reference', 'Reference sheet', 'Hoja de referencia', 'bookmark', 'text', '## Reference\n\n| Item | Details |\n|---|---|\n|  |  |'),
  NoteType('announcement', 'System announcement', 'Anuncio del sistema', 'megaphone', 'text', '> [!important] Announcement\n> \n\n**From:** \n**For:** everyone\n'),
  NoteType('communication', 'Headmate message', 'Mensaje interno', 'chat', 'text', '**To:** \n**From:** \n\n\n\n**Please reply below:**\n- '),
  NoteType('canvas', 'Freeform canvas', 'Lienzo libre', 'scribble', 'canvas', ''),
  NoteType('table', 'Table / structured list', 'Tabla / lista estructurada', 'table', 'text', '| Name | Notes | Done |\n|---|---|---|\n|  |  |  |'),
];

NoteType noteTypeOf(String? id) => noteTypes.firstWhere((t) => t.id == id, orElse: () => noteTypes.first);

/// Whether a note of type [from] can become [to] without losing anything.
/// Bodies are plain Markdown, so text types all convert; canvas notes keep
/// their drawing as a block and so convert too, but text notes only become
/// canvases when they are empty.
bool canConvertType(String from, String to, {required bool bodyEmpty}) {
  if (from == to) return false;
  final a = noteTypeOf(from).family, b = noteTypeOf(to).family;
  if (b == 'canvas') return bodyEmpty || a == 'canvas';
  return true;
}

/// Turns plain bullets and paragraph lines into checklist items.
String bodyAsChecklist(String body) {
  final blocks = parseBlocks(body);
  for (final b in blocks) {
    if (b.type == BlockType.bullet || b.type == BlockType.numbered) {
      b.type = BlockType.todo;
    }
  }
  final out = <NoteBlock>[];
  for (final b in blocks) {
    final lines = b.text.split('\n');
    if (b.type == BlockType.paragraph && lines.every((l) => l.length < 160)) {
      for (final l in lines) {
        if (l.trim().isNotEmpty) out.add(NoteBlock(type: BlockType.todo, text: l.trim(), attrs: {...b.attrs}));
      }
    } else {
      out.add(b);
    }
  }
  return blocksToMarkdown(out);
}

// ─────────────────────────── Built-in collections ───────────────────────────

abstract final class NoteCollection {
  static const all = 'all';
  static const quick = 'quick';
  static const recent = 'recent';
  static const pinned = 'pinned';
  static const favorites = 'favorites';
  static const shared = 'shared';
  static const mine = 'mine';
  static const checklists = 'checklists';
  static const attachments = 'attachments';
  static const archived = 'archived';
  static const deleted = 'deleted';
  static const templates = 'templates';
  static const builtIn = [all, quick, recent, pinned, favorites, shared, mine, checklists, attachments, archived, deleted, templates];

  static String notebook(String id) => 'notebook:$id';
  static String folder(String id) => 'folder:$id';
  static String member(String id) => 'member:$id';
  static String smart(String id) => 'smart:$id';
  static String tag(String t) => 'tag:$t';
  static const unassigned = 'member:-';
}

String collectionDefaultName(String id, {bool es = false}) => switch (id) {
  NoteCollection.all => es ? 'Todas las notas' : 'All Notes',
  NoteCollection.quick => es ? 'Notas rápidas' : 'Quick Notes',
  NoteCollection.recent => es ? 'Editadas hace poco' : 'Recently Edited',
  NoteCollection.pinned => es ? 'Fijadas' : 'Pinned',
  NoteCollection.favorites => es ? 'Favoritas' : 'Favorites',
  NoteCollection.shared => es ? 'Compartidas' : 'Shared',
  NoteCollection.mine => es ? 'Mis notas' : 'My Notes',
  NoteCollection.checklists => es ? 'Listas de tareas' : 'Checklists',
  NoteCollection.attachments => es ? 'Adjuntos' : 'Attachments',
  NoteCollection.archived => es ? 'Archivadas' : 'Archived',
  NoteCollection.deleted => es ? 'Eliminadas recientemente' : 'Recently Deleted',
  NoteCollection.templates => es ? 'Plantillas' : 'Templates',
  _ => id,
};

/// How the sidebar's built-in collections are arranged.
class CollectionPrefs {
  const CollectionPrefs({this.order = NoteCollection.builtIn, this.hidden = const {}, this.names = const {}, this.icons = const {}, this.collapsed = const {}});
  final List<String> order;
  final Set<String> hidden;
  final Map<String, String> names;
  final Map<String, String> icons;

  /// Collapsed sidebar sections and notebooks.
  final Set<String> collapsed;

  factory CollectionPrefs.fromJson(Object? j) {
    if (j is! Map) return const CollectionPrefs();
    final order = [for (final x in (j['order'] as List? ?? const [])) if (x is String && NoteCollection.builtIn.contains(x)) x];
    for (final id in NoteCollection.builtIn) {
      if (!order.contains(id)) order.add(id);
    }
    return CollectionPrefs(
      order: order,
      hidden: {for (final x in (j['hidden'] as List? ?? const [])) if (x is String) x},
      names: {for (final e in ((j['names'] as Map?) ?? const {}).entries) if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value as String},
      icons: {for (final e in ((j['icons'] as Map?) ?? const {}).entries) if (e.value is String) '${e.key}': e.value as String},
      collapsed: {for (final x in (j['collapsed'] as List? ?? const [])) if (x is String) x},
    );
  }

  Map<String, Object?> toJson() => {
    'order': order,
    'hidden': hidden.toList(),
    'names': names,
    'icons': icons,
    'collapsed': collapsed.toList(),
  };

  CollectionPrefs copyWith({List<String>? order, Set<String>? hidden, Map<String, String>? names, Map<String, String>? icons, Set<String>? collapsed}) =>
      CollectionPrefs(order: order ?? this.order, hidden: hidden ?? this.hidden, names: names ?? this.names, icons: icons ?? this.icons, collapsed: collapsed ?? this.collapsed);

  String nameOf(String id, {bool es = false}) => names[id] ?? collectionDefaultName(id, es: es);
}

/// Workspace settings layered over [NotesSettings].
class StudioSettings {
  const StudioSettings(this.base);
  final NotesSettings base;
  Map<String, dynamic> get _f => base.record?.fields ?? const {};

  CollectionPrefs get collections => CollectionPrefs.fromJson(_f['collections']);

  /// Library layout per place, remembered.
  String layoutFor(String place) {
    final v = base.layouts[place];
    if (StudioLayout.values.contains(v)) return v as String;
    return defaultLayout;
  }

  /// Layout used where none was chosen (masonry unless changed).
  String get defaultLayout => StudioLayout.values.contains(_f['defaultLayout']) ? _f['defaultLayout'] as String : StudioLayout.masonry;

  String sortFor(String place) {
    final m = _f['sorts'];
    final v = m is Map ? m[place] : null;
    return StudioSort.values.contains(v) ? v as String : defaultSort;
  }

  String get defaultSort => StudioSort.values.contains(_f['defaultSort']) ? _f['defaultSort'] as String : StudioSort.modified;

  /// How note cards look in the library.
  NoteCardPrefs get cards => NoteCardPrefs.fromJson(_f['cards']);

  /// Illustrated backgrounds on cards and the header (all at once).
  bool get decorations => _f['decorations'] != false;

  /// Cards without their own accent take their author's colour.
  bool get inheritAccent => _f['inheritAccent'] == true;

  /// Category pills under the search bar, in order.
  List<String> get categories {
    final l = [for (final x in (_f['categories'] as List? ?? const [])) if (x is String && NoteCategory.values.contains(x)) x];
    return l.isEmpty ? NoteCategory.defaults : l;
  }

  String get defaultCategory => NoteCategory.values.contains(_f['defaultCategory']) ? _f['defaultCategory'] as String : NoteCategory.all;
  bool get showPinned => _f['showPinned'] != false;
  bool get pinnedCollapsed => _f['pinnedCollapsed'] == true;

  /// Pinned notes in the order the user arranged them.
  List<String> get pinOrder => [for (final x in (_f['pinOrder'] as List? ?? const [])) if (x is String) x];

  /// What a tap on the + button makes: a note type id, or 'menu'.
  String get fabAction => _f['fabAction'] is String ? _f['fabAction'] as String : 'standard';

  /// relative, short or long.
  String get dateStyle => const ['relative', 'short', 'long'].contains(_f['dateStyle']) ? _f['dateStyle'] as String : 'relative';

  /// Background preset given to new notes (null = plain).
  String? get defaultLook => _f['defaultLook'] as String?;
  String get defaultType => _f['defaultType'] is String ? _f['defaultType'] as String : 'standard';
  String? get defaultNotebook => _f['defaultNotebook'] as String?;
  String? get defaultTemplate => _f['defaultTemplate'] as String?;
  String? get defaultPaper => _f['defaultPaper'] as String?;
  String? get defaultFont => _f['defaultFont'] as String?;
  bool get spellcheck => _f['spellcheck'] != false;
  bool get wordCount => _f['wordCount'] == true;

  /// Show text of private notes in card previews (off by default).
  bool get privatePreviews => _f['privatePreviews'] == true;

  /// The moon and clouds beside the Notes heading.
  bool get headerArt => _f['headerArt'] != false;

  /// Shared notes' text in reminder notifications.
  bool get notifyText => _f['notifyText'] != false;

  double get sidebarWidth => (_f['sidebarW'] as num?)?.toDouble().clamp(200, 420) ?? 260;
  double get libraryWidth => (_f['libraryW'] as num?)?.toDouble().clamp(260, 560) ?? 340;
  bool get sidebarCollapsed => _f['sidebarHidden'] == true;
  bool get libraryCollapsed => _f['libraryHidden'] == true;

  /// Show who wrote each block.
  bool get blockAuthorsDefault => _f['blockAuthors'] == true;
  bool get suggestFronter => _f['suggestFronter'] != false;
  int get trashDays => base.trashDays;
  int get keepVersions => base.keepVersions;
  double get autosaveSeconds => (_f['autosave'] as num?)?.toDouble() ?? 1.2;
  bool get relationshipMap => _f['showMap'] == true;
}

final studioSettingsProvider = Provider<StudioSettings>((ref) => StudioSettings(ref.watch(notesSettingsProvider)));

/// Category pills on the Notes page.
abstract final class NoteCategory {
  static const all = 'all';
  static const pinned = 'pinned';
  static const shared = 'shared';
  static const tags = 'tags';
  static const folders = 'folders';
  static const favorites = 'favorites';
  static const checklists = 'checklists';
  static const headmates = 'headmates';
  static const archived = 'archived';
  static const recent = 'recent';
  static const notebooks = 'notebooks';
  static const templates = 'templates';
  static const quick = 'quick';
  static const attachments = 'attachments';
  static const defaults = [all, pinned, shared, tags, folders];
  static const values = [all, pinned, shared, tags, folders, favorites, checklists, headmates, archived, recent, notebooks, templates, quick, attachments];

  /// Categories that browse something (tags, folders…) instead of listing notes.
  static const browsers = {tags, folders, headmates, notebooks};

  /// The collection a listing category shows.
  static String placeOf(String c) => switch (c) {
    pinned => NoteCollection.pinned,
    shared => NoteCollection.shared,
    favorites => NoteCollection.favorites,
    checklists => NoteCollection.checklists,
    archived => NoteCollection.archived,
    recent => NoteCollection.recent,
    templates => NoteCollection.templates,
    quick => NoteCollection.quick,
    attachments => NoteCollection.attachments,
    _ => NoteCollection.all,
  };

  /// The category a collection belongs under.
  static String ofPlace(String place) {
    if (place.startsWith('tag:')) return tags;
    if (place.startsWith('notebook:') || place.startsWith('folder:')) return folders;
    if (place.startsWith('member:')) return headmates;
    for (final c in values) {
      if (!browsers.contains(c) && placeOf(c) == place) return c;
    }
    return all;
  }

  static String label(String c, {bool es = false}) => switch (c) {
    all => es ? 'Todas' : 'All',
    pinned => es ? 'Fijadas' : 'Pinned',
    shared => es ? 'Compartidas' : 'Shared',
    tags => es ? 'Etiquetas' : 'Tags',
    folders => es ? 'Carpetas' : 'Folders',
    favorites => es ? 'Favoritas' : 'Favorites',
    checklists => es ? 'Listas' : 'Checklists',
    headmates => 'Headmates',
    archived => es ? 'Archivadas' : 'Archived',
    recent => es ? 'Editadas hace poco' : 'Recently edited',
    notebooks => es ? 'Cuadernos' : 'Notebooks',
    templates => es ? 'Plantillas' : 'Templates',
    quick => es ? 'Notas rápidas' : 'Quick notes',
    attachments => es ? 'Adjuntos' : 'Attachments',
    _ => c,
  };
}

/// Card display preferences for the library.
class NoteCardPrefs {
  const NoteCardPrefs({
    this.columns = 0,
    this.gap = 10,
    this.padding = 14,
    this.radius = 16,
    this.previewLines = 4,
    this.titleSize = 'm',
    this.showMeta = true,
    this.showAvatar = true,
    this.showTags = true,
    this.showDate = true,
    this.showChecklist = true,
    this.showAttachments = true,
    this.density = 'comfortable',
  });

  /// 0 = as many as fit.
  final int columns;
  final double gap, padding, radius;
  final int previewLines;

  /// s, m or l.
  final String titleSize;
  final bool showMeta, showAvatar, showTags, showDate, showChecklist, showAttachments;

  /// compact, comfortable or cozy.
  final String density;

  double get densityScale => switch (density) {
    'compact' => 0.75,
    'cozy' => 1.2,
    _ => 1,
  };

  factory NoteCardPrefs.fromJson(Object? j) {
    if (j is! Map) return const NoteCardPrefs();
    double d(String k, double def, double lo, double hi) => ((j[k] as num?)?.toDouble() ?? def).clamp(lo, hi);
    bool b(String k) => j[k] != false;
    return NoteCardPrefs(
      columns: ((j['cols'] as num?)?.toInt() ?? 0).clamp(0, 6),
      gap: d('gap', 10, 4, 24),
      padding: d('pad', 14, 8, 24),
      radius: d('r', 16, 4, 28),
      previewLines: ((j['lines'] as num?)?.toInt() ?? 4).clamp(1, 12),
      titleSize: const ['s', 'm', 'l'].contains(j['title']) ? j['title'] as String : 'm',
      showMeta: b('meta'),
      showAvatar: b('avatar'),
      showTags: b('tags'),
      showDate: b('date'),
      showChecklist: b('check'),
      showAttachments: b('files'),
      density: const ['compact', 'comfortable', 'cozy'].contains(j['density']) ? j['density'] as String : 'comfortable',
    );
  }

  Map<String, Object?> toJson() => {
    'cols': columns,
    'gap': gap,
    'pad': padding,
    'r': radius,
    'lines': previewLines,
    'title': titleSize,
    'meta': showMeta,
    'avatar': showAvatar,
    'tags': showTags,
    'date': showDate,
    'check': showChecklist,
    'files': showAttachments,
    'density': density,
  };

  NoteCardPrefs copyWith({int? columns, double? gap, double? padding, double? radius, int? previewLines, String? titleSize, bool? showMeta, bool? showAvatar, bool? showTags, bool? showDate, bool? showChecklist, bool? showAttachments, String? density}) => NoteCardPrefs(
    columns: columns ?? this.columns,
    gap: gap ?? this.gap,
    padding: padding ?? this.padding,
    radius: radius ?? this.radius,
    previewLines: previewLines ?? this.previewLines,
    titleSize: titleSize ?? this.titleSize,
    showMeta: showMeta ?? this.showMeta,
    showAvatar: showAvatar ?? this.showAvatar,
    showTags: showTags ?? this.showTags,
    showDate: showDate ?? this.showDate,
    showChecklist: showChecklist ?? this.showChecklist,
    showAttachments: showAttachments ?? this.showAttachments,
    density: density ?? this.density,
  );

  @override
  bool operator ==(Object other) => other is NoteCardPrefs && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;
}

/// Every note by id (for cards that watch only their own note).
final noteViewIndexProvider = Provider<Map<String, NoteView>>((ref) => {for (final v in ref.watch(noteViewsProvider)) v.id: v});

/// One note; notifies only when that note (or its meta) changes, so
/// ticking a checklist item on a card rebuilds only that card.
final noteViewByIdProvider = Provider.family<NoteView?, String>((ref, id) => ref.watch(noteViewIndexProvider.select((m) => m[id])));


abstract final class StudioLayout {
  static const list = 'list';
  static const notebook = 'notebook';
  static const grid = 'grid';
  static const masonry = 'masonry';
  static const timeline = 'timeline';
  static const board = 'board';
  static const minimal = 'minimal';
  static const compactMasonry = 'cmasonry';
  static const sticky = 'sticky';
  static const values = [masonry, compactMasonry, grid, list, minimal, notebook, sticky, timeline, board];
}

abstract final class StudioSort {
  static const modified = 'modified';
  static const created = 'created';
  static const title = 'title';
  static const author = 'author';
  static const manual = 'manual';
  static const type = 'type';
  static const oldest = 'oldest';
  static const titleDesc = 'titleDesc';
  static const values = [modified, created, oldest, title, titleDesc, author, type, manual];
}

// ─────────────────────────────── Note style ───────────────────────────────

/// Paper patterns.
abstract final class PaperPattern {
  static const blank = 'plain';
  static const lined = 'lined';
  static const dotted = 'dots';
  static const graph = 'graph';
  static const grid = 'grid';
  static const values = [blank, lined, dotted, graph, grid];
}

/// Paper tones.
abstract final class PaperTone {
  static const theme = 'theme';
  static const white = 'white';
  static const cream = 'cream';
  static const dark = 'dark';
  static const pastel = 'pastel';
  static const custom = 'custom';
  static const values = [theme, white, cream, dark, pastel, custom];
}

abstract final class NoteViewMode {
  static const standard = 'standard';
  static const wide = 'wide';
  static const compact = 'compact';
  static const focus = 'focus';
  static const fullscreen = 'fullscreen';
  static const reading = 'reading';
  static const split = 'split';
  static const values = [standard, wide, compact, focus, fullscreen, reading, split];
}

/// Per-note look. Every value is optional; null means "follow the theme".
class NoteStyle {
  const NoteStyle({
    this.font,
    this.size = 16,
    this.lineHeight = 1.5,
    this.paragraph = 10,
    this.margin = 24,
    this.width = 'standard',
    this.headings = 'classic',
    this.accent,
    this.tone = PaperTone.theme,
    this.paperColor,
    this.texture = 'none',
    this.background,
  });

  final String? font;
  final double size;
  final double lineHeight;
  final double paragraph;
  final double margin;

  /// narrow, standard, wide, full.
  final String width;

  /// classic, serif, underlined, accent, caps.
  final String headings;
  final int? accent;
  final String tone;
  final int? paperColor;

  /// none, paper, linen, canvas.
  final String texture;

  /// Media id of a page background image.
  final String? background;

  double get maxWidth => switch (width) {
    'narrow' => 620,
    'wide' => 1080,
    'full' => double.infinity,
    _ => 820,
  };

  factory NoteStyle.fromJson(Object? j) {
    if (j is! Map) return const NoteStyle();
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return NoteStyle(
      font: j['font'] as String?,
      size: d('size', 16).clamp(11, 30),
      lineHeight: d('line', 1.5).clamp(1.0, 2.4),
      paragraph: d('para', 10).clamp(0, 40),
      margin: d('margin', 24).clamp(4, 96),
      width: j['width'] as String? ?? 'standard',
      headings: j['headings'] as String? ?? 'classic',
      accent: (j['accent'] as num?)?.toInt(),
      tone: PaperTone.values.contains(j['tone']) ? j['tone'] as String : PaperTone.theme,
      paperColor: (j['paperColor'] as num?)?.toInt(),
      texture: j['texture'] as String? ?? 'none',
      background: j['bg'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'font': ?font,
    if (size != 16) 'size': size,
    if (lineHeight != 1.5) 'line': lineHeight,
    if (paragraph != 10) 'para': paragraph,
    if (margin != 24) 'margin': margin,
    if (width != 'standard') 'width': width,
    if (headings != 'classic') 'headings': headings,
    'accent': ?accent,
    if (tone != PaperTone.theme) 'tone': tone,
    'paperColor': ?paperColor,
    if (texture != 'none') 'texture': texture,
    'bg': ?background,
  };

  bool get isDefault => toJson().isEmpty;
}

// ─────────────────────────── Note view helpers ───────────────────────────

extension NoteViewStudio on NoteView {
  Map<String, dynamic> get _mf => meta?.fields ?? const {};
  String get type => noteTypeOf(_mf[NoteX.type] as String?).id;
  bool get inInbox => _mf[NoteX.inbox] == true;
  NoteStyle get style {
    final s = NoteStyle.fromJson(_mf[NoteX.style]);
    // Older notes kept the font beside the other fields.
    return s.font == null && font != null ? NoteStyle.fromJson({...s.toJson(), 'font': font}) : s;
  }

  String get viewMode => NoteViewMode.values.contains(_mf[NoteX.view]) ? _mf[NoteX.view] as String : NoteViewMode.standard;
  bool? get blockAuthors => _mf[NoteX.blockAuthors] is bool ? _mf[NoteX.blockAuthors] as bool : null;

  /// Who saved it last.
  String? get lastEditor => _mf[NoteX.editor] as String? ?? note.memberId;
  String? get group => _mf[NoteX.group] as String?;

  /// Organisational privacy: hidden from previews, widgets and
  /// notifications. This is not encryption.
  bool get isPrivate => _mf[NoteX.hidden] == true || (!shared && personalFor != null);
  double? get manualOrder => (_mf[NoteX.order] as num?)?.toDouble();

  /// Editing history: (member id or null, time).
  List<(String?, DateTime)> get contributions => [
    for (final h in (_mf[NoteX.history] as List? ?? const []))
      if (h is Map && DateTime.tryParse('${h['at']}') != null) (h['m'] as String?, DateTime.parse('${h['at']}')),
  ];

  /// Links to other Prism things: {kind, id, label}.
  List<Map<String, String>> get prismLinks => [
    for (final l in (_mf[NoteX.links] as List? ?? const []))
      if (l is Map) {for (final e in l.entries) '${e.key}': '${e.value}'},
  ];

  String? get conflictOf => _mf[NoteX.conflictOf] as String?;
  bool get hasAttachments => attachmentNames(note.body).isNotEmpty || note.body.contains('](media:') || note.body.contains('![');
  CardLook get look => CardLook.fromJson(_mf[CardLook.key]);
  bool get isChecklisty => type == 'checklist' || type == 'shopping' || type == 'reminder' || checklist.any;
}

/// Names of files and captions of media in [body].
List<String> attachmentNames(String body) => [
  for (final m in RegExp(r'\[📎\s*([^\]]*)\]\(').allMatches(body)) m.group(1)!.trim(),
  for (final m in RegExp(r'!\[([^\]]+)\]\(').allMatches(body)) m.group(1)!.trim(),
];

// ─────────────────────────────── Tags ───────────────────────────────

class NoteTagInfo {
  const NoteTagInfo(this.name, {this.color, this.category, this.record, this.count = 0});
  final String name;
  final int? color;
  final String? category;
  final TrackerRecord? record;
  final int count;
}

/// Every tag in use or registered, with colour and category.
final noteTagsProvider = Provider<List<NoteTagInfo>>((ref) {
  final reg = {
    for (final r in ref.watch(trackerKindProvider(NoteKinds.tag)).value ?? const <TrackerRecord>[]) r.title.toLowerCase(): r,
  };
  final counts = <String, int>{};
  for (final v in ref.watch(noteViewsProvider)) {
    if (v.inTrash) continue;
    for (final t in {...v.tags, ...inlineTags(v.note.body)}) {
      counts[t] = (counts[t] ?? 0) + 1;
    }
  }
  final names = {...reg.keys, ...counts.keys};
  return [
    for (final n in names)
      NoteTagInfo(n, color: reg[n]?.integer('color'), category: reg[n]?.str('category'), record: reg[n], count: counts[n] ?? 0),
  ]..sort((a, b) => a.name.compareTo(b.name));
});

/// Every tag on [v]: the ones set on it and `#tags` in the text.
Set<String> allTagsOf(NoteView v) => {...v.tags, ...inlineTags(v.note.body)};

/// Renames inline `#old` tags in [body] to `#new` (whole tag only).
String renameInlineTag(String body, String from, String to) =>
    body.replaceAllMapped(RegExp('(^|\\s)#${RegExp.escape(from)}(?![\\p{L}\\p{N}_-])', unicode: true, caseSensitive: false, multiLine: true), (m) => '${m[1]}#$to');

// ─────────────────────────────── Filters ───────────────────────────────

/// A combinable filter, also the rule of a smart collection.
class NoteFilter {
  const NoteFilter({
    this.query = '',
    this.types = const {},
    this.members = const {},
    this.unassigned = false,
    this.systemWide = false,
    this.tags = const {},
    this.notebooks = const {},
    this.pinned = false,
    this.favorite = false,
    this.checklist = false,
    this.attachments = false,
    this.reminder = false,
    this.privateOnly = false,
    this.modifiedDays,
    this.createdAfter,
    this.createdBefore,
  });

  final String query;
  final Set<String> types;

  /// Notes any of these headmates wrote or are attached to.
  final Set<String> members;

  /// Notes with no author.
  final bool unassigned;

  /// Notes shared with the whole system.
  final bool systemWide;
  final Set<String> tags;
  final Set<String> notebooks;
  final bool pinned;
  final bool favorite;
  final bool checklist;
  final bool attachments;
  final bool reminder;
  final bool privateOnly;
  final int? modifiedDays;
  final DateTime? createdAfter;
  final DateTime? createdBefore;

  bool get isEmpty =>
      query.trim().isEmpty &&
      types.isEmpty &&
      members.isEmpty &&
      !unassigned &&
      !systemWide &&
      tags.isEmpty &&
      notebooks.isEmpty &&
      !pinned &&
      !favorite &&
      !checklist &&
      !attachments &&
      !reminder &&
      !privateOnly &&
      modifiedDays == null &&
      createdAfter == null &&
      createdBefore == null;

  int get activeCount => [
    types.isNotEmpty,
    members.isNotEmpty || unassigned || systemWide,
    tags.isNotEmpty,
    notebooks.isNotEmpty,
    pinned,
    favorite,
    checklist,
    attachments,
    reminder,
    privateOnly,
    modifiedDays != null,
    createdAfter != null || createdBefore != null,
  ].where((x) => x).length;

  NoteFilter copyWith({
    String? query,
    Set<String>? types,
    Set<String>? members,
    bool? unassigned,
    bool? systemWide,
    Set<String>? tags,
    Set<String>? notebooks,
    bool? pinned,
    bool? favorite,
    bool? checklist,
    bool? attachments,
    bool? reminder,
    bool? privateOnly,
    int? Function()? modifiedDays,
    DateTime? Function()? createdAfter,
    DateTime? Function()? createdBefore,
  }) => NoteFilter(
    query: query ?? this.query,
    types: types ?? this.types,
    members: members ?? this.members,
    unassigned: unassigned ?? this.unassigned,
    systemWide: systemWide ?? this.systemWide,
    tags: tags ?? this.tags,
    notebooks: notebooks ?? this.notebooks,
    pinned: pinned ?? this.pinned,
    favorite: favorite ?? this.favorite,
    checklist: checklist ?? this.checklist,
    attachments: attachments ?? this.attachments,
    reminder: reminder ?? this.reminder,
    privateOnly: privateOnly ?? this.privateOnly,
    modifiedDays: modifiedDays != null ? modifiedDays() : this.modifiedDays,
    createdAfter: createdAfter != null ? createdAfter() : this.createdAfter,
    createdBefore: createdBefore != null ? createdBefore() : this.createdBefore,
  );

  Map<String, Object?> toJson() => {
    if (query.trim().isNotEmpty) 'q': query.trim(),
    if (types.isNotEmpty) 'types': types.toList(),
    if (members.isNotEmpty) 'members': members.toList(),
    if (unassigned) 'unassigned': true,
    if (systemWide) 'system': true,
    if (tags.isNotEmpty) 'tags': tags.toList(),
    if (notebooks.isNotEmpty) 'notebooks': notebooks.toList(),
    if (pinned) 'pinned': true,
    if (favorite) 'favorite': true,
    if (checklist) 'checklist': true,
    if (attachments) 'attachments': true,
    if (reminder) 'reminder': true,
    if (privateOnly) 'private': true,
    'days': ?modifiedDays,
    if (createdAfter != null) 'after': createdAfter!.toIso8601String(),
    if (createdBefore != null) 'before': createdBefore!.toIso8601String(),
  };

  factory NoteFilter.fromJson(Object? j) {
    if (j is! Map) return const NoteFilter();
    Set<String> s(String k) => {for (final x in (j[k] as List? ?? const [])) if (x is String) x};
    return NoteFilter(
      query: j['q'] as String? ?? '',
      types: s('types'),
      members: s('members'),
      unassigned: j['unassigned'] == true,
      systemWide: j['system'] == true,
      tags: s('tags'),
      notebooks: s('notebooks'),
      pinned: j['pinned'] == true,
      favorite: j['favorite'] == true,
      checklist: j['checklist'] == true,
      attachments: j['attachments'] == true,
      reminder: j['reminder'] == true,
      privateOnly: j['private'] == true,
      modifiedDays: (j['days'] as num?)?.toInt(),
      createdAfter: DateTime.tryParse('${j['after']}'),
      createdBefore: DateTime.tryParse('${j['before']}'),
    );
  }

  /// Converts an older smart folder rule.
  factory NoteFilter.fromLegacySmart(Map<String, dynamic> rule) => NoteFilter(
    tags: {if (rule['tag'] is String) rule['tag'] as String},
    members: {if (rule['member'] is String) rule['member'] as String},
    reminder: rule['reminder'] == true,
    pinned: rule['pinned'] == true,
    checklist: rule['checklist'] == true,
    modifiedDays: (rule['days'] as num?)?.toInt(),
  );

  bool matches(NoteView v, {required DateTime now, Map<String, String> notebookNames = const {}, Map<String, String> folderNames = const {}}) {
    if (types.isNotEmpty && !types.contains(v.type)) return false;
    if (members.isNotEmpty || unassigned || systemWide) {
      final a = v.authors;
      final hit = (members.isNotEmpty && (a.any(members.contains) || (v.personalFor != null && members.contains(v.personalFor)))) ||
          (unassigned && a.isEmpty) ||
          (systemWide && v.shared);
      if (!hit) return false;
    }
    if (tags.isNotEmpty) {
      final t = allTagsOf(v);
      if (!tags.every(t.contains)) return false;
    }
    if (notebooks.isNotEmpty && !notebooks.contains(v.notebook)) return false;
    if (pinned && !v.pinned) return false;
    if (favorite && !v.favorite) return false;
    if (checklist && !v.checklist.any) return false;
    if (attachments && !v.hasAttachments) return false;
    if (reminder && v.reminder == null) return false;
    if (privateOnly && !v.isPrivate) return false;
    if (modifiedDays != null && now.difference(v.updated).inDays > modifiedDays!) return false;
    if (createdAfter != null && v.note.createdAt.isBefore(createdAfter!)) return false;
    if (createdBefore != null && v.note.createdAt.isAfter(createdBefore!)) return false;
    if (query.trim().isNotEmpty && searchScore(v, query, notebookNames: notebookNames, folderNames: folderNames) <= 0) return false;
    return true;
  }
}

/// How well [v] matches [query]: 0 means no match. Searches the title,
/// body, tags, notebook and folder names, and attachment names. Every word
/// must be found somewhere.
int searchScore(NoteView v, String query, {Map<String, String> notebookNames = const {}, Map<String, String> folderNames = const {}}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 1;
  final title = v.title.toLowerCase();
  final body = v.note.body.toLowerCase();
  final tags = allTagsOf(v).join(' ');
  final book = (notebookNames[v.notebook] ?? '').toLowerCase();
  final folder = (folderNames[v.folder] ?? '').toLowerCase();
  final files = attachmentNames(v.note.body).join(' ').toLowerCase();
  var score = 0;
  for (final raw in words) {
    final w = raw.startsWith('#') ? raw.substring(1) : raw;
    if (w.isEmpty) continue;
    var s = 0;
    if (title.contains(w)) s += title.startsWith(w) ? 12 : 8;
    if (tags.contains(w)) s += 5;
    if (book.contains(w) || folder.contains(w)) s += 3;
    if (files.contains(w)) s += 3;
    if (body.contains(w)) s += 2;
    if (s == 0) return 0;
    score += s;
  }
  return score;
}

/// A short excerpt of [body] around the first [query] word.
String searchSnippet(String body, String query, {int radius = 50}) {
  final plain = notePreview(body, max: 1 << 20);
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final lower = plain.toLowerCase();
  for (final w in words) {
    final i = lower.indexOf(w.replaceFirst('#', ''));
    if (i >= 0) {
      final s = (i - radius).clamp(0, plain.length);
      final e = (i + w.length + radius).clamp(0, plain.length);
      return '${s > 0 ? '…' : ''}${plain.substring(s, e)}${e < plain.length ? '…' : ''}';
    }
  }
  return plain.length > radius * 2 ? '${plain.substring(0, radius * 2)}…' : plain;
}

// ─────────────────────────── Smart collections ───────────────────────────

class SmartCollection {
  const SmartCollection(this.id, this.name, this.filter, {this.icon, this.record, this.legacy = false});
  final String id;
  final String name;
  final NoteFilter filter;
  final String? icon;
  final TrackerRecord? record;

  /// Came from an older smart folder.
  final bool legacy;
}

final smartCollectionsProvider = Provider<List<SmartCollection>>((ref) => [
  for (final r in ref.watch(trackerKindProvider(NoteKinds.smart)).value ?? const <TrackerRecord>[])
    SmartCollection(r.id, r.title, NoteFilter.fromJson(r.fields['filter']), icon: r.str('icon'), record: r),
  for (final f in ref.watch(noteFoldersProvider))
    if (f.isSmart) SmartCollection(f.id, f.name, NoteFilter.fromLegacySmart(f.smart!), icon: f.icon, legacy: true),
]);

// ─────────────────────────────── Places ───────────────────────────────

/// Notes shown for a sidebar place (built-in collection, notebook, folder,
/// headmate, tag or smart collection), before the library filter.
List<NoteView> notesForPlace(
  String place,
  List<NoteView> all, {
  required DateTime now,
  String? me,
  List<NoteFolder> folders = const [],
  List<SmartCollection> smart = const [],
  Map<String, String> notebookNames = const {},
}) {
  final live = all.where((v) => !v.inTrash);
  final active = live.where((v) => !v.archived);
  if (place.startsWith('notebook:')) {
    final id = place.substring(9);
    return active.where((v) => v.notebook == id).toList();
  }
  if (place.startsWith('folder:')) {
    final ids = folderSubtree(folders, place.substring(7));
    return active.where((v) => v.folder != null && ids.contains(v.folder)).toList();
  }
  if (place == NoteCollection.unassigned) return active.where((v) => v.authors.isEmpty).toList();
  if (place.startsWith('member:')) {
    final id = place.substring(7);
    return active.where((v) => v.authors.contains(id) || v.personalFor == id).toList();
  }
  if (place.startsWith('tag:')) {
    final t = place.substring(4);
    return active.where((v) => allTagsOf(v).contains(t)).toList();
  }
  if (place.startsWith('smart:')) {
    final s = smart.where((x) => x.id == place.substring(6)).firstOrNull;
    if (s == null) return const [];
    return active.where((v) => s.filter.matches(v, now: now, notebookNames: notebookNames)).toList();
  }
  return switch (place) {
    NoteCollection.quick => active.where((v) => v.inInbox || v.type == 'quick').toList(),
    NoteCollection.recent => active.where((v) => now.difference(v.updated).inDays <= 7).toList(),
    NoteCollection.pinned => active.where((v) => v.pinned).toList(),
    NoteCollection.favorites => active.where((v) => v.favorite).toList(),
    NoteCollection.shared => active.where((v) => v.shared && !v.isPrivate).toList(),
    NoteCollection.mine => me == null ? const [] : active.where((v) => v.authors.contains(me) || v.personalFor == me).toList(),
    NoteCollection.checklists => active.where((v) => v.isChecklisty).toList(),
    NoteCollection.attachments => active.where((v) => v.hasAttachments).toList(),
    NoteCollection.archived => live.where((v) => v.archived).toList(),
    NoteCollection.deleted => all.where((v) => v.inTrash).toList(),
    _ => active.toList(),
  };
}

/// Sorts notes for the library. Pinned notes lead unless sorting manually.
List<NoteView> sortNotes(List<NoteView> notes, String sort, {Map<String, String> names = const {}, bool pinnedFirst = true}) {
  int cmp(NoteView a, NoteView b) => switch (sort) {
    StudioSort.created => b.note.createdAt.compareTo(a.note.createdAt),
    StudioSort.oldest => a.note.createdAt.compareTo(b.note.createdAt),
    StudioSort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    StudioSort.titleDesc => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
    StudioSort.author => (names[a.note.memberId] ?? '~').toLowerCase().compareTo((names[b.note.memberId] ?? '~').toLowerCase()),
    StudioSort.type => a.type.compareTo(b.type),
    StudioSort.manual => (a.manualOrder ?? -a.note.createdAt.millisecondsSinceEpoch.toDouble()).compareTo(b.manualOrder ?? -b.note.createdAt.millisecondsSinceEpoch.toDouble()),
    _ => b.updated.compareTo(a.updated),
  };
  final out = [...notes];
  out.sort((a, b) {
    if (pinnedFirst && sort != StudioSort.manual && a.pinned != b.pinned) return a.pinned ? -1 : 1;
    final c = cmp(a, b);
    return c != 0 ? c : b.updated.compareTo(a.updated);
  });
  return out;
}

// ─────────────────────────── Duplicates & storage ───────────────────────────

String _fingerprint(Note n) =>
    sha1.convert(utf8.encode('${n.title.trim().toLowerCase()}\u0000${n.body.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase()}')).toString();

/// Groups of live notes with the same title and text.
List<List<NoteView>> findDuplicates(List<NoteView> all) {
  final groups = <String, List<NoteView>>{};
  for (final v in all) {
    if (v.inTrash || (v.note.title.trim().isEmpty && v.note.body.trim().isEmpty)) continue;
    (groups[_fingerprint(v.note)] ??= []).add(v);
  }
  return [for (final g in groups.values) if (g.length > 1) (g..sort((a, b) => a.note.createdAt.compareTo(b.note.createdAt)))];
}

class NotesStorage {
  const NotesStorage({required this.notes, required this.bytes, required this.versions, required this.versionBytes, required this.trashed, required this.archived, required this.attachments});
  final int notes;
  final int bytes;
  final int versions;
  final int versionBytes;
  final int trashed;
  final int archived;
  final int attachments;
}

NotesStorage notesStorage(List<NoteView> all, List<TrackerRecord> versions) => NotesStorage(
  notes: all.length,
  bytes: all.fold(0, (s, v) => s + utf8.encode(v.note.title).length + utf8.encode(v.note.body).length),
  versions: versions.length,
  versionBytes: versions.fold(0, (s, r) => s + utf8.encode(r.body ?? '').length),
  trashed: all.where((v) => v.inTrash).length,
  archived: all.where((v) => v.archived && !v.inTrash).length,
  attachments: all.fold(0, (s, v) => s + attachmentNames(v.note.body).length),
);

// ─────────────────────────────── Actions ───────────────────────────────

/// Workspace actions layered over [NoteActions].
class StudioActions {
  StudioActions(this.ref);
  final Ref ref;

  NoteActions get notes => ref.read(noteActionsProvider);
  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  Future<void> updateSettings(Map<String, Object?> changes) => notes.updateSettings(changes);

  Future<void> saveCollections(CollectionPrefs p) => updateSettings({'collections': p.toJson()});

  Future<void> setSort(String place, String sort) {
    final f = ref.read(notesSettingsProvider).record?.fields ?? const {};
    final m = f['sorts'] is Map ? Map<String, dynamic>.from(f['sorts'] as Map) : <String, dynamic>{};
    return updateSettings({'sorts': {...m, place: sort}});
  }

  /// Creates a note. Nothing has to be chosen first: the author defaults
  /// to the current primary fronter (a suggestion the writer can change).
  Future<String?> create({
    String title = '',
    String body = '',
    String type = 'standard',
    String? memberId,
    Map<String, Object?> meta = const {},
    bool useFronter = true,
  }) {
    final who = memberId ?? (useFronter && ref.read(studioSettingsProvider).suggestFronter ? ref.read(primaryFronterIdProvider) : null);
    final now = DateTime.now();
    final d = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return notes.createNote(
      title: title,
      body: body.replaceAll('{date}', d),
      memberId: who,
      meta: {
        if (type != 'standard') NoteX.type: type,
        NoteX.editor: ?who,
        ...meta,
      },
    );
  }

  /// Saves text from the editor, keeping a version of the previous text
  /// now and then and recording who edited.
  Future<Note?> saveText(Note before, {required String title, required String body, String? editor}) async {
    if (before.title == title && before.body == body) return before;
    final since = DateTime.now().difference(before.modifiedAt);
    final versions = ref.read(noteVersionsProvider(before.id));
    if (versions.isEmpty || since.inMinutes >= 10) await notes.snapshot(before, reason: 'autosave');
    final saved = await ref.read(noteNotifierProvider.notifier).updateNote(before.copyWith(title: title, body: body));
    final meta = ref.read(noteMetaProvider)[before.id];
    final hist = [...(meta?.fields[NoteX.history] as List? ?? const [])];
    final last = hist.isEmpty ? null : hist.last;
    final now = DateTime.now();
    final changes = <String, Object?>{};
    if (editor != null && (meta?.str(NoteX.editor) != editor)) changes[NoteX.editor] = editor;
    final lastAt = last is Map ? DateTime.tryParse('${last['at']}') : null;
    if (last is! Map || last['m'] != editor || lastAt == null || now.difference(lastAt).inMinutes >= 30) {
      hist.add({'m': editor, 'at': now.toIso8601String()});
      while (hist.length > 60) {
        hist.removeAt(0);
      }
      changes[NoteX.history] = hist;
    }
    if (editor != null && !(meta?.strings(NoteField.authors) ?? const []).contains(editor) && before.memberId != editor) {
      changes[NoteField.authors] = [...?meta?.strings(NoteField.authors), editor];
    }
    if (changes.isNotEmpty) await notes.setMeta(before.id, changes);
    return saved;
  }

  Future<void> setStyle(String noteId, NoteStyle s) => notes.setMeta(noteId, {NoteX.style: s.isDefault ? null : s.toJson(), NoteField.font: null});

  Future<void> convertType(NoteView v, String to, {bool makeChecklist = false}) async {
    if (makeChecklist) {
      await ref.read(noteNotifierProvider.notifier).updateNote(v.note.copyWith(body: bodyAsChecklist(v.note.body)));
    }
    await notes.setMeta(v.id, {NoteX.type: to == 'standard' ? null : to, if (to != 'quick') NoteX.inbox: null});
  }

  Future<String?> duplicate(NoteView v, {String? notebook}) async {
    final id = await notes.createNote(
      title: v.note.title.isEmpty ? '' : '${v.note.title} (copy)',
      body: v.note.body,
      memberId: v.note.memberId,
      meta: {
        for (final e in (v.meta?.fields ?? const <String, dynamic>{}).entries)
          if (!const {NoteField.noteId, NoteX.history, NoteField.pinned, NoteField.trashed, 'recordedBy'}.contains(e.key)) e.key: e.value,
        NoteField.notebook: ?notebook,
      },
    );
    return id;
  }

  /// Copies [block] (Markdown) to the end of another note.
  Future<void> appendToNote(NoteView target, String blockMarkdown) async {
    final body = target.note.body.trimRight();
    await notes.snapshot(target.note, reason: 'block-move');
    await ref.read(noteNotifierProvider.notifier).updateNote(target.note.copyWith(body: body.isEmpty ? blockMarkdown : '$body\n\n$blockMarkdown'));
  }

  // ── Notebooks ──

  Future<String?> saveNotebook({
    TrackerRecord? editing,
    required String name,
    String? description,
    String? icon,
    int? color,
    String? cover,
    List<String> members = const [],
    String? group,
    bool collaborative = false,
    String? defaultTemplate,
  }) async {
    final id = await notes.saveNotebook(editing: editing, name: name, description: description, icon: icon, color: color, cover: cover);
    if (id == null) return null;
    final rec = (ref.read(trackerKindProvider(TrackerKind.noteNotebook)).value ?? const <TrackerRecord>[]).where((r) => r.id == id).firstOrNull;
    final extra = <String, Object?>{
      'members': members.isEmpty ? null : members,
      'group': group,
      'collab': collaborative ? true : null,
      'template': defaultTemplate,
    };
    if (rec != null) {
      await _t.save(rec.withFields(extra));
    } else if (extra.values.any((v) => v != null)) {
      // The new record may not have reached the provider yet.
      final r = await ref.read(trackerRecordRepositoryProvider).getById(id);
      if (r != null) await _t.save(r.withFields(extra));
    }
    return id;
  }

  Future<void> setNotebookFields(NoteNotebook b, Map<String, Object?> f) => _t.save(b.record.withFields(f));

  Future<void> reorderNotebooks(List<NoteNotebook> ordered) async {
    for (final (i, b) in ordered.indexed) {
      if (b.record.sortOrder != i) await _t.save(b.record.copyWith(sortOrder: i));
    }
  }

  /// Moves every note and folder of [from] into [into], then removes [from].
  Future<void> mergeNotebooks(NoteNotebook from, NoteNotebook into) async {
    for (final v in ref.read(noteViewsProvider)) {
      if (v.notebook == from.id) await notes.setMeta(v.id, {NoteField.notebook: into.id});
    }
    for (final f in ref.read(noteFoldersProvider)) {
      if (f.record.str('notebook') == from.id) await _t.save(f.record.withFields({'notebook': into.id}));
    }
    await _t.delete(from.id);
  }

  Future<String?> duplicateNotebook(NoteNotebook b) async {
    final id = await saveNotebook(
      name: '${b.name} (copy)',
      description: b.description,
      icon: b.icon,
      color: b.color,
      cover: b.cover,
      members: b.members,
      group: b.group,
      collaborative: b.collaborative,
      defaultTemplate: b.defaultTemplate,
    );
    if (id == null) return null;
    for (final v in ref.read(noteViewsProvider)) {
      if (v.notebook == b.id && !v.inTrash) await duplicate(v, notebook: id);
    }
    return id;
  }

  /// Deleting a notebook never deletes notes: they stay in All Notes.
  Future<void> deleteNotebook(NoteNotebook b) async {
    for (final f in ref.read(noteFoldersProvider)) {
      if (f.record.str('notebook') == b.id) await _t.save(f.record.withFields({'notebook': null}));
    }
    await notes.deleteNotebook(b);
  }

  Future<String?> createFolder({required String name, String? parent, String? notebook}) async {
    final id = await notes.saveFolder(name: name, parent: parent);
    if (id != null && notebook != null) {
      final r = await ref.read(trackerRecordRepositoryProvider).getById(id);
      if (r != null) await _t.save(r.withFields({'notebook': notebook}));
    }
    return id;
  }

  Future<void> moveFolder(NoteFolder f, {String? parent, String? notebook}) async {
    if (parent != null && folderSubtree(ref.read(noteFoldersProvider), f.id).contains(parent)) return;
    await _t.save(f.record.withFields({'parent': parent, 'notebook': notebook}));
  }

  Future<void> renameFolder(NoteFolder f, String name) => _t.save(f.record.copyWith(title: name));

  // ── Tags ──

  Future<void> saveTag(String name, {int? color, String? category}) async {
    final existing = ref.read(noteTagsProvider).where((t) => t.name == name).firstOrNull?.record;
    final fields = {'color': color, 'category': (category ?? '').trim().isEmpty ? null : category!.trim()};
    if (existing != null) {
      await _t.save(existing.withFields(fields));
    } else {
      await _t.create(kind: NoteKinds.tag, title: name, fields: {for (final e in fields.entries) if (e.value != null) e.key: e.value});
    }
  }

  /// Renames a tag everywhere (set tags and `#tags` in text). Renaming onto
  /// an existing tag merges the two.
  Future<int> renameTag(String from, String to) async {
    to = to.trim().toLowerCase().replaceAll(RegExp(r'^#'), '').replaceAll(RegExp(r'\s+'), '-');
    if (to.isEmpty || to == from) return 0;
    var n = 0;
    for (final v in ref.read(noteViewsProvider)) {
      var changed = false;
      if (v.tags.contains(from)) {
        await notes.setMeta(v.id, {NoteField.tags: {for (final t in v.tags) t == from ? to : t}.toList()});
        changed = true;
      }
      if (inlineTags(v.note.body).contains(from)) {
        await ref.read(noteNotifierProvider.notifier).updateNote(v.note.copyWith(body: renameInlineTag(v.note.body, from, to)));
        changed = true;
      }
      if (changed) n++;
    }
    final tags = ref.read(noteTagsProvider);
    final old = tags.where((t) => t.name == from).firstOrNull?.record;
    final target = tags.where((t) => t.name == to).firstOrNull?.record;
    if (old != null) {
      if (target == null) {
        await _t.save(old.copyWith(title: to));
      } else {
        await _t.delete(old.id);
      }
    }
    return n;
  }

  /// Removes a tag from every note's tag list (text is left alone).
  Future<void> deleteTag(String name) async {
    for (final v in ref.read(noteViewsProvider)) {
      if (v.tags.contains(name)) await notes.setMeta(v.id, {NoteField.tags: [for (final t in v.tags) if (t != name) t]});
    }
    final r = ref.read(noteTagsProvider).where((t) => t.name == name).firstOrNull?.record;
    if (r != null) await _t.delete(r.id);
  }

  // ── Smart collections ──

  Future<String> saveSmart({TrackerRecord? editing, required String name, required NoteFilter filter, String? icon}) async {
    if (editing != null) {
      await _t.save(editing.copyWith(title: name).withFields({'filter': filter.toJson(), 'icon': icon}));
      return editing.id;
    }
    final r = await _t.create(kind: NoteKinds.smart, title: name, fields: {'filter': filter.toJson(), 'icon': ?icon});
    return r.id;
  }

  Future<void> deleteSmart(SmartCollection s) async {
    if (s.legacy) {
      final f = ref.read(noteFoldersProvider).where((x) => x.id == s.id).firstOrNull;
      if (f != null) await notes.deleteFolder(f);
    } else {
      await _t.delete(s.id);
    }
  }

  // ── Bulk ──

  Future<void> bulkMeta(Iterable<String> ids, Map<String, Object?> changes) async {
    for (final id in ids) {
      await notes.setMeta(id, changes);
    }
  }

  Future<void> bulkAddTag(Iterable<NoteView> vs, String tag) async {
    for (final v in vs) {
      if (!v.tags.contains(tag)) await notes.setMeta(v.id, {NoteField.tags: [...v.tags, tag]});
    }
  }

  Future<void> bulkTrash(Iterable<String> ids) async {
    for (final id in ids) {
      await notes.trash(id);
    }
  }

  Future<void> setManualOrder(List<NoteView> ordered) async {
    for (final (i, v) in ordered.indexed) {
      if (v.manualOrder != i.toDouble()) await notes.setMeta(v.id, {NoteX.order: i});
    }
  }

  /// Keeps the oldest of each duplicate group; moves the rest to Recently
  /// Deleted (recoverable).
  Future<int> trashDuplicates(List<List<NoteView>> groups) async {
    var n = 0;
    for (final g in groups) {
      for (final v in g.skip(1)) {
        await notes.trash(v.id);
        n++;
      }
    }
    return n;
  }

  /// Deletes saved versions older than [days], keeping the newest of each
  /// note.
  Future<int> pruneVersions(int days) async {
    final now = DateTime.now();
    final byNote = <String, List<TrackerRecord>>{};
    for (final r in ref.read(trackerKindProvider(TrackerKind.noteVersion)).value ?? const <TrackerRecord>[]) {
      (byNote[r.str(NoteField.noteId) ?? ''] ??= []).add(r);
    }
    var n = 0;
    for (final list in byNote.values) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      for (final r in list.skip(1)) {
        if (now.difference(r.createdAt).inDays >= days) {
          await _t.delete(r.id);
          n++;
        }
      }
    }
    return n;
  }

  Future<void> emptyTrash() async {
    for (final v in ref.read(noteViewsProvider)) {
      if (v.inTrash) await notes.deleteForever(v.id);
    }
  }

  // ── Links to other Prism features ──

  Future<void> addLink(NoteView v, {required String kind, required String id, required String label}) async {
    final links = [...v.prismLinks.where((l) => !(l['kind'] == kind && l['id'] == id)), {'kind': kind, 'id': id, 'label': label}];
    await notes.setMeta(v.id, {NoteX.links: links});
  }

  Future<void> removeLink(NoteView v, String kind, String id) =>
      notes.setMeta(v.id, {NoteX.links: [for (final l in v.prismLinks) if (!(l['kind'] == kind && l['id'] == id)) l]});

  // ── Templates ──

  Future<void> saveTemplate({TrackerRecord? editing, required String title, required String body, String collection = '', String type = 'standard', String? icon}) async {
    final f = <String, Object?>{'category': 'custom', NoteX.templateCollection: collection.trim().isEmpty ? null : collection.trim(), NoteX.type: type == 'standard' ? null : type, 'icon': icon};
    if (editing != null) {
      await _t.save(editing.copyWith(title: title, body: body).withFields(f));
    } else {
      await _t.create(kind: TrackerKind.noteTemplate, title: title, body: body, fields: {for (final e in f.entries) if (e.value != null) e.key: e.value});
    }
  }

  Future<void> deleteTemplate(TrackerRecord r) => _t.delete(r.id);

  // ── Import ──

  /// Creates notes read from files or a backup. Never overwrites: a note
  /// whose id already exists here is skipped when identical and added as a
  /// copy when different. Original dates and authors are kept. Records
  /// (notebooks, folders, tags…) are added only when missing.
  Future<int> importNotes(List<ImportedNote> items, {List<TrackerRecord> records = const [], String? notebook, String? editor}) async {
    final trackerRepo = ref.read(trackerRecordRepositoryProvider);
    for (final r in records) {
      if (!const {TrackerKind.noteNotebook, TrackerKind.noteFolder, TrackerKind.noteTemplate, NoteKinds.tag, NoteKinds.smart}.contains(r.kind)) continue;
      if (await trackerRepo.getById(r.id) == null) await trackerRepo.create(r);
    }
    final repo = ref.read(notesRepositoryProvider);
    final existing = {for (final v in ref.read(noteViewsProvider)) v.id: v};
    var n = 0;
    for (final it in items) {
      final same = it.sourceId == null ? null : existing[it.sourceId];
      if (same != null && same.note.body == it.body && same.note.title == it.title) continue;
      final now = DateTime.now();
      final id = same == null && it.sourceId != null ? it.sourceId! : const Uuid().v4();
      await repo.createNote(Note(
        id: id,
        title: it.title,
        body: it.body,
        memberId: it.memberId ?? editor,
        date: it.createdAt ?? now,
        createdAt: it.createdAt ?? now,
        modifiedAt: it.modifiedAt ?? now,
      ));
      final meta = <String, Object?>{
        ...it.meta,
        NoteField.trashed: null,
        NoteField.notebook: ?notebook,
      };
      final tags = inlineTags(it.body);
      if (tags.isNotEmpty) meta[NoteField.tags] = {...((meta[NoteField.tags] as List?)?.whereType<String>() ?? const <String>[]), ...tags}.toList();
      meta.removeWhere((k, v) => v == null);
      if (meta.isNotEmpty) {
        await ref.read(trackerNotifierProvider.notifier).create(kind: TrackerKind.noteMeta, fields: {NoteField.noteId: id, ...meta});
      }
      n++;
    }
    return n;
  }
}

final studioActionsProvider = Provider<StudioActions>(StudioActions.new);

extension NoteNotebookStudio on NoteNotebook {
  List<String> get members => record.strings('members');
  String? get group => record.str('group');
  bool get collaborative => record.flag('collab');
  bool get archived => record.flag('archived');
  String? get defaultTemplate => record.str('template');
  int get sortOrder => record.sortOrder;
}

extension NoteFolderStudio on NoteFolder {
  String? get notebook => record.str('notebook');
}

/// Notebooks in the user's order.
final orderedNotebooksProvider = Provider<List<NoteNotebook>>((ref) {
  final list = [...ref.watch(noteNotebooksProvider)];
  list.sort((a, b) => a.sortOrder != b.sortOrder ? a.sortOrder.compareTo(b.sortOrder) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return list;
});

/// Notes that may appear outside Notes (Home widgets, activity feeds):
/// not deleted and not hidden from previews.
final previewableNotesProvider = Provider<List<Note>>((ref) => [
  for (final v in ref.watch(noteViewsProvider))
    if (!v.inTrash && !v.isPrivate) v.note,
]);
