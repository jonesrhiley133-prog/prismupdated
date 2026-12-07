import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/media_attachment.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/social/models/social.dart';
import 'package:prism_plurality/features/social/services/social_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';

/// Record kinds for the Media Library. Media files themselves stay where
/// they always lived (synced image records, encrypted attachments, video and
/// audio files on this device); these records only hold what the library
/// knows about them, keyed by the file's stable reference ("src").
abstract final class MediaHubKind {
  /// Metadata for one file (field `src`). One per file, created lazily.
  static const item = 'mediahub.item';
  static const album = 'mediahub.album';
  static const smart = 'mediahub.smart';
  static const settings = 'mediahub.settings';

  static const all = {item, album, smart, settings};
}

/// How a file is stored. Decides how it is shown and what can be done.
enum MediaSource {
  /// Synced image record (`social.media`): most of Prism's newer modules.
  image,

  /// Encrypted library image (`![](tag)` in bios, notes and chat).
  library,

  /// Encrypted chat attachment.
  chat,

  /// Video file kept on this device (`video:<file>`).
  video,

  /// Audio file kept on this device (`audio:<file>`).
  audio,

  /// Any other imported file kept on this device (`file:<name>`).
  file,

  /// An alter's profile picture (read from the member).
  avatar,

  /// An alter's imported banner (read from the member).
  banner,
}

/// The classifications offered in the library. Detected from the file and
/// changeable by hand.
enum MediaClass {
  image('Image', 'Imagen'),
  photo('Photo', 'Foto'),
  gif('GIF', 'GIF'),
  video('Video', 'Video'),
  audio('Audio recording', 'Grabación'),
  music('Music', 'Música'),
  emoji('Custom emoji', 'Emoji personalizado'),
  sticker('Sticker', 'Sticker'),
  avatar('Profile picture', 'Foto de perfil'),
  banner('Profile banner', 'Banner de perfil'),
  background('Background', 'Fondo'),
  artwork('Artwork', 'Arte'),
  document('Document', 'Documento'),
  scrapbook('Scrapbook asset', 'Recurso de álbum'),
  theme('Theme asset', 'Recurso de tema'),
  screenshot('Screenshot', 'Captura'),
  png('Transparent PNG', 'PNG transparente'),
  webp('WebP image', 'Imagen WebP'),
  svg('SVG image', 'Imagen SVG'),
  other('Other', 'Otro');

  const MediaClass(this.en, this.es);
  final String en;
  final String es;

  String label(bool spanish) => spanish ? es : en;

  static MediaClass? byName(String? n) {
    for (final c in values) {
      if (c.name == n) return c;
    }
    return null;
  }

  bool get isVisual => switch (this) {
    video || audio || music || document || other => false,
    _ => true,
  };
}

/// Broad groups for filters and storage figures.
enum MediaGroup {
  images,
  videos,
  audio,
  documents,
  emojis,
  stickers,
  chat,
  other,
}

/// Who a file belongs to.
enum MediaScope { system, alter, multiple, subsystem }

/// Detects the class of a file from its reference, mime type and name.
MediaClass detectMediaClass({
  required MediaSource source,
  String mime = '',
  String name = '',
  bool hasAlpha = false,
}) {
  final m = mime.toLowerCase();
  final n = name.toLowerCase();
  switch (source) {
    case MediaSource.avatar:
      return MediaClass.avatar;
    case MediaSource.banner:
      return MediaClass.banner;
    case MediaSource.video:
      return MediaClass.video;
    case MediaSource.audio:
      return MediaClass.audio;
    default:
      break;
  }
  if (m.contains('gif') || n.endsWith('.gif')) return MediaClass.gif;
  if (m.contains('svg') || n.endsWith('.svg')) return MediaClass.svg;
  if (m.contains('webp') || n.endsWith('.webp')) return MediaClass.webp;
  if (m.startsWith('video/')) return MediaClass.video;
  if (m.startsWith('audio/')) {
    return const ['.mp3', '.flac', '.m4a', '.ogg', '.wav'].any(n.endsWith)
        ? MediaClass.music
        : MediaClass.audio;
  }
  if (n.contains('screenshot') || n.contains('captura')) {
    return MediaClass.screenshot;
  }
  if (m.contains('png') || n.endsWith('.png')) {
    return hasAlpha ? MediaClass.png : MediaClass.image;
  }
  if (m.startsWith('image/') || source == MediaSource.image) {
    return source == MediaSource.chat ? MediaClass.photo : MediaClass.image;
  }
  if (source == MediaSource.library || source == MediaSource.chat) {
    return MediaClass.image;
  }
  if (m.startsWith('text/') ||
      m.contains('pdf') ||
      m.contains('document') ||
      m.contains('sheet') ||
      const [
        '.pdf',
        '.txt',
        '.md',
        '.doc',
        '.docx',
        '.csv',
        '.json',
        '.rtf',
        '.odt',
      ].any(n.endsWith)) {
    return MediaClass.document;
  }
  return MediaClass.other;
}

MediaGroup groupOf(MediaClass c, MediaSource s) {
  if (s == MediaSource.chat) return MediaGroup.chat;
  return switch (c) {
    MediaClass.video => MediaGroup.videos,
    MediaClass.audio || MediaClass.music => MediaGroup.audio,
    MediaClass.document => MediaGroup.documents,
    MediaClass.emoji => MediaGroup.emojis,
    MediaClass.sticker => MediaGroup.stickers,
    MediaClass.other => MediaGroup.other,
    _ => MediaGroup.images,
  };
}

/// One file in the library: where it lives plus what the library knows.
@immutable
class MediaEntry {
  const MediaEntry({
    required this.src,
    required this.source,
    required this.detected,
    required this.addedAt,
    this.name = '',
    this.mime = '',
    this.sizeBytes = 0,
    this.width = 0,
    this.height = 0,
    this.durationMs = 0,
    this.ownerId,
    this.hash,
    this.meta,
    this.attachment,
  });

