import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/net/lan_code.dart';
import 'package:rajon/game/net/lan_relay.dart';
import 'package:rajon/game/net/net_session.dart';

/// Talks to the relay as a device does; the same checks as server/relay/test.
class Peer {
  Peer(String url, String room, String sim, {Map<String, Object?> hello = const {}}) {
    unawaited(_open(room.isEmpty ? url : '$url?room=${Uri.encodeQueryComponent(room)}', sim, hello));
  }

  Future<void> _open(String url, String sim, Map<String, Object?> hello) async {
    final ws = _ws = await WebSocket.connect(url);
    ws.listen((m) => _in.add(m is String ? jsonDecode(m) : m), onDone: () => _in.add({'closed': ws.closeReason ?? ''}));
    json({'t': 'hello', 'v': 1, 'sim': sim, 'name': 'Test', ...hello});
  }

  late final WebSocket _ws;
  final StreamController<Object?> _in = StreamController();
  late final StreamIterator<Object?> _it = StreamIterator(_in.stream);

  Future<Object?> read() async {
    await _it.moveNext().timeout(const Duration(seconds: 5));
    return _it.current;
  }

  void json(Map<String, Object?> m) => _ws.add(jsonEncode(m));
  void input(int tick, int count, String body) {
    final b = utf8.encode(body), d = Uint8List(5 + b.length);
    ByteData.sublistView(d).setUint32(0, tick);
    d
      ..[4] = count
      ..setAll(5, b);
    _ws.add(d);
  }

  Future<Map<String, Object?>> want(String kind) async {
    final m = await read();
    expect(m, isA<Map<String, Object?>>().having((m) => m['t'], 't', kind));
    return m! as Map<String, Object?>;
  }

  Future<void> wantInput(int slot, int tick, String body) async {
    final d = await read();
    expect(d, isA<Uint8List>());
    d as Uint8List;
    expect((d[0], ByteData.sublistView(d).getUint32(1), utf8.decode(d.sublist(6))), (slot, tick, body));
  }

  Future<void> wantClosed(String reason) async {
    while (true) {
      final m = await read();
      if (m case {'closed': final Object r}) return expect(r, reason);
    }
  }

  Future<void> close() => _ws.close();
}

