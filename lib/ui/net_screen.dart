import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/balance.dart';
import '../core/look/wardrobe.dart';
import '../game/input_scheme.dart';
import '../game/net/lan_code.dart';
import '../game/net/net_session.dart';
import '../game/palette.dart';
import '../game/portraits.dart';
import '../game/save_store.dart';
import '../l10n/app_localizations.dart';
import 'game_screen.dart';
import 'site_names.dart';

/// Why a network game did not start or ended, in the player's language.
String netErrorText(AppLocalizations l, String reason) => switch (reason) {
  'offline' => l.netOffline,
  'version' => l.netVersion,
  'notFound' => l.netNotFound,
  'full' => l.netFull,
  'running' => l.netRunning,
  'busy' => l.netBusy,
  'noWifi' => l.netNoWifi,
  'lanOffline' => l.netLanOffline,
  _ => l.netLost,
};

/// Playing over the network (plan Z6b): open a room or enter its code, wait for the
/// others, and the host starts.
class NetScreen extends StatefulWidget {
  const NetScreen({super.key, this.url});

  /// Another relay than the built-in one (tests).
  final String? url;

  @override
  State<NetScreen> createState() => _NetScreenState();
}

class _NetScreenState extends State<NetScreen> {
  final TextEditingController _name = TextEditingController(text: Settings.netName.value);
  final TextEditingController _code = TextEditingController();
  NetSession? _session;
  String? _error;
  bool _busy = false;