  /// Stable reference used everywhere in Prism to point at this file.
  final String src;
  final MediaSource source;
  final MediaClass detected;
  final DateTime addedAt;
  final String name;
  final String mime;
  final int sizeBytes;
  final int width;
  final int height;
  final int durationMs;

  /// Member the file was created for, when the source records one.
  final String? ownerId;

  /// Content hash (SHA-256 of the stored bytes) when known.
  final String? hash;

  /// The library's metadata record, if any has been saved yet.
  final TrackerRecord? meta;
  final MediaAttachment? attachment;

  MediaClass get cls => MediaClass.byName(meta?.str('class')) ?? detected;
  MediaGroup get group => groupOf(cls, source);
  String get displayName {
    final t = meta?.title.trim() ?? '';
    if (t.isNotEmpty) return t;
    if (name.isNotEmpty) return name;
    return _fallbackName;
  }

  String get _fallbackName {
    final d = addedAt;
    return '${cls.en} ${d.year}-${_two(d.month)}-${_two(d.day)}';
  }

  bool get favorite => meta?.isPinned ?? false;
  bool get archived => meta?.flag('archived') == true;
  DateTime? get deletedAt => _date(meta?.str('deletedAt'));
  bool get isDeleted => deletedAt != null;
  bool get isPrivate => meta?.isPrivate ?? false;
  List<String> get tags => meta?.tags ?? const [];
  int get rating => meta?.integer('rating') ?? 0;

  /// Colour label index into [mediaColorLabels], or null.
  int? get colorLabel => meta?.integer('color');
  String get alt => meta?.str('alt') ?? '';
  String get description => meta?.body ?? '';
  DateTime? get usedAt => _date(meta?.str('usedAt'));
  DateTime? get viewedAt => _date(meta?.str('viewedAt'));
  DateTime? get editedAt => _date(meta?.str('editedAt'));
  DateTime get modifiedAt => meta?.modifiedAt ?? addedAt;
  String? get journalId => meta?.str('journal');

  /// Alters this belongs to; falls back to the creating alter.
  List<String> get owners {
    final o = meta?.strings('owners') ?? const <String>[];
    if (o.isNotEmpty) return o;
    final m = ownerId;
    return m == null || m.isEmpty ? const [] : [m];
  }

  String? get subsystemId => meta?.str('subsystem');
  MediaScope get scope {
    if (subsystemId != null) return MediaScope.subsystem;
    final o = owners;
    if (o.isEmpty) return MediaScope.system;
    return o.length == 1 ? MediaScope.alter : MediaScope.multiple;
  }

  /// Extra key/value details the user added.
  Map<String, String> get custom {
    final raw = meta?.fields['custom'];
    if (raw is! Map) return const {};
    return {for (final e in raw.entries) '${e.key}': '${e.value}'};
  }

  bool get isVisual =>
      cls.isVisual &&
      source != MediaSource.video &&
      source != MediaSource.audio &&
      (source != MediaSource.file || _imageExt(name));

  bool get isAnimated => cls == MediaClass.gif || mime.contains('gif');
  bool get editable =>
      source == MediaSource.image || source == MediaSource.library;
  double get aspect => width > 0 && height > 0 ? width / height : 1;
}

const mediaColorLabels = <int>[
  0xFFE5484D,
  0xFFF76B15,
  0xFFFFC53D,
  0xFF46A758,
  0xFF0090FF,
  0xFF8E4EC6,
  0xFF8D8D8D,
];

String _two(int n) => n.toString().padLeft(2, '0');
DateTime? _date(String? s) => s == null ? null : DateTime.tryParse(s);
bool _imageExt(String n) {
  final l = n.toLowerCase();
  return const [
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
    '.bmp',
  ].any(l.endsWith);
}

bool isImageFileName(String name) => _imageExt(name);

// ── Files kept on this device ────────────────────────────────────────────────

/// A video, audio or other file in one of Prism's media folders.
@immutable
class LocalMediaFile {
  const LocalMediaFile(this.src, this.path, this.size, this.modified);
  final String src;
  final String path;
  final int size;
  final DateTime modified;
}

Future<Directory?> mediaFolder(String name) async {
  if (kIsWeb) return null;
  final dir = Directory(
    p.join((await getApplicationSupportDirectory()).path, name),
  );
  await dir.create(recursive: true);
  return dir;
}

/// Folder for imported documents and other files.
const mediaFilesFolder = 'prism_media_files';

Future<List<LocalMediaFile>> _listFolder(String folder, String prefix) async {
  final dir = await mediaFolder(folder);
  if (dir == null) return const [];
  final out = <LocalMediaFile>[];
  try {
    await for (final e in dir.list(followLinks: false)) {
      if (e is! File) continue;
      final st = await e.stat();
      out.add(
        LocalMediaFile(
          '$prefix${p.basename(e.path)}',
          e.path,
          st.size,
          st.modified,
        ),
      );
    }
  } catch (_) {}
  return out;
}

/// Every video, audio and document file Prism keeps on this device.
/// Invalidate after importing or deleting a file.
final localMediaFilesProvider = FutureProvider<List<LocalMediaFile>>((
  ref,
) async {
  final parts = await Future.wait([
    _listFolder('social_videos', 'video:'),
    _listFolder('prism_audio', 'audio:'),
    _listFolder(mediaFilesFolder, 'file:'),
  ]);
  return [for (final l in parts) ...l];
});

/// Device path of a `video:`, `audio:` or `file:` reference.
Future<String?> localPathOf(String src) async {
  final (folder, prefix) = src.startsWith('video:')
      ? ('social_videos', 'video:')
      : src.startsWith('audio:')
      ? ('prism_audio', 'audio:')
      : src.startsWith('file:')
      ? (mediaFilesFolder, 'file:')
      : ('', '');
  if (folder.isEmpty) return null;
  final dir = await mediaFolder(folder);
  if (dir == null) return null;
  final path = p.join(dir.path, src.substring(prefix.length));
  return File(path).existsSync() ? path : null;
}

