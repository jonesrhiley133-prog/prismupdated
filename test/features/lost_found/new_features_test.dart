import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting/front_tile.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/lost_found/lost_data.dart';
import 'package:prism_plurality/features/lost_found/lost_screen.dart';
import 'package:prism_plurality/features/music/hub/mx_data.dart';
import 'package:prism_plurality/features/music/hub/mx_theme_switch.dart';
import 'package:prism_plurality/features/music/models/music_models.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

import '../../helpers/fake_repositories.dart';

// Fictional data only.
final _now = DateTime(2026, 12, 23, 15);
TrackerRecord _rec(String id, String kind, {String title = '', String? parentId, String? memberId, DateTime? at, Map<String, Object?> fields = const {}}) {
  final t = at ?? _now;
  return TrackerRecord(id: id, kind: kind, title: title, parentId: parentId, memberId: memberId, occurredAt: t, createdAt: t, modifiedAt: t).withFields(fields);
}

final _ivy = Member(id: 'm1', name: 'Ivy', emoji: '🌿', createdAt: DateTime(2026));
final _oak = Member(id: 'm2', name: 'Oak', emoji: '🌳', createdAt: DateTime(2026));
final _old = Member(id: 'm3', name: 'Moss', createdAt: DateTime(2026), isActive: false);

FrontingSession _s(String id, String member, DateTime start, {bool sleep = false}) =>
    FrontingSession(id: id, memberId: member, startTime: start, sessionType: sleep ? SessionType.sleep : SessionType.normal);

final _records = [
  _rec('i1', LostKind.item, title: 'Keys', fields: {'emoji': '🔑'}),
  _rec('i2', LostKind.item, title: 'Meds', fields: {'emoji': '💊', 'missing': true}),
  _rec('i3', LostKind.item, title: 'Charger'),
  _rec('s1', LostKind.spot, parentId: 'i1', title: 'Blue bag, front pocket', memberId: 'm1', at: _now.subtract(const Duration(hours: 2))),
  _rec('s2', LostKind.spot, parentId: 'i1', title: 'Hook by the door', memberId: 'm2', at: _now.subtract(const Duration(days: 3))),
  _rec('s3', LostKind.spot, parentId: 'i2', title: 'Kitchen drawer', memberId: 'm2', at: _now.subtract(const Duration(days: 1))),
  _rec('s4', LostKind.spot, parentId: 'i3', title: 'blue bag, front pocket', at: _now.subtract(const Duration(days: 5))),
];

