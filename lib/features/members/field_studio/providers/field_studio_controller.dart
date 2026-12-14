import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:prism_plurality/core/constants/custom_field_namespaces.dart';
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/domain/models/custom_field_value.dart';
import 'package:prism_plurality/domain/models/media_attachment.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';
import 'package:prism_plurality/features/members/providers/bio_image_providers.dart';
import 'package:prism_plurality/features/members/providers/custom_fields_providers.dart';
import 'package:prism_plurality/features/members/services/bio_image_processor.dart';

/// Single = one alter's fields in detail. Multiple = the same fields across
/// every selected alter at once.
enum StudioMode { single, multiple }

/// An image waiting in the Studio's import tray.
///
/// Device imports hold their bytes until save; nothing is uploaded or added to
/// the library unless the image is actually assigned somewhere. Library
/// imports are references to images that already exist, so assigning them
/// creates no new file at all.
@immutable
class TrayImage {
  const TrayImage({
    required this.id,
    required this.tag,
    required this.label,
    this.alt = '',
    this.bytes,
    this.originalBytes,
    this.library,
  });

  final String id;

  /// The library tag the `![](tag)` references will use.
  final String tag;
  final String label;
  final String alt;

  /// Device bytes (possibly cropped). Null for untouched library images.
  final Uint8List? bytes;

  /// Pre-crop bytes, kept so a crop can be undone ("restore original").
  final Uint8List? originalBytes;

  /// The existing library image this tray entry points at.
  final MediaAttachment? library;

  /// True when assigning this image reuses an existing library file.
  bool get reusesLibrary => library != null && bytes == null;
  bool get isCropped => originalBytes != null;

  TrayImage copyWith({
    String? tag,
    String? alt,
    Uint8List? bytes,
    Uint8List? originalBytes,
    bool clearOriginal = false,
    bool detachLibrary = false,
  }) => TrayImage(
    id: id,
    tag: tag ?? this.tag,
    label: label,
    alt: alt ?? this.alt,
    bytes: bytes ?? this.bytes,
    originalBytes: clearOriginal ? null : (originalBytes ?? this.originalBytes),
    library: detachLibrary ? null : library,
  );
}

@immutable
class FieldStudioState {
  const FieldStudioState({
    this.mode = StudioMode.single,
    this.selectedMemberIds = const [],
    this.focusedMemberId,
    this.tray = const [],
    this.selectedTrayIds = const {},
    this.edits = StudioEdits.empty,
    this.originals = const {},
    this.originalsLoaded = false,
    this.canUndo = false,
    this.canRedo = false,
    this.saving = false,
    this.recentMemberIds = const [],
    this.pinnedFieldIds = const {},
    this.recentFieldIds = const [],
  });

  final StudioMode mode;

  /// Alters chosen in the directory (ordered by selection).
  final List<String> selectedMemberIds;

  /// The alter whose fields the Single editor shows.
  final String? focusedMemberId;
  final List<TrayImage> tray;
  final Set<String> selectedTrayIds;
  final StudioEdits edits;

  /// Stored values at session start, keyed by slot.
  final Map<FieldSlot, String> originals;
  final bool originalsLoaded;
  final bool canUndo;
  final bool canRedo;
  final bool saving;
  final List<String> recentMemberIds;
  final Set<String> pinnedFieldIds;
  final List<String> recentFieldIds;

  /// Members an assignment targets: the focused alter in Single mode, every
  /// selected alter in Multiple mode.
  List<String> get targetMemberIds =>
      mode == StudioMode.single ? [?focusedMemberId] : selectedMemberIds;

  List<TrayImage> get selectedTray =>
      tray.where((t) => selectedTrayIds.contains(t.id)).toList();

  String originalValue(FieldSlot slot) => originals[slot] ?? '';

  /// The value as it will be after saving.
  String valueFor(FieldSlot slot) =>
      edits.values[slot] ?? originals[slot] ?? '';

  bool isDirty(FieldSlot slot) {
    final pending = edits.values[slot];
    return pending != null && pending != originalValue(slot);
  }

  /// How many pending references point at [image] (assigned indicator).
  int assignmentCount(TrayImage image) {
    var n = 0;
    for (final entry in edits.values.entries) {
      final before = imageTagsIn(originalValue(entry.key));
      final after = imageTagsIn(entry.value);
      n +=
          after.where((t) => t == image.tag).length -
          before.where((t) => t == image.tag).length;
    }
    return n < 0 ? 0 : n;
  }