void main() {
  Future<LanRelay> start([RelayLimits limits = const RelayLimits()]) async {
    final r = (await LanRelay.open(addresses: [InternetAddress.loopbackIPv4], limits: limits))!;
    addTearDown(r.close);
    return r;
  }

  /// Two players in a running game.
  Future<(Peer, Peer)> pair(LanRelay r) async {
    final a = Peer(r.url, '', 's1');
    expect((await a.want('room'))['code'], r.codes.first);
    final b = Peer(r.url, r.codes.first.toLowerCase(), 's1');
    final lobby = await b.want('room');
    expect((lobby['you'], lobby['host'], (lobby['players']! as List).length), (1, 0, 2));
    await a.want('room');
    a.json({
      't': 'start',
      'data': {'seed': 7},
    });
    for (final p in [a, b]) {
      expect((await p.want('start'))['data'], {'seed': 7});
    }
    return (a, b);
  }

  test('the code carries the address and only home networks are let through', () {
    const made = ['192.168.0.12', '10.255.255.254', '172.20.10.1', '169.254.1.1']; // devconv:allow-ip
    for (final ip in [...made, '127.0.0.1']) {
      for (var p = 0; p < LanCode.ports; p++) {
        final code = LanCode.encode(InternetAddress(ip), LanCode.firstPort + p);
        expect(code, hasLength(LanCode.length));
        final (a, port) = LanCode.decode(code.toLowerCase())!;
        expect((a.address, port), (ip, LanCode.firstPort + p));
      }
    }
    final far = LanCode.encode(InternetAddress('8.8.8.8'), LanCode.firstPort);
    for (final bad in [far, '9999999', 'ABCDE', 'ABC DEF', 'ABCDEF0', '']) {
      expect(LanCode.decode(bad), isNull, reason: bad);
    }
  });

  test('mobile data, tunnels and virtual machines are no way in', () {
    for (final n in [
      'pdp_ip0',
      'rmnet_data1',
      'utun3',
      'docker0',
      'awdl0',
      'vEthernet (WSL)',
      'VirtualBox Host-Only',
    ]) {
      expect(LanCode.interfaceRank(n), isNull, reason: n);
    }
    for (final n in ['en0', 'wlan0', 'ap0', 'swlan0', 'eth0', 'Wi-Fi', 'wlp3s0']) {
      expect(LanCode.interfaceRank(n), 0, reason: n);
    }
    // The hotspot of an iPhone; behind its Wi-Fi.
    expect(LanCode.interfaceRank('bridge100'), 1);
  });

  test('input goes on in order, leaving names the first missing tick', () async {
    final (a, b) = await pair(await start());
    a
      ..input(0, 3, 'abc')
      ..input(3, 2, 'de');
    await b.wantInput(0, 0, 'abc');
    await b.wantInput(0, 3, 'de');
    b.input(0, 1, 'x');
    await a.wantInput(1, 0, 'x');
    a.json({'t': 'hash', 'tick': 60, 'fp': 4294967295});
    expect(await b.want('hash'), {'t': 'hash', 'slot': 0, 'tick': 60, 'fp': 4294967295});
    await a.close();
    expect(await b.want('left'), {'t': 'left', 'slot': 0, 'tick': 5, 'host': 1});
  });

  test('a skipped tick and a running game are refused', () async {
    final r = await start();
    final (a, _) = await pair(r);
    await Peer(r.url, r.codes.first, 's1').wantClosed('running');
    a.input(1, 1, 'a');
    await a.wantClosed('bad');
  });

  test('refusals come with their reason', () async {
    final r = await start();
    final code = r.codes.first;
    await Peer(r.url, code, 's1').wantClosed('notFound'); // nobody opened it yet
    await Peer(r.url, 'ZZZZZZZ', 's1').wantClosed('notFound');
    await Peer(r.url, '', 's1', hello: {'v': 2}).wantClosed('version');
    await Peer(r.url, '', 's1', hello: {'name': 'x' * 25}).wantClosed('bad');
    final a = Peer(r.url, '', 's1');
    await a.want('room');
    await Peer(r.url, code, 's2').wantClosed('version');
    for (var i = 1; i < 8; i++) {
      await Peer(r.url, code, 's1').want('room');
    }
    await Peer(r.url, code, 's1').wantClosed('full');
  });

  test('a web page is not let in', () async {
    final r = await start();
    await expectLater(
      WebSocket.connect(r.url, headers: {'origin': 'https://example.com'}),
      throwsA(isA<WebSocketException>()),
    );
  });

  test('the silent are dropped in a game, not in the lobby or while loading', () async {
    const quick = Duration(milliseconds: 200);
    final slow = await start(const RelayLimits(silence: quick));
    final (a, b) = await pair(slow);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    a.input(0, 1, 'a');
    await b.wantInput(0, 0, 'a');

    final strict = await start(const RelayLimits(silence: quick, loading: Duration.zero));
    final (c, d) = await pair(strict);
    await c.wantClosed('');
    await d.wantClosed('');
  });

  test('a flood is cut off', () async {
    final a = Peer((await start(const RelayLimits(burst: 5, msgsPerSec: 1))).url, '', 's1');
    await a.want('room');
    for (var i = 0; i < 10; i++) {
      a.json({'t': 'ping', 'ts': i});
    }
    await a.wantClosed('bad');
  });

  group('the app', () {
    Future<void> closed(NetSession s) async {
      for (var i = 0; s.phase != NetPhase.closed; i++) {
        if (i > 500) fail('waited too long');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    test('says why there is no game over Wi-Fi', () async {
      final patience = NetSession.lanPatience;
      NetSession.lanPatience = Duration.zero;
      addTearDown(() => NetSession.lanPatience = patience);
      final alone = NetSession(name: 'Anna', lan: true, lanAddresses: const []);
      final typo = NetSession(name: 'Anna', room: LanCode.encode(InternetAddress('8.8.8.8'), LanCode.firstPort));
      final nobody = NetSession(
        name: 'Anna',
        room: LanCode.encode(InternetAddress.loopbackIPv4, LanCode.firstPort + LanCode.ports - 1),
      );
      for (final s in [alone, typo, nobody]) {
        addTearDown(s.dispose);
        await closed(s);
      }
      expect([alone.error, typo.error, nobody.error], ['noWifi', 'notFound', 'lanOffline']);
    });

    test('the room ends with its host and frees the port', () async {
      final a = NetSession(name: 'Anna', lan: true, lanAddresses: [InternetAddress.loopbackIPv4]);
      while (a.phase != NetPhase.lobby) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final b = NetSession(name: 'Bob', room: a.code);
      addTearDown(b.dispose);
      while (b.phase != NetPhase.lobby) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final port = LanCode.decode(a.code)!.$2;
      a.dispose();
      await closed(b);
      expect(b.error, 'lost');
      await (await ServerSocket.bind(InternetAddress.anyIPv4, port)).close();
    });
  });
}
