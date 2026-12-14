/// Pure (Flutter-free) state for a Custom Field Studio editing session:
/// pending field edits, undo/redo history and the pre-save change summary.
///
/// Nothing here writes anywhere. Pending edits only become real when the user
/// saves, at which point the controller writes them through the regular
/// custom-field repository (the same path the member editor uses).
library;

import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';

/// A (member, field) pair — one custom field value on one alter's profile.
class FieldSlot {
  const FieldSlot(this.memberId, this.fieldId);

  final String memberId;
  final String fieldId;

  @override
  bool operator ==(Object other) =>
      other is FieldSlot &&
      other.memberId == memberId &&
      other.fieldId == fieldId;

  @override
  int get hashCode => Object.hash(memberId, fieldId);

  @override
  String toString() => 'FieldSlot($memberId, $fieldId)';
}

/// A long-text field the user asked the Studio to create. It is created as a
/// normal Prism custom field on save (fields are system-wide, so it appears on
/// every alter's profile once it has a value — exactly like fields made in
/// Settings → Custom Fields).
class PendingField {
  const PendingField({
    required this.id,
    required this.name,
    this.emoji,
    this.gallery = FieldGalleryConfig.defaults,
  });

  final String id;
  final String name;
  final String? emoji;
  final FieldGalleryConfig gallery;

  PendingField copyWith({String? name, FieldGalleryConfig? gallery}) =>
      PendingField(
        id: id,
        name: name ?? this.name,
        emoji: emoji,
        gallery: gallery ?? this.gallery,
      );
}

/// One immutable snapshot of everything the user has changed but not saved.
class StudioEdits {
  const StudioEdits({
    this.values = const {},
    this.galleries = const {},
    this.hideTitle = const {},
    this.newFields = const [],
  });

  static const empty = StudioEdits();

  /// New markdown value per slot. Absent = unchanged.
  final Map<FieldSlot, String> values;

  /// New gallery layout per existing field id.
  final Map<String, FieldGalleryConfig> galleries;

  /// New "hide title on profile" flag per existing field id.
  final Map<String, bool> hideTitle;
  final List<PendingField> newFields;

  bool get isEmpty =>
      values.isEmpty &&
      galleries.isEmpty &&
      hideTitle.isEmpty &&
      newFields.isEmpty;

  StudioEdits withValue(FieldSlot slot, String? value) {
    final next = Map<FieldSlot, String>.from(values);
    if (value == null) {
      next.remove(slot);
    } else {
      next[slot] = value;
    }
    return StudioEdits(
      values: next,
      galleries: galleries,
      hideTitle: hideTitle,
      newFields: newFields,
    );
  }

  StudioEdits withValues(Map<FieldSlot, String?> updates) {
    final next = Map<FieldSlot, String>.from(values);
    updates.forEach((slot, value) {
      if (value == null) {
        next.remove(slot);
      } else {
        next[slot] = value;
      }
    });
    return StudioEdits(
      values: next,
      galleries: galleries,
      hideTitle: hideTitle,
      newFields: newFields,
    );
  }

  StudioEdits withGallery(String fieldId, FieldGalleryConfig? gallery) {
    final pendingIdx = newFields.indexWhere((f) => f.id == fieldId);
    if (pendingIdx >= 0) {
      final fields = List<PendingField>.from(newFields);
      fields[pendingIdx] = fields[pendingIdx].copyWith(
        gallery: gallery ?? FieldGalleryConfig.defaults,
      );
      return StudioEdits(
        values: values,
        galleries: galleries,
        hideTitle: hideTitle,
        newFields: fields,
      );
    }
    final next = Map<String, FieldGalleryConfig>.from(galleries);
    if (gallery == null) {
      next.remove(fieldId);
    } else {
      next[fieldId] = gallery;
    }
    return StudioEdits(
      values: values,
      galleries: next,
      hideTitle: hideTitle,
      newFields: newFields,
    );
  }

  StudioEdits withHideTitle(String fieldId, bool? hide) {
    final next = Map<String, bool>.from(hideTitle);
    if (hide == null) {
      next.remove(fieldId);
    } else {
      next[fieldId] = hide;
    }
    return StudioEdits(
      values: values,
      galleries: galleries,
      hideTitle: next,
      newFields: newFields,
    );
  }

  StudioEdits withNewField(PendingField field) => StudioEdits(
    values: values,
    galleries: galleries,
    hideTitle: hideTitle,
    newFields: [...newFields, field],
  );

