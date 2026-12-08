import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/contact.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/contacts/providers/contact_providers.dart';
import 'package:prism_plurality/features/dissociation/dx_data.dart';
import 'package:prism_plurality/features/dissociation/dx_notifications.dart';
import 'package:prism_plurality/features/dissociation/dx_screen.dart';
import 'package:prism_plurality/features/dissociation/dx_timeline.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 12, 8, 15);

TrackerRecord _rec(
  String id,
  String kind,
  Map<String, Object?> fields, {
  DateTime? at,
  DateTime? end,
  bool private = false,
  String? body,
}) => TrackerRecord(
  id: id,
  kind: kind,
  title: '',
  body: body,
  occurredAt: at,
  endedAt: end,
  isPrivate: private,
  createdAt: at ?? _t0,
  modifiedAt: at ?? _t0,
).withFields(fields);

DxEntry _entry(
  String id, {
  required DateTime at,
  DateTime? end,
  List<String> exp = const ['dp.self'],
  String status = 'complete',
  Map<String, Object?> extra = const {},
  bool private = false,
}) => DxEntry(
  _rec(
    id,
    DxKind.entry,
    {'v': 1, 'status': status, 'exp': exp, ...extra},
    at: at,
    end: end,
    private: private,
  ),
);

DxSettings _settings(Map<String, Object?> f) => DxSettings(_rec('s', DxKind.settings, f));

