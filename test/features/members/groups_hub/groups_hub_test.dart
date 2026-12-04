import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/domain/models/member_group.dart';
import 'package:prism_plurality/domain/models/member_group_entry.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/domain/repositories/entity_repository.dart';
import 'package:prism_plurality/features/members/groups_hub/group_meta.dart';
import 'package:prism_plurality/features/members/groups_hub/group_templates.dart';
import 'package:prism_plurality/features/members/groups_hub/groups_hub.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/members/studio/profile_config.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

/// Tracker records that re-emit on every change.
class _Repo implements EntityRepository<TrackerRecord> {
  final rows = <TrackerRecord>[];
  final _c = StreamController<List<TrackerRecord>>.broadcast();
  void _emit() => _c.add([...rows]);
  @override
  Stream<List<TrackerRecord>> watchAll() async* {
    yield [...rows];
    yield* _c.stream;
  }

  @override
  Future<List<TrackerRecord>> getAll() async => [...rows];
  @override
  Future<TrackerRecord?> getById(String id) async =>
      rows.where((r) => r.id == id).firstOrNull;
  @override
  Future<void> create(TrackerRecord item) async {
    rows.add(item);
    _emit();
  }

  @override
  Future<void> update(TrackerRecord item) async {
    rows[rows.indexWhere((r) => r.id == item.id)] = item;
    _emit();
  }

  @override
  Future<void> delete(String id) async {
    rows.removeWhere((r) => r.id == id);
    _emit();
  }
}

/// In-memory groups + memberships.
class _Groups {
  final groups = <MemberGroup>[];
  final entries = <MemberGroupEntry>[];
  final _g = StreamController<List<MemberGroup>>.broadcast();
  final _e = StreamController<List<MemberGroupEntry>>.broadcast();
  List<MemberGroup> get _sorted =>
      [...groups]..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  void emit() {
    _g.add(_sorted);
    _e.add([...entries]);
  }

  Stream<List<MemberGroup>> watchGroups() async* {
    yield _sorted;
    yield* _g.stream;
  }

  Stream<List<MemberGroupEntry>> watchEntries() async* {
    yield [...entries];
    yield* _e.stream;
  }
}

class _FakeGroupNotifier extends GroupNotifier {
  _FakeGroupNotifier(this.s);
  final _Groups s;
  @override
  Future<void> build() async {}
  @override
  Future<void> createGroup(MemberGroup group) async {
    s.groups.add(group);
    s.emit();
  }

  @override
  Future<void> updateGroup(MemberGroup group) async {
    s.groups[s.groups.indexWhere((g) => g.id == group.id)] = group;
    s.emit();
  }

  @override
  Future<void> reorderGroups(List<MemberGroup> groups) async {
    for (var i = 0; i < groups.length; i++) {
      final at = s.groups.indexWhere((g) => g.id == groups[i].id);
      s.groups[at] = s.groups[at].copyWith(displayOrder: i);
    }
    s.emit();
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    s.groups.removeWhere((g) => g.id == groupId);
    s.entries.removeWhere((e) => e.groupId == groupId);
    s.emit();
  }

  @override
  Future<void> addMemberToGroup(String groupId, String memberId) async {
    s.entries.add(
      MemberGroupEntry(
        id: '$groupId:$memberId',
        groupId: groupId,
        memberId: memberId,
      ),
    );
    s.emit();
  }

  @override
  Future<void> removeMemberFromGroup(String groupId, String memberId) async {
    s.entries.removeWhere(
      (e) => e.groupId == groupId && e.memberId == memberId,
    );
    s.emit();
  }
}

MemberGroup _g(String id, {String? parent, int order = 0}) => MemberGroup(
  id: id,
  name: id,
  parentGroupId: parent,
  displayOrder: order,
  createdAt: DateTime(2026),
);

final _members = <Member>[
  Member(id: 'm1', name: 'Ash', createdAt: DateTime(2026)),
  Member(id: 'm2', name: 'Birch', createdAt: DateTime(2026)),
  Member(id: 'm3', name: 'Cedar', createdAt: DateTime(2026)),
];

final _profiles = <String, ProfileConfig>{
  'm1': const ProfileConfig({
    'roles': [
      {'name': 'Protector'},
    ],
    'hobbies': ['Painting', 'Chess'],
  }),
  'm2': const ProfileConfig({
    'roles': [
      {'name': 'Caretaker'},
    ],
    'hobbies': 'painting at night',
  }),
};

List<Override> _overrides(_Repo repo, _Groups s) => [
  trackerRecordRepositoryProvider.overrideWithValue(repo),
  allGroupsProvider.overrideWith((ref) => s.watchGroups()),
  allGroupEntriesProvider.overrideWith((ref) => s.watchEntries()),
  groupNotifierProvider.overrideWith(() => _FakeGroupNotifier(s)),
  userVisibleAllMemberListProvider.overrideWithValue(AsyncData(_members)),
  memberProfileProvider.overrideWith((ref, id) => _profiles[id]),
  memberNamePreferDisplayProvider.overrideWithValue(false),
];

