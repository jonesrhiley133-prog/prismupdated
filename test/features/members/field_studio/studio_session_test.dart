import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';

CustomField _longText({CustomFieldTypeConfig? config, String? raw}) =>
    CustomField(
      id: 'f1',
      name: 'Moodboard',
      fieldType: CustomFieldType.longText,
      fieldTypeId: 'long_text',
      createdAt: DateTime(2026),
      typeConfig: config,
      unknownTypeConfigRaw: raw,
    );

void main() {
  const a = FieldSlot('m1', 'f1');
  const b = FieldSlot('m2', 'f1');

  group('StudioHistory', () {
    test('undo/redo walk snapshots and new edits drop the redo branch', () {
      final h = StudioHistory();
      h.push(h.current.withValue(a, 'one'));
      h.push(h.current.withValue(a, 'two'));
      expect(h.current.values[a], 'two');
      expect(h.undo(), isTrue);
      expect(h.current.values[a], 'one');
      expect(h.redo(), isTrue);
      expect(h.current.values[a], 'two');
      h.undo();
      h.push(h.current.withValue(b, 'x'));
      expect(h.canRedo, isFalse);
      expect(h.current.values.keys, containsAll([a, b]));
    });
  });

  group('summarizeEdits', () {
    test('counts alters, fields, images and flags destructive changes', () {
      final originals = {a: 'Text\n\n![](old)', b: ''};
      final edits = StudioEdits.empty
          .withValue(a, 'Text\n\n![](new1)\n\n![](new2)') // replaced old
          .withValue(b, '![](new1)');
      final s = summarizeEdits(edits, (slot) => originals[slot] ?? '');
      expect(s.affectedAlters, 2);
      expect(s.modifiedFields, 2);
      expect(s.newlyFilledFields, 1);
      expect(s.assignedImages, 3);
      expect(s.removedImages, 1);
      expect(s.destructiveChanges.single.slot, a);
    });

    test('append-only edits are not destructive; no-op values ignored', () {
      final edits = StudioEdits.empty
          .withValue(a, 'Text\n\n![](x)')
          .withValue(b, 'same');
      final s = summarizeEdits(edits, (slot) => slot == a ? 'Text' : 'same');
      expect(s.modifiedFields, 1);
      expect(s.destructiveChanges, isEmpty);
    });

    test('pending new fields and their values can be dropped together', () {
      const field = PendingField(id: 'new', name: 'Outfits');
      final edits = StudioEdits.empty
          .withNewField(field)
          .withValue(const FieldSlot('m1', 'new'), '![](a)')
          .withoutNewField('new');
      expect(edits.isEmpty, isTrue);
    });
  });

  group('FieldGalleryConfig storage', () {
    test('round-trips through LongTextConfig.extra, keeping other keys', () {
      final field = _longText(
        config: const LongTextConfig(
          hideTitleOnProfile: true,
          extra: {'futureKey': 1},
        ),
      );
      const gallery = FieldGalleryConfig(
        style: FieldGalleryStyle.masonry,
        columns: 4,
        showCaptions: true,
      );
      final written = longTextConfigWithGallery(field, gallery)!;
      expect(written.hideTitleOnProfile, isTrue);
      expect(written.extra['futureKey'], 1);

      // Through the real codec, as storage/sync would.
      final json = CustomFieldTypeConfigCodec.toJson(written);
      final decoded = CustomFieldTypeConfigCodec.fromJson(json);
      final reread = galleryConfigOf(_longText(config: decoded));
      expect(reread, gallery);
    });

    test('choosing inline removes the key; legacy null config is fine', () {
      final field = _longText();
      expect(galleryConfigOf(field).isGallery, isFalse);
      final written = longTextConfigWithGallery(
        field,
        FieldGalleryConfig.defaults,
      )!;
      expect(written.extra.containsKey(FieldGalleryConfig.storageKey), false);
    });

    test('never rewrites an unrecognised future config blob', () {
      final field = _longText(raw: '{"runtimeType":"fromTheFuture"}');
      expect(
        longTextConfigWithGallery(field, const FieldGalleryConfig()),
        isNull,
      );
    });

    test('malformed payloads fall back to safe defaults', () {
      final g = FieldGalleryConfig.fromJson({
        'style': 'hologram',
        'columns': 99,
        'borderColorHex': 'red',
      });
      expect(g.style, FieldGalleryStyle.inline);
      expect(g.columns, 6);
      expect(g.borderColorHex, isNull);
    });
  });
}