void main() {
  group('entries', () {
    test('duration subtracts pauses and keeps running timers live', () {
      final e = _entry(
        'a',
        at: _t0,
        status: 'ongoing',
        extra: {
          'pauses': [
            DxPause(_t0.add(const Duration(minutes: 10)), _t0.add(const Duration(minutes: 25))).toJson(),
          ],
        },
      );
      expect(e.isOngoing, isTrue);
      expect(e.isPaused, isFalse);
      expect(e.durationAt(_t0.add(const Duration(minutes: 40))), const Duration(minutes: 25));
    });

    test('an open pause stops the clock', () {
      final e = _entry(
        'b',
        at: _t0,
        status: 'ongoing',
        extra: {
          'pauses': [DxPause(_t0.add(const Duration(minutes: 5)), null).toJson()],
        },
      );
      expect(e.isPaused, isTrue);
      expect(e.durationAt(_t0.add(const Duration(hours: 2))), const Duration(minutes: 5));
    });

    test('saved without an end time has no duration and is approximate', () {
      final e = _entry('c', at: _t0, extra: {'endC': 'unknown'});
      expect(e.durationAt(_t0.add(const Duration(hours: 1))), isNull);
      expect(e.isApproximate, isTrue);
    });

    test('labels fall back to the saved snapshot when a descriptor is gone', () {
      final e = _entry(
        'd',
        at: _t0,
        exp: ['c:gone'],
        extra: {
          'labels': {'c:gone': 'Glass wall'},
        },
      );
      expect(dxLabel('c:gone', const [], snapshot: e.labels), 'Glass wall');
      expect(dxLabel('dr.dreamlike', const []), 'Surroundings feel dreamlike');
    });

    test('unknown schema fields are read safely', () {
      final e = DxEntry(_rec('x', DxKind.entry, {'v': 99, 'exp': 'not a list', 'int': 'x', 'measures': 3}));
      expect(e.experiences, isEmpty);
      expect(e.intensity, isNull);
      expect(e.measures, isEmpty);
      expect(e.status, 'complete');
    });
  });

  group('templates', () {
    test('round trip keeps questions and renames', () {
      final t = DxTemplate.fromPreset(dxPresets.first).copyWith(
        name: 'Mine',
        renames: {'notes': 'Thoughts'},
        fields: const [DxField(id: 'q1', type: 'ynu', label: 'Did I eat?', inQuick: true)],
      );
      final back = DxTemplate.fromRecord(_rec('t1', DxKind.template, t.toFields()).copyWith(title: 'Mine'));
      expect(back.name, 'Mine');
      expect(back.sectionName('notes', false), 'Thoughts');
      expect(back.fields.single.label, 'Did I eat?');
      expect(back.fields.single.inQuick, isTrue);
    });

    test('there are sixteen starting points and a general default', () {
      expect(dxPresets.length, 16);
      expect(
        dxTemplateById([for (final p in dxPresets) DxTemplate.fromPreset(p)], 'missing').id,
        'preset:general',
      );
    });
  });

  group('summaries', () {
    test('days without entries stay empty, not zeroed into a score', () {
      final list = [
        _entry('1', at: _t0),
        _entry('2', at: _t0.subtract(const Duration(days: 2))),
        _entry('3', at: _t0.subtract(const Duration(days: 2, hours: 1))),
      ];
      final days = dxByDay(list, _t0);
      expect(days.length, 7);
      expect(days.last.$2.length, 1);
      expect(days[4].$2.length, 2);
      expect(days.where((d) => d.$2.isEmpty).length, 5);
    });

    test('counts each key once per entry', () {
      final c = dxCounts([
        ['a', 'a', 'b'],
        ['a'],
      ]);
      expect(c.first, ('a', 2));
      expect(c.last, ('b', 1));
    });

    test('filters respect privacy, drafts, archive and categories', () {
      final list = [
        _entry('1', at: _t0, exp: ['dr.dreamlike']),
        _entry('2', at: _t0, private: true),
        _entry('3', at: _t0, status: 'draft'),
        _entry('4', at: _t0, extra: {'archived': true}),
      ];
      expect(dxApplyFilter(list, const DxFilter(), showPrivate: false).map((e) => e.id), ['1']);
      expect(dxApplyFilter(list, const DxFilter(), showPrivate: true).map((e) => e.id), ['1', '2']);
      expect(
        dxApplyFilter(
          list,
          const DxFilter(showDrafts: true, showArchived: true),
          showPrivate: false,
        ).map((e) => e.id),
        ['1', '3', '4'],
      );
      expect(dxApplyFilter(list, const DxFilter(categories: {'dr'}), showPrivate: true).map((e) => e.id), [
        '1',
      ]);
    });
  });

  group('reminders', () {
    test('nothing is scheduled by default', () {
      expect(planDxReminders(DxSettings(null), _t0), isEmpty);
    });

    test('check-ins use discreet wording and skip quiet hours', () {
      final s = _settings({
        'nCheck': true,
        'nTimes': ['09:00', '23:00'],
        'qFrom': '22:00',
        'qTo': '07:00',
      });
      final plan = planDxReminders(s, _t0, days: 2);
      expect(plan, isNotEmpty);
      expect(plan.every((p) => p.at.hour == 9), isTrue);
      expect(plan.every((p) => !p.title.toLowerCase().contains('dissoc')), isTrue);
    });

    test('low-stimulation mode pauses reminders', () {
      final s = _settings({
        'nCheck': true,
        'nTimes': ['18:00'],
        'lowStim': true,
      });
      expect(planDxReminders(s, _t0), isEmpty);
    });

    test('quiet hours wrap past midnight', () {
      expect(dxInQuiet(DateTime(2026, 1, 1, 23, 30), '22:00', '07:00'), isTrue);
      expect(dxInQuiet(DateTime(2026, 1, 1, 6, 59), '22:00', '07:00'), isTrue);
      expect(dxInQuiet(DateTime(2026, 1, 1, 7), '22:00', '07:00'), isFalse);
    });
  });

  group('screen', () {
    Future<void> pump(
      WidgetTester tester,
      List<TrackerRecord> entries, {
      Size size = const Size(420, 900),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            for (final k in DxKind.all)
              trackerKindProvider(
                k,
              ).overrideWith((ref) => AsyncValue.data(k == DxKind.entry ? entries : const <TrackerRecord>[])),
            allMembersProvider.overrideWith((ref) => Stream.value(const <Member>[])),
            currentFronterProvider.overrideWith((ref) => Stream.value(null)),
            contactsProvider.overrideWith((ref) => Stream.value(const <Contact>[])),
            subsystemsProvider.overrideWithValue(const []),
            memberNamePreferDisplayProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DissociationScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    final sample = [
      for (var i = 0; i < 8; i++)
        _rec(
          'e$i',
          DxKind.entry,
          {
            'v': 1,
            'status': 'complete',
            'exp': [i.isEven ? 'dp.self' : 'cog.fog'],
            'int': (i % 5) + 1,
            'intL': 'Mild',
            'ctx': ['home'],
          },
          at: DateTime.now().subtract(Duration(days: i, hours: 2)),
          end: DateTime.now().subtract(Duration(days: i, hours: 1)),
        ),
    ];

    for (final size in const [Size(360, 800), Size(900, 1000)]) {
      testWidgets('every tab renders at ${size.width.toInt()} wide', (tester) async {
        await pump(tester, sample, size: size);
        expect(find.text('Dissociation'), findsWidgets);
        for (final label in ['Log Experience', 'Timeline', 'Insights', 'Grounding', 'Settings', 'Overview']) {
          await tester.ensureVisible(find.text(label).first);
          await tester.pump();
          await tester.tap(find.text(label).first);
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: label);
        }
      });
    }

    testWidgets('empty state never implies nothing happened', (tester) async {
      await pump(tester, const []);
      expect(find.textContaining('only means nothing was logged'), findsOneWidget);
    });
  });
}
