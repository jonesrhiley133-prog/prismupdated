import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/providers/notes_providers.dart';
import 'package:prism_plurality/features/notes/hub/notes_data.dart';
import 'package:prism_plurality/features/notes/hub/notes_notifications.dart';
import 'package:prism_plurality/features/notes/hub/notes_templates.dart';
import 'package:prism_plurality/features/notes/studio/note_blocks.dart';
import 'package:prism_plurality/features/notes/studio/notes_io.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';
import 'package:prism_plurality/features/notes/views/notes_workspace.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

final _now = DateTime.now();

Note _note(String id, String title, String body, {String? member, int hoursAgo = 1}) => Note(
  id: id,
  title: title,
  body: body,
  memberId: member,
  date: _now,
  createdAt: _now.subtract(Duration(hours: hoursAgo + 5)),
  modifiedAt: _now.subtract(Duration(hours: hoursAgo)),
);

TrackerRecord _rec(String id, String kind, {String title = '', Map<String, Object?> f = const {}}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  data: jsonEncode(f),
  createdAt: _now.subtract(const Duration(days: 2)),
  modifiedAt: _now,
);

final _notes = [
  _note('n1', 'Garden plans', 'Spring ideas\n- [ ] Buy seeds\n- [x] Clear the bed\n#garden', member: 'm-ivy'),
  _note('n2', 'Reading list', 'Books to try. See [[Garden plans]].', member: 'm-oak', hoursAgo: 3),
  _note('n3', 'Old draft', 'Something to throw away', hoursAgo: 30),
  _note('n4', 'Quiet thoughts', 'Just for me', member: 'm-ivy', hoursAgo: 8),
];

final _folders = [
  _rec('f-home', TrackerKind.noteFolder, title: 'Home', f: {'icon': 'house'}),
  _rec('f-yard', TrackerKind.noteFolder, title: 'Yard', f: {'parent': 'f-home'}),
  _rec('f-smart', TrackerKind.noteFolder, title: 'Has a list', f: {'smart': {'checklist': true}}),
];

List<TrackerRecord> _meta({String? layout}) => [
  _rec('mt1', TrackerKind.noteMeta, f: {
    NoteField.noteId: 'n1',
    NoteField.pinned: true,
    NoteField.folder: 'f-yard',
    NoteField.tags: ['garden'],
    NoteField.reminder: _now.add(const Duration(days: 1)).toIso8601String(),
  }),
  _rec('mt2', TrackerKind.noteMeta, f: {NoteField.noteId: 'n2', NoteField.favorite: true, NoteField.notebook: 'b1'}),
  _rec('mt3', TrackerKind.noteMeta, f: {NoteField.noteId: 'n3', NoteField.trashed: _now.subtract(const Duration(days: 40)).toIso8601String()}),
  _rec('mt4', TrackerKind.noteMeta, f: {NoteField.noteId: 'n4', NoteField.shared: false, NoteField.personalFor: 'm-ivy',
    NoteField.reminder: _now.add(const Duration(hours: 5)).toIso8601String()}),
  _rec('b1', TrackerKind.noteNotebook, title: 'Book club'),
  ..._folders,
  if (layout != null) _rec('s', TrackerKind.notesSettings, f: {'layouts': {for (final p in NoteCollection.builtIn) p: layout}, 'showMap': true}),
];

final _members = [
  Member(id: 'm-ivy', name: 'Ivy', emoji: '🌿', createdAt: DateTime(2024)),
  Member(id: 'm-oak', name: 'Oak', emoji: '🌳', createdAt: DateTime(2024)),
];

List<Override> _overrides({String? layout}) => [
  trackerRecordsProvider.overrideWith((ref) => Stream.value(_meta(layout: layout))),
  allNotesProvider.overrideWith((ref) => Stream.value(_notes)),
  allMembersProvider.overrideWith((ref) => Stream.value(_members)),
  allMemberListProvider.overrideWith((ref) => Stream.value(_members)),
  userVisibleMembersProvider.overrideWithValue(AsyncValue.data(_members)),
  userVisibleMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  primaryFronterIdProvider.overrideWithValue(null),
];

