// PrismDiscordBridge: wires Prism's fronting state to Discord.
//
//   FrontingActivityObserver  ─┐
//   PresencePrivacyManager     ├─▶ PresenceTemplateManager ─▶ PresenceSyncManager ─▶ PresenceTransport
//   app lock / settings       ─┘                                                     (desktop IPC | Android SDK)
//
// The observer is reactive (Riverpod streams from Prism's database), so
// nothing polls. Fronting itself never waits on Discord.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/features/discord/bridge/discord_auth_manager.dart';
import 'package:prism_plurality/features/discord/bridge/discord_connection_manager.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';
import 'package:prism_plurality/features/discord/bridge/presence_sync_manager.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart';
import 'package:prism_plurality/features/fronting/providers/fronting_providers.dart';
import 'package:prism_plurality/features/fronting_roles/roles_data.dart' show primaryFronterIdProvider;
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/providers/settings_providers.dart' show systemNameProvider;
import 'package:prism_plurality/shared/app_lock_state.dart';

/// FrontingActivityObserver: who's fronting, from Prism's own data. Null
/// while it's still loading (so nothing is cleared by mistake at startup).
final frontingSnapshotProvider = Provider<FrontingSnapshot?>((ref) {
  final active = ref.watch(activeSessionsProvider).value;
  final members = ref.watch(allMembersProvider).value;
  if (active == null || members == null) return null;
  final (fronting, since) = currentFronters(active, {for (final m in members) m.id: m});
  return FrontingSnapshot.from(
    fronting,
    primaryId: ref.watch(primaryFronterIdProvider),
    since: since,
    systemName: ref.watch(systemNameProvider),
  );
});

/// The route this platform uses, and what it can do (before anything has
/// been tried: see [presenceCapabilitiesProvider] for the live view).
final presenceBaseCapabilitiesProvider = FutureProvider<PresenceCapabilities>((ref) async {
  if (discordPresenceSupported) {
    return const PresenceCapabilities(
      route: 'desktop_ipc',
      authentication: Capability(CapabilityState.limited, 'not_needed_desktop'),
      publishing: Capability(CapabilityState.untested),
      background: Capability(CapabilityState.limited, 'while_open'),
      images: Capability(CapabilityState.untested),
      multipleFronters: Capability(CapabilityState.untested),
    );
  }
  if (!kIsWeb && Platform.isAndroid) return ref.watch(nativePresenceBridgeProvider).capabilities();
  if (!kIsWeb && Platform.isIOS) {
    return const PresenceCapabilities(
      route: 'none',
      authentication: Capability.no('ios_not_built'),
      publishing: Capability.no('ios_not_built'),
      background: Capability.no('ios_not_built'),
      images: Capability.no('ios_not_built'),
      multipleFronters: Capability.no('ios_not_built'),
    );
  }
  return const PresenceCapabilities(
    route: 'none',
    authentication: Capability.no('platform'),
    publishing: Capability.no('platform'),
    background: Capability.no('platform'),
    images: Capability.no('platform'),
    multipleFronters: Capability.no('platform'),
  );
});

/// The sync manager for this platform's route, or null where there's none.
final presenceSyncManagerProvider = Provider<PresenceSyncManager?>((ref) {
  final caps = ref.watch(presenceBaseCapabilitiesProvider).value;
  if (caps == null || !caps.publishing.usable) return null;
  final PresenceTransport transport;
  switch (caps.route) {
    case 'desktop_ipc':
      transport = DesktopIpcTransport();
    case 'android_sdk':
      final auth = ref.read(discordAuthProvider.notifier);
      transport = AndroidSdkTransport(
        ref.read(nativePresenceBridgeProvider),
        token: (appId) => ref.read(discordAuthProvider).linked ? auth.validToken(appId) : Future.value(null),
      );
    default:
      return null;
  }
  final m = PresenceSyncManager(transport);
  ref.onDispose(m.dispose);
  return m;
});

/// The sync status, for the settings screen.
final presenceSyncStatusProvider = Provider<ValueListenable<PresenceSyncStatus>?>(
  (ref) => ref.watch(presenceSyncManagerProvider)?.status,
);

/// Capabilities with what has actually worked on this device folded in.
PresenceCapabilities liveCapabilities(PresenceCapabilities base, PresenceSyncStatus? s) {
  if (s == null) return base;
  Capability up(Capability c, bool worked) => worked && c.state == CapabilityState.untested ? const Capability(CapabilityState.verified) : c;
  return base.copyWith(
    publishing: up(base.publishing, s.everPublished),
    images: up(base.images, s.imagesAccepted),
    multipleFronters: up(base.multipleFronters, s.multipleAccepted),
  );
}

/// What would be sent right now, for the privacy preview.
final presencePreviewProvider = Provider<(VisibleFronting, PresenceActivity?)>((ref) {
  final settings = ref.watch(discordPresenceSettingsProvider);
  final snap = ref.watch(frontingSnapshotProvider) ?? FrontingSnapshot.empty;
  final v = PresencePrivacyManager.apply(snap, settings, locked: ref.watch(appLockedProvider));
  return (v, PresenceTemplateManager.render(v, settings, spanish: PlatformDispatcher.instance.locale.languageCode == 'es'));
});

/// Kept alive from the app root: keeps Discord in step with fronting.
final discordPresenceBridgeProvider = Provider<void>((ref) {
  final manager = ref.watch(presenceSyncManagerProvider);
  if (manager == null) return;
  final settings = ref.watch(discordPresenceSettingsProvider);
  final snap = ref.watch(frontingSnapshotProvider);
  // Still loading: don't touch whatever is showing.
  if (snap == null && settings.enabled) return;
  final v = PresencePrivacyManager.apply(snap ?? FrontingSnapshot.empty, settings, locked: ref.watch(appLockedProvider));
  final activity = PresenceTemplateManager.render(v, settings, spanish: PlatformDispatcher.instance.locale.languageCode == 'es');
  manager.update(settings.effectiveAppId, activity);

  // Back in the foreground: try again straight away if something failed.
  final lifecycle = AppLifecycleListener(onResume: () {
    if (manager.status.value.phase == SyncPhase.waiting) manager.retry();
  });
  ref.onDispose(lifecycle.dispose);
});