  List<TrayImage> get unassignedTray =>
      tray.where((t) => assignmentCount(t) == 0).toList();

  FieldStudioState copyWith({
    StudioMode? mode,
    List<String>? selectedMemberIds,
    String? focusedMemberId,
    bool clearFocus = false,
    List<TrayImage>? tray,
    Set<String>? selectedTrayIds,
    StudioEdits? edits,
    Map<FieldSlot, String>? originals,
    bool? originalsLoaded,
    bool? canUndo,
    bool? canRedo,
    bool? saving,
    List<String>? recentMemberIds,
    Set<String>? pinnedFieldIds,
    List<String>? recentFieldIds,
  }) => FieldStudioState(
    mode: mode ?? this.mode,
    selectedMemberIds: selectedMemberIds ?? this.selectedMemberIds,
    focusedMemberId: clearFocus
        ? null
        : (focusedMemberId ?? this.focusedMemberId),
    tray: tray ?? this.tray,
    selectedTrayIds: selectedTrayIds ?? this.selectedTrayIds,
    edits: edits ?? this.edits,
    originals: originals ?? this.originals,
    originalsLoaded: originalsLoaded ?? this.originalsLoaded,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    saving: saving ?? this.saving,
    recentMemberIds: recentMemberIds ?? this.recentMemberIds,
    pinnedFieldIds: pinnedFieldIds ?? this.pinnedFieldIds,
    recentFieldIds: recentFieldIds ?? this.recentFieldIds,
  );
}

/// Outcome of [FieldStudioController.save].
class StudioSaveResult {
  const StudioSaveResult({
    this.writtenValues = 0,
    this.createdFields = 0,
    this.failedImageTags = const [],
    this.errors = const [],
  });

  final int writtenValues;
  final int createdFields;

  /// Images that could not be added to the library. Their references were
  /// left out of the saved values and the images stay in the tray.
  final List<String> failedImageTags;
  final List<Object> errors;

  bool get ok => errors.isEmpty && failedImageTags.isEmpty;
}

/// Where an assignment puts images relative to what the field already holds.
enum AssignMode { append, replace }

/// Session controller for Custom Field Studio. One instance per open Studio
/// (auto-disposed on close, which also discards any unsaved staged images).
class FieldStudioController extends Notifier<FieldStudioState> {
  static const _uuid = Uuid();
  static const _prefsMode = 'fieldStudio.lastMode';
  static const _prefsRecent = 'fieldStudio.recentMembers';
  static const _prefsPinned = 'fieldStudio.pinnedFields';
  static const _prefsRecentFields = 'fieldStudio.recentFields';

  final StudioHistory _history = StudioHistory();
  late final String _sessionId = 'field-studio-${_uuid.v4()}';
  bool _launchedWithMembers = false;

  BioImageProcessor get _processor =>
      ref.read(bioImageProcessorProvider(_sessionId));

  @override
  FieldStudioState build() {
    // Keep this session's image processor alive for the Studio's lifetime so
    // staging is isolated from any other open editor.
    ref.watch(bioImageProcessorProvider(_sessionId));
    unawaited(_loadOriginals());
    unawaited(_loadPrefs());
    return const FieldStudioState();
  }

  // ── Loading ──────────────────────────────────────────────────────────────

  /// Re-reads saved field values (e.g. after another screen changed them).
  Future<void> reloadOriginals() => _loadOriginals();

  Future<void> _loadOriginals() async {
    final repo = ref.read(customFieldsRepositoryProvider);
    final values = await repo.getAllValues();
    if (!ref.mounted) return;
    state = state.copyWith(
      originals: {
        for (final v in values) FieldSlot(v.memberId, v.customFieldId): v.value,
      },
      originalsLoaded: true,
    );
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    final modeName = prefs.getString(_prefsMode);
    state = state.copyWith(
      // An explicit launch (e.g. from bulk selection) may already have set
      // the mode; only restore the remembered one when nothing chose yet.
      mode: _launchedWithMembers
          ? state.mode
          : StudioMode.values.firstWhere(
              (m) => m.name == modeName,
              orElse: () => state.mode,
            ),
      recentMemberIds: prefs.getStringList(_prefsRecent) ?? const [],
      pinnedFieldIds: (prefs.getStringList(_prefsPinned) ?? const []).toSet(),
      recentFieldIds: prefs.getStringList(_prefsRecentFields) ?? const [],
    );
  }

