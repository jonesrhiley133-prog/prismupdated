import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/core/database/database_providers.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/chat/providers/chat_providers.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/share/share_to_prism.dart';
import 'package:prism_plurality/features/social/models/social.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';
import 'package:prism_plurality/shared/social_embed/social_embed_card.dart';
import 'package:prism_plurality/shared/social_embed/social_link.dart';
import 'package:prism_plurality/shared/social_embed/social_link_service.dart';
import 'package:prism_plurality/shared/widgets/prism_toast.dart';

import '../../helpers/fake_repositories.dart';

final _members = [
  Member(id: 'm1', name: 'Ivy', createdAt: DateTime(2026)),
  Member(id: 'm2', name: 'Oak', createdAt: DateTime(2026)),
];

class _Info extends SocialLinkService {
  _Info() : super(allowNetwork: false);
  @override
  Future<ResolvedLink> resolve(String url) async => ResolvedLink(
    SocialLink.parse(url),
    LinkInfo(url: url, title: 'Sample dance clip', author: 'sample.account'),
  );
}

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(500, 1400);
  addTearDown(t.view.reset);
  final repo = FakeMemberRepository()..seed(_members);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        memberRepositoryProvider.overrideWithValue(repo),
        socialLinkServiceProvider.overrideWithValue(_Info()),
        currentFronterProvider.overrideWith((ref) => Stream.value(_members.first)),
        conversationsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        builder: (context, c) => PrismToastHost(child: c!),
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a shared TikTok shows the site, who posted it, a play button and the link', (t) async {
    await _pump(
      t,
      const SingleChildScrollView(
        child: SocialEmbedCard(url: 'https://www.tiktok.com/@sample.account/video/7312345678901234567'),
      ),
    );
    expect(find.text('Sample dance clip'), findsOneWidget);
    expect(find.textContaining('TikTok'), findsWidgets);
    expect(find.textContaining('sample.account'), findsWidgets);
    expect(find.text('Play'), findsOneWidget);
    expect(find.textContaining('tiktok.com/@sample.account/video/'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Open link outside Prism')), findsOneWidget);
  });

  testWidgets('posts say "View post"; plain links get a small preview', (t) async {
    await _pump(
      t,
      const SingleChildScrollView(
        child: SocialEmbeds(text: 'See https://x.com/someone/status/1790000000000000000 and https://example.com/page'),
      ),
    );
    expect(find.byType(SocialEmbedCard), findsNWidgets(2));
    expect(find.text('View post'), findsOneWidget);
    expect(find.textContaining('example.com/page'), findsWidgets);
  });

  testWidgets('text with no links shows nothing', (t) async {
    await _pump(t, const SocialEmbeds(text: 'Just words.'));
    expect(find.byType(SocialEmbedCard), findsNothing);
  });

  test('story slides keep their shared link', () {
    const s = StorySlide(link: 'https://youtu.be/dQw4w9WgXcQ', durationMs: 15000);
    final back = StorySlide.fromJson(s.toJson());
    expect(back.link, 'https://youtu.be/dQw4w9WgXcQ');
    expect(back.isEmpty, isFalse);
    expect(back.copyWith(clearLink: true).link, isNull);
    expect(StorySlide.fromJson({'link': 'javascript:alert(1)'}).link, isNull);
  });

  test('shared text keeps the caption above the link', () {
    expect(sharedBody('  so good  ', 'https://a.b/c'), 'so good\n\nhttps://a.b/c');
    expect(sharedBody('', 'https://a.b/c'), 'https://a.b/c');
    expect(ShareIntake.read({'text': 'https://a.b/c', 'subject': 'Hi'}), (text: 'https://a.b/c', subject: 'Hi'));
    expect(ShareIntake.read({'text': '  '}), isNull);
    expect(ShareIntake.read(null), isNull);
  });

  testWidgets('the Share to Prism sheet previews the link and offers every destination', (t) async {
    await _pump(t, const ShareToPrismSheet(url: 'https://www.instagram.com/reel/C1a2b3c4d5/', caption: 'look at this'));
    expect(find.text('Share to Prism'), findsOneWidget);
    expect(find.byType(SocialEmbedCard), findsOneWidget);
    for (final d in ['Board', 'Journal', 'Story', 'Blog post', 'Chat']) {
      expect(find.text(d), findsOneWidget, reason: d);
    }
    expect(find.text('look at this'), findsOneWidget);
    expect(find.text('Post to Board'), findsOneWidget);
    await t.tap(find.text('Chat'));
    await t.pumpAndSettle();
    expect(find.text('There are no chats yet.'), findsOneWidget);
    expect(find.text('Post to Chat'), findsOneWidget);
  });
}