String mimeForName(String name) {
  final e = p.extension(name).toLowerCase();
  return switch (e) {
    '.png' => 'image/png',
    '.jpg' || '.jpeg' => 'image/jpeg',
    '.gif' => 'image/gif',
    '.webp' => 'image/webp',
    '.svg' => 'image/svg+xml',
    '.mp4' || '.m4v' => 'video/mp4',
    '.mov' => 'video/quicktime',
    '.webm' => 'video/webm',
    '.mkv' => 'video/x-matroska',
    '.3gp' => 'video/3gpp',
    '.mp3' => 'audio/mpeg',
    '.m4a' || '.aac' => 'audio/aac',
    '.ogg' || '.opus' => 'audio/ogg',
    '.wav' => 'audio/wav',
    '.flac' => 'audio/flac',
    '.pdf' => 'application/pdf',
    '.txt' => 'text/plain',
    '.md' => 'text/markdown',
    '.csv' => 'text/csv',
    '.json' => 'application/json',
    _ => 'application/octet-stream',
  };
}

// ── The library ──────────────────────────────────────────────────────────────

final _chatMediaProvider = StreamProvider<List<MediaAttachment>>(
  (ref) => ref.watch(mediaAttachmentRepositoryProvider).watchAllChatMedia(),
);

final _libraryImagesProvider = StreamProvider<List<MediaAttachment>>(
  (ref) => ref.watch(mediaAttachmentRepositoryProvider).watchLibraryImages(),
);

/// Library metadata records keyed by their file reference.
final mediaMetaBySrcProvider = Provider<Map<String, TrackerRecord>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(MediaHubKind.item)).value ?? const [];
  final out = <String, TrackerRecord>{};
  for (final r in rows) {
    final s = r.str('src');
    if (s != null) out[s] = r;
  }
  return out;
});

int _b64Size(String? data) => data == null ? 0 : (data.length * 3) ~/ 4;

/// Every file Prism holds, from every store, with its library metadata.
/// Newest first. Includes archived and recently deleted entries; screens
/// filter as needed.
final mediaEntriesProvider = Provider<List<MediaEntry>>((ref) {
  final meta = ref.watch(mediaMetaBySrcProvider);
  final out = <MediaEntry>[];
  final seen = <String>{};
  void add(MediaEntry e) {
    if (seen.add(e.src)) out.add(e);
  }

  final records = ref.watch(socialDataProvider.select((d) => d.mediaRecords));
  for (final r in records.values) {
    if (r.kind != SocialKind.media) continue;
    final mime = r.str('mime') ?? 'image/jpeg';
    add(
      MediaEntry(
        src: r.id,
        source: MediaSource.image,
        detected: detectMediaClass(
          source: MediaSource.image,
          mime: mime,
          name: r.title,
          hasAlpha: mime.contains('png'),
        ),
        addedAt: r.createdAt,
        name: r.title,
        mime: mime,
        sizeBytes: _b64Size(r.str('data')),
        width: r.integer('w') ?? 0,
        height: r.integer('h') ?? 0,
        ownerId: r.memberId,
        hash: r.str('hash'),
        meta: meta[r.id],
      ),
    );
  }

  for (final a in ref.watch(_libraryImagesProvider).value ?? const []) {
    if (a.isDeleted) continue;
    final src = 'att:${a.id}';
    add(
      MediaEntry(
        src: src,
        source: MediaSource.library,
        detected: detectMediaClass(
          source: MediaSource.library,
          mime: a.mimeType,
          name: a.tag,
        ),
        addedAt: meta[src]?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        name: a.tag,
        mime: a.mimeType,
        sizeBytes: a.sizeBytes,
        width: a.width,
        height: a.height,
        ownerId: a.memberId.isEmpty ? null : a.memberId,
        hash: a.plaintextHash.isEmpty ? null : a.plaintextHash,
        meta: meta[src],
        attachment: a,
      ),
    );
  }

  for (final a in ref.watch(_chatMediaProvider).value ?? const []) {
    if (a.isDeleted || a.tag.isNotEmpty) continue;
    final src = 'att:${a.id}';
    final isVoice = a.mediaType == 'voice' || a.mimeType.startsWith('audio/');
    add(
      MediaEntry(
        src: src,
        source: MediaSource.chat,
        detected: isVoice
            ? MediaClass.audio
            : a.mediaType == 'gif'
            ? MediaClass.gif
            : detectMediaClass(source: MediaSource.chat, mime: a.mimeType),
        addedAt: meta[src]?.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        mime: a.mimeType,
        sizeBytes: a.sizeBytes,
        width: a.width,
        height: a.height,
        durationMs: a.durationMs,
        hash: a.plaintextHash.isEmpty ? null : a.plaintextHash,
        meta: meta[src],
        attachment: a,
      ),
    );
  }

  for (final f in ref.watch(localMediaFilesProvider).value ?? const []) {
    final name = f.src.substring(f.src.indexOf(':') + 1);
    final source = f.src.startsWith('video:')
        ? MediaSource.video
        : f.src.startsWith('audio:')
        ? MediaSource.audio
        : MediaSource.file;
    final mime = mimeForName(name);
    add(
      MediaEntry(
        src: f.src,
        source: source,
        detected: detectMediaClass(source: source, mime: mime, name: name),
        addedAt: f.modified,
        name: meta[f.src]?.str('origName') ?? name,
        mime: mime,
        sizeBytes: f.size,
        meta: meta[f.src],
      ),
    );
  }

  final members = ref.watch(allMembersProvider).value ?? const <Member>[];
  for (final m in members) {
    final av = m.avatarImageData;
    if (av != null && av.isNotEmpty) {
      final src = 'avatar:${m.id}';
      add(
        MediaEntry(
          src: src,
          source: MediaSource.avatar,
          detected: MediaClass.avatar,
          addedAt: m.createdAt,
          name: m.name,
          mime: 'image/jpeg',
          sizeBytes: av.length,
          ownerId: m.id,
          meta: meta[src],
        ),
      );
    }
    final bn = m.pkBannerImageData;
    if (bn != null && bn.isNotEmpty) {
      final src = 'mbanner:${m.id}';
      add(
        MediaEntry(
          src: src,
          source: MediaSource.banner,
          detected: MediaClass.banner,
          addedAt: m.createdAt,
          name: m.name,
          mime: 'image/jpeg',
          sizeBytes: bn.length,
          ownerId: m.id,
          meta: meta[src],
        ),
      );
    }
  }

  out.sort((a, b) => b.addedAt.compareTo(a.addedAt));
  return out;
});