  /// Applies the launch context (alter preselected from a profile, or several
  /// alters from bulk selection).
  void initialize({List<String> memberIds = const []}) {
    if (memberIds.isEmpty) return;
    _launchedWithMembers = true;
    state = state.copyWith(
      selectedMemberIds: memberIds,
      focusedMemberId: memberIds.first,
      mode: memberIds.length > 1 ? StudioMode.multiple : StudioMode.single,
    );
    _touchRecentMember(memberIds.first);
  }

  // ── Mode & alter selection ───────────────────────────────────────────────

  void setMode(StudioMode mode) {
    var selected = state.selectedMemberIds;
    final focus = state.focusedMemberId;
    if (mode == StudioMode.multiple && selected.isEmpty && focus != null) {
      selected = [focus];
    }
    state = state.copyWith(mode: mode, selectedMemberIds: selected);
    unawaited(
      SharedPreferences.getInstance().then(
        (p) => p.setString(_prefsMode, mode.name),
      ),
    );
  }

  /// Single mode: show this alter. Multiple mode: toggle it.
  void tapMember(String memberId) {
    if (state.mode == StudioMode.single) {
      focusMember(memberId);
    } else {
      toggleMember(memberId);
    }
  }

  void focusMember(String memberId) {
    final selected = state.selectedMemberIds.contains(memberId)
        ? state.selectedMemberIds
        : [memberId, ...state.selectedMemberIds];
    state = state.copyWith(
      focusedMemberId: memberId,
      selectedMemberIds: state.mode == StudioMode.single
          ? [memberId]
          : selected,
    );
    _touchRecentMember(memberId);
  }

  void toggleMember(String memberId) {
    final selected = [...state.selectedMemberIds];
    if (!selected.remove(memberId)) selected.add(memberId);
    state = state.copyWith(
      selectedMemberIds: selected,
      focusedMemberId: selected.contains(state.focusedMemberId)
          ? state.focusedMemberId
          : (selected.isEmpty ? null : selected.first),
      clearFocus: selected.isEmpty,
    );
  }

  /// Adds (or with [replace], sets) a batch: a group, a subsystem, all alters.
  void selectMembers(Iterable<String> memberIds, {bool replace = false}) {
    final next = replace ? <String>[] : [...state.selectedMemberIds];
    for (final id in memberIds) {
      if (!next.contains(id)) next.add(id);
    }
    state = state.copyWith(
      selectedMemberIds: next,
      focusedMemberId: next.contains(state.focusedMemberId)
          ? state.focusedMemberId
          : (next.isEmpty ? null : next.first),
      clearFocus: next.isEmpty,
    );
  }

  void deselectMembers(Iterable<String> memberIds) {
    final drop = memberIds.toSet();
    final next = state.selectedMemberIds
        .where((id) => !drop.contains(id))
        .toList();
    state = state.copyWith(
      selectedMemberIds: next,
      focusedMemberId: next.contains(state.focusedMemberId)
          ? state.focusedMemberId
          : (next.isEmpty ? null : next.first),
      clearFocus: next.isEmpty,
    );
  }

  void clearMemberSelection() =>
      state = state.copyWith(selectedMemberIds: const [], clearFocus: true);

  void _touchRecentMember(String memberId) {
    final next = [
      memberId,
      ...state.recentMemberIds.where((id) => id != memberId),
    ].take(8).toList();
    state = state.copyWith(recentMemberIds: next);
    unawaited(
      SharedPreferences.getInstance().then(
        (p) => p.setStringList(_prefsRecent, next),
      ),
    );
  }

  void _touchRecentField(String fieldId) {
    final next = [
      fieldId,
      ...state.recentFieldIds.where((id) => id != fieldId),
    ].take(8).toList();
    state = state.copyWith(recentFieldIds: next);
    unawaited(
      SharedPreferences.getInstance().then(
        (p) => p.setStringList(_prefsRecentFields, next),
      ),
    );
  }

