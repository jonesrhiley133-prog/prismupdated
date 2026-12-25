import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:prism_plurality/features/discord/bridge/discord_connection_manager.dart';
import 'package:prism_plurality/features/discord/bridge/native_presence_bridge.dart';
import 'package:prism_plurality/features/discord/bridge/presence_core.dart';

enum SyncPhase {
  /// Sharing is off or paused; nothing is showing on Discord.
  idle,

  /// Sending.
  sending,

  /// Discord shows the latest state.
  synced,

  /// Failed; trying again after [PresenceSyncStatus.retryAt].
  waiting,

  /// Failed in a way that needs the user (bad app id, signed out, no SDK).
  blocked,
}

@immutable
class PresenceSyncStatus {
  const PresenceSyncStatus(this.phase, {this.error, this.retryAt, this.syncedAt, this.everPublished = false, this.imagesAccepted = false, this.multipleAccepted = false});
  final SyncPhase phase;
  final String? error;
  final DateTime? retryAt;
  final DateTime? syncedAt;

  /// A publish has succeeded on this device (makes "publishing" verified).
  final bool everPublished;

  /// Discord accepted an activity with a picture / with several fronters.
  final bool imagesAccepted;
  final bool multipleAccepted;

  PresenceSyncStatus next(SyncPhase phase, {String? error, DateTime? retryAt, DateTime? syncedAt, PresenceActivity? accepted}) => PresenceSyncStatus(
    phase,
    error: error,
    retryAt: retryAt,
    syncedAt: syncedAt ?? this.syncedAt,
    everPublished: everPublished || accepted != null,
    imagesAccepted: imagesAccepted || accepted?.largeImage != null,
    multipleAccepted: multipleAccepted || (accepted?.partySize ?? 0) > 1,
  );
}

/// Sends the latest activity: waits a moment so quick corrections go out
/// once, never sends the same thing twice, keeps to Discord's rate limit,
/// and backs off exponentially when sending fails.
class PresenceSyncManager {
  PresenceSyncManager(
    this.transport, {
    this.debounce = const Duration(milliseconds: 800),
    this.minGap = const Duration(seconds: 4),
    this.maxBackoff = const Duration(minutes: 5),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final PresenceTransport transport;
  final Duration debounce;
  final Duration minGap;
  final Duration maxBackoff;
  final DateTime Function() _now;
  final status = ValueNotifier(const PresenceSyncStatus(SyncPhase.idle));

  String _appId = '';
  PresenceActivity? _want;
  bool _wantSet = false;
  PresenceActivity? _sent;
  bool _sentSet = false;
  int _failures = 0;
  Timer? _timer;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;
  bool _again = false;
  bool _disposed = false;

  /// What should show (null clears it). Sends after [debounce].
  void update(String appId, PresenceActivity? activity) {
    final changed = !_wantSet || appId != _appId || activity != _want;
    _appId = appId;
    _want = activity;
    _wantSet = true;
    if (!changed) return;
    _failures = 0;
    _schedule(debounce);
  }

  /// Try again now (app came back to the foreground, "Retry" button).
  void retry() {
    _failures = 0;
    _sentSet = false;
    _schedule(Duration.zero);
  }

  Duration backoffFor(int failures) {
    final secs = 2 << (failures - 1).clamp(0, 16); // 2, 4, 8, … s
    final d = Duration(seconds: secs);
    return d > maxBackoff ? maxBackoff : d;
  }

  void _schedule(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    final gap = minGap - _now().difference(_last);
    _timer = Timer(gap > delay ? gap : delay, _flush);
  }

  Future<void> _flush() async {
    if (_disposed) return;
    if (_busy) {
      _again = true;
      return;
    }
    final want = _want;
    if (_sentSet && want == _sent) {
      status.value = status.value.next(want == null ? SyncPhase.idle : SyncPhase.synced);
      return;
    }
    if (_appId.isEmpty) {
      status.value = status.value.next(SyncPhase.blocked, error: 'no_app_id');
      return;
    }
    _busy = true;
    status.value = status.value.next(SyncPhase.sending);
    PublishResult r;
    try {
      _last = _now();
      r = await transport.publish(_appId, want);
    } catch (_) {
      r = const PublishResult.failed('error');
    } finally {
      _busy = false;
    }
    if (_disposed) return;
    if (r.ok) {
      _failures = 0;
      _sent = want;
      _sentSet = true;
      status.value = status.value.next(want == null ? SyncPhase.idle : SyncPhase.synced, syncedAt: _now(), accepted: want);
    } else if (!r.retryable) {
      status.value = status.value.next(SyncPhase.blocked, error: r.error);
    } else {
      _failures++;
      final wait = r.retryAfter ?? backoffFor(_failures);
      status.value = status.value.next(SyncPhase.waiting, error: r.error, retryAt: _now().add(wait));
      _schedule(wait);
    }
    if (_again) {
      _again = false;
      _schedule(Duration.zero);
    }
  }

  /// Clears the status (best effort) and stops.
  Future<void> dispose() async {
    _disposed = true;
    _timer?.cancel();
    await transport.dispose();
  }
}