final mediaEntryProvider = Provider.family<MediaEntry?, String>((ref, src) {
  for (final e in ref.watch(mediaEntriesProvider)) {
    if (e.src == src) return e;
  }
  return null;
});

/// Live entries: not archived and not in Recently Deleted.
final liveMediaProvider = Provider<List<MediaEntry>>((ref) {
  return [
    for (final e in ref.watch(mediaEntriesProvider))
      if (!e.archived && !e.isDeleted) e,
  ];
});

// ── Albums ───────────────────────────────────────────────────────────────────

enum AlbumSort { manual, newest, oldest, name, size, rating }

@immutable
class MediaAlbum {
  const MediaAlbum(this.record);
  final TrackerRecord record;

  String get id => record.id;
  String get name => record.title.isEmpty ? 'Album' : record.title;
  String get description => record.body ?? '';
  String? get parentId => record.parentId;
  String? get cover => record.str('cover');
  String? get banner => record.str('banner');
  int? get color => record.integer('color');
  String? get icon => record.str('icon');
  List<String> get items => record.strings('items');
  List<String> get owners => record.strings('owners');
  List<String> get tags => record.tags;
  bool get isPrivate => record.isPrivate;
  bool get favorite => record.isPinned;
  bool get pinned => record.flag('pinned');
  bool get collapsed => record.flag('collapsed');

  /// Album or collection; collections show as horizontal shelves.
  bool get isCollection => record.str('type') == 'collection';
  String get layout => record.str('layout') ?? 'grid';
  AlbumSort get sort =>
      AlbumSort.values.asNameMap()[record.str('sort')] ?? AlbumSort.manual;
  DateTime get createdAt => record.createdAt;
  DateTime get modifiedAt => record.modifiedAt;
  int get sortOrder => record.sortOrder;
}

final mediaAlbumsProvider = Provider<List<MediaAlbum>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(MediaHubKind.album)).value ?? const [];
  final list = [for (final r in rows) MediaAlbum(r)]
    ..sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    });
  return list;
});

/// Album entries in the album's chosen order.
List<MediaEntry> albumEntries(MediaAlbum album, Map<String, MediaEntry> bySrc) {
  final list = [
    for (final s in album.items)
      if (bySrc[s] case final e? when !e.isDeleted) e,
  ];
  sortEntries(list, album.sort);
  return list;
}

void sortEntries(List<MediaEntry> list, AlbumSort sort) {
  switch (sort) {
    case AlbumSort.manual:
      break;
    case AlbumSort.newest:
      list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    case AlbumSort.oldest:
      list.sort((a, b) => a.addedAt.compareTo(b.addedAt));
    case AlbumSort.name:
      list.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
    case AlbumSort.size:
      list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    case AlbumSort.rating:
      list.sort((a, b) => b.rating.compareTo(a.rating));
  }
}

final mediaBySrcProvider = Provider<Map<String, MediaEntry>>((ref) {
  return {for (final e in ref.watch(mediaEntriesProvider)) e.src: e};
});

// ── Smart albums ─────────────────────────────────────────────────────────────

/// Fields a smart album rule can test.
enum SmartField {
  addedWithin('Added within (days)', 'Añadido en (días)'),
  owner('Belongs to alter', 'Pertenece a'),
  cls('Type is', 'Tipo es'),
  tag('Has tag', 'Tiene etiqueta'),
  unused('Not used anywhere', 'Sin usar'),
  largerThan('Larger than (MB)', 'Mayor que (MB)'),
  animated('Animated', 'Animado'),
  chat('Chat attachment', 'Adjunto de chat'),
  favorite('Favorite', 'Favorito'),
  ratingAtLeast('Rating at least', 'Valoración mínima'),
  editedWithin('Edited within (days)', 'Editado en (días)'),
  journal('Attached to journal entry', 'En entrada de diario'),
  nameContains('Name contains', 'Nombre contiene');

  const SmartField(this.en, this.es);
  final String en;
  final String es;
  String label(bool spanish) => spanish ? es : en;
}

@immutable
class SmartRule {
  const SmartRule(this.field, [this.value = '', this.negate = false]);
  final SmartField field;
  final String value;
  final bool negate;

  Map<String, Object?> toJson() => {
    'f': field.name,
    'v': value,
    if (negate) 'n': true,
  };

  static SmartRule? fromJson(Object? o) {
    if (o is! Map) return null;
    final f = SmartField.values.asNameMap()['${o['f']}'];
    if (f == null) return null;
    return SmartRule(f, '${o['v'] ?? ''}', o['n'] == true);
  }

  bool test(MediaEntry e, {required Set<String> used, required DateTime now}) {
    final r = _test(e, used, now);
    return negate ? !r : r;
  }

