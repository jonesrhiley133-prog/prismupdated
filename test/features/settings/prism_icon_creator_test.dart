import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/core/app_icon/icon_art.dart';
import 'package:prism_plurality/core/app_icon/icon_catalog.dart';
import 'package:prism_plurality/core/app_icon/icon_scenes.dart';
import 'package:prism_plurality/features/settings/views/prism_icon_creator.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _paint(IconArt a) {
  final rec = ui.PictureRecorder();
  paintIconArt(Canvas(rec), 120, a);
  rec.endRecording().dispose();
}

void main() {
  const full = IconArt(
    bg: 'nebula',
    fg: 'prism',
    c1: 0xFF112233,
    c2: 0xFF445566,
    c3: 0xFF778899,
    logo: 'outline',
    deco: 'stars',
    scene: 'christmas',
    v: 3,
    trims: ['snowcap', 'ring', 'ringFront'],
    tint: 0xFFFFC2D9,
    glow: 0xFF9AD0FF,
    pScale: 0.42,
    pX: 0.45,
    pY: 0.6,
    flag: 'trans',
    hue: 40,
    sat: 1.4,
    bright: -0.2,
    seed: 12,
    frame: 0xFFFFFFFF,
    frameWidth: 0.03,
  );

  test('designs round-trip through JSON and design codes', () {
    expect(IconArt.fromJson(full.toJson()).toJson(), full.toJson());
    final code = iconDesignCode(full);
    expect(code, startsWith('prism-icon:'));
    expect(iconDesignFromCode(code)!.toJson(), full.toJson());
    expect(iconDesignFromCode('hello'), isNull);
    expect(iconDesignFromCode('prism-icon:!!!'), isNull);
  });

  test('saved designs are checked and kept in range', () {
    final a = IconArt.fromJson({
      'bg': 'lava',
      'scene': 'nope',
      'flag': 'nope',
      'trims': ['star', 'boom', 3],
      'pScale': 9,
      'pX': -3,
      'hue': 999,
      'sat': -1,
      'v': 40,
      'logo': 'sparkly',
    });
    expect(a.bg, 'linear');
    expect(a.scene, isNull);
    expect(a.flag, isNull);
    expect(a.trims, ['star']);
    expect(a.pScale, 0.8);
    expect(a.pX, 0.3);
    expect(a.hue, 180);
    expect(a.sat, 0);
    expect(a.v, 4);
    expect(a.logo, 'color');
    expect(IconArt.fromJson({'scene': 'flag.disability'}).scene, 'flag.disability');
  });

  test('copyWith can clear optional parts', () {
    final b = full.copyWith(scene: null, flag: null, tint: null, frame: null);
    expect(b.scene, isNull);
    expect(b.flag, isNull);
    expect(b.tint, isNull);
    expect(b.frame, isNull);
    expect(b.glow, full.glow);
    expect(full.copyWith().toJson(), full.toJson());
  });

  test('every option paints', () {
    _paint(full);
    _paint(full.copyWith(scene: null));
    _paint(full.copyWith(scene: 'flag.progress', trims: ['flagBeam']));
    for (final s in iconPrismStyles) {
      _paint(full.copyWith(logo: s));
    }
    final r = math.Random(3);
    for (var i = 0; i < 40; i++) {
      final a = randomIconDesign(r);
      expect(a.scene == null || iconScenes.contains(a.scene) || a.scene!.startsWith('flag.'), isTrue);
      for (final t in a.trims) {
        expect(iconTrims, contains(t));
      }
      _paint(a);
    }
  });

  testWidgets('the creator opens, switches modes and makes designs', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1200, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showPrismIconCreator(
                    context,
                    start: permanentIconDesigns[4].art,
                    startId: permanentIconDesigns[4].id,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Icon Creator'), findsOneWidget);
    final list = find.descendant(
      of: find.byKey(const ValueKey('iconCreatorList')),
      matching: find.byType(Scrollable),
    ).first;
    Future<void> show(Finder f, double dir) async {
      await t.scrollUntilVisible(f, 400 * dir, scrollable: list);
      await t.pump(const Duration(milliseconds: 50));
    }

    await show(find.byTooltip('Surprise me'), -1);
    await t.tap(find.byTooltip('Surprise me'));
    await t.pump(const Duration(milliseconds: 100));
    await show(find.text('Photo and emoji studio'), 1);
    expect(find.text('Use as app icon'), findsNothing, reason: 'changed from the built-in design');
    await show(find.byTooltip('Undo'), -1);
    await t.tap(find.byTooltip('Undo'));
    await t.pump(const Duration(milliseconds: 100));
    await show(find.text('Use as app icon'), 1);
    expect(find.text('Use as app icon'), findsOneWidget, reason: 'back to the built-in design');
    await show(find.text('Advanced'), -1);
    await t.tap(find.text('Advanced'));
    await t.pump(const Duration(milliseconds: 300));
    await show(find.text('Behind the Prism'), 1);
    await show(find.text('Hue'), 1);
    await show(find.text('Frame'), 1);
    expect(t.takeException(), isNull);
  });
}
