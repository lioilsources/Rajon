import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'lan_code.dart';

/// How long the relay waits and how much it takes; the same as in server/relay.
class RelayLimits {
  const RelayLimits({
    this.helloWait = const Duration(seconds: 5),
    this.silence = const Duration(seconds: 10),
    this.loading = const Duration(seconds: 30),
    this.lobbyWait = const Duration(minutes: 2),
    this.msgsPerSec = 90,
    this.burst = 300,
  });

  final Duration helloWait, silence, loading, lobbyWait;
  final int msgsPerSec, burst;
}

/// Why a connection is refused; travels as the close reason.
class _Refusal implements Exception {
  const _Refusal(this.reason);
  final String reason;
}

class _Client {
  _Client(this.ws, {required this.creator, required this.seen, required int burst}) : tokens = burst.toDouble();

  final WebSocket ws;
  final bool creator;
  int slot = -1; // no seat before the hello
  String name = '';
  Object? info;
  int next = 0; // the next tick expected from this player
  int rtt = 0;
  Duration seen;
  double tokens;
  bool gone = false;
}

/// The relay inside the host's app, for a game on one Wi-Fi without the internet
/// (docs/sit.md). One room, the same protocol and rules as server/relay/src/relay.js:
/// a change there belongs here too, and test/net/ runs both.
class LanRelay {
  LanRelay._(this._server, this.codes, this._limits) {
    _server.listen(_onRequest, onError: (_) {});
    final tick = Duration(milliseconds: math.min(1000, _limits.silence.inMilliseconds ~/ 2));
    _timer = Timer.periodic(tick, (_) => _watch());
  }

  static const int _protocol = 1, _maxPlayers = 8, _minPlayers = 2, _maxMessage = 8 << 10, _maxName = 24;

  /// u32 first tick, u8 tick count.
  static const int _inputHeader = 5;

  /// Open sockets, also those without a hello.
  static const int _maxClients = 16;

  /// Null when the device is on no network the others could reach it through.
  /// Throws [SocketException] when no port is free.
  static Future<LanRelay?> open({List<InternetAddress>? addresses, RelayLimits limits = const RelayLimits()}) async {
    final own = addresses ?? await LanCode.addresses();
    if (own.isEmpty) return null;
    for (var i = 0; ; i++) {
      final port = LanCode.firstPort + i;
      try {
        final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
        return LanRelay._(server, [for (final a in own) LanCode.encode(a, port)], limits);
      } on SocketException {
        if (i == LanCode.ports - 1) rethrow;
      }
    }
  }

  /// One per address of this device; any of them leads here, the first most likely.
  final List<String> codes;
  final HttpServer _server;
  final RelayLimits _limits;
  final Stopwatch _clock = Stopwatch()..start();
  late final Timer _timer;
  final Set<_Client> _clients = {};
  final List<_Client?> _players = List.filled(_maxPlayers, null);
  String? _sim;
  int _host = 0;
  bool _running = false;
  Duration _started = Duration.zero;

  /// The host's own way in.
  String get url => 'ws://127.0.0.1:${_server.port}/ws';

  Future<void> close() async {
    _timer.cancel();
    for (final c in [..._clients]) {
      _drop(c);
    }
    await _server.close();
  }

  Future<void> _onRequest(HttpRequest r) async {
    try {
      // Browsers send an origin: no web page has business here.
      if (r.uri.path != '/ws' || !WebSocketTransformer.isUpgradeRequest(r) || r.headers.value('origin') != null) {
        r.response.statusCode = HttpStatus.notFound;
        return await r.response.close();
      }
      final room = (r.uri.queryParameters['room'] ?? '').toUpperCase();
      final creator = room.isEmpty && (r.connectionInfo?.remoteAddress.isLoopback ?? false);
      final ws = await WebSocketTransformer.upgrade(r, compression: CompressionOptions.compressionOff);
      if (_clients.length >= _maxClients) return await ws.close(WebSocketStatus.policyViolation, 'busy');
      if (!creator && !codes.contains(room)) return await ws.close(WebSocketStatus.policyViolation, 'notFound');
      final c = _Client(ws, creator: creator, seen: _clock.elapsed, burst: _limits.burst);
      _clients.add(c);
      ws.listen((data) => _receive(c, data), onDone: () => _drop(c), onError: (_) => _drop(c));
    } on Exception {
      // The other side went away in the middle of it.
    }
  }