Future<ProviderContainer> _container(_Repo repo, _Groups s) async {
  final c = ProviderContainer(overrides: _overrides(repo, s));
  addTearDown(c.dispose);
  // Keep the streams alive.
  c.listen(groupMetaMapProvider, (_, _) {});
  c.listen(groupTreeProvider, (_, _) {});
  c.listen(groupDirectMembersProvider, (_, _) {});
  c.listen(templateLibraryProvider, (_, _) {});
  await pumpEventQueue();
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('template library', () {
    test('has at least 100 templates across all 16 categories', () {
      expect(builtinGroupTemplates.length, greaterThanOrEqualTo(100));
      expect(groupTemplateCategories.length, 16);
      for (final (k, _, _, _) in groupTemplateCategories) {
        expect(
          builtinGroupTemplates.where((t) => t.category == k),
          isNotEmpty,
          reason: 'category $k has templates',
        );
      }
      final ids = builtinGroupTemplates.map((t) => t.id).toSet();
      expect(ids.length, builtinGroupTemplates.length, reason: 'unique ids');
    });

    test('templates round-trip through JSON with nested subgroups', () {
      final t = builtinGroupTemplates.firstWhere(
        (t) => t.subgroups.any((s) => s.children.isNotEmpty),
      );
      final back = GroupTemplate.fromJson(jsonDecode(jsonEncode(t.toJson())))!;
      expect(back.name, t.name);
      expect(back.groupCount, t.groupCount);
      expect(back.saved, isTrue);
    });
  });

  group('smart rules', () {
    test('match only what is written on profiles', () {
      const rule = GroupRule(field: 'hobbies', value: 'paint');
      expect(rule.matches(_members[0], _profiles['m1']), isTrue);
      expect(rule.matches(_members[1], _profiles['m2']), isTrue);
      expect(rule.matches(_members[2], null), isFalse);
      const exact = GroupRule(field: 'roles', value: 'protector', exact: true);
      expect(exact.matches(_members[0], _profiles['m1']), isTrue);
      expect(exact.matches(_members[1], _profiles['m2']), isFalse);
      const empty = GroupRule(field: 'roles', value: ' ');
      expect(empty.matches(_members[0], _profiles['m1']), isFalse);
    });

    test('apply adds matches, undo removes only what it added, and '
        'hand-removed members are not re-added', () async {
      final repo = _Repo();
      final s = _Groups()..groups.add(_g('Painters'));
      // Cedar was added by hand and must survive undo.
      s.entries.add(
        const MemberGroupEntry(id: 'x', groupId: 'Painters', memberId: 'm3'),
      );
      final c = await _container(repo, s);
      final hub = c.read(groupsHubActionsProvider);
      await hub.saveMeta('Painters', {
        'rule': const GroupRule(field: 'hobbies', value: 'paint').toJson(),
      });
      await pumpEventQueue();

      expect(await hub.applyRule('Painters'), 2);
      await pumpEventQueue();
      expect(c.read(groupDirectMembersProvider)['Painters'], {
        'm1',
        'm2',
        'm3',
      });

      // Remove Birch by hand; re-applying must not bring them back.
      await hub.removeMembers('Painters', ['m2']);
      await pumpEventQueue();
      expect(await hub.applyRule('Painters'), 0);
      await pumpEventQueue();
      expect(
        c.read(groupMetaProvider('Painters')).ruleExcluded,
        contains('m2'),
      );

      expect(await hub.undoRule('Painters'), 1);
      await pumpEventQueue();
      expect(c.read(groupDirectMembersProvider)['Painters'], {'m3'});
    });
  });

  group('organisation actions', () {
    test('moving a group into its own subgroup is refused', () async {
      final s = _Groups()
        ..groups.addAll([_g('A'), _g('B', parent: 'A'), _g('C', parent: 'B')]);
      final c = await _container(_Repo(), s);
      final hub = c.read(groupsHubActionsProvider);
      expect(hub.canMove('A', 'C'), isFalse);
      expect(await hub.moveGroup('A', 'C'), isFalse);
      expect(await hub.moveGroup('C', null, index: 0), isTrue);
      await pumpEventQueue();
      final tree = c.read(groupTreeProvider);
      expect(tree[null]!.map((g) => g.id), ['C', 'A']);
    });

    test(
      'merge moves members, subgroups and tags then removes the source',
      () async {
        final repo = _Repo();
        final s = _Groups()
          ..groups.addAll([_g('Src'), _g('Kid', parent: 'Src'), _g('Dst')])
          ..entries.add(
            const MemberGroupEntry(id: 'e', groupId: 'Src', memberId: 'm1'),
          );
        final c = await _container(repo, s);
        final hub = c.read(groupsHubActionsProvider);
        await hub.saveMeta('Src', {
          'tags': ['art'],
        });
        await pumpEventQueue();
        await hub.mergeGroups('Src', 'Dst');
        await pumpEventQueue();
        expect(s.groups.map((g) => g.id), isNot(contains('Src')));
        expect(s.groups.firstWhere((g) => g.id == 'Kid').parentGroupId, 'Dst');
        expect(c.read(groupDirectMembersProvider)['Dst'], {'m1'});
        expect(c.read(groupMetaProvider('Dst')).tags, ['art']);
      },
    );

    test('duplicate copies subgroups and members', () async {
      final s = _Groups()
        ..groups.addAll([_g('P'), _g('Q', parent: 'P')])
        ..entries.add(
          const MemberGroupEntry(id: 'e', groupId: 'Q', memberId: 'm2'),
        );
      final c = await _container(_Repo(), s);
      final copy = await c.read(groupsHubActionsProvider).duplicateGroup('P');
      await pumpEventQueue();
      final kids = c.read(groupTreeProvider)[copy]!;
      expect(kids.single.name, 'Q');
      expect(c.read(groupDirectMembersProvider)[kids.single.id], {'m2'});
    });

    test('installing a template creates the nested structure', () async {
      final s = _Groups();
      final c = await _container(_Repo(), s);
      final t = builtinGroupTemplates.firstWhere(
        (t) => t.id == 'builtin.ages.agegroups',
      );
      final root = await c.read(templateActionsProvider).install(t);
      await pumpEventQueue();
      expect(s.groups.length, t.groupCount);
      expect(c.read(groupTreeProvider)[root]!.map((g) => g.name), [
        'Adults',
        'Middles',
        'Littles',
        'Age sliders',
      ]);
      // Subgroups inherit the parent's look and no rule is applied.
      final kid = c.read(groupTreeProvider)[root]!.first;
      expect(c.read(groupMetaProvider(kid.id)).inherit, isTrue);
      expect(c.read(groupMetaProvider(root)).rule, isNull);
    });

    test('a group can be saved as a template and imported back', () async {
      final s = _Groups()..groups.addAll([_g('Top'), _g('Sub', parent: 'Top')]);
      final c = await _container(_Repo(), s);
      final actions = c.read(templateActionsProvider);
      final t = await actions.saveGroupAsTemplate('Top');
      await pumpEventQueue();
      expect(
        c.read(templateLibraryProvider).saved.single.subgroups.single.name,
        'Sub',
      );
      final n = await actions.import(actions.export([t]));
      await pumpEventQueue();
      expect(n, 1);
      expect(c.read(templateLibraryProvider).saved.length, 2);
    });
  });

  test('collapsed groups are remembered between sessions', () async {
    final c1 = ProviderContainer();
    addTearDown(c1.dispose);
    c1.read(groupHubPrefsProvider);
    await pumpEventQueue();
    c1.read(groupHubPrefsProvider.notifier).toggle('Ages');
    await pumpEventQueue();

    final c2 = ProviderContainer();
    addTearDown(c2.dispose);
    c2.read(groupHubPrefsProvider);
    await pumpEventQueue();
    expect(c2.read(groupHubPrefsProvider).collapsed, {'Ages'});
  });

  testWidgets('collapsing a parent hides its subgroups without changing data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final s = _Groups()
      ..groups.addAll([
        _g('Age Groups'),
        _g('Adults', parent: 'Age Groups'),
        _g('Littles', parent: 'Age Groups', order: 1),
        _g('Role Categories', order: 1),
      ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(_Repo(), s),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: const [Locale('en')],
          builder: (context, child) => PrismToastHost(child: child!),
          home: Scaffold(
            body: GroupsHub(
              onOpen: (_) {},
              onOpenMember: (_) {},
              onCreate: () {},
              onCreateSub: (_) {},
              onEditDetails: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Templates'), findsOneWidget);
    expect(find.text('Adults'), findsOneWidget);
    expect(find.text('3 members aren’t in any group'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Collapse Age Groups'));
    await tester.pumpAndSettle();
    expect(find.text('Adults'), findsNothing);
    expect(find.text('Littles'), findsNothing);
    expect(find.text('Role Categories'), findsOneWidget);
    expect(s.groups.length, 4);

    // Search reaches subgroups even while collapsed.
    await tester.enterText(find.byType(TextField).first, 'litt');
    await tester.pumpAndSettle();
    expect(find.text('Littles'), findsOneWidget);
    expect(find.text('Role Categories'), findsNothing);
  });
}
