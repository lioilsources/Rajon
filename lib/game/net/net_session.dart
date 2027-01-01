import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/balance.dart';
import '../../core/look/cast.dart';
import '../../core/look/recipe.dart';
import '../../core/look/wardrobe.dart';
import '../../core/net/lockstep.dart';
import '../../core/net/rules.dart';
import '../../core/sim.dart';
import 'lan_code.dart';
import 'lan_relay.dart';

/// Somebody in the room, as the relay tells it.
class NetPlayer {
  const NetPlayer({required this.slot, required this.name, required this.look, required this.face, required this.rtt});

  factory NetPlayer.fromJson(Map<String, Object?> j) {
    final info = j['info'];
    final face = info is Map ? info['face'] : null;
    return NetPlayer(
      slot: j['slot']! as int,
      name: j['name']! as String,
      look: Recipe.fromJson(info is Map ? info['look'] : null),
      // Only built-in portraits travel; an imported face stays on its device.
      face: cast.any((m) => m.slug == face) ? face! as String : '',
      rtt: j['rtt'] as int? ?? 0,
    );
  }

  final int slot;
  final String name;
  final Recipe look;
  final String face;
  final int rtt;
}

/// What the host chose for everyone when starting.
class NetStart {
  const NetStart({required this.seed, required this.dayNight, required this.weather, this.spy});

  factory NetStart.fromJson(Object? j) => j is Map
      ? NetStart(
          seed: j['seed'] as int? ?? 0,
          dayNight: j['dayNight'] == true,
          weather: j['weather'] == true,
          spy: j['spy'] as String?,
        )
      : throw const FormatException('start');

  final int seed;
  final bool dayNight, weather;

  /// The district for "Na špiona" (plan Z6c), or null for the free ride.
  final String? spy;

  Map<String, Object> toJson() => {'seed': seed, 'dayNight': dayNight, 'weather': weather, 'spy': ?spy};
}

enum NetPhase { connecting, lobby, playing, closed }

/// The connection to the relay (docs/sit.md): first a room, then a [Lockstep] game.
class NetSession extends ChangeNotifier {
  NetSession({
    required this.name,
    this.room = '',
    this.lan = false,
    Recipe? look,
    this.face = '',
    String? url,
    this.rules = rulesVersion,
    this.lanAddresses,
  }) : look = look ?? Wardrobe.defaultPlayer,
       url = url ?? defaultUrl {
    unawaited(_open());
  }

  /// The relay; tests put their own here.
  static String defaultUrl = const String.fromEnvironment('RELAY_URL', defaultValue: 'wss://rajon-net.ol1n.com/ws');
  static const int _protocol = 1;

  /// How long to look for a host on the Wi-Fi; tests are in a hurry.
  static Duration lanPatience = const Duration(seconds: 15);

  /// The relay's limits.
  static const int nameMax = 24, codeLength = 5;

  final String name, room, face, url, rules;
  final Recipe look;

  /// Opens the room on this device, for others on the same Wi-Fi; no internet needed.
  /// Joining needs no flag, the code tells.
  final bool lan;

  /// Instead of this device's real addresses (tests).
  final List<InternetAddress>? lanAddresses;
  LanRelay? _relay;

  /// Codes that lead here when [code] does not: the device is on more networks.
  List<String> get otherCodes => _relay?.codes.skip(1).toList() ?? const [];

  NetPhase phase = NetPhase.connecting;
  String code = '';
  int me = 0, host = 0;
  List<NetPlayer> players = const [];
  NetStart? start;

  /// Why the session ended: a reason from the relay, `offline` when it could not be
  /// reached (`lanOffline` on the Wi-Fi), `noWifi` when there is nobody to host for, `lost` when the line broke; null when we left ourselves.
  String? error;

  /// Slots whose world went another way than ours; empty in a healthy game.
  final Set<int> drifted = {};

  /// The player at this index of [Sim.players] left.
  void Function(int index, String name)? onLeft;

  WebSocket? _socket;
  Timer? _ping;
  int _rtt = 0;
  final Stopwatch _clock = Stopwatch()..start();
  Lockstep? _game;
  final List<void Function(Lockstep)> _early = [];
  bool _disposed = false;

  bool get isHost => me == host;
  bool get canStart => phase == NetPhase.lobby && isHost && players.length > 1;
  Lockstep? get game => _game;

  String nameOf(int slot) => players.where((p) => p.slot == slot).firstOrNull?.name ?? '';

  Future<void> _open() async {
    final toLan = room.length == LanCode.length;
    try {
      final WebSocket socket;
      if (lan) {
        final relay = await LanRelay.open(addresses: lanAddresses);
        if (relay == null) return _close('noWifi');
        if (phase == NetPhase.closed) return unawaited(relay.close());
        _relay = relay;
        socket = await _connect(relay.url);
      } else if (toLan) {
        final at = LanCode.decode(room);
        if (at == null) return _close('notFound');
        socket = await _connectLan('ws://${at.$1.address}:${at.$2}/ws?room=${room.toUpperCase()}');
      } else {
        // The code is in the address: it leads the connection to the room's own server.
        socket = await _connect(room.isEmpty ? url : '$url?room=${Uri.encodeQueryComponent(room)}');
      }
      if (phase == NetPhase.closed) return unawaited(socket.close());
      _socket = socket;
      socket.listen(_onMessage, onDone: () => _close(_reason(socket)), onError: (_) => _close('lost'));
      _send({
        't': 'hello',
        'v': _protocol,
        'sim': rules,
        'name': name,
        'info': {'look': look.toJson(), 'face': face == Wardrobe.ownFace ? '' : face},
      });
      _ping = Timer.periodic(const Duration(seconds: 1), (_) => _sendPing());
    } on Exception {
      _close(lan || toLan ? 'lanOffline' : 'offline');
    }
  }

