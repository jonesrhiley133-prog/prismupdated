import 'dart:async';

import 'package:prism_plurality/features/discord/bridge/native_presence_bridge.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';
import 'package:prism_plurality/features/discord/discord_ipc.dart';

/// One way of getting an activity onto the user's Discord profile.
abstract class PresenceTransport {
  /// desktop_ipc or android_sdk.
  String get route;

  /// Shows [activity], or clears the status when null.
  Future<PublishResult> publish(String appId, PresenceActivity? activity);

  /// Lets go of connections (clears presence first where it can).
  Future<void> dispose();
}

/// Discord desktop (Linux, macOS) over its local IPC socket.
class DesktopIpcTransport implements PresenceTransport {
  DesktopIpcTransport({DiscordIpc Function(String appId)? connect})
    : _factory = connect ?? ((id) => DiscordIpc(clientId: id));

  final DiscordIpc Function(String appId) _factory;
  DiscordIpc? _ipc;
  String? _appId;

  /// The Discord account presence shows on, once connected.
  String? get username => _ipc?.username;

  @override
  String get route => 'desktop_ipc';

  @override
  Future<PublishResult> publish(String appId, PresenceActivity? activity) async {
    if (_ipc != null && (_appId != appId || !_ipc!.connected)) {
      await _ipc!.close();
      _ipc = null;
    }
    if (_ipc == null) {
      if (activity == null) return const PublishResult.ok(); // nothing showing
      final ipc = _factory(appId);
      try {
        await ipc.connect();
      } on DiscordIpcException catch (e) {
        return PublishResult.failed(
          e.code == 'rejected' ? 'rejected' : 'not_running',
          retryable: e.code != 'rejected',
        );
      }
      _ipc = ipc;
      _appId = appId;
    }
    try {
      await _ipc!.setActivity(activity?.toIpcJson());
      return const PublishResult.ok();
    } on DiscordIpcException catch (e) {
      return PublishResult.failed(e.code == 'error' ? 'rejected' : 'not_running', retryable: e.code != 'error');
    }
  }

  @override
  Future<void> dispose() async {
    final ipc = _ipc;
    _ipc = null;
    if (ipc != null && ipc.connected) {
      try {
        await ipc.setActivity(null);
      } catch (_) {}
    }
    await ipc?.close();
  }
}

/// Android: the Discord Social SDK, through the native bridge. With a
/// linked account the SDK connects to Discord itself; without one it goes
/// through the Discord app installed on the phone.
class AndroidSdkTransport implements PresenceTransport {
  AndroidSdkTransport(this._bridge, {this.token});
  final NativePresenceBridge _bridge;

  /// A valid access token when the account is linked.
  final Future<String?> Function(String appId)? token;
  String? _usedToken;

  @override
  String get route => 'android_sdk';

  @override
  Future<PublishResult> publish(String appId, PresenceActivity? activity) async {
    final t = await token?.call(appId);
    if (t != null && t != _usedToken) {
      try {
        await _bridge.useToken(appId, t);
        _usedToken = t;
      } on DiscordAuthException catch (e) {
        return PublishResult.failed(e.code == 'network' ? 'network' : 'auth', retryable: e.code == 'network');
      }
    }
    return _bridge.publish(appId, activity);
  }

  @override
  Future<void> dispose() async {
    try {
      await _bridge.publish('', null);
    } catch (_) {}
    await _bridge.shutdown();
  }
}