  /// The host's choice: "Na špiona" (plan Z6c) and where.
  bool _spy = false;
  String _district = Balance.spyDistricts.first;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _session?.dispose();
    super.dispose();
  }

  Future<void> _connect(String room, {bool lan = false}) async {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    unawaited(Settings.setNetName(name));
    // Dressed as in the saved game, if there is one.
    final Wardrobe w = await SaveStore.wardrobe();
    if (!mounted) return;
    final s = NetSession(name: name, room: room, lan: lan, look: w.player(0), face: w.face(0), url: widget.url);
    s.addListener(() => _onSession(s));
    setState(() {
      _session = s;
      _busy = false;
    });
  }

  void _onSession(NetSession s) {
    if (!mounted || _session != s) return;
    if (s.phase == NetPhase.playing && s.game == null && s.drifted.isEmpty) {
      // The game takes the session over and ends it.
      _session = null;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/game'),
          builder: (_) => GameScreen(net: s),
        ),
      );
      return;
    }
    setState(() {
      if (s.phase != NetPhase.closed) return;
      _error = s.error;
      _session = null;
      // Disposing a notifier inside its own notification is not allowed.
      scheduleMicrotask(s.dispose);
    });
  }

  void _leave() {
    final s = _session;
    setState(() => _session = null);
    s?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = _session;
    return Scaffold(
      appBar: AppBar(title: Text(l.netTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: s == null
                    ? _entry(l)
                    : s.phase == NetPhase.lobby
                    ? _lobby(l, s)
                    : [
                        const SizedBox(height: 40),
                        const Center(child: CircularProgressIndicator()),
                        const SizedBox(height: 16),
                        Center(child: Text(l.netConnecting)),
                        TextButton(onPressed: _leave, child: Text(l.backButton)),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _entry(AppLocalizations l) => [
    Text(l.netIntro, style: const TextStyle(color: Palette.muted)),
    const SizedBox(height: 20),
    TextField(
      key: const Key('netName'),
      controller: _name,
      maxLength: NetSession.nameMax,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: l.netName, border: const OutlineInputBorder()),
      onChanged: (_) => setState(() {}),
    ),
    const SizedBox(height: 8),
    FilledButton(
      key: const Key('netCreate'),
      onPressed: _name.text.trim().isEmpty ? null : () => _connect(''),
      child: Text(l.netCreate),
    ),
    const SizedBox(height: 8),
    OutlinedButton(
      key: const Key('netCreateLan'),
      onPressed: _name.text.trim().isEmpty ? null : () => _connect('', lan: true),
      child: Text(l.netCreateLan),
    ),
    const SizedBox(height: 8),
    Text(l.netLanHint, style: const TextStyle(color: Palette.muted)),
    const SizedBox(height: 24),
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: const Key('netCode'),
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
              LengthLimitingTextInputFormatter(LanCode.length),
              TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
            ],
            decoration: InputDecoration(labelText: l.netCode, border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 56,
          child: OutlinedButton(
            key: const Key('netJoin'),
            onPressed:
                _name.text.trim().isEmpty || !const [NetSession.codeLength, LanCode.length].contains(_code.text.length)
                ? null
                : () => _connect(_code.text),
            child: Text(l.netJoin),
          ),
        ),
      ],
    ),
    if (_error case final e?) ...[
      const SizedBox(height: 20),
      Text(
        netErrorText(l, e),
        key: const Key('netError'),
        style: const TextStyle(color: Palette.accent),
      ),
    ],
  ];

  List<Widget> _lobby(AppLocalizations l, NetSession s) => [
    Text(
      l.netCode,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Palette.muted),
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SelectableText(
          s.code,
          key: const Key('netRoomCode'),
          style: const TextStyle(color: Palette.text, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 6),
        ),
        IconButton(
          tooltip: l.netCopy,
          icon: const Icon(Icons.copy),
          onPressed: () => Clipboard.setData(ClipboardData(text: s.code)),
        ),
      ],
    ),
    Text(
      s.lan ? l.netShareLan : l.netShare,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Palette.muted),
    ),
    if (s.otherCodes.isNotEmpty)
      Text(
        l.netOtherCodes(s.otherCodes.join(', ')),
        key: const Key('netOtherCodes'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Palette.muted),
      ),
    const SizedBox(height: 20),
    for (final p in s.players)
      ListTile(
        key: Key('netPlayer${p.slot}'),
        leading: p.face.isEmpty ? const CircleAvatar(child: Icon(Icons.person)) : Portrait(p.face, size: 40),
        title: Text(p.name),
        subtitle: p.slot == s.host ? Text(l.netHost) : null,
        trailing: p.slot == s.me ? Text(l.netYou, style: const TextStyle(color: Palette.muted)) : null,
      ),
    const SizedBox(height: 20),
    if (s.isHost) ...[
      SegmentedButton<bool>(
        key: const Key('netMode'),
        segments: [
          ButtonSegment(value: false, label: Text(l.modeFree)),
          ButtonSegment(value: true, label: Text(l.modeSpy)),
        ],
        selected: {_spy},
        onSelectionChanged: (v) => setState(() => _spy = v.first),
      ),
      const SizedBox(height: 8),
      Text(
        _spy ? l.spyRules : l.modeFreeHint,
        key: const Key('netModeHint'),
        style: const TextStyle(color: Palette.muted),
      ),
      if (_spy) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('netDistrict'),
          initialValue: _district,
          decoration: InputDecoration(labelText: l.spyDistrict, border: const OutlineInputBorder()),
          items: [for (final d in Balance.spyDistricts) DropdownMenuItem(value: d, child: Text(districtName(l, d)))],
          onChanged: (d) => setState(() => _district = d ?? _district),
        ),
      ],
      const SizedBox(height: 20),
      FilledButton(
        key: const Key('netStart'),
        onPressed: s.canStart
            ? () => s.startGame(
                NetStart(
                  seed: math.Random().nextInt(1 << 30),
                  dayNight: Settings.dayNight.value,
                  weather: Settings.weather.value,
                  spy: _spy ? _district : null,
                ),
              )
            : null,
        child: Text(s.players.length > 1 ? l.netStart : l.netNeedMore),
      ),
    ] else
      Text(l.netWaitHost, textAlign: TextAlign.center),
    TextButton(key: const Key('netLeave'), onPressed: _leave, child: Text(l.netLeave)),
  ];
}