  static Future<WebSocket> _connect(String to) => WebSocket.connect(to).timeout(const Duration(seconds: 10));

  /// Apple refuses the first tries while the player reads its question about the local
  /// network, so this one keeps trying for a while. Past any proxy: it is next door.
  Future<WebSocket> _connectLan(String to) async {
    final client = HttpClient()
      ..findProxy = ((_) => 'DIRECT')
      ..connectionTimeout = const Duration(seconds: 4);
    final since = Stopwatch()..start();
    try {
      while (true) {
        try {
          return await WebSocket.connect(to, customClient: client).timeout(const Duration(seconds: 6));
        } on Exception {
          if (phase == NetPhase.closed || since.elapsed > lanPatience) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 700));
        }
      }
    } finally {
      client.close();
    }
  }

  String _reason(WebSocket s) => (s.closeReason ?? '').isEmpty ? 'lost' : s.closeReason!;

  void _send(Map<String, Object?> m) => _out(jsonEncode(m));

  /// The game may still run a few ticks after the line broke; writing would throw.
  void _out(Object data) {
    final s = _socket;
    if (phase != NetPhase.closed && s != null && s.readyState == WebSocket.open) s.add(data);
  }

  void _sendPing() => _send({'t': 'ping', 'ts': _clock.elapsedMilliseconds, 'rtt': _rtt});

  /// The host starts the game for everyone in the room.
  void startGame(NetStart s) {
    if (canStart) _send({'t': 'start', 'data': s.toJson()});
  }

  void _onMessage(Object? data) {
    if (phase == NetPhase.closed) return;
    try {
      if (data is List<int>) return _toGame((g) => g.receive(Uint8List.fromList(data)));
      final m = (jsonDecode(data! as String) as Map).cast<String, Object?>();
      switch (m['t']) {
        case 'room':
          code = m['code']! as String;
          me = m['you']! as int;
          host = m['host']! as int;
          _players(m['players']);
          if (phase == NetPhase.connecting) _sendPing();
          phase = NetPhase.lobby;
          notifyListeners();
        case 'start':
          _players(m['players']);
          start = NetStart.fromJson(m['data']);
          phase = NetPhase.playing;
          notifyListeners();
        case 'pong':
          final took = _clock.elapsedMilliseconds - (m['ts']! as int);
          _rtt = _rtt == 0 ? took : ((_rtt * 3 + took) / 4).round();
        case 'hash':
          final slot = m['slot']! as int, tick = m['tick']! as int, fp = m['fp']! as int;
          _toGame((g) => g.checkHash(slot, tick, fp));
        case 'left':
          host = m['host']! as int;
          final slot = m['slot']! as int, tick = m['tick']! as int;
          _toGame((g) => g.playerLeft(slot, tick));
      }
    } on FormatException {
      _close('bad');
    } on TypeError {
      _close('bad');
    }
  }

  void _players(Object? list) =>
      players = [for (final p in list! as List) NetPlayer.fromJson((p as Map).cast<String, Object?>())];

  /// Messages may come before the game's map is loaded; they wait in order.
  void _toGame(void Function(Lockstep) m) {
    final g = _game;
    g == null ? _early.add(m) : m(g);
  }

  /// Input delay in ticks, worked out alike on every device: the way between the two
  /// slowest lines, a packet's worth of ticks and some room for jitter.
  static int delayFor(Iterable<int> rtts) {
    final worst = rtts.toList()..sort();
    final way = worst.reversed.take(2).fold(0, (a, b) => a + b) / 2;
    final ticks = (way * Balance.ticksPerSecond / 1000).ceil() + Balance.netTicksPerPacket + Balance.netJitterTicks;
    return math.min(ticks, Balance.netDelayMax);
  }

  /// Begins the lockstep over [sim], which must be new and made from [start].
  Lockstep begin(Sim sim) {
    final s = start!;
    sim
      ..dayNight = s.dayNight
      ..weatherOn = s.weather;
    for (final (i, p) in players.indexed) {
      sim.wardrobe
        ..setPlayer(i, p.look)
        ..setFace(i, p.face);
    }
    final g = Lockstep(
      sim: sim,
      slots: [for (final p in players) p.slot],
      me: me,
      delay: delayFor(players.map((p) => p.rtt)),
      send: _out,
      sendHash: (tick, fp) => _send({'t': 'hash', 'tick': tick, 'fp': fp}),
      onLeft: (index, slot) {
        sim.wardrobe.removePlayer(index);
        onLeft?.call(index, nameOf(slot));
      },
      onDesync: (slot, _) {
        if (drifted.add(slot)) notifyListeners();
      },
    );
    // With everybody in: the mode places them itself.
    if (s.spy case final district?) sim.startSpy(district);
    sim.events.clear();
    _game = g;
    try {
      for (final m in _early) {
        m(g);
      }
    } on FormatException {
      _close('bad');
    }
    _early.clear();
    return g;
  }

  void _close(String? why) {
    if (phase == NetPhase.closed) return;
    phase = NetPhase.closed;
    error = why;
    _ping?.cancel();
    unawaited(_socket?.close());
    unawaited(_relay?.close());
    if (!_disposed) notifyListeners();
  }

  /// Leaves the room or the game.
  void leave() => _close(null);

  @override
  void dispose() {
    _disposed = true;
    _close(null);
    super.dispose();
  }
}