Widget _app(Widget child, {String? layout}) => ProviderScope(
  overrides: _overrides(layout: layout),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, c) => PrismToastHost(child: c!),
    home: Scaffold(body: child),
  ),
);

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<NoteView> _views() {
  final meta = {for (final r in _meta()) if (r.kind == TrackerKind.noteMeta) r.str(NoteField.noteId)!: r};
  return [for (final n in _notes) NoteView(n, meta[n.id])];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  group('note helpers', () {
    test('checklists, links and inline tags are read from the text', () {
      final v = _views().first;
      expect(v.checklist.total, 2);
      expect(v.checklist.done, 1);
      expect(toggleChecklistItem(v.note.body, 0), contains('- [x] Buy seeds'));
      expect(wikiLinks(_notes[1].body), ['Garden plans']);
      expect(inlineTags(_notes[0].body), contains('garden'));
      expect(notePreview('See [[Garden plans]] and [site](https://example.com)'), 'See Garden plans and site');
    });

    test('backlinks, folders and smart folders', () {
      final views = _views();
      expect(backlinksTo(views, views.first).map((v) => v.id), ['n2']);
      expect(resolveLink(views, 'garden PLANS')?.id, 'n1');
      final folders = [for (final r in _folders) NoteFolder(r)];
      expect(folderSubtree(folders, 'f-home'), {'f-home', 'f-yard'});
      expect(folderPath(folders, 'f-yard'), ['Home', 'Yard']);
      expect(matchesSmart(views.first, {'checklist': true}, _now), isTrue);
      expect(matchesSmart(views[1], {'checklist': true}, _now), isFalse);
    });

    test('meta never touches the note itself; personal notes stay personal', () {
      final views = _views();
      expect(views[3].shared, isFalse);
      expect(views[3].personalFor, 'm-ivy');
      expect(views[0].shared, isTrue);
      expect(views[2].inTrash, isTrue);
      expect(views[0].note.body, _notes[0].body);
    });

    test('reminders: future, live notes only; personal text is hidden', () {
      final plan = planNoteReminders(_views(), _now);
      expect(plan.length, 2);
      expect(plan.first.at.isBefore(plan.last.at), isTrue);
      final personal = plan.first;
      expect(personal.title, 'Note reminder');
      expect(personal.body, isNot(contains('Just for me')));
      expect(plan.last.title, 'Garden plans');
    });

    test('there are 60 templates across 6 categories and they fill in', () {
      expect(noteTemplates.length, 60);
      expect(NoteTemplateCategory.all.length, 6);
      for (final c in NoteTemplateCategory.all) {
        expect(noteTemplates.where((t) => t.category == c), isNotEmpty, reason: c);
      }
      expect(noteTemplates.map((t) => t.id).toSet().length, noteTemplates.length);
      for (final t in noteTemplates) {
        expect(t.fill(_now).contains('{{'), isFalse, reason: t.id);
      }
    });

    test('exports carry the text', () {
      final v = _views().first;
      expect(noteToMarkdown(v, author: 'Ivy'), contains('# Garden plans'));
      expect(noteToJson(v)['id'], 'n1');
      expect(noteToText(v), startsWith('Garden plans'));
    });
  });

  group('studio data', () {
    test('21 note types; conversion only between compatible ones', () {
      expect(noteTypes.length, 21);
      expect(noteTypes.map((t) => t.id).toSet().length, 21);
      expect(canConvertType('standard', 'meeting', bodyEmpty: false), isTrue);
      expect(bodyAsChecklist('Milk\nEggs'), allOf(contains('- [ ] Milk'), contains('- [ ] Eggs')));
    });

    test('built-in collections pick the right notes', () {
      final all = _views();
      List<String> ids(String place, {String? me}) => notesForPlace(place, all, now: _now, me: me).map((v) => v.id).toList()..sort();
      expect(NoteCollection.builtIn.length, 12);
      expect(ids(NoteCollection.all), ['n1', 'n2', 'n4']);
      expect(ids(NoteCollection.pinned), ['n1']);
      expect(ids(NoteCollection.favorites), ['n2']);
      expect(ids(NoteCollection.deleted), ['n3']);
      expect(ids(NoteCollection.checklists), contains('n1'));
      expect(ids(NoteCollection.shared), isNot(contains('n4')));
      expect(ids(NoteCollection.mine, me: 'm-ivy'), ['n1', 'n4']);
      expect(ids(NoteCollection.notebook('b1')), ['n2']);
      expect(ids(NoteCollection.member('m-oak')), ['n2']);
      expect(ids(NoteCollection.tag('garden')), ['n1']);
    });

    test('private notes stay out of previews but are not encrypted', () {
      final v = _views()[3];
      expect(v.isPrivate, isTrue);
      expect(v.note.body, 'Just for me');
    });

    test('sorts and filters combine', () {
      final all = _views().where((v) => !v.inTrash).toList();
      expect(StudioLayout.values.length, 9);
      expect(StudioSort.values.length, 8);
      expect(sortNotes(all, StudioSort.title).map((v) => v.id).first, 'n1');
      expect(sortNotes(all, StudioSort.title, pinnedFirst: false).map((v) => v.title).toList(), ['Garden plans', 'Quiet thoughts', 'Reading list']);
      const f = NoteFilter(members: {'m-ivy'}, pinned: true);
      expect(f.activeCount, 2);
      expect(all.where((v) => f.matches(v, now: _now)).map((v) => v.id), ['n1']);
      final round = NoteFilter.fromJson(f.toJson());
      expect(round.members, {'m-ivy'});
      expect(round.pinned, isTrue);
      expect(searchScore(all.first, 'seeds'), greaterThan(0));
      expect(searchScore(all.first, 'zebra'), 0);
    });

    test('duplicates are found by content', () {
      final a = NoteView(_note('d1', 'Same', 'Body text'), null);
      final b = NoteView(_note('d2', 'same ', 'Body   text'), null);
      expect(findDuplicates([a, b, _views().first]).single.length, 2);
    });
  });

  group('import and export', () {
    test('markdown, text and html files import', () {
      final md = importNotesFromFile('trip.md', Uint8List.fromList(utf8.encode('# Trip\n\nPack bags')));
      expect(md.single.title, 'Trip');
      expect(md.single.body, contains('Pack bags'));
      final txt = importNotesFromFile('list.txt', Uint8List.fromList(utf8.encode('Groceries\nMilk')));
      expect(txt.single.body, contains('Milk'));
      final html = importNotesFromFile('page.html', Uint8List.fromList(utf8.encode('<h1>Hello</h1><p><b>Bold</b> text</p>')));
      expect(html.single.body, contains('**Bold**'));
      expect(importableExtensions, containsAll(['txt', 'md', 'html']));
    });

    test('exports and the Prism backup round-trip', () async {
      final v = _views().first;
      expect(exportMarkdown(v), contains('Garden plans'));
      expect(exportText(v), contains('Buy seeds'));
      expect(exportHtml(v), contains('<'));
      expect((await exportPdf(v)).length, greaterThan(100));
      final text = writeNotesBackup(notes: _views(), extras: [_folders.first]);
      final back = readNotesBackup(text);
      expect(back.notes.length, 4);
      expect(back.notes.first.meta[NoteField.pinned], isTrue);
      expect(back.records.single.title, 'Home');
      expect(() => readNotesBackup('{"nope":1}'), throwsFormatException);
    });

    test('blocks round-trip through markdown', () {
      final blocks = parseBlocks('# Title\n\n- [ ] Task\n\n> quote');
      expect(blocksToMarkdown(blocks), contains('- [ ] Task'));
    });
  });

  for (final size in const [Size(900, 1800), Size(1080, 2400), Size(2000, 2700), Size(2560, 1600)]) {
    final w = size.width.toInt();
    testWidgets('workspace renders every collection ($w wide)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final places = [
        ...NoteCollection.builtIn,
        NoteCollection.notebook('b1'),
        NoteCollection.folder('f-home'),
        NoteCollection.member('m-ivy'),
        NoteCollection.tag('garden'),
        NoteCollection.unassigned,
      ];
      for (final place in places) {
        await tester.pumpWidget(_app(NotesWorkspaceScreen(key: ValueKey(place), initialPlace: place)));
        await _pump(tester);
        expect(tester.takeException(), isNull, reason: place);
      }
      await tester.pumpWidget(_app(const NotesWorkspaceScreen(key: ValueKey('ov'))));
      await _pump(tester);
      expect(find.text('Garden plans'), findsWidgets);
      expect(find.text('Old draft'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('every layout renders ($w wide)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      for (final l in StudioLayout.values) {
        await tester.pumpWidget(_app(NotesWorkspaceScreen(key: ValueKey(l), initialPlace: NoteCollection.all), layout: l));
        await _pump(tester);
        expect(tester.takeException(), isNull, reason: l);
        expect(find.textContaining('Garden plans'), findsWidgets, reason: l);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('note page opens the block editor ($w wide)', (tester) async {
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
        'notes.draft.n1': jsonEncode({'t': 'Garden plans', 'b': 'Unsaved words', 'at': _now.toIso8601String()}),
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const NotePage(noteId: 'n1')));
      await _pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Buy seeds'), findsWidgets);
      // A draft that differs from the saved note is offered back, not applied.
      expect(find.text('Restore it'), findsOneWidget);
      expect(find.textContaining('Unsaved words'), findsNothing);
      await tester.pumpWidget(_app(const NotePage(noteId: 'missing')));
      await _pump(tester);
      expect(find.text('This note no longer exists.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
