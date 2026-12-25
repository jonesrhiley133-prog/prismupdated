import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:prism_plurality/features/discord/bridge/presence_core.dart';

/// What a publish attempt came back with.
@immutable
class PublishResult {
  const PublishResult.ok() : ok = true, error = null, retryable = false, retryAfter = null;
  const PublishResult.failed(this.error, {this.retryable = true, this.retryAfter}) : ok = false;

  final bool ok;

  /// not_running, rejected, auth, sdk_missing, network, error, …
  final String? error;
  final bool retryable;
  final Duration? retryAfter;

  static PublishResult fromNative(Object? r) {
    if (r is! Map) return const PublishResult.failed('error');
    if (r['ok'] == true) return const PublishResult.ok();
    final after = r['retryAfter'];
    return PublishResult.failed(
      r['error'] as String? ?? 'error',
      retryable: r['retryable'] != false,
      retryAfter: after is num && after > 0 ? Duration(milliseconds: (after * 1000).round()) : null,
    );
  }
}

/// Tokens from Discord's OAuth2 flow (PKCE, done by the Social SDK).
@immutable
class DiscordTokens {
  const DiscordTokens({required this.accessToken, required this.refreshToken, required this.expiresAt, this.scopes = ''});
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String scopes;

  bool expiresWithin(Duration d, DateTime now) => expiresAt.isBefore(now.add(d));

  static DiscordTokens? fromNative(Object? r, DateTime now) {
    if (r is! Map || r['accessToken'] is! String || (r['accessToken'] as String).isEmpty) return null;
    final secs = r['expiresIn'] is int ? r['expiresIn'] as int : 3600;
    return DiscordTokens(
      accessToken: r['accessToken'] as String,
      refreshToken: r['refreshToken'] as String? ?? '',
      expiresAt: now.add(Duration(seconds: secs)),
      scopes: r['scopes'] as String? ?? '',
    );
  }
}

class DiscordAuthException implements Exception {
  const DiscordAuthException(this.code, [this.detail]);

  /// cancelled, denied, sdk_missing, network, revoked, error.
  final String code;
  final String? detail;
  @override
  String toString() => 'DiscordAuthException($code${detail == null ? '' : ': $detail'})';
}

/// The platform channel to the native PrismDiscordBridge (Android: Kotlin +
/// the Discord Social SDK). Every call is safe on platforms without it.
class NativePresenceBridge {
  NativePresenceBridge({MethodChannel? channel, bool? available})
    : _channel = channel ?? const MethodChannel('com.prismplural.prism/discord'),
      _available = available ?? (!kIsWeb && Platform.isAndroid);

  final MethodChannel _channel;
  final bool _available;

  bool get available => _available;

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    if (!_available) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw DiscordAuthException(e.code, e.message);
    }
  }

  /// What the native side can do. [PresenceCapabilities.none] when there's
  /// no native bridge on this platform.
  Future<PresenceCapabilities> capabilities() async {
    try {
      final r = await _call<Map<Object?, Object?>>('capabilities');
      return r == null ? PresenceCapabilities.none : PresenceCapabilities.fromNative(r);
    } catch (_) {
      return PresenceCapabilities.none;
    }
  }

  /// Shows [activity] (or clears the status when null).
  Future<PublishResult> publish(String appId, PresenceActivity? activity) async {
    try {
      final r = await _call<Map<Object?, Object?>>('publish', {
        'appId': appId,
        'activity': activity?.toNative(),
      });
      return r == null ? const PublishResult.failed('sdk_missing', retryable: false) : PublishResult.fromNative(r);
    } on DiscordAuthException catch (e) {
      return PublishResult.failed(e.code);
    }
  }

  /// Runs Discord's sign-in (opens the Discord app or a browser) and swaps
  /// the code for tokens in the app (public client, PKCE).
  Future<DiscordTokens> authorize(String appId) async {
    final r = await _call<Map<Object?, Object?>>('authorize', {'appId': appId});
    if (r == null) throw const DiscordAuthException('sdk_missing');
    return DiscordTokens.fromNative(r, DateTime.now()) ?? (throw const DiscordAuthException('error'));
  }

  Future<DiscordTokens> refresh(String appId, String refreshToken) async {
    final r = await _call<Map<Object?, Object?>>('refresh', {'appId': appId, 'refreshToken': refreshToken});
    if (r == null) throw const DiscordAuthException('sdk_missing');
    return DiscordTokens.fromNative(r, DateTime.now()) ?? (throw const DiscordAuthException('revoked'));
  }

  /// Hands a stored token to the SDK and connects it.
  Future<void> useToken(String appId, String accessToken) => _call<void>('useToken', {'appId': appId, 'accessToken': accessToken});

  /// Disconnects the SDK and revokes [accessToken] with Discord.
  Future<void> signOut(String appId, String? accessToken) => _call<void>('signOut', {'appId': appId, 'accessToken': ?accessToken});

  /// Stops the SDK (clears presence, stops its callback loop).
  Future<void> shutdown() => _call<void>('shutdown');
}
