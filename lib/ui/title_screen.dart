import 'package:flutter/material.dart';

import '../game/palette.dart';
import '../game/radio.dart';
import '../l10n/app_localizations.dart';
import '../core/look/wardrobe.dart';
import 'game_screen.dart';
import 'net_screen.dart';
import 'settings_screen.dart';
import 'wardrobe_screen.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  @override
  void initState() {
    super.initState();
    TitleMusic.start();
  }

  @override
  void dispose() {
    TitleMusic.stop();
    super.dispose();
  }

  /// Into the game: the title music stops and starts again on the way back.
  /// A new game starts in the wardrobe (plan Z4): the look and the gang, then the streets.
  Future<void> _play({bool fresh = false}) async {
    Wardrobe? wardrobe;
    if (fresh) {
      wardrobe = Wardrobe();
      final go = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/wardrobe'),
          builder: (_) => WardrobeScreen(wardrobe: wardrobe!, fresh: true),
        ),
      );
      if (go != true || !mounted) return;
    }
    TitleMusic.stop();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/game'),
        builder: (_) => GameScreen(fresh: fresh, wardrobe: wardrobe),
      ),
    );
    if (mounted) TitleMusic.start();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 3),
              Text(
                l.titleKicker,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: Palette.accent,
                  letterSpacing: 3,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.appTitle,
                key: const Key('title'),
                style: theme.textTheme.displayLarge?.copyWith(color: Palette.text, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              Text(l.titleTagline, style: theme.textTheme.bodyLarge?.copyWith(color: Palette.muted, height: 1.5)),
              const Spacer(flex: 2),
              // Side by side: a phone on its side has no height to spare.
              SizedBox(
                height: 56,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: FilledButton(
                        key: const Key('play'),
                        onPressed: _play,
                        child: Text(l.playButton, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: OutlinedButton.icon(
                        key: const Key('netPlay'),
                        icon: const Icon(Icons.group),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(name: '/room'),
                            builder: (_) => const NetScreen(),
                          ),
                        ),
                        label: Text(l.netTitle, maxLines: 2, textAlign: TextAlign.center),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    key: const Key('newGame'),
                    onPressed: () => _play(fresh: true),
                    child: Text(l.newGameButton, style: const TextStyle(color: Palette.muted)),
                  ),
                  TextButton(
                    key: const Key('settings'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: '/settings'),
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                    child: Text(l.settingsButton, style: const TextStyle(color: Palette.muted)),
                  ),
                  TextButton(
                    onPressed: () => _about(context, l),
                    child: Text(l.aboutButton, style: const TextStyle(color: Palette.muted)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _about(BuildContext context, AppLocalizations l) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.aboutTitle),
        content: Text(l.aboutBody),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l.closeButton))],
      ),
    );
  }
}
