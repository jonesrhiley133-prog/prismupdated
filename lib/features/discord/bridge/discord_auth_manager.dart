import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/core/services/secure_storage.dart';
import 'package:prism_plurality/features/discord/bridge/native_presence_bridge.dart';
import 'package:prism_plurality/features/discord/discord_presence.dart' show discordPresenceSettingsProvider;

/// Where Discord tokens live: the platform's secure storage (Android
/// Keystore, iOS Keychain). Never synced, never in plain preferences.
abstract class DiscordTokenStore {
  Future<DiscordTokens?> read();
  Future<void> write(DiscordTokens t);
  Future<void> clear();
}

class SecureDiscordTokenStore implements DiscordTokenStore {
  static const _access = 'discord_oauth_access';
  static const _refresh = 'discord_oauth_refresh';
  static const _expires = 'discord_oauth_expires';
  static const _scopes = 'discord_oauth_scopes';

  @override
  Future<DiscordTokens?> read() async {
    final a = (await safeSecureRead(_access)).value;
    if (a == null || a.isEmpty) return null;
    final ms = int.tryParse((await safeSecureRead(_expires)).value ?? '') ?? 0;
    return DiscordTokens(
      accessToken: a,
      refreshToken: (await safeSecureRead(_refresh)).value ?? '',
      expiresAt: DateTime.fromMillisecondsSinceEpoch(ms),
      scopes: (await safeSecureRead(_scopes)).value ?? '',
    );
  }

  @override
  Future<void> write(DiscordTokens t) async {
    await safeSecureWrite(_access, t.accessToken);
    await safeSecureWrite(_refresh, t.refreshToken);
    await safeSecureWrite(_expires, '${t.expiresAt.millisecondsSinceEpoch}');
    await safeSecureWrite(_scopes, t.scopes);
  }

  @override
  Future<void> clear() async {
    for (final k in [_access, _refresh, _expires, _scopes]) {
      try {
        await runLockedSecureStorageOp(() => secureStorage.delete(key: k));
      } catch (_) {}
    }
  }
}

enum DiscordAuthPhase { signedOut, signingIn, signedIn, expired, error }

@immutable
class DiscordAuthState {
  const DiscordAuthState(this.phase, {this.expiresAt, this.error});
  final DiscordAuthPhase phase;
  final DateTime? expiresAt;
  final String? error;

  bool get linked => phase == DiscordAuthPhase.signedIn;
}

/// Discord account linking (needed for presence on iPhone; optional on
/// Android, where presence can go through the installed Discord app).
///
/// Uses Discord's own OAuth2 sign-in with PKCE and only the presence scopes
/// (openid, sdk.social_layer_presence). Prism never asks for a password and
/// never reads another app's tokens.
class DiscordAuthManager extends Notifier<DiscordAuthState> {
  DiscordTokens? _tokens;
  Timer? _refreshTimer;

  NativePresenceBridge get _bridge => ref.read(nativePresenceBridgeProvider);
  DiscordTokenStore get _store => ref.read(discordTokenStoreProvider);

  @override
  DiscordAuthState build() {
    ref.onDispose(() => _refreshTimer?.cancel());
    unawaited(_restore());
    return const DiscordAuthState(DiscordAuthPhase.signedOut);
  }

  /// The current access token (refreshed first if it's about to expire),
  /// or null when not linked.
  Future<String?> validToken(String appId) async {
    final t = _tokens;
    if (t == null) return null;
    if (!t.expiresWithin(const Duration(minutes: 5), DateTime.now())) return t.accessToken;
    return (await _refresh(appId))?.accessToken;
  }

  Future<void> _restore() async {
    final t = await _store.read();
    if (t == null) return;
    _tokens = t;
    final expired = t.expiresWithin(Duration.zero, DateTime.now());
    state = DiscordAuthState(expired && t.refreshToken.isEmpty ? DiscordAuthPhase.expired : DiscordAuthPhase.signedIn, expiresAt: t.expiresAt);
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    final t = _tokens;
    if (t == null || t.refreshToken.isEmpty) return;
    var wait = t.expiresAt.difference(DateTime.now()) - const Duration(minutes: 10);
    if (wait.isNegative) wait = Duration.zero;
    _refreshTimer = Timer(wait, () {
      final appId = ref.read(discordAppIdProvider);
      if (appId.isNotEmpty) unawaited(_refresh(appId));
    });
  }

  Future<DiscordTokens?> _refresh(String appId) async {
    final t = _tokens;
    if (t == null || t.refreshToken.isEmpty) {
      state = DiscordAuthState(DiscordAuthPhase.expired, expiresAt: t?.expiresAt);
      return null;
    }
    try {
      final n = await _bridge.refresh(appId, t.refreshToken);
      _tokens = n;
      await _store.write(n);
      state = DiscordAuthState(DiscordAuthPhase.signedIn, expiresAt: n.expiresAt);
      _scheduleRefresh();
      return n;
    } on DiscordAuthException catch (e) {
      if (e.code == 'network') {
        // Try again later; the old token may still be good for a while.
        _refreshTimer = Timer(const Duration(minutes: 2), () => unawaited(_refresh(appId)));
        return t.expiresWithin(Duration.zero, DateTime.now()) ? null : t;
      }
      // Revoked or rejected: the user has to link again.
      _tokens = null;
      await _store.clear();
      state = DiscordAuthState(DiscordAuthPhase.expired, error: e.code);
      return null;
    }
  }

  /// Opens Discord's sign-in.
  Future<void> connect(String appId) async {
    state = const DiscordAuthState(DiscordAuthPhase.signingIn);
    try {
      final t = await _bridge.authorize(appId);
      _tokens = t;
      await _store.write(t);
      state = DiscordAuthState(DiscordAuthPhase.signedIn, expiresAt: t.expiresAt);
      _scheduleRefresh();
    } on DiscordAuthException catch (e) {
      state = DiscordAuthState(
        e.code == 'cancelled' ? DiscordAuthPhase.signedOut : DiscordAuthPhase.error,
        error: e.code == 'cancelled' ? null : e.code,
      );
    }
  }

  /// Unlinks: revokes the token with Discord, forgets it here.
  Future<void> disconnect(String appId) async {
    _refreshTimer?.cancel();
    final t = _tokens;
    _tokens = null;
    await _store.clear();
    state = const DiscordAuthState(DiscordAuthPhase.signedOut);
    try {
      await _bridge.signOut(appId, t?.accessToken);
    } catch (_) {}
  }
}

final nativePresenceBridgeProvider = Provider<NativePresenceBridge>((ref) => NativePresenceBridge());
final discordTokenStoreProvider = Provider<DiscordTokenStore>((ref) => SecureDiscordTokenStore());

/// The Discord application id in use (the system's own, or one built in).
final discordAppIdProvider = Provider<String>((ref) => ref.watch(discordPresenceSettingsProvider).effectiveAppId);

final discordAuthProvider = NotifierProvider<DiscordAuthManager, DiscordAuthState>(DiscordAuthManager.new);
