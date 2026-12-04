import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/domain/models/models.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart';
import 'package:prism_plurality/features/members/providers/member_groups_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/polls/advanced/poll_stats_screen.dart';
import 'package:prism_plurality/features/polls/hub/poll_data.dart';
import 'package:prism_plurality/features/polls/hub/poll_integrations.dart';
import 'package:prism_plurality/features/polls/hub/poll_model.dart';
import 'package:prism_plurality/features/polls/views/poll_detail_screen.dart';
import 'package:prism_plurality/features/polls/views/polls_list_screen.dart';
import 'package:prism_plurality/features/subsystems/hub/subsystem_data.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

// Fictional headmates and polls only.
final _now = DateTime.now();
final _members = [
  Member(id: 'm-ivy', name: 'Ivy Example', createdAt: _now),
  Member(id: 'm-oak', name: 'Oak Example', createdAt: _now),
];

TrackerRecord _rec(String id, String kind, {String? parent, String title = '', String? member, Map<String, Object?> f = const {}}) => TrackerRecord(
  id: id,
  kind: kind,
  title: title,
  parentId: parent,
  memberId: member,
  data: jsonEncode(f),
  createdAt: _now.subtract(const Duration(hours: 2)),
  modifiedAt: _now.subtract(const Duration(hours: 2)),
);

final _polls = [
  Poll(
    id: 'p-movie',
    question: 'Which film for movie night?',
    createdAt: _now.subtract(const Duration(hours: 3)),
    expiresAt: _now.add(const Duration(days: 2)),
    options: [
      PollOption(id: 'o1', text: 'Space adventure', votes: [PollVote(id: 'v1', memberId: 'm-oak', votedAt: _now)]),
      const PollOption(id: 'o2', text: 'Cartoon classic', sortOrder: 1),
    ],
  ),
  Poll(
    id: 'p-anon',
    question: 'How is everyone feeling?',
    createdAt: _now.subtract(const Duration(days: 1)),
    isAnonymous: true,
    isClosed: true,
    options: [
      PollOption(id: 'a1', text: 'Good', votes: [PollVote(id: 'v2', memberId: hashedVoterKey('p-anon', 'm-ivy'), votedAt: _now)]),
      const PollOption(id: 'a2', text: 'Tired', sortOrder: 1),
    ],
  ),
];

final _records = [
  _rec('meta-movie', PollKind.meta, parent: 'p-movie', f: {'type': PollFormats.single, 'creator': 'm-oak', 'category': 'fun', 'tags': ['weekend']}),
  _rec('meta-anon', PollKind.meta, parent: 'p-anon', f: {'type': PollFormats.single, 'hashVoters': true}),
  _rec('c1', PollKind.comment, parent: 'p-movie', title: 'Popcorn ready!', member: 'm-oak'),
];

List<Override> _overrides() => [
  pollsFullProvider.overrideWith((ref) => Stream.value(_polls)),
  trackerRecordsProvider.overrideWith((ref) => Stream.value(_records)),
  userVisibleMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  userVisibleAllMemberListProvider.overrideWithValue(AsyncValue.data(_members)),
  allGroupsProvider.overrideWith((ref) => Stream.value(const <MemberGroup>[])),
  subMembershipsProvider.overrideWithValue(const []),
  currentRolesProvider.overrideWithValue(const []),
  primaryFronterIdProvider.overrideWithValue('m-ivy'),
  activeSessionProvider.overrideWith((ref) => Stream.value(null)),
  pollNowProvider.overrideWith((ref) => Stream.value(_now)),
];

Widget _app(Widget home) => ProviderScope(
  overrides: _overrides(),
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    builder: (context, child) => PrismToastHost(child: child!),
    home: home,
  ),
);

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
  }

  testWidgets('polls page lists polls with tabs and the create banner', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const PollsListScreen()));
    await _pump(tester);
    expect(find.text('Polls'), findsWidgets);
    expect(find.text('Which film for movie night?'), findsOneWidget);
    expect(find.textContaining('Awaiting my vote'), findsWidgets);
    expect(find.text('Space adventure'), findsWidgets);
    await tester.drag(find.text('All polls').first, const Offset(-200, 0));
    await _pump(tester);
    await tester.tap(find.textContaining('Awaiting my vote').first);
    await _pump(tester);
    expect(find.text('Which film for movie night?'), findsOneWidget);
    expect(find.text('How is everyone feeling?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('detail page tabs render; anonymous voters stay hidden', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const PollDetailScreen(pollId: 'p-anon')));
    await _pump(tester);
    expect(find.text('How is everyone feeling?'), findsWidgets);
    for (final t in ['Overview', 'Results', 'Participants']) {
      final tab = find.text(t);
      if (tab.evaluate().isEmpty) continue;
      await tester.ensureVisible(tab.first);
      await tester.tap(tab.first);
      await _pump(tester);
    }
    expect(find.text('Ivy Example'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('detail page shows discussion for a public poll', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const PollDetailScreen(pollId: 'p-movie', initialTab: 'discussion')));
    await _pump(tester);
    expect(find.textContaining('Popcorn ready!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('analytics, home card and profile section render', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(const PollStatsScreen()));
    await _pump(tester);
    expect(find.text('Poll analytics'), findsOneWidget);

    await tester.pumpWidget(_app(const Scaffold(body: PollsHomeCard())));
    await _pump(tester);
    expect(find.text('Which film for movie night?'), findsOneWidget);

    await tester.pumpWidget(_app(Scaffold(body: MemberPollsSection(memberId: 'm-ivy', wrap: (c, t, child) => child))));
    await _pump(tester);
    // Ivy only voted in an anonymous poll, so nothing is shown for her.
    expect(find.text('How is everyone feeling?'), findsNothing);

    await tester.pumpWidget(_app(Scaffold(body: SingleChildScrollView(child: MemberPollsSection(memberId: 'm-oak', wrap: (c, t, child) => child)))));
    await _pump(tester);
    expect(find.text('Which film for movie night?'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
