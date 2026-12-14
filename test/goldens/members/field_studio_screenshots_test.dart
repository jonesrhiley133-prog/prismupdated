// Renders the Custom Field Studio to PNGs for visual review.
//
// Not a golden comparison: run with
//   flutter test test/goldens/members/field_studio_screenshots_test.dart \
//     --dart-define=STUDIO_SHOTS_DIR=/some/dir
// and the screenshots are written there. Without the define it is skipped.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:prism_plurality/core/database/database_provider.dart'
    show databaseProvider;
import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/core/constants/custom_field_namespaces.dart';
import 'package:prism_plurality/domain/models/custom_field_value.dart';
import 'package:prism_plurality/core/services/media/media_providers.dart';
import 'package:prism_plurality/core/sync/prism_sync_providers.dart';
import 'package:prism_plurality/domain/custom_fields/field_gallery_config.dart';
import 'package:prism_plurality/domain/models/custom_field.dart';
import 'package:prism_plurality/domain/models/custom_field_type_config.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/features/members/field_studio/providers/field_studio_controller.dart';
import 'package:prism_plurality/features/members/field_studio/views/custom_field_studio_screen.dart';
import 'package:prism_plurality/features/members/field_studio/widgets/review_changes_sheet.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';
import 'package:prism_plurality/features/members/widgets/custom_field_renderers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/bio_image_test_utils.dart';
import '../../helpers/prism_golden.dart';

const _outDir = String.fromEnvironment('STUDIO_SHOTS_DIR');

Uint8List _swatch(int seed, {int w = 240, int h = 240}) {
  final colors = [
    [0xE5, 0x8A, 0x6B],
    [0x6B, 0x9E, 0xE5],
    [0x8F, 0xC9, 0x7A],
    [0xC2, 0x7A, 0xD6],
    [0xE8, 0xC3, 0x5A],
    [0x5A, 0xC8, 0xC0],
  ];
  final a = colors[seed % colors.length];
  final b = colors[(seed + 2) % colors.length];
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final t = (x + y) / (w + h);
      image.setPixelRgb(
        x,
        y,
        (a[0] * (1 - t) + b[0] * t).round(),
        (a[1] * (1 - t) + b[1] * t).round(),
        (a[2] * (1 - t) + b[2] * t).round(),
      );
    }
  }
  // A simple "sun" so images read as pictures, not flat fills.
  img.fillCircle(
    image,
    x: w * 2 ~/ 3,
    y: h ~/ 3,
    radius: w ~/ 7,
    color: img.ColorRgb8(255, 250, 235),
  );
  return img.encodePng(image);
}

class _Harness {
  _Harness() : infra = TestBioImageInfra.create();

  final TestBioImageInfra infra;
  late final ProviderContainer container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(infra.database),
      prismSyncHandleProvider.overrideWithBuild((ref, notifier) => null),
      mediaServiceProvider.overrideWithValue(infra.mediaService),
    ],
  );

  Future<void> seed() async {
    final members = container.read(memberRepositoryProvider);
    final names = [
      ('m1', 'Juniper', '🌿', '#5B8F62'),
      ('m2', 'Echo', '🌊', '#5076B8'),
      ('m3', 'Sol', '☀️', '#D99A2B'),
      ('m4', 'Wren', '🪶', '#8E66C9'),
      ('m5', 'Kit', '🦊', '#C8643C'),
      ('m6', 'Marlowe', '🎻', '#4F8A8B'),
    ];
    for (var i = 0; i < names.length; i++) {
      final n = names[i];
      await members.createMember(
        Member(
          id: n.$1,
          name: n.$2,
          emoji: n.$3,
          pronouns: i.isEven ? 'they/them' : 'she/her',
          createdAt: DateTime(2026),
          displayOrder: i,
          customColorEnabled: true,
          customColorHex: n.$4,
        ),
      );
    }
    final groups = container.read(memberGroupsRepositoryProvider);
    await groups.createGroup(
      MemberGroup(id: 'g1', name: 'Littles', createdAt: DateTime(2026)),
    );
    await groups.addMemberToGroup('g1', 'm3', 'e1');
    await groups.addMemberToGroup('g1', 'm5', 'e2');

    final fields = container.read(customFieldsRepositoryProvider);
    Future<void> field(
      String id,
      String name,
      int order, {
      FieldGalleryConfig? gallery,
    }) => fields.createField(
      CustomField(
        id: id,
        name: name,
        fieldType: CustomFieldType.longText,
        fieldTypeId: 'long_text',
        displayOrder: order,
        createdAt: DateTime(2026),
        typeConfig: LongTextConfig(
          extra: gallery == null
              ? const {}
              : {FieldGalleryConfig.storageKey: gallery.toJson()},
        ),
      ),
    );
    await field(
      'f1',
      'Moodboard',
      0,
      gallery: const FieldGalleryConfig(
        style: FieldGalleryStyle.grid,
        columns: 3,
        showCaptions: true,
      ),
    );
    await field('f2', 'Appearance', 1);
    await field(
      'f3',
      'Aesthetic',
      2,
      gallery: const FieldGalleryConfig(style: FieldGalleryStyle.carousel),
    );
    await field('f4', 'Comfort items', 3);
    await fields.createField(
      CustomField(
        id: 'f5',
        name: 'Favorite color',
        fieldType: CustomFieldType.text,
        fieldTypeId: 'text',
        displayOrder: 4,
        createdAt: DateTime(2026),
      ),
    );
    await fields.upsertValue(
      _valueOf('f2', 'm1', 'Tall, freckles, always in green flannel.'),
    );
    await fields.upsertValue(
      _valueOf('f2', 'm2', 'Short silver hair, ocean-blue eyes.'),
    );
    await fields.upsertValue(_valueOf('f5', 'm1', 'Moss green'));
  }

  Future<FieldStudioController> studio(List<String> memberIds) async {
    final c = container.read(fieldStudioControllerProvider.notifier);
    await c.reloadOriginals();
    c.initialize(memberIds: memberIds);
    return c;
  }

  Future<void> dispose() async {
    container.dispose();
    await infra.close();
  }
}

