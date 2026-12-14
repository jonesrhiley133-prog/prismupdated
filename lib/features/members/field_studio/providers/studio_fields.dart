import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/custom_fields/registry.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/providers/custom_fields_providers.dart';

/// A field as the Studio lists it, with the group it belongs to (category).
class StudioFieldEntry {
  const StudioFieldEntry({
    required this.field,
    this.category,
    this.isPending = false,
  });

  /// The field with any pending (unsaved) layout/visibility applied, so cards
  /// and previews show what the profile will look like after saving.
  final CustomField field;

  /// Parent group field, when the field is nested in one.
  final CustomField? category;

  /// Queued by the Studio and not created yet.
  final bool isPending;

  bool get supportsImages => fieldSupportsImages(field);
  bool get isTextual =>
      supportsImages ||
      (field.fieldTypeId ?? '') == 'text' ||
      field.fieldType == CustomFieldType.text;
}

/// Every non-group custom field in display order (groups become categories),
/// followed by fields queued in this session.
final studioFieldsProvider = Provider.autoDispose<List<StudioFieldEntry>>((
  ref,
) {
  final raw = ref.watch(customFieldsProvider).value ?? const <CustomField>[];
  final edits = ref.watch(fieldStudioControllerProvider.select((s) => s.edits));
  final byId = {for (final f in raw) f.id: f};

  CustomField withPending(CustomField f) {
    var out = f;
    final gallery = edits.galleries[f.id];
    if (gallery != null) {
      final cfg = longTextConfigWithGallery(out, gallery);
      if (cfg != null) out = out.copyWith(typeConfig: cfg);
    }
    final hide = edits.hideTitle[f.id];
    if (hide != null) {
      out = out.copyWith(
        typeConfig: switch (out.typeConfig) {
          final LongTextConfig c => c.copyWith(hideTitleOnProfile: hide),
          final TextConfig c => c.copyWith(hideTitleOnProfile: hide),
          null when fieldSupportsImages(out) => LongTextConfig(
            hideTitleOnProfile: hide,
          ),
          _ => out.typeConfig,
        },
      );
    }
    return out;
  }

  bool isGroup(CustomField f) => f.fieldTypeId == kGroupFieldTypeId;

  final topLevel = raw.where((f) {
    final parent = f.parentFieldId == null ? null : byId[f.parentFieldId];
    return parent == null || !isGroup(parent);
  }).toList()..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

  final out = <StudioFieldEntry>[];
  for (final f in topLevel) {
    if (isGroup(f)) {
      final children =
          raw.where((c) => c.parentFieldId == f.id && !isGroup(c)).toList()
            ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      for (final c in children) {
        out.add(StudioFieldEntry(field: withPending(c), category: f));
      }
    } else {
      out.add(StudioFieldEntry(field: withPending(f)));
    }
  }
  for (final p in edits.newFields) {
    final base = CustomField(
      id: p.id,
      name: p.name,
      fieldType: CustomFieldType.longText,
      fieldTypeId: 'long_text',
      createdAt: DateTime.now(),
      typeConfig: p.emoji == null
          ? null
          : LongTextConfig(headerIcon: CustomFieldHeaderIcon.emoji(p.emoji!)),
    );
    out.add(
      StudioFieldEntry(
        field: base.copyWith(
          typeConfig: longTextConfigWithGallery(base, p.gallery),
        ),
        isPending: true,
      ),
    );
  }
  return out;
});