  bool _test(MediaEntry e, Set<String> used, DateTime now) {
    final n = num.tryParse(value);
    switch (field) {
      case SmartField.addedWithin:
        return now.difference(e.addedAt).inHours <= (n ?? 7) * 24;
      case SmartField.owner:
        return e.owners.contains(value);
      case SmartField.cls:
        return e.cls.name == value;
      case SmartField.tag:
        final v = value.toLowerCase();
        return e.tags.any((t) => t.toLowerCase() == v);
      case SmartField.unused:
        return !used.contains(e.src);
      case SmartField.largerThan:
        return e.sizeBytes > (n ?? 5) * 1024 * 1024;
      case SmartField.animated:
        return e.isAnimated;
      case SmartField.chat:
        return e.source == MediaSource.chat;
      case SmartField.favorite:
        return e.favorite;
      case SmartField.ratingAtLeast:
        return e.rating >= (n ?? 1);
      case SmartField.editedWithin:
        final ed = e.editedAt;
        return ed != null && now.difference(ed).inHours <= (n ?? 7) * 24;
      case SmartField.journal:
        return value.isEmpty ? e.journalId != null : e.journalId == value;
      case SmartField.nameContains:
        return e.displayName.toLowerCase().contains(value.toLowerCase());
    }
  }
}

@immutable
class SmartAlbum {
  const SmartAlbum(this.record);
  final TrackerRecord record;
  String get id => record.id;
  String get name => record.title.isEmpty ? 'Smart album' : record.title;
  bool get matchAll => record.str('match') != 'any';
  int? get color => record.integer('color');
  String? get icon => record.str('icon');
  List<SmartRule> get rules {
    final raw = record.fields['rules'];
    if (raw is! List) return const [];
    return [for (final r in raw) ?SmartRule.fromJson(r)];
  }

  bool matches(MediaEntry e, {required Set<String> used, DateTime? now}) =>
      evaluateRules(rules, e, matchAll: matchAll, used: used, now: now);
}

bool evaluateRules(
  List<SmartRule> rules,
  MediaEntry e, {
  required bool matchAll,
  required Set<String> used,
  DateTime? now,
}) {
  if (rules.isEmpty) return false;
  final t = now ?? DateTime.now();
  return matchAll
      ? rules.every((r) => r.test(e, used: used, now: t))
      : rules.any((r) => r.test(e, used: used, now: t));
}

final smartAlbumsProvider = Provider<List<SmartAlbum>>((ref) {
  final rows =
      ref.watch(trackerKindProvider(MediaHubKind.smart)).value ?? const [];
  return [for (final r in rows) SmartAlbum(r)];
});

/// Ready-made smart albums offered with one tap.
List<(String, String, List<SmartRule>, bool)> smartAlbumPresets() => [
  (
    'This week',
    'Esta semana',
    [const SmartRule(SmartField.addedWithin, '7')],
    true,
  ),
  (
    'Profile pictures',
    'Fotos de perfil',
    [SmartRule(SmartField.cls, MediaClass.avatar.name)],
    true,
  ),
  (
    'Profile banners',
    'Banners',
    [SmartRule(SmartField.cls, MediaClass.banner.name)],
    true,
  ),
  ('Unused', 'Sin usar', [const SmartRule(SmartField.unused)], true),
  (
    'Large files',
    'Archivos grandes',
    [const SmartRule(SmartField.largerThan, '5')],
    true,
  ),
  (
    'Screenshots',
    'Capturas',
    [SmartRule(SmartField.cls, MediaClass.screenshot.name)],
    true,
  ),
  ('Animated', 'Animados', [const SmartRule(SmartField.animated)], true),
  (
    'Chat attachments',
    'Adjuntos de chat',
    [const SmartRule(SmartField.chat)],
    true,
  ),
  (
    'Scrapbook decorations',
    'Decoraciones',
    [SmartRule(SmartField.cls, MediaClass.scrapbook.name)],
    true,
  ),
  (
    'Recently edited',
    'Editados',
    [const SmartRule(SmartField.editedWithin, '14')],
    true,
  ),
];

// ── Usage ("Used In") ────────────────────────────────────────────────────────

/// One place a file is used.
@immutable
class MediaUse {
  const MediaUse({
    required this.recordId,
    required this.kind,
    required this.title,
    this.memberId,
    this.parentId,
  });

  /// Tracker record id, `member:<id>`, `msg:<id>` (chat) or `lib:<tag>`.
  final String recordId;
  final String kind;
  final String title;
  final String? memberId;
  final String? parentId;
}

final _uuidRe = RegExp(
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}',
);
final _fileRefRe = RegExp(r'(?:video|audio|file):[A-Za-z0-9._-]+');

/// Pure index builder (runs in a background isolate): reference → uses.
/// Each row is (id, kind, title, data, memberId, parentId).
Map<String, List<List<String?>>> buildUsageIndex(List<List<String?>> rows) {
  final out = <String, List<List<String?>>>{};
  for (final r in rows) {
    final data = r[3];
    if (data == null || data.isEmpty) continue;
    final found = <String>{};
    for (final m in _uuidRe.allMatches(data)) {
      found.add(m.group(0)!);
    }
    for (final m in _fileRefRe.allMatches(data)) {
      found.add(m.group(0)!);
    }
    found.remove(r[0]);
    for (final f in found) {
      (out[f] ??= []).add([r[0], r[1], r[2], r[4], r[5]]);
    }
  }
  return out;
}

/// Where each file is used, across every record in Prism (except the media
/// records themselves), plus profile pictures and chat messages. Built off
/// the main isolate.
final mediaUsageProvider = FutureProvider<Map<String, List<MediaUse>>>((
  ref,
) async {
  final all = ref.watch(trackerRecordsProvider).value ?? const [];
  final rows = <List<String?>>[
    for (final r in all)
      if (r.kind != SocialKind.media && !MediaHubKind.all.contains(r.kind))
        [r.id, r.kind, r.title, r.data, r.memberId, r.parentId],
  ];
  final raw = rows.isEmpty
      ? const <String, List<List<String?>>>{}
      : await compute(buildUsageIndex, rows);
  final out = <String, List<MediaUse>>{};
  raw.forEach((k, v) {
    out[k] = [
      for (final u in v)
        MediaUse(
          recordId: u[0]!,
          kind: u[1]!,
          title: u[2] ?? '',
          memberId: u[3],
          parentId: u[4],
        ),
    ];
  });
  // Profile pictures and banners belong to their member.
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[]) {
    for (final src in ['avatar:${m.id}', 'mbanner:${m.id}']) {
      (out[src] ??= []).add(
        MediaUse(
          recordId: 'member:${m.id}',
          kind: src.startsWith('avatar') ? 'member.avatar' : 'member.banner',
          title: m.name,
          memberId: m.id,
        ),
      );
    }
  }
  // Chat attachments belong to their message.
  for (final a in ref.watch(_chatMediaProvider).value ?? const []) {
    if (a.messageId.isEmpty) continue;
    (out['att:${a.id}'] ??= []).add(
      MediaUse(recordId: 'msg:${a.messageId}', kind: 'chat.message', title: ''),
    );
  }
  // Library images are used wherever their ![](tag) appears.
  for (final a in ref.watch(_libraryImagesProvider).value ?? const []) {
    if (a.tag.isEmpty) continue;
    (out['att:${a.id}'] ??= []).add(
      MediaUse(recordId: 'lib:${a.tag}', kind: 'library.tag', title: a.tag),
    );
  }
  return out;
});

