import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/repositories/entity_repository.dart';
import 'package:prism_plurality/features/journal/jx/jx_data.dart';
import 'package:prism_plurality/features/journal/jx/jx_dream_editor.dart';
import 'package:prism_plurality/features/journal/jx/jx_dreams.dart';
import 'package:prism_plurality/features/journal/jx/jx_library.dart';
import 'package:prism_plurality/features/journal/jx/jx_settings.dart';
import 'package:prism_plurality/features/journal/utils/journal_stats.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/domain/models/mood_entry.dart';

class _Repo implements EntityRepository<TrackerRecord> {
  final rows = <TrackerRecord>[];
  @override
  Stream<List<TrackerRecord>> watchAll() async* {
    yield [...rows];
  }

  @override
  Future<List<TrackerRecord>> getAll() async => [...rows];
  @override
  Future<TrackerRecord?> getById(String id) async => rows.where((r) => r.id == id).firstOrNull;
  @override
  Future<void> create(TrackerRecord item) async => rows.add(item);
  @override
  Future<void> update(TrackerRecord item) async => rows[rows.indexWhere((r) => r.id == item.id)] = item;
  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r.id == id);
}

TrackerRecord rec(
  String id,
  String kind, {
  String title = '',
  String body = '',
  DateTime? at,
  Map<String, Object?> fields = const {},
  String? memberId,
  List<String> tags = const [],
  bool isPrivate = false,
  bool isPinned = false,
}) {
  final t = at ?? DateTime(2026, 3, 4, 9);
  return TrackerRecord(
    id: id,
    kind: kind,
    title: title,
    body: body,
    data: fields.isEmpty ? null : jsonEncode(fields),
    occurredAt: t,
    memberId: memberId,
    tags: tags,
    isPrivate: isPrivate,
    isPinned: isPinned,
    createdAt: t,
    modifiedAt: t,
  );
}

typedef _H = ({ProviderContainer c, _Repo repo, Future<void> Function() refresh, JxActions a});

_H _harness() {
  final repo = _Repo();
  final c = ProviderContainer(overrides: [trackerRecordRepositoryProvider.overrideWithValue(repo)]);
  c.listen(trackerRecordsProvider, (_, _) {});
  Future<void> refresh() async {
    c.invalidate(trackerRecordsProvider);
    await c.read(trackerRecordsProvider.future);
  }

  return (c: c, repo: repo, refresh: refresh, a: c.read(jxActionsProvider));
}