  /// Drops a pending field and every value written into it.
  StudioEdits withoutNewField(String fieldId) => StudioEdits(
    values: {
      for (final e in values.entries)
        if (e.key.fieldId != fieldId) e.key: e.value,
    },
    galleries: galleries,
    hideTitle: hideTitle,
    newFields: [
      for (final f in newFields)
        if (f.id != fieldId) f,
    ],
  );

  /// Applies [transform] to every pending value (e.g. renaming a tag).
  StudioEdits mapValues(String Function(String) transform) => StudioEdits(
    values: {for (final e in values.entries) e.key: transform(e.value)},
    galleries: galleries,
    hideTitle: hideTitle,
    newFields: newFields,
  );
}

/// Linear undo/redo over [StudioEdits] snapshots.
class StudioHistory {
  StudioHistory({StudioEdits initial = StudioEdits.empty, this.limit = 200})
    : _current = initial;

  final int limit;
  StudioEdits _current;
  final List<StudioEdits> _undo = [];
  final List<StudioEdits> _redo = [];

  StudioEdits get current => _current;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Records [next] as a new step. Any redo branch is discarded.
  void push(StudioEdits next) {
    if (identical(next, _current)) return;
    _undo.add(_current);
    if (_undo.length > limit) _undo.removeAt(0);
    _redo.clear();
    _current = next;
  }

  bool undo() {
    if (_undo.isEmpty) return false;
    _redo.add(_current);
    _current = _undo.removeLast();
    return true;
  }

  bool redo() {
    if (_redo.isEmpty) return false;
    _undo.add(_current);
    _current = _redo.removeLast();
    return true;
  }

  void reset([StudioEdits next = StudioEdits.empty]) {
    _undo.clear();
    _redo.clear();
    _current = next;
  }
}

/// One alter's field value that will change on save.
class SlotChange {
  const SlotChange({
    required this.slot,
    required this.before,
    required this.after,
  });

  final FieldSlot slot;
  final String before;
  final String after;

  int get imagesAdded => addedImageCount(before, after);
  int get imagesRemoved => removedImageCount(before, after);
  bool get isNewlyFilled => before.trim().isEmpty && after.trim().isNotEmpty;
  bool get isCleared => before.trim().isNotEmpty && after.trim().isEmpty;
  bool get textChanged => stripImageRefs(before) != stripImageRefs(after);

  /// A change that discards existing content (images or text) — always called
  /// out separately in the review so nothing is lost silently.
  bool get isDestructive =>
      imagesRemoved > 0 ||
      isCleared ||
      (before.trim().isNotEmpty &&
          textChanged &&
          !stripImageRefs(after).contains(stripImageRefs(before).trim()));
}

/// Everything the review sheet shows before saving.
class StudioChangeSummary {
  const StudioChangeSummary({
    required this.changes,
    required this.createdFields,
    required this.formattingChanges,
  });

  final List<SlotChange> changes;
  final List<PendingField> createdFields;

  /// Field ids whose gallery layout or title visibility changes.
  final Set<String> formattingChanges;

  int get affectedAlters => {for (final c in changes) c.slot.memberId}.length;
  int get modifiedFields => changes.length;
  int get newlyFilledFields => changes.where((c) => c.isNewlyFilled).length;
  int get assignedImages => changes.fold(0, (sum, c) => sum + c.imagesAdded);
  int get removedImages => changes.fold(0, (sum, c) => sum + c.imagesRemoved);
  List<SlotChange> get destructiveChanges =>
      changes.where((c) => c.isDestructive).toList();

  bool get isEmpty =>
      changes.isEmpty && createdFields.isEmpty && formattingChanges.isEmpty;
}

/// Builds the summary for [edits]. [originalValue] returns the value currently
/// stored for a slot ('' when the alter has no value yet). Pending values equal
/// to the stored value are not counted (and are not written on save).
StudioChangeSummary summarizeEdits(
  StudioEdits edits,
  String Function(FieldSlot slot) originalValue, {
  FieldGalleryConfig Function(String fieldId)? currentGallery,
  bool Function(String fieldId)? currentHideTitle,
}) {
  final changes = <SlotChange>[];
  edits.values.forEach((slot, after) {
    final before = originalValue(slot);
    if (before == after) return;
    changes.add(SlotChange(slot: slot, before: before, after: after));
  });
  final formatting = <String>{};
  edits.galleries.forEach((fieldId, gallery) {
    if (currentGallery == null || currentGallery(fieldId) != gallery) {
      formatting.add(fieldId);
    }
  });
  edits.hideTitle.forEach((fieldId, hide) {
    if (currentHideTitle == null || currentHideTitle(fieldId) != hide) {
      formatting.add(fieldId);
    }
  });
  return StudioChangeSummary(
    changes: changes,
    createdFields: edits.newFields,
    formattingChanges: formatting,
  );
}