/// References that are used somewhere.
final usedMediaSrcsProvider = Provider<Set<String>>((ref) {
  final u = ref.watch(mediaUsageProvider).value ?? const {};
  return {
    for (final e in u.entries)
      // A library tag on its own doesn't count as a use.
      if (e.value.any((x) => x.kind != 'library.tag')) e.key,
  };
});

// ── Settings ─────────────────────────────────────────────────────────────────

enum GalleryMode {
  standard('Gallery', 'Galería'),
  compact('Compact', 'Compacta'),
  masonry('Masonry', 'Mosaico'),
  list('Detailed list', 'Lista'),
  timeline('Timeline', 'Cronología'),
  albums('Albums', 'Álbumes'),
  folders('Folders', 'Carpetas'),
  large('Large previews', 'Vista grande');

  const GalleryMode(this.en, this.es);
  final String en;
  final String es;
  String label(bool spanish) => spanish ? es : en;
}

/// Library preferences; stored as one synced record.
@immutable
class MediaHubSettings {
  const MediaHubSettings(this.f);
  final Map<String, dynamic> f;

  T _v<T>(String k, T d) => f[k] is T ? f[k] as T : d;
  GalleryMode get mode =>
      GalleryMode.values.asNameMap()[f['mode']] ?? GalleryMode.standard;
  double get thumb => (_v<num>('thumb', 110)).toDouble();
  double get spacing => (_v<num>('spacing', 6)).toDouble();
  double get radius => (_v<num>('radius', 12)).toDouble();
  bool get showNames => _v('names', false);
  bool get showBadges => _v('badges', true);
  AlbumSort get sort =>
      AlbumSort.values.asNameMap()[f['sort']] ?? AlbumSort.newest;
  int get retentionDays => _v<num>('retention', 30).toInt();
  bool get saveImports => _v('saveImports', true);
  bool get backupChat => _v('backupChat', true);
  bool get backupPrivate => _v('backupPrivate', false);
  bool get backupDocs => _v('backupDocs', true);
  bool get localOnly => _v('localOnly', false);
  int get storageLimitMb => _v<num>('limitMb', 0).toInt();
  String get downloadQuality => _v('dlQuality', 'original');
  List<String> get recent => [
    for (final x in _v<List>('recent', const [])) '$x',
  ];
}

final mediaHubSettingsProvider = Provider<MediaHubSettings>((ref) {
  final rows =
      ref.watch(trackerKindProvider(MediaHubKind.settings)).value ?? const [];
  return MediaHubSettings(rows.isEmpty ? const {} : rows.first.fields);
});

// ── Actions ──────────────────────────────────────────────────────────────────

const _uuid = Uuid();

/// Changes to library metadata, albums and settings. File contents are never
/// changed here; deleting a file for good needs [purge].
class MediaHubActions {
  MediaHubActions(this.ref);
  final Ref ref;

  TrackerNotifier get _t => ref.read(trackerNotifierProvider.notifier);

  TrackerRecord? _meta(String src) => ref.read(mediaMetaBySrcProvider)[src];

  /// Applies [change] to the metadata record of [src], creating it if needed.
  Future<void> edit(
    String src,
    TrackerRecord Function(TrackerRecord r) change,
  ) async {
    var r = _meta(src);
    if (r == null) {
      final created = await _t.create(
        kind: MediaHubKind.item,
        fields: {'src': src},
      );
      r = created;
    }
    await _t.save(change(r));
  }

  Future<void> setField(String src, String key, Object? value) =>
      edit(src, (r) => r.withFields({...r.fields, key: value}));

  Future<void> rename(String src, String name) =>
      edit(src, (r) => r.copyWith(title: name));
  Future<void> setFavorite(String src, bool v) =>
      edit(src, (r) => r.copyWith(isPinned: v));
  Future<void> setPrivate(String src, bool v) =>
      edit(src, (r) => r.copyWith(isPrivate: v));
  Future<void> setTags(String src, List<String> tags) =>
      edit(src, (r) => r.copyWith(tags: tags));
  Future<void> setDescription(String src, String text) =>
      edit(src, (r) => r.copyWith(body: text));
  Future<void> setClass(String src, MediaClass? c) =>
      setField(src, 'class', c?.name);
  Future<void> setRating(String src, int stars) =>
      setField(src, 'rating', stars.clamp(0, 5));
  Future<void> setColor(String src, int? index) =>
      setField(src, 'color', index);
  Future<void> setAlt(String src, String alt) => setField(src, 'alt', alt);
  Future<void> setOwners(String src, List<String> ids, {String? subsystem}) =>
      edit(
        src,
        (r) =>
            r.withFields({...r.fields, 'owners': ids, 'subsystem': subsystem}),
      );
  Future<void> setCustom(String src, Map<String, String> custom) =>
      setField(src, 'custom', custom);
  Future<void> archive(String src, bool v) => setField(src, 'archived', v);