void main() {
  group('library content', () {
    test('counts the spec asks for', () {
      expect(jxEntryTypes.length, greaterThanOrEqualTo(30));
      expect(jxBuiltinTemplates.length, greaterThanOrEqualTo(50));
      expect(jxBuiltinPrompts.length, greaterThanOrEqualTo(200));
      expect(jxPromptCategories.length, greaterThanOrEqualTo(18));
      expect(jxBannerPresets.length, greaterThanOrEqualTo(30));
      expect(JxLayout.values.length, 10);
      expect(jxJournalActions.length, 12);
      expect(jxDreamActions.length, 10);
      expect(jxDreamClasses.length, greaterThanOrEqualTo(21));
      expect(jxDreamCharacteristics.length, greaterThanOrEqualTo(13));
      expect(jxEmotionPhases.map((e) => e.id), ['before', 'during', 'after', 'later']);
    });

    test('ids are unique', () {
      Set<String> ids(Iterable<String> l) {
        final s = l.toSet();
        expect(s.length, l.length);
        return s;
      }

      ids(jxBuiltinTemplates.map((t) => t.id));
      ids(jxBuiltinPrompts.map((p) => p.id));
      ids(jxEntryTypes.map((t) => t.id));
      ids(jxDreamClasses.map((t) => t.id));
      ids(jxBannerPresets.map((t) => t.id));
    });

    test('every prompt belongs to a known category', () {
      final cats = jxPromptCategories.map((c) => c.id).toSet();
      for (final p in jxBuiltinPrompts) {
        expect(cats, contains(p.category), reason: p.id);
      }
      expect(jxBuiltinPrompts.where((p) => p.category == 'dreams'), isNotEmpty);
    });

    test('the first dream classes keep the old type ids', () {
      expect(jxDreamClasses.take(7).map((c) => c.id), [
        'vivid',
        'lucid',
        'nightmare',
        'recurring',
        'fragment',
        'shared',
        'calm',
      ]);
    });
  });

  group('migration of older records', () {
    test('old journal entries read without changes', () {
      final e = JxEntry(
        rec(
          'a',
          JxKind.entry,
          title: 'Old',
          body: 'Hello there',
          memberId: 'm1',
          fields: {'mood': 4, 'category': 'c1'},
        ),
      );
      expect(e.authors, ['m1']);
      expect(e.mood, 4);
      expect(e.category, 'c1');
      expect(e.draft, isFalse);
      expect(e.deleted, isFalse);
      expect(e.words, 3); // title + body
    });

    test('old dreams map types, emotions, lucidity and symbols', () {
      final d = JxDream(
        rec(
          'd',
          JxKind.dream,
          body: 'A house by the sea',
          fields: {
            'types': ['lucid', 'nightmare'],
            'emotions': ['fear', 'wonder'],
            'lucidity': 4,
            'symbols': ['key', 'door'],
            'members': ['m2'],
            'reflection': 'Old notes',
          },
        ),
      );
      expect(d.classes, containsAll(['lucid', 'nightmare']));
      expect(d.emotionPhases['during'], ['fear', 'wonder']);
      expect(d.chars['lucidity'], 4);
      expect(d.symbolWords, ['key', 'door']);
      expect(d.appearing, ['m2']);
      expect(d.legacyReflection, 'Old notes');
      expect(d.isLucid, isTrue);
      expect(d.isNightmare, isTrue);
    });

    test('journal stats ignore drafts, archived and deleted entries', () {
      final now = DateTime(2026, 3, 4, 12);
      final all = [
        rec('1', JxKind.entry, body: 'a'),
        rec('2', JxKind.entry, body: 'b', fields: {'draft': true}),
        rec('3', JxKind.entry, body: 'c', fields: {'archived': true}),
        rec('4', JxKind.entry, body: 'd', fields: {'deletedAt': '2026-03-01T00:00:00Z'}),
      ];
      expect(JournalStats.of(all, now).total, 1);
    });
  });

  group('inline media and text', () {
    test('media tags survive and are counted', () {
      final tag = jxMediaTag('Img:ABC/1');
      final e = JxEntry(
        rec(
          'a',
          JxKind.entry,
          body: 'Look $tag here',
          fields: {
            'media': ['x'],
          },
        ),
      );
      expect(e.inlineMedia, ['Img:ABC/1']);
      expect(e.allMedia, containsAll(['x', 'Img:ABC/1']));
      expect(e.words, 2);
      expect(jxPlain('**bold** ==hl== $tag'), isNot(contains('prism-media')));
    });
  });

  group('filters, search and sort', () {
    final list = [
      JxEntry(
        rec(
          '1',
          JxKind.entry,
          title: 'Beach day',
          body: 'sand and sun',
          memberId: 'a',
          tags: ['summer'],
          at: DateTime(2026, 1, 2),
          fields: {'mood': 5, 'type': 'journal'},
        ),
      ),
      JxEntry(
        rec(
          '2',
          JxKind.entry,
          title: 'Rain',
          body: 'grey sky, stayed in',
          memberId: 'b',
          at: DateTime(2026, 2, 3),
          fields: {'fav': true, 'type': 'vent'},
        ),
      ),
      JxEntry(
        rec(
          '3',
          JxKind.entry,
          title: 'Anon',
          body: 'quiet thoughts',
          at: DateTime(2026, 3, 4),
          fields: {'anon': true},
          isPrivate: true,
        ),
      ),
      JxEntry(
        rec(
          '4',
          JxKind.entry,
          title: 'Zed',
          body: 'a much longer entry with many words in it',
          memberId: 'a',
          at: DateTime(2025, 12, 1),
          isPinned: true,
        ),
      ),
    ];

    test('headmates, anonymous, favorites and private', () {
      expect(list.where(JxFilter(members: {'a'}).matches).map((e) => e.id), ['1', '4']);
      expect(list.where(JxFilter(members: {'__anon'}).matches).map((e) => e.id), ['3']);
      expect(list.where(const JxFilter(favorites: true).matches).map((e) => e.id), ['2']);
      expect(list.where(const JxFilter(privateOnly: true).matches).map((e) => e.id), ['3']);
      expect(list.where(JxFilter(types: {'vent'}).matches).map((e) => e.id), ['2']);
      expect(list.where(JxFilter(moods: {5}).matches).map((e) => e.id), ['1']);
      expect(list.where(JxFilter(tags: {'summer'}).matches).map((e) => e.id), ['1']);
    });

    test('date range', () {
      final f = JxFilter(from: DateTime(2026, 1, 15), to: DateTime(2026, 2, 28));
      expect(list.where(f.matches).map((e) => e.id), ['2']);
    });

    test('phrases, exclusions and author names', () {
      expect(list.where(const JxFilter(query: '"grey sky"').matches).map((e) => e.id), ['2']);
      expect(list.where(const JxFilter(query: 'sky -rain').matches), isEmpty);
      expect(
        list.where((e) => const JxFilter(query: 'alex').matches(e, names: {'a': 'Alex'})).map((e) => e.id),
        ['1', '4'],
      );
    });

    test('filters round-trip through JSON for saved filters', () {
      final f = JxFilter(query: 'x', members: {'a'}, moods: {3}, favorites: true, from: DateTime(2026, 1, 1));
      final back = JxFilter.fromJson(jsonDecode(jsonEncode(f.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), f.toJson());
    });

    test('sorts', () {
      expect(jxSort(list, JxSort.newest).map((e) => e.id), ['4', '3', '2', '1']); // pinned first
      expect(jxSort(list, JxSort.oldest).map((e) => e.id).skip(1), ['1', '2', '3']);
      expect(jxSort(list, JxSort.alpha).first.id, '3');
      expect(jxSort(list, JxSort.longest).first.id, '4');
      expect(jxByMonth(jxSort(list, JxSort.newest).skip(1).toList()).length, 3);
    });

    test('On This Day skips private and opted-out entries', () {
      final now = DateTime(2027, 1, 2);
      final e = [
        JxEntry(rec('a', JxKind.entry, at: DateTime(2026, 1, 2))),
        JxEntry(rec('b', JxKind.entry, at: DateTime(2025, 1, 2), isPrivate: true)),
        JxEntry(rec('c', JxKind.entry, at: DateTime(2024, 1, 2), fields: {'noResurface': true})),
        JxEntry(rec('d', JxKind.entry, at: DateTime(2027, 1, 2))),
      ];
      expect(jxOnThisDay(e, now).map((x) => x.id), ['a']);
    });

    test('daily prompt is stable and respects hidden categories', () {
      final s = JxSettings(
        rec(
          's',
          JxKind.settings,
          fields: {
            'hidePromptCats': ['dreams'],
          },
        ),
      );
      final a = jxDailyPrompt(jxBuiltinPrompts, DateTime(2026, 5, 5), s);
      final b = jxDailyPrompt(jxBuiltinPrompts, DateTime(2026, 5, 5, 23), s);
      expect(a, isNotNull);
      expect(a!.id, b!.id);
      for (var d = 1; d < 40; d++) {
        expect(jxDailyPrompt(jxBuiltinPrompts, DateTime(2026, 1, d), s)!.category, isNot('dreams'));
      }
    });
  });

  group('settings', () {
    test('per-headmate overrides win over system values', () {
      final r = rec(
        's',
        JxKind.settings,
        fields: {
          'layout': 'gallery',
          'per': {
            'm1': {'layout': 'compact'},
          },
        },
      );
      expect(JxSettings(r).layout, JxLayout.gallery);
      expect(JxSettings(r, memberId: 'm1').layout, JxLayout.compact);
      expect(JxSettings(r, memberId: 'm2').layout, JxLayout.gallery);
    });

    test('low-light mode follows the setting and night hours', () {
      final off = JxSettings(null);
      final auto = JxSettings(rec('s', JxKind.settings, fields: {'autoLowLight': true}));
      expect(jxLowLightNow(off, DateTime(2026, 1, 1, 23)), isFalse);
      expect(jxLowLightNow(auto, DateTime(2026, 1, 1, 23)), isTrue);
      expect(jxLowLightNow(auto, DateTime(2026, 1, 1, 13)), isFalse);
    });

    test('saveSettings stores and clears headmate overrides', () async {
      final h = _harness();
      await h.a.saveSettings({'layout': 'diary'});
      await h.refresh();
      await h.a.saveSettings({'layout': 'gallery'}, memberId: 'm1');
      await h.refresh();
      final r = h.c.read(jxSettingsRecordProvider);
      expect(JxSettings(r).layout, JxLayout.diary);
      expect(JxSettings(r, memberId: 'm1').layout, JxLayout.gallery);
      await h.a.saveSettings({'layout': null}, memberId: 'm1');
      await h.refresh();
      expect(h.c.read(jxSettingsRecordProvider)!.fields['per'], isNull);
    });
  });

  group('entries: drafts, trash, versions, duplicates', () {
    test('drafts and deleted entries are kept out of the main list', () async {
      final h = _harness();
      await h.a.createEntry(title: 'Published', body: 'x');
      await h.a.createEntry(title: 'Draft', body: 'y', fields: {'draft': true});
      await h.refresh();
      expect(h.c.read(jxEntriesProvider).map((e) => e.title), ['Published']);
      expect(h.c.read(jxDraftsProvider).map((e) => e.title), ['Draft']);

      final pub = h.c.read(jxEntriesProvider).single;
      await h.a.trash(pub.r);
      await h.refresh();
      expect(h.c.read(jxEntriesProvider), isEmpty);
      expect(h.c.read(jxDeletedProvider).single.title, 'Published');
      await h.a.restore(h.c.read(jxDeletedProvider).single.r);
      await h.refresh();
      expect(h.c.read(jxEntriesProvider).single.title, 'Published');
    });

    test('expired trash is purged, recent trash is kept', () async {
      final h = _harness();
      h.repo.rows
        ..add(rec('old', JxKind.entry, fields: {'deletedAt': '2026-01-01T00:00:00Z'}))
        ..add(rec('new', JxKind.entry, fields: {'deletedAt': '2026-03-01T00:00:00Z'}));
      await h.refresh();
      final n = await h.a.purgeExpired(now: DateTime.utc(2026, 3, 10));
      expect(n, 1);
      expect(h.repo.rows.map((r) => r.id), ['new']);
    });

    test('saving keeps versions within the limit and restore works', () async {
      final h = _harness();
      var r = await h.a.createEntry(title: 'v1', body: 'one');
      for (final b in ['two', 'three', 'four']) {
        await h.refresh();
        final cur = h.repo.rows.firstWhere((x) => x.id == r.id);
        await h.a.saveEntry(cur, cur.copyWith(body: b), keep: 2);
      }
      await h.refresh();
      r = h.repo.rows.firstWhere((x) => x.id == r.id);
      final e = JxEntry(r);
      expect(e.body, 'four');
      expect(e.history.length, 2);
      await h.a.restoreVersion(r, e.history.last);
      await h.refresh();
      expect(h.repo.rows.firstWhere((x) => x.id == r.id).body, e.history.last.body);
    });

    test('duplicate copies content without history or trash flags', () async {
      final h = _harness();
      final r = await h.a.createEntry(title: 'Orig', body: 'text', fields: {'mood': 2});
      final d = await h.a.duplicate(r);
      expect(d.id, isNot(r.id));
      expect(d.title, 'Orig (copy)');
      expect(JxEntry(d).mood, 2);
      expect(d.fields.containsKey('history'), isFalse);
    });
  });

  group('collections and library', () {
    test('deleting a collection strips references and re-parents children', () async {
      final h = _harness();
      final parent = await h.a.createItem(JxKind.collection, 'Parent');
      final child = await h.a.createItem(JxKind.collection, 'Child', parentId: parent.id);
      final e = await h.a.createEntry(
        title: 'E',
        fields: {
          'collections': [parent.id, 'other'],
        },
      );
      await h.refresh();
      await h.a.deleteItem(JxKind.collection, parent.id);
      await h.refresh();
      expect(JxEntry(h.repo.rows.firstWhere((r) => r.id == e.id)).collections, ['other']);
      expect(h.repo.rows.firstWhere((r) => r.id == child.id).parentId, isNull);
    });
  });

  group('dreams', () {
    test('connections are only made when asked, both ways', () async {
      final h = _harness();
      await h.a.createDream(
        title: 'A',
        fields: {
          'symRefs': ['s1', 's2'],
        },
      );
      await h.a.createDream(
        title: 'B',
        fields: {
          'symRefs': ['s1', 's2'],
        },
      );
      await h.a.createDream(
        title: 'C',
        fields: {
          'symRefs': ['s1'],
        },
      );
      await h.refresh();
      final dreams = h.c.read(jxDreamsProvider);
      final a = dreams.firstWhere((d) => d.title == 'A');
      final sug = jxDreamSuggestions(a, dreams);
      expect(sug.map((s) => s.$1.title), ['B']);
      // Suggesting changes nothing.
      expect(h.c.read(jxDreamsProvider).every((d) => d.connections.isEmpty), isTrue);
      await h.a.connectDreams(a, sug.single.$1);
      await h.refresh();
      final after = h.c.read(jxDreamsProvider);
      expect(after.firstWhere((d) => d.title == 'A').connections, hasLength(1));
      expect(after.firstWhere((d) => d.title == 'B').connections, hasLength(1));
      expect(jxDreamSuggestions(after.firstWhere((d) => d.title == 'A'), after), isEmpty);
    });

    test('library lookups include scene places', () {
      final d = JxDream(
        rec(
          'd',
          JxKind.dream,
          fields: {
            'scenes': [
              {'id': 's', 'title': 'Hall', 'text': '', 'place': 'p1'},
            ],
            'orderU': true,
          },
        ),
      );
      expect(d.scenes.single.place, 'p1');
      expect(d.orderUncertain, isTrue);
      expect(jxDreamsFor(JxKind.dreamPlace, 'p1', [d]), [d]);
      expect(jxDreamsFor(JxKind.dreamSymbol, 'p1', [d]), isEmpty);
    });

    test('insights are counts only', () {
      final ds = [
        JxDream(
          rec(
            '1',
            JxKind.dream,
            fields: {
              'classes': ['lucid'],
              'emo': {
                'during': ['joy'],
              },
              'themes': ['flying'],
            },
          ),
        ),
        JxDream(
          rec(
            '2',
            JxKind.dream,
            fields: {
              'classes': ['nightmare'],
              'emo': {
                'after': ['fear', 'joy'],
              },
              'themes': ['flying'],
            },
          ),
        ),
      ];
      final i = JxDreamInsights.of(ds);
      expect(i.total, 2);
      expect(i.lucid, 1);
      expect(i.nightmares, 1);
      expect(i.emotions['joy'], 2);
      expect(i.themes['flying'], 2);
    });

    test('quick-item names have a fallback emoji per kind', () {
      expect(jxKindEmoji(JxKind.dreamPerson), '👤');
      expect(jxKindEmoji('unknown'), '•');
    });
  });

  group('reflections', () {
    test('a reflection links to several entries without changing them', () async {
      final h = _harness();
      final a = await h.a.createEntry(title: 'A');
      final b = await h.a.createEntry(title: 'B');
      await h.refresh();
      final before = [for (final r in h.repo.rows) r.data];
      await h.a.addReflection(kind: 'entry', body: 'Both of these', links: [a.id, b.id]);
      await h.refresh();
      expect(h.c.read(jxReflectionsProvider).single.links, [a.id, b.id]);
      expect([for (final r in h.repo.rows.where((r) => r.kind == JxKind.entry)) r.data], before);
    });
  });

  group('export and import', () {
    final entries = [
      JxEntry(rec('e1', JxKind.entry, title: 'Hello', body: 'World ${jxMediaTag('m1')}', memberId: 'a')),
    ];
    final dreams = [JxDream(rec('d1', JxKind.dream, title: 'Sea', body: 'Waves'))];

    test('every text format contains the content', () {
      for (final f in ['txt', 'md', 'html', 'json', 'native']) {
        final out = jxExport(entries, f, dreams: dreams, names: {'a': 'Alex'});
        expect(out, contains('Hello'), reason: f);
        expect(out, contains('Sea'), reason: f);
      }
      expect(jxExport(entries, 'txt'), contains('(media)'));
      expect(jxExport(entries, 'md'), contains('# Hello'));
      expect(jxExport(entries, 'html'), contains('<html'));
    });

    test('native import restores records and never duplicates', () async {
      final native = jxExport(entries, 'native', dreams: dreams);
      final h = _harness();
      expect(await h.a.importNative(native), 2);
      await h.refresh();
      expect(await h.a.importNative(native), 0);
      expect(h.repo.rows.length, 2);
    });

    test('native import rejects other files', () async {
      final h = _harness();
      expect(() => h.a.importNative('{"format":"other"}'), throwsFormatException);
    });

    test('markdown import takes the heading as title', () async {
      final h = _harness();
      final r = await h.a.importText('# My day\n\nIt was fine.');
      expect(r.title, 'My day');
      expect(r.body, 'It was fine.');
    });
  });

  group('mood integration', () {
    test('only nearby check-ins from the same author are offered', () {
      MoodEntry m(String id, DateTime at, String? who) =>
          MoodEntry(id: id, memberId: who, recordedAt: at, createdAt: at, modifiedAt: at);
      final at = DateTime(2026, 3, 4, 12);
      final all = [
        m('near', at.add(const Duration(minutes: 30)), 'a'),
        m('far', at.add(const Duration(hours: 5)), 'a'),
        m('other', at, 'b'),
        m('system', at, null),
      ];
      expect(jxNearbyMoods(all, at, memberId: 'a').map((x) => x.id), ['near', 'system']);
    });
  });
}