Future<void> _shoot(
  WidgetTester tester, {
  required _Harness h,
  required Size size,
  required String name,
  bool dark = false,
  Future<void> Function(WidgetTester tester)? before,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final theme = AppTheme.withAppFontFamily(
    dark ? AppTheme.dark() : AppTheme.light(),
    'Lexend',
    preserveDisplayFont: true,
  );
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DefaultTextStyle.merge(
            style: const TextStyle(fontFamilyFallback: ['NotoColorEmoji']),
            child: const CustomFieldStudioScreen(),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  if (before != null) {
    await before(tester);
    await _settle(tester);
  }
  await _capture(tester, key, name);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

void _loadTray(FieldStudioController c) {
  c.importBytes([
    for (var i = 0; i < 7; i++)
      (
        bytes: _swatch(i),
        name: ['sunset', 'forest', 'sea', 'room', 'cat', 'city', 'garden'][i],
      ),
  ]);
}

void main() {
  setUpAll(loadPrismGoldenFonts);

  final skip = _outDir.isEmpty ? 'set STUDIO_SHOTS_DIR to render' : null;

  Future<void> run(
    WidgetTester tester,
    Future<void> Function(_Harness h) body,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final h = _Harness();
    try {
      await tester.runAsync(h.seed);
      await body(h);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(h.dispose);
    }
  }

  testWidgets('phone: single alter, fields with images', skip: skip != null, (
    tester,
  ) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(390, 844),
        name: '01_phone_single_fields',
        before: (tester) async {
          final c = await tester.runAsync(() => h.studio(['m1']));
          _loadTray(c!);
          final tray = h.container.read(fieldStudioControllerProvider).tray;
          c.assign(
            images: tray.sublist(0, 4),
            fieldId: 'f1',
            memberIds: ['m1'],
          );
          c.assign(images: [tray[4]], fieldId: 'f2', memberIds: ['m1']);
          await tester.tap(find.text('Fields'));
        },
      );
    });
  });

  testWidgets('phone: alters tab, multiple mode', skip: skip != null, (
    tester,
  ) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(390, 844),
        name: '02_phone_multi_alters',
        before: (tester) async {
          final c = await tester.runAsync(() => h.studio(['m1', 'm2', 'm3']));
          _loadTray(c!);
          await tester.tap(find.text('Alters').first);
        },
      );
    });
  });

  testWidgets('phone: multiple mode fields with coverage', skip: skip != null, (
    tester,
  ) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(390, 844),
        name: '03_phone_multi_fields',
        before: (tester) async {
          final c = await tester.runAsync(() => h.studio(['m1', 'm2', 'm3']));
          _loadTray(c!);
          final tray = h.container.read(fieldStudioControllerProvider).tray;
          c.assign(
            images: tray.sublist(0, 3),
            fieldId: 'f1',
            memberIds: ['m1', 'm2'],
          );
          await tester.tap(find.text('Fields'));
        },
      );
    });
  });

  testWidgets('phone: image tray tab (dark)', skip: skip != null, (
    tester,
  ) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(390, 844),
        dark: true,
        name: '04_phone_tray_dark',
        before: (tester) async {
          final c = await tester.runAsync(() => h.studio(['m1']));
          _loadTray(c!);
          final tray = h.container.read(fieldStudioControllerProvider).tray;
          c.assign(
            images: tray.sublist(0, 2),
            fieldId: 'f1',
            memberIds: ['m1'],
          );
          await tester.tap(find.text('Images'));
        },
      );
    });
  });

  testWidgets('desktop: three panels', skip: skip != null, (tester) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(1440, 900),
        name: '05_desktop_three_panel',
        before: (tester) async {
          final c = await tester.runAsync(
            () => h.studio(['m1', 'm2', 'm3', 'm4']),
          );
          _loadTray(c!);
          final tray = h.container.read(fieldStudioControllerProvider).tray;
          c.assign(
            images: tray.sublist(0, 4),
            fieldId: 'f1',
            memberIds: ['m1', 'm2', 'm3'],
          );
          c.assign(images: [tray[5]], fieldId: 'f3', memberIds: ['m4']);
        },
      );
    });
  });

  testWidgets('phone: review changes sheet', skip: skip != null, (
    tester,
  ) async {
    await run(tester, (h) async {
      await _shoot(
        tester,
        h: h,
        size: const Size(390, 844),
        name: '06_phone_review_sheet',
        before: (tester) async {
          final c = await tester.runAsync(() => h.studio(['m1', 'm2']));
          _loadTray(c!);
          final tray = h.container.read(fieldStudioControllerProvider).tray;
          c.assign(
            images: tray.sublist(0, 3),
            fieldId: 'f1',
            memberIds: ['m1', 'm2'],
          );
          c.assign(
            images: [tray[3]],
            fieldId: 'f2',
            memberIds: ['m2'],
            mode: AssignMode.replace,
          );
          final ctx = tester.element(find.byType(CustomFieldStudioScreen));
          // ignore: unawaited_futures
          showReviewSheet(ctx);
        },
      );
    });
  });

  testWidgets('profile: how gallery layouts display', skip: skip != null, (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final images = {for (var i = 0; i < 6; i++) 'img-$i': _swatch(i)};
    String md(int n, {String text = ''}) =>
        '$text${text.isEmpty ? '' : '\n\n'}'
        '${[for (var i = 0; i < n; i++) buildImageToken(tag: 'img-$i', alt: 'Photo ${i + 1}')].join('\n\n')}';
    CustomField f(String name, FieldGalleryConfig g) => CustomField(
      id: name,
      name: name,
      fieldType: CustomFieldType.longText,
      fieldTypeId: 'long_text',
      createdAt: DateTime(2026),
      typeConfig: LongTextConfig(
        extra: {FieldGalleryConfig.storageKey: g.toJson()},
      ),
    );
    final theme = AppTheme.withAppFontFamily(
      AppTheme.light(),
      'Lexend',
      preserveDisplayFont: true,
    );
    final key = GlobalKey();
    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: Scaffold(
              body: ListView(
                children: [
                  section(
                    'Grid · 3 columns · captions',
                    buildLongTextWithGallery(
                      f(
                        'Moodboard',
                        const FieldGalleryConfig(
                          style: FieldGalleryStyle.grid,
                          columns: 3,
                          showCaptions: true,
                        ),
                      ),
                      md(6, text: 'Things that feel like home.'),
                      bytesOverride: (t) => images[t],
                    ),
                  ),
                  section(
                    'Carousel',
                    buildLongTextWithGallery(
                      f(
                        'Aesthetic',
                        const FieldGalleryConfig(
                          style: FieldGalleryStyle.carousel,
                        ),
                      ),
                      md(4),
                      bytesOverride: (t) => images[t],
                    ),
                  ),
                  section(
                    'Polaroid',
                    buildLongTextWithGallery(
                      f(
                        'Memories',
                        const FieldGalleryConfig(
                          style: FieldGalleryStyle.polaroid,
                          columns: 3,
                          showCaptions: true,
                        ),
                      ),
                      md(3),
                      bytesOverride: (t) => images[t],
                    ),
                  ),
                  section(
                    'Compact (+N)',
                    buildLongTextWithGallery(
                      f(
                        'Refs',
                        const FieldGalleryConfig(
                          style: FieldGalleryStyle.compact,
                        ),
                      ),
                      md(6),
                      bytesOverride: (t) => images[t],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _capture(tester, key, '07_profile_gallery_layouts');
  });
}

CustomFieldValue _valueOf(String fieldId, String memberId, String value) =>
    CustomFieldValue(
      id: deriveCustomFieldValueId(customFieldId: fieldId, memberId: memberId),
      customFieldId: fieldId,
      memberId: memberId,
      value: value,
    );
