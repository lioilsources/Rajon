import 'dart:io';

/// The room code of a game played without the internet (docs/sit.md): it carries the
/// host's address on the Wi-Fi, so nothing has to be searched for in the network.
/// Seven characters; the codes of the internet relay have five.
abstract final class LanCode {
  static const int length = 7;

  /// The host takes the first of these that is free.
  static const int firstPort = 47311, ports = 6;

  /// The relay's alphabet: no 0/O, 1/I/L.
  static const String _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static String encode(InternetAddress address, int port) {
    final b = address.rawAddress;
    var v = (((b[0] << 8 | b[1]) << 8 | b[2]) << 8 | b[3]) * ports + (port - firstPort);
    final out = List.filled(length, '');
    for (var i = length - 1; i >= 0; i--) {
      out[i] = _alphabet[v % _alphabet.length];
      v ~/= _alphabet.length;
    }
    return out.join();
  }

  /// Null for anything that is no address in a home network: a typo must not send
  /// the app to a stranger.
  static (InternetAddress, int)? decode(String code) {
    if (code.length != length) return null;
    var v = 0;
    for (final c in code.toUpperCase().split('')) {
      final i = _alphabet.indexOf(c);
      if (i < 0) return null;
      v = v * _alphabet.length + i;
    }
    final port = firstPort + v % ports;
    v ~/= ports;
    if (v > 0xffffffff) return null;
    final address = InternetAddress('${v >> 24}.${v >> 16 & 255}.${v >> 8 & 255}.${v & 255}');
    return isLocal(address) ? (address, port) : null;
  }

  static bool isLocal(InternetAddress a) {
    if (a.type != InternetAddressType.IPv4) return false;
    final [x, y, _, _] = a.rawAddress;
    return x == 10 || x == 127 || (x == 172 && y >= 16 && y < 32) || (x == 192 && y == 168) || (x == 169 && y == 254);
  }

  /// This device's addresses others may reach, the likeliest first.
  static Future<List<InternetAddress>> addresses() async {
    final found = <(int, InternetAddress)>[];
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      final rank = interfaceRank(i.name);
      if (rank == null) continue;
      for (final a in i.addresses) {
        if (!a.isLoopback && !a.isLinkLocal && isLocal(a)) found.add((rank, a));
      }
    }
    // The sort is not stable; the address decides between equals.
    found.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.address.compareTo(b.$2.address));
    return [for (final (_, a) in found) a];
  }

  static final RegExp _elsewhere = RegExp(
    // Mobile data, VPNs, Apple's own links, containers and virtual machines.
    r'^(pdp_ip|rmnet|r_rmnet|ccmni|v4-|clat|utun|tun|tap|ppp|ipsec|wg|zt|tailscale|awdl|llw|docker|br-|veth|virbr|vmnet|vboxnet)|vethernet|virtual|vmware',
    caseSensitive: false,
  );
  static final RegExp _wifi = RegExp(r'^(en|wl|ap|swlan|softap|eth)|wi-?fi', caseSensitive: false);

  /// Null for an interface other players cannot come through.
  static int? interfaceRank(String name) => _elsewhere.hasMatch(name)
      ? null
      : _wifi.hasMatch(name)
      ? 0
      : 1;
}
