import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/discord/bridge/discord_auth_manager.dart';
import 'package:prism_plurality/features/discord/bridge/discord_connection_manager.dart';
import 'package:prism_plurality/features/discord/bridge/native_presence_bridge.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';
import 'package:prism_plurality/features/discord/bridge/presence_settings_screen.dart';
import 'package:prism_plurality/features/discord/bridge/presence_sync_manager.dart';
import 'package:prism_plurality/features/discord/bridge/prism_discord_bridge.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart';
import 'package:prism_plurality/domain/models/fronting_session.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/app_lock_state.dart';
import 'package:prism_plurality/l10n/app_localizations.dart';

Member m(String id, String name, {String emoji = '❔', String? avatar}) =>
    Member(id: id, name: name, emoji: emoji, pkAvatarCachedUrl: avatar, createdAt: DateTime(2026));

class _FakeTransport implements PresenceTransport {
  final sent = <PresenceActivity?>[];
  final results = <PublishResult>[];
  bool disposed = false;

  @override
  String get route => 'fake';

  @override
  Future<PublishResult> publish(String appId, PresenceActivity? activity) async {
    sent.add(activity);
    return results.isEmpty ? const PublishResult.ok() : results.removeAt(0);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

class _MemStore implements DiscordTokenStore {
  DiscordTokens? t;
  @override
  Future<void> clear() async => t = null;
  @override
  Future<DiscordTokens?> read() async => t;
  @override
  Future<void> write(DiscordTokens v) async => t = v;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final justin = m('j', 'Justin', emoji: '⭐', avatar: 'https://example.com/j.png');
  final ivy = m('i', 'Ivy');
  final sol = m('s', 'Sol');
  final since = DateTime(2026, 12, 25, 8);
  const on = DiscordPresenceSettings(enabled: true, emoji: false);

  FrontingSnapshot snap(List<Member> f, {String? primary}) =>
      FrontingSnapshot.from(f, primaryId: primary, since: since, systemName: 'The Starlight Constellation');

  group('FrontingActivityObserver snapshot', () {
    test('the primary role wins, everyone else is a co-fronter', () {
      final s = snap([ivy, justin, sol], primary: 'j');
      expect(s.primary, justin);
      expect(s.coFronters, [ivy, sol]);
      expect(snap([ivy, justin]).primary, ivy, reason: 'no primary set: the latest switch');
      expect(snap(const []).isEmpty, isTrue);
    });
  });

  group('PresencePrivacyManager', () {
    test('sharing is off by default', () {
      expect(const DiscordPresenceSettings().enabled, isFalse);
      final v = PresencePrivacyManager.apply(snap([justin]), const DiscordPresenceSettings(), locked: false);
      expect(v.pause, PresencePause.disabled);
      expect(PresenceTemplateManager.render(v, const DiscordPresenceSettings()), isNull);
    });

    test('manual pause and the app lock clear the status', () {
      expect(PresencePrivacyManager.apply(snap([justin]), on.copyWith(paused: true), locked: false).pause, PresencePause.manual);
      expect(PresencePrivacyManager.apply(snap([justin]), on, locked: true).pause, PresencePause.locked);
      expect(PresencePrivacyManager.apply(snap([justin]), on.copyWith(pauseWhenLocked: false), locked: true).pause, PresencePause.none);
    });

    test('hidden headmates, co-fronters and system name', () {
      final v = PresencePrivacyManager.apply(snap([justin, ivy, sol]), on.copyWith(hidden: {'i'}), locked: false);
      expect(v.shown, [justin, sol]);
      expect(v.hiddenCount, 1);
      expect(v.systemName, isNull, reason: 'system name is hidden unless turned on');
      final solo = PresencePrivacyManager.apply(snap([justin, ivy]), on.copyWith(showCoFronters: false, showSystemName: true), locked: false);
      expect(solo.shown, [justin]);
      expect(solo.hiddenCount, 1);
      expect(solo.systemName, 'The Starlight Constellation');
      expect(PresencePrivacyManager.apply(snap([justin]), on.copyWith(timer: false), locked: false).since, isNull);
    });
  });

  group('PresenceTemplateManager', () {
    PresenceActivity? r(DiscordPresenceSettings s, List<Member> f, {String? primary}) =>
        PresenceTemplateManager.render(PresencePrivacyManager.apply(snap(f, primary: primary), s, locked: false), s);

    test('the system template reads like the spec', () {
      final a = r(on.copyWith(template: 'system', showSystemName: true), [justin])!;
      expect(a.details, 'The Starlight Constellation');
      expect(a.state, 'Currently fronting: Justin');
      expect(a.startMs, since.millisecondsSinceEpoch);
      expect(a.largeImage, 'https://example.com/j.png');
    });

    test('custom text fills in names', () {
      final a = r(on.copyWith(template: 'custom', customDetails: 'Currently Fronting: {fronter}', customState: 'with {cofronters}'), [justin, ivy], primary: 'j')!;
      expect(a.details, 'Currently Fronting: Justin');
      expect(a.state, 'with Ivy');
      final b = r(on.copyWith(template: 'custom', customDetails: '{system} · {count}', showSystemName: false), [justin])!;
      expect(b.details, '· 1', reason: 'a hidden system name is never filled in');
    });

    test('several fronters set a party size; one does not', () {
      expect(r(on, [justin, ivy])!.partySize, 2);
      expect(r(on, [justin])!.partySize, isNull);
      expect(r(on.copyWith(showCoFronters: false), [justin, ivy])!.details, 'Fronting: Justin +1');
    });

    test('lines fit Discord\'s 2–128 characters', () {
      final long = m('l', 'x' * 300);
      expect(r(on, [long])!.details.length, 128);
      expect(r(on.copyWith(template: 'custom', customDetails: 'A'), [justin])!.details.length, 2);
    });
  });

  group('capabilities', () {
    test('nothing is verified until it has worked here', () {
      const base = PresenceCapabilities(
        route: 'android_sdk',
        authentication: Capability(CapabilityState.untested),
        publishing: Capability(CapabilityState.untested),
        background: Capability(CapabilityState.limited, 'foreground_only'),
        images: Capability(CapabilityState.untested),
        multipleFronters: Capability(CapabilityState.untested),
      );
      expect(liveCapabilities(base, const PresenceSyncStatus(SyncPhase.waiting)).publishing.state, CapabilityState.untested);
      final after = liveCapabilities(
        base,
        const PresenceSyncStatus(SyncPhase.idle).next(SyncPhase.synced, accepted: const PresenceActivity(details: 'Fronting: Justin', largeImage: 'https://x/y.png')),
      );
      expect(after.publishing.state, CapabilityState.verified);
      expect(after.images.state, CapabilityState.verified);
      expect(after.multipleFronters.state, CapabilityState.untested);
      expect(after.background.state, CapabilityState.limited);
    });

    test('reads what the native side reports', () {
      final c = PresenceCapabilities.fromNative({
        'route': 'none',
        'publishing': {'state': 'unavailable', 'note': 'sdk_missing'},
      });
      expect(c.publishing.usable, isFalse);
      expect(c.publishing.note, 'sdk_missing');
      expect(c.images.usable, isFalse);
    });
  });

  group('PresenceSyncManager', () {
    test('debounces, dedupes and clears immediately when sharing stops', () async {
      final t = _FakeTransport();
      final s = PresenceSyncManager(t, debounce: const Duration(milliseconds: 20), minGap: Duration.zero);
      s.update('1', const PresenceActivity(details: 'Fronting: A'));
      s.update('1', const PresenceActivity(details: 'Fronting: B'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(t.sent, [const PresenceActivity(details: 'Fronting: B')], reason: 'a quick correction goes out once');
      s.update('1', const PresenceActivity(details: 'Fronting: B'));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(t.sent.length, 1);
      s.update('1', null);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(t.sent.last, isNull);
      expect(s.status.value.phase, SyncPhase.idle);
      await s.dispose();
      expect(t.disposed, isTrue);
    });

    test('a failure is retried with backoff; a hard failure blocks', () async {
      final t = _FakeTransport()..results.addAll([const PublishResult.failed('network', retryAfter: Duration(milliseconds: 30))]);
      final s = PresenceSyncManager(t, debounce: Duration.zero, minGap: Duration.zero);
      s.update('1', const PresenceActivity(details: 'Fronting: A'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(s.status.value.phase, SyncPhase.waiting);
      expect(s.status.value.everPublished, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(t.sent.length, 2);
      expect(s.status.value.phase, SyncPhase.synced);

      t.results.add(const PublishResult.failed('sdk_missing', retryable: false));
      s.update('1', const PresenceActivity(details: 'Fronting: C'));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(s.status.value.phase, SyncPhase.blocked);
      expect(s.status.value.error, 'sdk_missing');
      await s.dispose();
    });

    test('no application id is a block, not a send', () async {
      final t = _FakeTransport();
      final s = PresenceSyncManager(t, debounce: Duration.zero, minGap: Duration.zero);
      s.update('', const PresenceActivity(details: 'Fronting: A'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(t.sent, isEmpty);
      expect(s.status.value.error, 'no_app_id');
      await s.dispose();
    });
  });

  group('NativePresenceBridge', () {
    const channel = MethodChannel('test/discord');
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c);
        return switch (c.method) {
          'capabilities' => {
            'route': 'android_sdk',
            'authentication': {'state': 'untested'},
            'publishing': {'state': 'untested', 'note': 'discord_app_required'},
            'background': {'state': 'limited', 'note': 'foreground_only'},
            'images': {'state': 'untested'},
            'multipleFronters': {'state': 'untested'},
          },
          'publish' => {'ok': false, 'error': 'not_running', 'retryable': true, 'retryAfter': 1.5},
          'authorize' => {'accessToken': 'at', 'refreshToken': 'rt', 'expiresIn': 604800, 'scopes': 'openid sdk.social_layer_presence'},
          'refresh' => throw PlatformException(code: 'revoked'),
          _ => null,
        };
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    test('capabilities and publish results come across honestly', () async {
      final b = NativePresenceBridge(channel: channel, available: true);
      final c = await b.capabilities();
      expect(c.route, 'android_sdk');
      expect(c.publishing.state, CapabilityState.untested);
      final r = await b.publish('1', const PresenceActivity(details: 'Fronting: A', startMs: 5));
      expect(r.ok, isFalse);
      expect(r.error, 'not_running');
      expect(r.retryAfter, const Duration(milliseconds: 1500));
      expect((calls.last.arguments as Map)['activity'], {'details': 'Fronting: A', 'startMs': 5});
    });

    test('without the native side, nothing claims to work', () async {
      final b = NativePresenceBridge(channel: channel, available: false);
      expect((await b.capabilities()).publishing.usable, isFalse);
      final r = await b.publish('1', const PresenceActivity(details: 'x '));
      expect(r.ok, isFalse);
      expect(r.retryable, isFalse);
      expect(calls, isEmpty);
    });

    test('sign in stores tokens securely; a revoked refresh signs out', () async {
      final store = _MemStore();
      final c = ProviderContainer(
        overrides: [
          nativePresenceBridgeProvider.overrideWithValue(NativePresenceBridge(channel: channel, available: true)),
          discordTokenStoreProvider.overrideWithValue(store),
          discordAppIdProvider.overrideWithValue('123456789012345678'),
        ],
      );
      addTearDown(c.dispose);
      final auth = c.read(discordAuthProvider.notifier);
      await auth.connect('123456789012345678');
      expect(c.read(discordAuthProvider).linked, isTrue);
      expect(store.t!.accessToken, 'at');
      expect(store.t!.scopes, 'openid sdk.social_layer_presence');
      expect(await auth.validToken('123456789012345678'), 'at');

      // Make it near expiry: the refresh is revoked, so it's cleared.
      store.t = DiscordTokens(accessToken: 'at', refreshToken: 'rt', expiresAt: DateTime.now().add(const Duration(minutes: 1)));
      final c2 = ProviderContainer(
        overrides: [
          nativePresenceBridgeProvider.overrideWithValue(NativePresenceBridge(channel: channel, available: true)),
          discordTokenStoreProvider.overrideWithValue(store),
          discordAppIdProvider.overrideWithValue('123456789012345678'),
        ],
      );
      addTearDown(c2.dispose);
      c2.read(discordAuthProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await c2.read(discordAuthProvider.notifier).validToken('123456789012345678'), isNull);
      expect(c2.read(discordAuthProvider).phase, DiscordAuthPhase.expired);
      expect(store.t, isNull);

      await auth.disconnect('123456789012345678');
      expect(c.read(discordAuthProvider).phase, DiscordAuthPhase.signedOut);
      expect(calls.last.method, 'signOut');
    });
  });

  group('Presence screen', () {
    const android = PresenceCapabilities(
      route: 'android_sdk',
      authentication: Capability(CapabilityState.untested),
      publishing: Capability(CapabilityState.untested),
      background: Capability(CapabilityState.limited, 'foreground_only'),
      images: Capability(CapabilityState.untested, 'sdk_url_images'),
      multipleFronters: Capability(CapabilityState.untested),
    );

    Future<ProviderContainer> pump(WidgetTester tester, PresenceCapabilities caps, {Map<String, Object> prefs = const {}}) async {
      SharedPreferences.setMockInitialValues(prefs);
      await tester.binding.setSurfaceSize(const Size(500, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = ProviderContainer(
        overrides: [
          discordTokenStoreProvider.overrideWithValue(_MemStore()),
          allMembersProvider.overrideWith((ref) => Stream.value([justin, ivy])),
          activeSessionsProvider.overrideWith(
            (ref) => Stream.value([FrontingSession(id: 's1', memberId: 'j', startTime: since)]),
          ),
        ],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: const [Locale('en')], home: Scaffold(body: SingleChildScrollView(child: DiscordPresencePanel(capabilities: caps)))),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return c;
    }

    testWidgets('off by default: nothing is shared, and it says so', (tester) async {
      await pump(tester, android);
      expect(find.text('Nothing is shared: sharing is off'), findsOneWidget);
      expect(find.text('Compatibility'), findsOneWidget);
      expect(find.textContaining('Not confirmed yet'), findsWidgets);
      expect(find.text('Connect Discord'), findsNothing, reason: 'only on Android devices');
    });

    testWidgets('turned on, the preview shows the exact lines; locking pauses it', (tester) async {
      final c = await pump(tester, android, prefs: {
        'discord_presence_v1': '{"enabled":true,"appId":"123456789012345678","template":"system","showSystemName":false,"emoji":false}',
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(c.read(discordPresenceSettingsProvider).enabled, isTrue);
      expect(find.text('Currently fronting: Justin'), findsWidgets);
      c.read(appLockedProvider.notifier).set(true);
      await tester.pump();
      expect(find.text('Nothing is shared while Prism is locked'), findsOneWidget);
    });

    testWidgets('a build without the SDK says presence isn\'t possible here', (tester) async {
      await pump(tester, PresenceCapabilities.fromNative({'route': 'none', 'publishing': {'state': 'unavailable', 'note': 'sdk_missing'}}));
      expect(find.textContaining('doesn\'t let Prism show presence'), findsOneWidget);
      expect(find.textContaining('built without Discord'), findsWidgets);
    });
  });
}
