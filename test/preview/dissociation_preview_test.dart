import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_screen.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/theme/app_theme.dart';

// Fictional preview data only.
class _T extends TrackerNotifier {
  @override
  Future<void> save(TrackerRecord record, {DateTime? now}) async {}
}

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

final _now = DateTime.now();
DateTime _at(int daysAgo, int h, int m, [int s = 0]) =>
    DateTime(_now.year, _now.month, _now.day - daysAgo, h, m, s);

TrackerRecord _r(
  String id,
  String kind,
  Map<String, Object?> f, {
  String title = '',
  String? body,
  DateTime? at,
  DateTime? end,
  List<String> tags = const [],
  bool pin = false,
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  body: body,
  occurredAt: at,
  endedAt: end,
  tags: tags,
  isPinned: pin,
  createdAt: _now,
  modifiedAt: _now,
).withFields(f);

void main() {
  testWidgets('dissociation', (t) async {
    await t.runAsync(() async {
      const m = '/opt/flutter-sdk/flutter/bin/cache/artifacts/material_fonts';
      await _font('Roboto', ['$m/Roboto-Regular.ttf', '$m/Roboto-Bold.ttf']);
      await _font('NotoColorEmoji', ['assets/fonts/NotoColorEmoji.ttf']);
      await _font('MaterialIcons', ['$m/MaterialIcons-Regular.otf']);
    });
    final members = [
      Member(id: 'm1', name: 'Sol', emoji: '☀️', createdAt: _now),
      Member(id: 'm2', name: 'Wren', emoji: '🐦', createdAt: _now),
    ];
    Map<String, Object?> e(
      List<String> exp,
      int intensity,
      String label, {
      List<String> ctx = const [],
      List<String> who = const [],
      Map<String, double>? measures,
      String mode = 'quick',
    }) => {
      'v': 1,
      'mode': mode,
      'status': 'complete',
      'exp': exp,
      'int': intensity,
      'intL': label,
      'scale': 'labels',
      if (ctx.isNotEmpty) 'ctx': ctx,
      if (who.isNotEmpty) 'who': who.length > 1 ? 'multi' : 'single',
      if (who.isNotEmpty) 'members': who,
      'measures': ?measures,
    };
    final entries = [
      _r('o1', DxKind.entry, {
        'v': 1,
        'mode': 'ongoing',
        'status': 'ongoing',
        'exp': ['dr.dreamlike'],
      }, at: _now.subtract(const Duration(minutes: 23))),
      _r(
        'e1',
        DxKind.entry,
        e(
          ['dp.self', 'cog.fog'],
          3,
          'Moderate',
          ctx: ['school', 'tired'],
          who: ['m2'],
          mode: 'detailed',
          measures: {'distress': 4, 'presence': 3},
        ),
        at: _at(0, 10, 15),
        end: _at(0, 10, 55),
        body: 'Lecture hall felt far away.',
      ),
      _r('e2', DxKind.entry, e(['gen.off'], 2, 'Mild'), at: _at(1, 21, 5)),
      _r(
        'e3',
        DxKind.entry,
        {
          ...e(['mem.time'], 4, 'Strong', who: ['m1']),
          'startC': 'approx',
          'mode': 'retro',
        },
        at: _at(2, 16, 0),
        end: _at(2, 17, 30),
      ),
      _r(
        'e4',
        DxKind.entry,
        e(['dr.foggy', 'sen.overload'], 3, 'Moderate', ctx: ['crowd', 'loud']),
        at: _at(4, 13, 40),
        end: _at(4, 14, 10),
      ),
      _r('e5', DxKind.entry, e(['emo.numb'], 2, 'Mild', who: ['m1', 'm2']), at: _at(5, 19, 20)),
      _r(
        'e6',
        DxKind.entry,
        e(['dp.self'], 1, 'Barely noticeable', ctx: ['home']),
        at: _at(8, 8, 30),
        end: _at(8, 8, 45),
      ),
      _r('d1', DxKind.entry, {'v': 1, 'mode': 'quick', 'status': 'draft', 'later': true}, at: _at(3, 22, 10)),
    ];
    final records = <String, List<TrackerRecord>>{
      DxKind.entry: entries,
      DxKind.settings: [
        _r('s', DxKind.settings, {
          'note': 'You’ve felt this before, and it passed. Feet on the floor, look for something blue.',
          'autoFronter': true,
        }),
      ],
      DxKind.grounding: [
        _r(
          'g1',
          DxKind.grounding,
          {
            'group': 'soothing',
            'steps': ['Hold the smooth stone.', 'Notice its weight and temperature.'],
            'color': 0xFF7FB7A4,
          },
          title: 'Pocket stone',
          body: 'The grey stone from the beach trip.',
        ),
      ],
      DxKind.template: [
        _r(
          't1',
          DxKind.template,
          DxTemplate.fromPreset(dxPresets[1]).copyWith(name: 'After class').toFields(),
          title: 'After class',
        ),
      ],
    };
    final c = ProviderContainer(
      overrides: [
        trackerNotifierProvider.overrideWith(_T.new),
        trackerKindProvider.overrideWith((ref, k) => AsyncValue.data(records[k] ?? const <TrackerRecord>[])),
        allMembersProvider.overrideWith((ref) => Stream.value(members)),
        activeMemberListProvider.overrideWith((ref) => Stream.value(members)),
        memberNamePreferDisplayProvider.overrideWithValue(false),
        currentFronterProvider.overrideWith((ref) => Stream.value(members[1])),
        contactsProvider.overrideWith((ref) => Stream.value(const <Contact>[])),
        subsystemsProvider.overrideWithValue(const []),
      ],
    );
    t.view.devicePixelRatio = 1;
    final key = GlobalKey();
    final base = AppTheme.dark(accentColor: const Color(0xFF8FA8FF));
    final theme = base.copyWith(
      scaffoldBackgroundColor: const Color(0xFF10162E),
      colorScheme: base.colorScheme.copyWith(
        surface: const Color(0xFF10162E),
        surfaceContainerLow: const Color(0xFF161D3A),
        surfaceContainer: const Color(0xFF1A2244),
        surfaceContainerHigh: const Color(0xFF1F2850),
        surfaceContainerHighest: const Color(0xFF26305C),
      ),
      textTheme: base.textTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoColorEmoji']),
    );
    Widget app(Widget home) => UncontrolledProviderScope(
      container: c,
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    Future<void> shot(String n, double h) async {
      t.view.physicalSize = Size(430, h);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.5);
        File(
          '.preview/$n.png',
        ).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }

    Directory('.preview').createSync();
    final pages = {
      'overview': 2600.0,
      'log': 1500.0,
      'timeline': 1500.0,
      'insights': 2600.0,
      'grounding': 2000.0,
      'settings': 4200.0,
    };
    for (final e in pages.entries) {
      t.view.physicalSize = Size(430, e.value);
      await t.pumpWidget(app(DissociationScreen(key: ValueKey(e.key), initialTab: e.key)));
      await shot('dx_${e.key}', e.value);
    }
    t.view.physicalSize = const Size(430, 1700);
    await t.pumpWidget(app(const DissociationScreen(key: ValueKey('q'), initialTab: 'overview')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byTooltip('Quick log'));
    await shot('dx_quicklog', 1700);
    t.view.physicalSize = const Size(430, 2200);
    await t.pumpWidget(app(const DissociationScreen(key: ValueKey('d'), initialTab: 'log')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Detailed log').first);
    await shot('dx_detailed', 2200);
  });
}