void main() {
  group('Lost & found', () {
    final items = [for (final r in _records.where((r) => r.kind == LostKind.item)) LostItem(r)];
    final spots = <String, List<LostSpot>>{};
    for (final r in _records.where((r) => r.kind == LostKind.spot)) {
      spots.putIfAbsent(r.parentId!, () => []).add(LostSpot(r));
    }
    for (final l in spots.values) {
      l.sort((a, b) => b.at.compareTo(a.at));
    }

    test('search finds things by name, by where they are, and by who left them', () {
      expect(searchLost(items, spots, 'key').map((i) => i.name), ['Keys']);
      expect(searchLost(items, spots, 'blue bag').map((i) => i.name), ['Keys', 'Charger']);
      expect(searchLost(items, spots, 'oak', names: {'m1': 'Ivy', 'm2': 'Oak'}).map((i) => i.name), ['Keys', 'Meds']);
      expect(searchLost(items, spots, 'kitchen drawer').map((i) => i.name), ['Meds']);
      expect(searchLost(items, spots, '  '), items);
      expect(searchLost(items, spots, 'umbrella'), isEmpty);
    });

    test('places used before are suggested, most used first, ignoring case', () {
      final all = [for (final l in spots.values) ...l];
      expect(knownLostPlaces(all).first.toLowerCase(), 'blue bag, front pocket');
      expect(knownLostPlaces(all), hasLength(3));
    });

    testWidgets('the page shows what is missing first, and where everything is', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(480, 1400);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            memberRepositoryProvider.overrideWithValue(FakeMemberRepository()..seed([_ivy, _oak])),
            trackerRecordsProvider.overrideWith((ref) => Stream.value(_records)),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: const [Locale('en')],
            builder: (context, c) => PrismToastHost(child: c!),
            home: const Scaffold(body: LostFoundView()),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('STILL LOOKING'), findsOneWidget);
      expect(find.text('Last seen: Kitchen drawer'), findsOneWidget);
      expect(find.text('📍 Blue bag, front pocket'), findsOneWidget);
      expect(find.textContaining('by Ivy'), findsOneWidget);
      expect(t.getTopLeft(find.text('Meds')).dy, lessThan(t.getTopLeft(find.text('Keys')).dy));

      await t.enterText(find.byType(TextField).first, 'charger');
      await t.pumpAndSettle();
      expect(find.text('Charger'), findsOneWidget);
      expect(find.text('Keys'), findsNothing);
    });
  });

  group('Quick Settings tile', () {
    test('shows who is fronting and offers them first, then others', () {
      final snap = frontTileSnapshot(
        active: [_s('a', 'm2', _now), _s('z', 'm1', _now, sleep: true)],
        candidates: [_ivy, _old, _oak],
        byId: {for (final m in [_ivy, _oak, _old]) m.id: m},
        replace: true,
        spanish: false,
      );
      expect(snap['fronting'], 'Oak');
      final members = (snap['members']! as List).cast<Map<String, Object?>>();
      expect(members.map((m) => m['name']), ['Oak', 'Ivy']);
      expect(members.first['fronting'], isTrue);
      expect(members.first['emoji'], '🌳');
    });

    test('in Spanish', () {
      final snap = frontTileSnapshot(active: const [], candidates: [_ivy], byId: {'m1': _ivy}, replace: false, spanish: true);
      expect(snap['label'], 'Al frente');
      expect(snap['fronting'], '');
    });
  });

  group('Theme songs on switch', () {
    test('only people who just started fronting count', () {
      final before = [_s('a', 'm1', _now.subtract(const Duration(hours: 1)))];
      final after = [...before, _s('b', 'm2', _now.subtract(const Duration(seconds: 20)))];
      expect(newFronters(before, after, now: _now), ['m2']);
      // Opening Prism (no previous state) or old sessions arriving don't.
      expect(newFronters(null, after, now: _now), isEmpty);
      expect(newFronters(const [], before, now: _now), isEmpty);
      // Sleep doesn't.
      expect(newFronters(before, [...before, _s('c', 'm2', _now, sleep: true)], now: _now), isEmpty);
    });

    test('picks the first new fronter who has a theme song', () {
      final lib = MusicLibrary(
        tracks: [
          Track(id: 't1', file: 'a.mp3', title: 'Sunrise Walk', artist: 'Sample Band', addedAt: DateTime(2026)),
          Track(id: 't2', file: 'b.mp3', title: 'Quiet Hours', addedAt: DateTime(2026)),
        ],
      );
      final profiles = {
        'm1': MusicProfile(_rec('p1', 'music.profile', memberId: 'm1', fields: {'theme': 't1', 'favs': ['t2', 'gone']})),
        'm2': MusicProfile(_rec('p2', 'music.profile', memberId: 'm2', fields: {'theme': 'missing'})),
      };
      final members = {'m1': _ivy, 'm2': _oak};
      final pick = themeFor(['m2', 'm1'], profiles, lib, members, withFavourites: true)!;
      expect(pick.member.name, 'Ivy');
      expect(pick.track.title, 'Sunrise Walk');
      expect(pick.queue, ['t1', 't2']);
      expect(themeFor(['m1'], profiles, lib, members)!.queue, ['t1']);
      expect(themeFor(['m2'], profiles, lib, members), isNull);
    });
  });
}