  void togglePinnedField(String fieldId) {
    final next = {...state.pinnedFieldIds};
    if (!next.remove(fieldId)) next.add(fieldId);
    state = state.copyWith(pinnedFieldIds: next);
    unawaited(
      SharedPreferences.getInstance().then(
        (p) => p.setStringList(_prefsPinned, next.toList()),
      ),
    );
  }

  // ── Tray ─────────────────────────────────────────────────────────────────

  /// Adds device images (gallery, files, camera, clipboard) to the tray.
  /// Newly imported images are selected so they can be assigned right away;
  /// earlier selections are kept.
  void importBytes(List<({Uint8List bytes, String name})> images) {
    if (images.isEmpty) return;
    final taken = _takenTags();
    final added = <TrayImage>[];
    for (final img in images) {
      if (img.bytes.isEmpty) continue;
      final tag = _uniqueTag(_baseName(img.name), taken);
      taken.add(tag);
      added.add(
        TrayImage(
          id: _uuid.v4(),
          tag: tag,
          label: img.name.isEmpty ? tag : img.name,
          bytes: img.bytes,
        ),
      );
    }
    state = state.copyWith(
      tray: [...state.tray, ...added],
      selectedTrayIds: {...state.selectedTrayIds, ...added.map((t) => t.id)},
    );
  }

  /// Adds existing library images (from the Media Manager / existing fields).
  /// Images already in the tray are not duplicated.
  void importLibrary(List<MediaAttachment> images) {
    final have = {for (final t in state.tray) t.tag};
    final added = [
      for (final a in images)
        if (!have.contains(a.tag))
          TrayImage(id: _uuid.v4(), tag: a.tag, label: a.tag, library: a),
    ];
    state = state.copyWith(
      tray: [...state.tray, ...added],
      selectedTrayIds: {...state.selectedTrayIds, ...added.map((t) => t.id)},
    );
  }

  void toggleTrayImage(String id) {
    final next = {...state.selectedTrayIds};
    if (!next.remove(id)) next.add(id);
    state = state.copyWith(selectedTrayIds: next);
  }

  void selectAllTray() => state = state.copyWith(
    selectedTrayIds: {for (final t in state.tray) t.id},
  );

  void selectUnassignedTray() => state = state.copyWith(
    selectedTrayIds: {for (final t in state.unassignedTray) t.id},
  );

  void clearTraySelection() => state = state.copyWith(selectedTrayIds: {});

  /// Removes images from the tray. Unsaved device images that were already
  /// assigned have their pending references removed too (they would otherwise
  /// point at an image that never gets saved). Library images keep their
  /// assignments because the file already exists.
  void removeFromTray(Iterable<String> ids) {
    final drop = ids.toSet();
    final removedUnsaved = state.tray
        .where((t) => drop.contains(t.id) && !t.reusesLibrary)
        .map((t) => t.tag)
        .toList();
    if (removedUnsaved.isNotEmpty) {
      _commit(
        state.edits.mapValues((v) {
          var out = v;
          for (final tag in removedUnsaved) {
            out = removeImageTag(out, tag);
          }
          return out;
        }),
      );
    }
    state = state.copyWith(
      tray: state.tray.where((t) => !drop.contains(t.id)).toList(),
      selectedTrayIds: state.selectedTrayIds.difference(drop),
    );
  }

  /// Sets the default alt text / caption used for new references.
  void setTrayAlt(String id, String alt) =>
      _updateTray(id, (t) => t.copyWith(alt: alt.trim()));

  /// Renames an unsaved image's tag; pending references follow the rename.
  /// Returns an error message, or null on success.
  String? renameTray(String id, String newTag) {
    final image = state.tray.firstWhere((t) => t.id == id);
    if (image.reusesLibrary) {
      return 'Library images are renamed from the Media Manager.';
    }
    final tag = BioImageProcessor.normalizeTag(newTag);
    if (tag.isEmpty) return 'Tag cannot be empty.';
    if (tag == image.tag) return null;
    if (_takenTags().contains(tag)) return 'Tag "$tag" is already in use.';
    _commit(state.edits.mapValues((v) => renameImageTag(v, image.tag, tag)));
    _updateTray(id, (t) => t.copyWith(tag: tag));
    return null;
  }

