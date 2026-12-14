import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/database/database_provider.dart'
    show databaseProvider;
import 'package:prism_plurality/core/constants/custom_field_namespaces.dart';
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/services/media/media_providers.dart';
import 'package:prism_plurality/core/sync/prism_sync_providers.dart';
import 'package:prism_plurality/data/repositories/drift_media_attachment_repository.dart';
import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/domain/models/custom_field_value.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/field_studio/services/studio_session.dart';
import 'package:prism_plurality/features/members/providers/bio_image_providers.dart';
import 'package:prism_plurality/features/members/services/bio_image_processor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/bio_image_test_utils.dart';

/// Real processor except for preparation: staging skips native compression
/// (unavailable under `flutter test`) and stages a synthetic prepared image.
/// Upload + library record creation stay real.
class _TestProcessor extends BioImageProcessor {
  _TestProcessor({required super.mediaService, required super.repository});

  int prepared = 0;
  final Set<String> failTags = {};

  @override
  Future<String> stageDeviceImage(
    Uint8List bytes,
    String tag, {
    String? altText,
  }) async {
    if (failTags.contains(tag)) throw StateError('too large');
    prepared++;
    staged.add(testStagedBioImage(mediaId: 'media-$tag', tag: tag));
    return tag;
  }
}

void main() {
  late TestBioImageInfra infra;
  late ProviderContainer container;
  late _TestProcessor processor;

  final png = Uint8List.fromList(const [137, 80, 78, 71, 13, 10, 26, 10]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    infra = TestBioImageInfra.create();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(infra.database),
        prismSyncHandleProvider.overrideWithBuild((ref, notifier) => null),
        mediaServiceProvider.overrideWithValue(infra.mediaService),
        bioImageProcessorProvider.overrideWith((ref, sessionId) {
          processor = _TestProcessor(
            mediaService: infra.mediaService,
            repository:
                ref.watch(mediaAttachmentRepositoryProvider)
                    as DriftMediaAttachmentRepository,
          );
          return processor;
        }),
      ],
    );
    // autoDispose controller: keep it alive for the test.
    container.listen(fieldStudioControllerProvider, (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await infra.close();
  });

  Future<void> createLongTextField(String id, {String name = 'Moodboard'}) =>
      container
          .read(customFieldsRepositoryProvider)
          .createField(
            CustomField(
              id: id,
              name: name,
              fieldType: CustomFieldType.longText,
              fieldTypeId: 'long_text',
              createdAt: DateTime(2026),
              typeConfig: const LongTextConfig(hideTitleOnProfile: true),
            ),
          );

  Future<FieldStudioController> ready() async {
    final c = container.read(fieldStudioControllerProvider.notifier);
    for (var i = 0; i < 50; i++) {
      if (container.read(fieldStudioControllerProvider).originalsLoaded) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    // Pick up values seeded after the controller was first built.
    await c.reloadOriginals();
    return c;
  }

  FieldStudioState read() => container.read(fieldStudioControllerProvider);

  test(
    'one image assigned to many alters is stored once and appended',
    () async {
      await createLongTextField('f1');
      final repo = container.read(customFieldsRepositoryProvider);
      // m1 already has content that must survive.
      await repo.upsertValue(
        _value('f1', 'm1', 'Existing text\n\n![](old-pic)'),
      );
      final c = await ready();

      c.initialize(memberIds: ['m1', 'm2', 'm3']);
      c.importBytes([(bytes: png, name: 'sunset.png')]);
      final image = read().tray.single;
      expect(read().selectedTrayIds, {image.id});

      c.assign(images: [image], fieldId: 'f1', memberIds: ['m1', 'm2', 'm3']);
      expect(read().assignmentCount(image), 3);

      final summary = c.summary(await repo.getAllFields());
      expect(summary.affectedAlters, 3);
      expect(summary.assignedImages, 3);
      expect(summary.destructiveChanges, isEmpty);

      final result = await c.save();
      expect(result.ok, isTrue, reason: '${result.errors}');
      expect(result.writtenValues, 3);

      // One prepared + one library record, three references.
      expect(processor.prepared, 1);
      final library = await container
          .read(mediaAttachmentRepositoryProvider)
          .getForMember('');
      expect(library.where((a) => a.tag == image.tag), hasLength(1));

      final m1 = await repo.getValueForField('f1', 'm1');
      expect(m1!.value, startsWith('Existing text'));
      expect(imageTagsIn(m1.value), ['old-pic', image.tag]);
      for (final m in ['m2', 'm3']) {
        final v = await repo.getValueForField('f1', m);
        expect(imageTagsIn(v!.value), [image.tag]);
      }
      // Saved images leave the tray; history resets.
      expect(read().tray, isEmpty);
      expect(read().canUndo, isFalse);
    },
  );

  test(
    'removing an image from one field keeps the library file and other refs',
    () async {
      await createLongTextField('f1');
      final repo = container.read(customFieldsRepositoryProvider);
      final c = await ready();
      c.initialize(memberIds: ['m1']);
      c.importBytes([(bytes: png, name: 'a.png')]);
      final image = read().tray.single;
      c.assign(images: [image], fieldId: 'f1', memberIds: ['m1', 'm2']);
      await c.save();

      c.removeImageAt(const FieldSlot('m1', 'f1'), 0);
      final r = await c.save();
      expect(r.ok, isTrue);

      expect(await repo.getValueForField('f1', 'm1'), isNull);
      expect(imageTagsIn((await repo.getValueForField('f1', 'm2'))!.value), [
        image.tag,
      ]);
      final library = await container
          .read(mediaAttachmentRepositoryProvider)
          .getForMember('');
      expect(library.where((a) => a.tag == image.tag), hasLength(1));
    },
  );

  test('replace keeps text; undo/redo walk the pending edits', () async {
    await createLongTextField('f1');
    final repo = container.read(customFieldsRepositoryProvider);
    await repo.upsertValue(_value('f1', 'm1', 'Bio\n\n![](old)'));
    final c = await ready();
    c.initialize(memberIds: ['m1']);
    c.importBytes([(bytes: png, name: 'new.png')]);
    final image = read().tray.single;

    c.assign(
      images: [image],
      fieldId: 'f1',
      memberIds: ['m1'],
      mode: AssignMode.replace,
    );
    const slot = FieldSlot('m1', 'f1');
    expect(read().valueFor(slot), 'Bio\n\n![](${image.tag})');

    c.undo();
    expect(read().valueFor(slot), 'Bio\n\n![](old)');
    expect(read().isDirty(slot), isFalse);
    c.redo();
    expect(read().valueFor(slot), 'Bio\n\n![](${image.tag})');

    final s = c.summary(await repo.getAllFields());
    expect(s.removedImages, 1);
    expect(s.destructiveChanges.single.slot, slot);
  });

  test(
    'an image that fails to save is left out of values and stays in tray',
    () async {
      await createLongTextField('f1');
      final repo = container.read(customFieldsRepositoryProvider);
      final c = await ready();
      c.initialize(memberIds: ['m1']);
      c.importBytes([
        (bytes: png, name: 'ok.png'),
        (bytes: png, name: 'huge.png'),
      ]);
      final ok = read().tray[0];
      final bad = read().tray[1];
      processor.failTags.add(bad.tag);
      c.assign(images: [ok, bad], fieldId: 'f1', memberIds: ['m1']);

      final result = await c.save();
      expect(result.failedImageTags, [bad.tag]);
      final saved = await repo.getValueForField('f1', 'm1');
      expect(imageTagsIn(saved!.value), [ok.tag]);
      expect(read().tray.map((t) => t.id), [bad.id]);
    },
  );

  test('gallery layout and new fields save into the existing config', () async {
    await createLongTextField('f1');
    final repo = container.read(customFieldsRepositoryProvider);
    final c = await ready();
    c.initialize(memberIds: ['m1']);

    const gallery = FieldGalleryConfig(
      style: FieldGalleryStyle.carousel,
      showCaptions: true,
    );
    c.setGallery('f1', gallery);
    final newId = c.createField(
      name: 'Outfits',
      emoji: '👗',
      gallery: const FieldGalleryConfig(style: FieldGalleryStyle.grid),
    );
    c.setText(FieldSlot('m1', newId), 'Hello');

    final result = await c.save();
    expect(result.ok, isTrue, reason: '${result.errors}');
    expect(result.createdFields, 1);

    final f1 = (await repo.getFieldById('f1'))!;
    expect(galleryConfigOf(f1), gallery);
    // Existing setting on the field is preserved.
    expect((f1.typeConfig! as LongTextConfig).hideTitleOnProfile, isTrue);

    final created = (await repo.getFieldById(newId))!;
    expect(created.fieldTypeId, 'long_text');
    expect(galleryConfigOf(created).style, FieldGalleryStyle.grid);
    expect((await repo.getValueForField(newId, 'm1'))!.value, 'Hello');
  });

  test('removing an assigned unsaved image drops its pending refs', () async {
    await createLongTextField('f1');
    final c = await ready();
    c.initialize(memberIds: ['m1']);
    c.importBytes([(bytes: png, name: 'x.png')]);
    final image = read().tray.single;
    c.assign(images: [image], fieldId: 'f1', memberIds: ['m1']);
    expect(read().isDirty(const FieldSlot('m1', 'f1')), isTrue);
    c.removeFromTray([image.id]);
    expect(read().isDirty(const FieldSlot('m1', 'f1')), isFalse);
  });
}

CustomFieldValue _value(String fieldId, String memberId, String value) =>
    CustomFieldValue(
      id: deriveCustomFieldValueId(customFieldId: fieldId, memberId: memberId),
      customFieldId: fieldId,
      memberId: memberId,
      value: value,
    );