  Future<void> markUsed(String src) async {
    await setField(src, 'usedAt', DateTime.now().toIso8601String());
    final s = ref.read(mediaHubSettingsProvider);
    final recent = [src, ...s.recent.where((x) => x != src)].take(40).toList();
    await saveSettings({'recent': recent});
  }

  Future<void> markViewed(String src) =>
      setField(src, 'viewedAt', DateTime.now().toIso8601String());

  /// Moves [src] to Recently Deleted. The file itself is kept.
  Future<void> softDelete(String src) =>
      setField(src, 'deletedAt', DateTime.now().toIso8601String());
  Future<void> restore(String src) => setField(src, 'deletedAt', null);

  /// Bulk helpers.
  Future<void> bulk(
    Iterable<String> srcs,
    Future<void> Function(String) f,
  ) async {
    for (final s in srcs) {
      await f(s);
    }
  }

  Future<void> bulkAddTags(Iterable<String> srcs, List<String> add) => bulk(
    srcs,
    (s) => edit(s, (r) => r.copyWith(tags: normalizeTags([...r.tags, ...add]))),
  );

  /// Renames each file to "[base] 1", "[base] 2"…
  Future<void> bulkRename(List<String> srcs, String base) async {
    for (var i = 0; i < srcs.length; i++) {
      await rename(srcs[i], '$base ${i + 1}');
    }
  }

  // Albums.

  Future<TrackerRecord> createAlbum({
    required String name,
    String? parentId,
    bool collection = false,
    int? color,
    String? icon,
    String description = '',
    List<String> items = const [],
  }) {
    final n = ref.read(mediaAlbumsProvider).length;
    return _t.create(
      kind: MediaHubKind.album,
      title: name,
      body: description,
      parentId: parentId,
      sortOrder: n,
      fields: {
        'items': items,
        if (collection) 'type': 'collection',
        'color': ?color,
        'icon': ?icon,
      },
    );
  }

  Future<void> saveAlbum(TrackerRecord r) => _t.save(r);

  Future<void> addToAlbum(String albumId, Iterable<String> srcs) async {
    final a = _album(albumId);
    if (a == null) return;
    final items = [...a.items];
    for (final s in srcs) {
      if (!items.contains(s)) items.add(s);
    }
    await _t.save(a.record.withFields({...a.record.fields, 'items': items}));
  }

  Future<void> removeFromAlbum(String albumId, Iterable<String> srcs) async {
    final a = _album(albumId);
    if (a == null) return;
    final drop = srcs.toSet();
    await _t.save(
      a.record.withFields({
        ...a.record.fields,
        'items': [
          for (final s in a.items)
            if (!drop.contains(s)) s,
        ],
      }),
    );
  }

  Future<void> moveToAlbum(
    String? fromAlbumId,
    String toAlbumId,
    Iterable<String> srcs,
  ) async {
    await addToAlbum(toAlbumId, srcs);
    if (fromAlbumId != null && fromAlbumId != toAlbumId) {
      await removeFromAlbum(fromAlbumId, srcs);
    }
  }

  Future<void> reorderAlbum(String albumId, List<String> order) async {
    final a = _album(albumId);
    if (a == null) return;
    await _t.save(
      a.record.withFields({
        ...a.record.fields,
        'items': order,
        'sort': AlbumSort.manual.name,
      }),
    );
  }

  Future<void> deleteAlbum(String albumId) async {
    // Nested albums move up to the deleted album's parent; files stay.
    final a = _album(albumId);
    if (a == null) return;
    for (final c in ref.read(mediaAlbumsProvider)) {
      if (c.parentId == albumId) {
        await _t.save(c.record.copyWith(parentId: a.parentId));
      }
    }
    await _t.delete(albumId, children: false);
  }

  MediaAlbum? _album(String id) {
    for (final a in ref.read(mediaAlbumsProvider)) {
      if (a.id == id) return a;
    }
    return null;
  }

  // Smart albums.

  Future<void> saveSmartAlbum({
    String? id,
    required String name,
    required List<SmartRule> rules,
    required bool matchAll,
    int? color,
  }) async {
    final fields = {
      'rules': [for (final r in rules) r.toJson()],
      'match': matchAll ? 'all' : 'any',
      'color': ?color,
    };
    if (id == null) {
      await _t.create(kind: MediaHubKind.smart, title: name, fields: fields);
      return;
    }
    for (final s in ref.read(smartAlbumsProvider)) {
      if (s.id == id) {
        await _t.save(
          s.record.copyWith(title: name).withFields({
            ...s.record.fields,
            ...fields,
          }),
        );
      }
    }
  }

  Future<void> deleteSmartAlbum(String id) => _t.delete(id, children: false);

  // Settings.

  Future<void> saveSettings(Map<String, Object?> changes) async {
    final rows =
        ref.read(trackerKindProvider(MediaHubKind.settings)).value ?? const [];
    if (rows.isEmpty) {
      await _t.create(kind: MediaHubKind.settings, fields: changes);
    } else {
      final r = rows.first;
      await _t.save(r.withFields({...r.fields, ...changes}));
    }
  }

  // Files on this device.

  /// Copies an imported file into Prism; returns its `file:` reference.
  /// Identical files are stored once (matched by SHA-256).
  Future<String?> importFile(String path, {String? originalName}) async {
    final dir = await mediaFolder(mediaFilesFolder);
    if (dir == null) return null;
    final src = File(path);
    if (!await src.exists()) return null;
    final bytes = await src.readAsBytes();
    final hash = await compute(sha256Hex, bytes);
    for (final r in ref.read(mediaMetaBySrcProvider).values) {
      final s = r.str('src');
      if (s != null && s.startsWith('file:') && r.str('hash') == hash) {
        if (await localPathOf(s) != null) return s;
      }
    }
    final name = originalName ?? p.basename(path);
    final ext = p.extension(name).toLowerCase();
    final stored = '${_uuid.v4()}$ext';
    await File(p.join(dir.path, stored)).writeAsBytes(bytes, flush: true);
    final ref0 = 'file:$stored';
    await edit(
      ref0,
      (r) => r.copyWith(title: p.basenameWithoutExtension(name)).withFields({
        ...r.fields,
        'hash': hash,
        'origName': name,
      }),
    );
    ref.invalidate(localMediaFilesProvider);
    return ref0;
  }