  /// Stores a crop. The pre-crop bytes are kept for [restoreOriginal]. A crop
  /// of a library image becomes a new image (new tag) — the original library
  /// file and every profile already using it are left untouched.
  void applyCrop(String id, Uint8List cropped, {Uint8List? sourceBytes}) {
    final image = state.tray.firstWhere((t) => t.id == id);
    if (image.reusesLibrary) {
      final taken = _takenTags();
      final tag = _uniqueTag('${image.tag}-crop', taken);
      // References already pointing at the library image stay on it; new
      // assignments of this tray entry use the cropped copy.
      _updateTray(
        id,
        (t) => TrayImage(
          id: t.id,
          tag: tag,
          label: '${t.label} (cropped)',
          alt: t.alt,
          bytes: cropped,
          originalBytes: sourceBytes,
        ),
      );
      return;
    }
    _updateTray(
      id,
      (t) =>
          t.copyWith(bytes: cropped, originalBytes: t.originalBytes ?? t.bytes),
    );
  }

  void restoreOriginal(String id) => _updateTray(id, (t) {
    final original = t.originalBytes;
    if (original == null) return t;
    return TrayImage(
      id: t.id,
      tag: t.tag,
      label: t.label,
      alt: t.alt,
      bytes: original,
      library: t.library,
    );
  });

  void reorderTray(int from, int to) {
    final tray = [...state.tray];
    if (from < 0 || from >= tray.length) return;
    final item = tray.removeAt(from);
    tray.insert(to.clamp(0, tray.length), item);
    state = state.copyWith(tray: tray);
  }

  void _updateTray(String id, TrayImage Function(TrayImage) update) {
    state = state.copyWith(
      tray: [for (final t in state.tray) t.id == id ? update(t) : t],
    );
  }

  Set<String> _takenTags() {
    final library = ref.read(imageLibraryProvider).value ?? const [];
    return {for (final a in library) a.tag, for (final t in state.tray) t.tag};
  }