  void _receive(_Client c, Object? data) {
    if (c.gone) return;
    try {
      final now = _clock.elapsed;
      final passed = (now - c.seen).inMicroseconds / Duration.microsecondsPerSecond;
      c
        ..tokens = math.min(_limits.burst.toDouble(), c.tokens + passed * _limits.msgsPerSec) - 1
        ..seen = now;
      if (c.tokens < 0) throw const _Refusal('bad');
      if (data is List<int>) return _input(c, Uint8List.fromList(data));
      if (data is! String || data.length > _maxMessage) throw const _Refusal('bad');
      final msg = jsonDecode(data);
      if (msg is! Map) throw const _Refusal('bad');
      c.slot < 0 ? _join(c, msg) : _control(c, msg);
    } on _Refusal catch (e) {
      _drop(c, e.reason);
    } on FormatException {
      _drop(c, 'bad');
    }
  }

  void _join(_Client c, Map<Object?, Object?> msg) {
    final given = msg['name'], sim = msg['sim'];
    final name = given is String ? given.trim() : '';
    if (msg['t'] != 'hello' || name.isEmpty || name.runes.length > _maxName) throw const _Refusal('bad');
    if (sim is! String || sim.isEmpty || sim.length > 64) throw const _Refusal('bad');
    if (msg['v'] != _protocol) throw const _Refusal('version');
    if (c.creator) _sim ??= sim;
    if (_sim == null) throw const _Refusal('notFound');
    if (_sim != sim) throw const _Refusal('version');
    if (_running) throw const _Refusal('running');
    final slot = _players.indexOf(null);
    if (slot < 0) throw const _Refusal('full');
    c
      ..slot = slot
      ..name = name
      ..info = msg['info'];
    _players[slot] = c;
    _announce();
  }

  void _control(_Client c, Map<Object?, Object?> msg) {
    switch (msg['t']) {
      case 'ping':
        // Everyone gets these with the start and works out the same input delay.
        c.rtt = math.min(_uint(msg['rtt']), 2000);
        _send(c, jsonEncode({'t': 'pong', 'ts': msg['ts'] ?? 0}));
      case 'start':
        final players = _views();
        if (c.slot != _host || _running || players.length < _minPlayers) return;
        _running = true;
        _started = _clock.elapsed;
        _broadcast(null, jsonEncode({'t': 'start', 'data': msg['data'], 'players': players}));
      case 'hash':
        if (_running) {
          _broadcast(c, jsonEncode({'t': 'hash', 'slot': c.slot, 'tick': _uint(msg['tick']), 'fp': _uint(msg['fp'])}));
        }
      default:
        throw const _Refusal('bad');
    }
  }

  /// Passes a run of ticks on with the sender's slot in front.
  void _input(_Client c, Uint8List data) {
    if (c.slot < 0 || !_running || data.length < _inputHeader || data.length > _maxMessage || data[4] == 0) {
      throw const _Refusal('bad');
    }
    if (ByteData.sublistView(data).getUint32(0) != c.next) throw const _Refusal('bad');
    c.next += data[4];
    _broadcast(
      c,
      Uint8List(data.length + 1)
        ..[0] = c.slot
        ..setAll(1, data),
    );
  }

  void _drop(_Client c, [String reason = '']) {
    if (c.gone) return;
    c.gone = true;
    _clients.remove(c);
    unawaited(
      c.ws
          .close(reason.isEmpty ? WebSocketStatus.normalClosure : WebSocketStatus.policyViolation, reason)
          .catchError((_) {}),
    );
    if (c.slot < 0) return;
    _players[c.slot] = null;
    if (_host == c.slot) _host = math.max(0, _players.indexWhere((p) => p != null));
    if (_running) {
      // Sent after all of c's input, so everyone has every tick below this one.
      _broadcast(null, jsonEncode({'t': 'left', 'slot': c.slot, 'tick': c.next, 'host': _host}));
    } else {
      _announce();
    }
  }

  /// Disconnects players who went silent: the others wait for their input.
  void _watch() {
    final now = _clock.elapsed;
    final playing = now - _started > _limits.loading ? _limits.silence : _limits.loading;
    for (final c in [..._clients]) {
      final limit = c.slot < 0
          ? _limits.helloWait
          : _running
          ? playing
          : _limits.lobbyWait;
      if (now - c.seen > limit) _drop(c);
    }
  }

  List<Map<String, Object?>> _views() => [
    for (final p in _players.nonNulls) {'slot': p.slot, 'name': p.name, 'rtt': p.rtt, 'info': p.info},
  ];

  void _announce() {
    final players = _views();
    for (final p in _players.nonNulls) {
      _send(p, jsonEncode({'t': 'room', 'code': codes.first, 'you': p.slot, 'host': _host, 'players': players}));
    }
  }

  void _broadcast(_Client? except, Object data) {
    for (final p in _players.nonNulls) {
      if (p != except) _send(p, data);
    }
  }

  void _send(_Client c, Object data) {
    if (c.ws.readyState == WebSocket.open) c.ws.add(data);
  }

  /// Whole numbers only; the app closes on anything else.
  static int _uint(Object? v) => v is int && v >= 0 && v <= 0xffffffff ? v : 0;
}
