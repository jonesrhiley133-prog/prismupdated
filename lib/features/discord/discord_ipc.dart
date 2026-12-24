import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Talks to the Discord desktop app over its local socket (the "RPC" that
/// games use for Rich Presence). Linux and macOS: a Unix socket named
/// `discord-ipc-0` … `discord-ipc-9` in the runtime or temp folder.
///
/// Every message is a frame: a little-endian op code, a little-endian
/// length, then that many bytes of JSON.
class DiscordIpc {
  DiscordIpc({required this.clientId, List<String>? socketPaths})
    : _paths = socketPaths;

  final String clientId;
  final List<String>? _paths;

  Socket? _socket;
  StreamSubscription<Uint8List>? _sub;
  final _buffer = BytesBuilder();
  Completer<void>? _ready;
  final _waiting = <String, Completer<Map<String, Object?>>>{};
  final _rand = Random();

  /// The Discord user Prism is showing presence for, once connected.
  String? username;

  bool get connected => _socket != null && (_ready?.isCompleted ?? false);

  /// Told when Discord closes the connection (quit, logged out, …).
  void Function(String? reason)? onClosed;

  static const opHandshake = 0;
  static const opFrame = 1;
  static const opClose = 2;
  static const opPing = 3;
  static const opPong = 4;

  /// Where Discord (and its Flatpak, Snap and Vesktop builds) put the socket.
  static List<String> defaultSocketPaths([Map<String, String>? env]) {
    final e = env ?? Platform.environment;
    final bases = <String>{
      for (final k in ['XDG_RUNTIME_DIR', 'TMPDIR', 'TMP', 'TEMP'])
        if ((e[k] ?? '').isNotEmpty) e[k]!.replaceFirst(RegExp(r'/+$'), ''),
      '/tmp',
    };
    const subdirs = [
      '',
      'app/com.discordapp.Discord/',
      'app/com.discordapp.DiscordCanary/',
      'snap.discord/',
      'snap.discord-canary/',
      'app/dev.vencord.Vesktop/',
      '.flatpak/dev.vencord.Vesktop/xdg-run/',
    ];
    return [
      for (var i = 0; i < 10; i++)
        for (final b in bases)
          for (final s in subdirs) '$b/${s}discord-ipc-$i',
    ];
  }

  static Uint8List encode(int op, Object? payload) {
    final body = utf8.encode(jsonEncode(payload));
    final out = ByteData(8 + body.length)
      ..setInt32(0, op, Endian.little)
      ..setInt32(4, body.length, Endian.little);
    final bytes = out.buffer.asUint8List();
    bytes.setRange(8, 8 + body.length, body);
    return bytes;
  }

  /// Connects and says hello. Throws [DiscordIpcException] when Discord
  /// isn't running or turns the app id down.
  Future<void> connect({Duration timeout = const Duration(seconds: 5)}) async {
    if (connected) return;
    await close();
    Socket? socket;
    for (final p in _paths ?? defaultSocketPaths()) {
      // Default paths are only tried when the file exists, to keep this quick.
      if (_paths == null && FileSystemEntity.typeSync(p) == FileSystemEntityType.notFound) continue;
      try {
        socket = await Socket.connect(
          InternetAddress(p, type: InternetAddressType.unix),
          0,
          timeout: const Duration(seconds: 2),
        );
        break;
      } catch (_) {}
    }
    if (socket == null) throw const DiscordIpcException('not_running');
    _socket = socket;
    _ready = Completer<void>();
    _sub = socket.listen(_onData, onDone: () => _closed(null), onError: (_) => _closed(null), cancelOnError: true);
    socket.add(encode(opHandshake, {'v': 1, 'client_id': clientId}));
    try {
      await _ready!.future.timeout(timeout);
    } on TimeoutException {
      await close();
      throw const DiscordIpcException('timeout');
    }
  }

  void _onData(Uint8List data) {
    _buffer.add(data);
    while (true) {
      final all = _buffer.toBytes();
      if (all.length < 8) return;
      final h = ByteData.sublistView(all, 0, 8);
      final op = h.getInt32(0, Endian.little);
      final len = h.getInt32(4, Endian.little);
      if (len < 0 || len > 1 << 20) {
        _closed('bad_frame');
        return;
      }
      if (all.length < 8 + len) return;
      final body = all.sublist(8, 8 + len);
      _buffer.clear();
      if (all.length > 8 + len) _buffer.add(all.sublist(8 + len));
      Object? json;
      try {
        json = jsonDecode(utf8.decode(body));
      } catch (_) {}
      _handle(op, json is Map ? json.cast<String, Object?>() : const {});
    }
  }

  void _handle(int op, Map<String, Object?> msg) {
    switch (op) {
      case opPing:
        _socket?.add(encode(opPong, msg));
      case opClose:
        final reason = msg['message']?.toString() ?? msg['code']?.toString();
        if (!(_ready?.isCompleted ?? true)) {
          _ready!.completeError(DiscordIpcException('rejected', reason));
        }
        _closed(reason);
      case opFrame:
        if (msg['evt'] == 'READY' && !(_ready?.isCompleted ?? true)) {
          final user = (msg['data'] as Map?)?['user'];
          if (user is Map) username = (user['global_name'] ?? user['username'])?.toString();
          _ready!.complete();
          return;
        }
        final nonce = msg['nonce'];
        if (nonce is String) {
          final w = _waiting.remove(nonce);
          if (w == null) return;
          if (msg['evt'] == 'ERROR') {
            final d = msg['data'];
            w.completeError(DiscordIpcException('error', d is Map ? d['message']?.toString() : null));
          } else {
            w.complete(msg);
          }
        }
    }
  }

  void _closed(String? reason) {
    final had = _socket != null;
    _sub?.cancel();
    _sub = null;
    _socket?.destroy();
    _socket = null;
    _buffer.clear();
    for (final w in _waiting.values) {
      w.completeError(const DiscordIpcException('closed'));
    }
    _waiting.clear();
    if (had) onClosed?.call(reason);
  }

  String _nonce() =>
      List.generate(16, (_) => _rand.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Future<Map<String, Object?>> _command(String cmd, Map<String, Object?> args) {
    final s = _socket;
    if (s == null || !connected) return Future.error(const DiscordIpcException('closed'));
    final nonce = _nonce();
    final c = Completer<Map<String, Object?>>();
    _waiting[nonce] = c;
    s.add(encode(opFrame, {'cmd': cmd, 'args': args, 'nonce': nonce}));
    return c.future.timeout(const Duration(seconds: 8), onTimeout: () {
      _waiting.remove(nonce);
      throw const DiscordIpcException('timeout');
    });
  }

  /// Shows [activity] on the user's profile, or clears it when null.
  Future<void> setActivity(Map<String, Object?>? activity) =>
      _command('SET_ACTIVITY', {'pid': pid, 'activity': activity});

  Future<void> close() async {
    final s = _socket;
    if (s == null) return;
    try {
      s.add(encode(opClose, {}));
      await s.flush();
    } catch (_) {}
    // Closing on purpose isn't news.
    final cb = onClosed;
    onClosed = null;
    _closed(null);
    onClosed = cb;
  }
}

class DiscordIpcException implements Exception {
  const DiscordIpcException(this.code, [this.detail]);
  final String code;
  final String? detail;
  @override
  String toString() => 'DiscordIpcException($code${detail == null ? '' : ': $detail'})';
}