  static String _baseName(String name) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final normalized = BioImageProcessor.normalizeTag(base).toLowerCase();
    if (normalized.isEmpty) return 'img';
    return normalized.length > 24 ? normalized.substring(0, 24) : normalized;
  }

  String _uniqueTag(String base, Set<String> taken) {
    while (true) {
      final tag = '$base-${_uuid.v4().substring(0, 6)}';
      if (!taken.contains(tag)) return tag;
    }
  }

  // ── Assignment & field edits ─────────────────────────────────────────────

  /// Adds [images] to [fieldId] on each of [memberIds].
  ///
  /// [AssignMode.append] (the default) keeps everything already in the field
  /// and skips images the field already shows. [AssignMode.replace] removes
  /// the field's existing images (its text is always kept); callers must
  /// confirm with the user before passing it.
  void assign({
    required List<TrayImage> images,
    required String fieldId,
    required List<String> memberIds,
    AssignMode mode = AssignMode.append,
  }) {
    if (images.isEmpty || memberIds.isEmpty) return;
    final updates = <FieldSlot, String?>{};
    for (final memberId in memberIds) {
      final slot = FieldSlot(memberId, fieldId);
      final current = state.valueFor(slot);
      final next = switch (mode) {
        AssignMode.replace => replaceImageTokens(current, [
          for (final i in images) buildImageToken(tag: i.tag, alt: i.alt),
        ]),
        AssignMode.append => () {
          final present = imageTagsIn(current).toSet();
          return appendImageTokens(current, [
            for (final i in images)
              if (!present.contains(i.tag))
                buildImageToken(tag: i.tag, alt: i.alt),
          ]);
        }(),
      };
      updates[slot] = _normalized(slot, next);
    }
    _commit(state.edits.withValues(updates));
    _touchRecentField(fieldId);
  }

  /// Moves images out of one field into another on the same alters.
  void moveImages({
    required List<String> tags,
    required String fromFieldId,
    required String toFieldId,
    required List<String> memberIds,
  }) {
    final updates = <FieldSlot, String?>{};
    for (final memberId in memberIds) {
      final from = FieldSlot(memberId, fromFieldId);
      final to = FieldSlot(memberId, toFieldId);
      final source = state.valueFor(from);
      final moving = parseImageRefs(
        source,
      ).where((r) => tags.contains(r.tag)).toList();
      if (moving.isEmpty) continue;
      var stripped = source;
      for (final tag in tags) {
        stripped = removeImageTag(stripped, tag);
      }
      final present = imageTagsIn(state.valueFor(to)).toSet();
      updates[from] = _normalized(from, stripped);
      updates[to] = _normalized(
        to,
        appendImageTokens(state.valueFor(to), [
          for (final r in moving)
            if (!present.contains(r.tag)) r.token,
        ]),
      );
    }
    if (updates.isNotEmpty) _commit(state.edits.withValues(updates));
  }

  void removeImageAt(FieldSlot slot, int index) =>
      _setValue(slot, removeImageRefAt(state.valueFor(slot), index));

  void reorderImage(FieldSlot slot, int from, int to) =>
      _setValue(slot, reorderImageRefs(state.valueFor(slot), from, to));

  void setImageCaption(FieldSlot slot, int index, String alt) =>
      _setValue(slot, setImageAltAt(state.valueFor(slot), index, alt));

  /// Replaces the whole value of [slot] (the text editor in a field card).
  void setText(FieldSlot slot, String value) => _setValue(slot, value);

  /// Writes the same text on every selected alter (Multiple mode bulk edit).
  /// Each alter keeps its own images; only the text part is replaced.
  void setTextAcross(String fieldId, List<String> memberIds, String text) {
    final updates = <FieldSlot, String?>{};
    for (final memberId in memberIds) {
      final slot = FieldSlot(memberId, fieldId);
      final images = parseImageRefs(state.valueFor(slot));
      updates[slot] = _normalized(
        slot,
        appendImageTokens(text.trim(), [for (final r in images) r.token]),
      );
    }
    _commit(state.edits.withValues(updates));
    _touchRecentField(fieldId);
  }

  /// Copies a field's content from one alter to others (append by default).
  void copyFieldContent({
    required FieldSlot from,
    required List<String> toMemberIds,
    AssignMode mode = AssignMode.append,
  }) {
    final source = state.valueFor(from);
    if (source.trim().isEmpty) return;
    final updates = <FieldSlot, String?>{};
    for (final memberId in toMemberIds) {
      if (memberId == from.memberId) continue;
      final slot = FieldSlot(memberId, from.fieldId);
      final current = state.valueFor(slot);
      final next = mode == AssignMode.replace || current.trim().isEmpty
          ? source
          : '${current.trimRight()}\n\n$source';
      updates[slot] = _normalized(slot, next);
    }
    _commit(state.edits.withValues(updates));
  }

  /// Duplicates a field's content into another field on the same alters.
  void copyContentToField({
    required String fromFieldId,
    required String toFieldId,
    required List<String> memberIds,
  }) {
    final updates = <FieldSlot, String?>{};
    for (final memberId in memberIds) {
      final source = state.valueFor(FieldSlot(memberId, fromFieldId));
      if (source.trim().isEmpty) continue;
      final slot = FieldSlot(memberId, toFieldId);
      final current = state.valueFor(slot);
      updates[slot] = _normalized(
        slot,
        current.trim().isEmpty ? source : '${current.trimRight()}\n\n$source',
      );
    }
    if (updates.isNotEmpty) _commit(state.edits.withValues(updates));
  }

  void revertSlot(FieldSlot slot) => _commit(state.edits.withValue(slot, null));

  void _setValue(FieldSlot slot, String value) {
    _commit(state.edits.withValue(slot, _normalized(slot, value)));
    _touchRecentField(slot.fieldId);
  }

  /// A pending value equal to what is stored is dropped (null) so no-ops are
  /// neither counted in the review nor written.
  String? _normalized(FieldSlot slot, String value) =>
      value == state.originalValue(slot) ? null : value;

  // ── Field formatting & creation ──────────────────────────────────────────

  void setGallery(String fieldId, FieldGalleryConfig gallery) =>
      _commit(state.edits.withGallery(fieldId, gallery));

  /// Copies [gallery] (layout only — never images) onto [fieldIds].
  void applyGalleryTo(Iterable<String> fieldIds, FieldGalleryConfig gallery) {
    var edits = state.edits;
    for (final id in fieldIds) {
      edits = edits.withGallery(id, gallery);
    }
    _commit(edits);
  }

  void revertFormatting(String fieldId) => _commit(
    state.edits.withGallery(fieldId, null).withHideTitle(fieldId, null),
  );

  void setHideTitle(String fieldId, bool hide) =>
      _commit(state.edits.withHideTitle(fieldId, hide));

  /// Queues a new long-text field (created as a normal Prism custom field on
  /// save). Returns its id so the UI can jump to it.
  String createField({
    required String name,
    String? emoji,
    FieldGalleryConfig gallery = FieldGalleryConfig.defaults,
  }) {
    final id = _uuid.v4();
    _commit(
      state.edits.withNewField(
        PendingField(id: id, name: name.trim(), emoji: emoji, gallery: gallery),
      ),
    );
    return id;
  }

  void discardNewField(String fieldId) =>
      _commit(state.edits.withoutNewField(fieldId));

  // ── History ──────────────────────────────────────────────────────────────

  void _commit(StudioEdits next) {
    _history.push(next);
    _syncHistory();
  }

  void undo() {
    if (_history.undo()) _syncHistory();
  }

  void redo() {
    if (_history.redo()) _syncHistory();
  }

  void discardAll() {
    _history.reset();
    _syncHistory();
  }

  void _syncHistory() {
    state = state.copyWith(
      edits: _history.current,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
    );
  }

  StudioChangeSummary summary(List<CustomField> fields) {
    final byId = {for (final f in fields) f.id: f};
    return summarizeEdits(
      state.edits,
      state.originalValue,
      currentGallery: (id) {
        final f = byId[id];
        return f == null ? FieldGalleryConfig.defaults : galleryConfigOf(f);
      },
      currentHideTitle: (id) => _hideTitleOf(byId[id]),
    );
  }

  static bool _hideTitleOf(CustomField? field) => switch (field?.typeConfig) {
    final LongTextConfig c => c.hideTitleOnProfile,
    final TextConfig c => c.hideTitleOnProfile,
    _ => false,
  };

  // ── Save ─────────────────────────────────────────────────────────────────

  /// Writes every pending change through the normal custom-field repository:
  ///
  /// 1. Creates queued fields as regular long-text custom fields.
  /// 2. Adds newly imported images that are actually used to the shared
  ///    library — each image once, however many alters reference it.
  /// 3. Writes the changed values in one batched transaction.
  /// 4. Writes gallery / title-visibility settings.
  ///
  /// Member records, sharing and privacy settings are never touched.
  Future<StudioSaveResult> save() async {
    if (state.saving) return const StudioSaveResult();
    state = state.copyWith(saving: true);
    final errors = <Object>[];
    var created = 0;
    var written = 0;
    var failedTags = <String>[];
    try {
      final edits = state.edits;
      final fieldNotifier = ref.read(customFieldNotifierProvider.notifier);
      final repo = ref.read(customFieldsRepositoryProvider);

      // 1. New fields.
      final failedFieldIds = <String>{};
      for (final f in edits.newFields) {
        final config = longTextConfigWithGallery(
          CustomField(
            id: f.id,
            name: f.name,
            fieldType: CustomFieldType.longText,
            fieldTypeId: 'long_text',
            createdAt: DateTime.now(),
            typeConfig: f.emoji == null
                ? null
                : LongTextConfig(
                    headerIcon: CustomFieldHeaderIcon.emoji(f.emoji!),
                  ),
          ),
          f.gallery,
        );
        final err = await fieldNotifier.createField(
          id: f.id,
          name: f.name,
          fieldType: CustomFieldType.longText,
          fieldTypeId: 'long_text',
          typeConfig: config,
        );
        if (err != null) {
          errors.add(err);
          failedFieldIds.add(f.id);
        } else {
          created++;
        }
      }

      // 2. Images: stage + upload only tray images referenced by a value
      // that will actually be written.
      final changes = <FieldSlot, String>{
        for (final e in edits.values.entries)
          if (e.value != state.originalValue(e.key) &&
              !failedFieldIds.contains(e.key.fieldId))
            e.key: e.value,
      };
      final usedTags = {for (final v in changes.values) ...imageTagsIn(v)};
      final processor = _processor;
      final stagingFailed = <String>[];
      for (final image in state.tray) {
        if (image.reusesLibrary || !usedTags.contains(image.tag)) continue;
        try {
          await processor.stageDeviceImage(
            image.bytes!,
            image.tag,
            altText: image.alt.isEmpty ? null : image.alt,
          );
        } catch (e) {
          debugPrint('[FieldStudio] could not prepare ${image.tag}: $e');
          stagingFailed.add(image.tag);
        }
      }
      final commitFailed = await processor.commitStaged();
      failedTags = [...stagingFailed, ...commitFailed];

      // Never save a reference to an image that did not make it into the
      // library; those images stay in the tray for another try.
      if (failedTags.isNotEmpty) {
        for (final slot in changes.keys.toList()) {
          var v = changes[slot]!;
          for (final tag in failedTags) {
            v = removeImageTag(v, tag);
          }
          if (v == state.originalValue(slot)) {
            changes.remove(slot);
          } else {
            changes[slot] = v;
          }
        }
      }

      // 3. Values — one transaction, same write path as the member editor.
      final valueErrors = await repo.commitValueBatch(() async {
        final failures = <Object>[];
        for (final entry in changes.entries) {
          try {
            if (entry.value.trim().isEmpty) {
              await repo.deleteValueFor(entry.key.fieldId, entry.key.memberId);
            } else {
              await repo.upsertValue(
                CustomFieldValue(
                  id: deriveCustomFieldValueId(
                    customFieldId: entry.key.fieldId,
                    memberId: entry.key.memberId,
                  ),
                  customFieldId: entry.key.fieldId,
                  memberId: entry.key.memberId,
                  value: entry.value,
                ),
              );
            }
            written++;
          } catch (e) {
            failures.add(e);
          }
        }
        return failures;
      });
      errors.addAll(valueErrors);

      // 4. Formatting on existing fields.
      final formattingIds = {...edits.galleries.keys, ...edits.hideTitle.keys};
      for (final id in formattingIds) {
        final field = await repo.getFieldById(id);
        if (field == null) continue;
        final err = await _writeFormatting(
          fieldNotifier,
          field,
          gallery: edits.galleries[id],
          hideTitle: edits.hideTitle[id],
        );
        if (err != null) errors.add(err);
      }

      // Reset the session to the freshly saved state, keeping images that
      // failed (or were never assigned) in the tray.
      await _loadOriginals();
      final assignedSaved = state.tray
          .where((t) => usedTags.contains(t.tag) && !failedTags.contains(t.tag))
          .map((t) => t.id)
          .toSet();
      _history.reset();
      state = state.copyWith(
        tray: state.tray.where((t) => !assignedSaved.contains(t.id)).toList(),
        selectedTrayIds: state.selectedTrayIds.difference(assignedSaved),
      );
      _syncHistory();
    } catch (e) {
      errors.add(e);
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
    return StudioSaveResult(
      writtenValues: written,
      createdFields: created,
      failedImageTags: failedTags,
      errors: errors,
    );
  }

  Future<Object?> _writeFormatting(
    CustomFieldNotifier notifier,
    CustomField field, {
    FieldGalleryConfig? gallery,
    bool? hideTitle,
  }) async {
    if (field.unknownTypeConfigRaw != null) return null; // preserve verbatim
    CustomFieldTypeConfig? next = field.typeConfig;
    if (gallery != null) {
      final withGallery = longTextConfigWithGallery(field, gallery);
      if (withGallery != null) next = withGallery;
    }
    if (hideTitle != null) {
      next = switch (next) {
        final LongTextConfig c => c.copyWith(hideTitleOnProfile: hideTitle),
        final TextConfig c => c.copyWith(hideTitleOnProfile: hideTitle),
        null when fieldSupportsImages(field) => LongTextConfig(
          hideTitleOnProfile: hideTitle,
        ),
        null
            when field.fieldTypeId == 'text' ||
                field.fieldType == CustomFieldType.text =>
          TextConfig(hideTitleOnProfile: hideTitle),
        _ => next,
      };
    }
    if (next == field.typeConfig) return null;
    // Mirror the field editor: an all-default legacy config is cleared rather
    // than stored.
    final isDefault = switch (next) {
      final LongTextConfig c =>
        !c.hideTitleOnProfile && c.headerIcon == null && c.extra.isEmpty,
      final TextConfig c =>
        !c.hideTitleOnProfile && c.headerIcon == null && c.extra.isEmpty,
      _ => false,
    };
    if (next == null || isDefault) {
      return field.typeConfig == null
          ? null
          : notifier.clearTypedConfig(field.id);
    }
    return notifier.writeTypedConfig(field.id, next);
  }
}

final fieldStudioControllerProvider =
    NotifierProvider.autoDispose<FieldStudioController, FieldStudioState>(
      FieldStudioController.new,
    );