  /// Permanently removes a file. Callers must have confirmed with the user
  /// and dealt with any places it is used.
  Future<bool> purge(String src) async {
    final meta = _meta(src);
    try {
      if (src.startsWith('video:') ||
          src.startsWith('audio:') ||
          src.startsWith('file:')) {
        final path = await localPathOf(src);
        if (path != null) await File(path).delete();
        ref.invalidate(localMediaFilesProvider);
      } else if (src.startsWith('att:')) {
        await ref
            .read(mediaAttachmentRepositoryProvider)
            .delete(src.substring(4));
      } else if (src.startsWith('avatar:') || src.startsWith('mbanner:')) {
        return false; // Removed from the alter's profile instead.
      } else {
        await _t.delete(src, children: false);
      }
    } catch (e) {
      debugPrint('[media] purge failed for $src: $e');
      return false;
    }
    if (meta != null) await _t.delete(meta.id, children: false);
    return true;
  }

  /// Purges items whose Recently Deleted retention has passed.
  Future<int> purgeExpired({DateTime? now}) async {
    final days = ref.read(mediaHubSettingsProvider).retentionDays;
    if (days <= 0) return 0;
    final t = now ?? DateTime.now();
    var n = 0;
    for (final e in ref.read(mediaEntriesProvider)) {
      final d = e.deletedAt;
      if (d != null && t.difference(d).inDays >= days) {
        if (await purge(e.src)) n++;
      }
    }
    return n;
  }

  /// Replaces every use of [from] with [to] in records that refer to it.
  Future<int> replaceReferences(String from, String to) async {
    final all = ref.read(trackerRecordsProvider).value ?? const [];
    var n = 0;
    for (final r in all) {
      final d = r.data;
      if (d == null || !d.contains(from)) continue;
      if (r.kind == SocialKind.media || MediaHubKind.all.contains(r.kind)) {
        continue;
      }
      await _t.save(r.copyWith(data: d.replaceAll(from, to)));
      n++;
    }
    // Album memberships move to the replacement too.
    for (final a in ref.read(mediaAlbumsProvider)) {
      if (!a.items.contains(from)) continue;
      final items = [
        for (final s in a.items) s == from ? to : s,
      ].toSet().toList();
      await _t.save(a.record.withFields({...a.record.fields, 'items': items}));
    }
    return n;
  }

  /// Removes references to [src] from the given records (list fields lose
  /// the entry; text fields keep everything else).
  Future<int> removeReferences(String src, Set<String> recordIds) async {
    final all = ref.read(trackerRecordsProvider).value ?? const [];
    var n = 0;
    for (final r in all) {
      if (!recordIds.contains(r.id)) continue;
      final cleaned = _stripRef(r.fields, src);
      await _t.save(r.withFields(cleaned));
      n++;
    }
    return n;
  }
}

Map<String, dynamic> _stripRef(Map<String, dynamic> f, String src) {
  Object? clean(Object? v) {
    if (v is String) return v == src ? null : v.replaceAll(src, '');
    if (v is List) {
      return [
        for (final x in v)
          if (x != src) clean(x),
      ];
    }
    if (v is Map) {
      return {for (final e in v.entries) '${e.key}': clean(e.value)};
    }
    return v;
  }

  return {for (final e in f.entries) e.key: clean(e.value)};
}

String sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();

final mediaHubActionsProvider = Provider<MediaHubActions>(MediaHubActions.new);

// ── Duplicates & storage ─────────────────────────────────────────────────────

/// Groups of entries with the same content hash (two or more each).
List<List<MediaEntry>> findDuplicates(List<MediaEntry> entries) {
  final by = <String, List<MediaEntry>>{};
  for (final e in entries) {
    final h = e.hash ?? e.meta?.str('hash');
    if (h == null || h.isEmpty) continue;
    (by[h] ??= []).add(e);
  }
  return [
    for (final g in by.values)
      if (g.length > 1) g,
  ];
}

/// Measured bytes per group, from the stored files and records.
Map<MediaGroup, int> storageByGroup(List<MediaEntry> entries) {
  final out = {for (final g in MediaGroup.values) g: 0};
  for (final e in entries) {
    out[e.group] = out[e.group]! + e.sizeBytes;
  }
  return out;
}

/// Library metadata as JSON (albums, tags, owners, references) for export.
String exportLibraryMetadata(
  List<MediaEntry> entries,
  List<MediaAlbum> albums,
  List<SmartAlbum> smart,
) {
  return const JsonEncoder.withIndent('  ').convert({
    'format': 'prism-media-library',
    'version': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'items': [
      for (final e in entries)
        {
          'src': e.src,
          'name': e.displayName,
          'class': e.cls.name,
          'mime': e.mime,
          'size': e.sizeBytes,
          'width': e.width,
          'height': e.height,
          'added': e.addedAt.toIso8601String(),
          'tags': e.tags,
          'owners': e.owners,
          'rating': e.rating,
          'favorite': e.favorite,
          'alt': e.alt,
          'description': e.description,
          if (e.hash != null) 'hash': e.hash,
        },
    ],
    'albums': [
      for (final a in albums)
        {
          'id': a.id,
          'name': a.name,
          'parent': a.parentId,
          'collection': a.isCollection,
          'description': a.description,
          'items': a.items,
          'tags': a.tags,
          'owners': a.owners,
        },
    ],
    'smartAlbums': [
      for (final s in smart)
        {
          'name': s.name,
          'match': s.matchAll ? 'all' : 'any',
          'rules': [for (final r in s.rules) r.toJson()],
        },
    ],
  });
}

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) {
    return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}
