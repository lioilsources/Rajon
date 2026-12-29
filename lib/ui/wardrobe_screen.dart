import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/look/attributes.dart';
import '../core/look/cast.dart';
import '../core/look/recipe.dart';
import '../core/look/wardrobe.dart';
import '../game/figure/figure_look.dart';
import '../game/figure/figure_moves.dart';
import '../game/figure/figure_painter.dart';
import '../game/gang_style.dart';
import '../game/palette.dart';
import '../game/portraits.dart';
import '../game/rajon_pack.dart';
import '../l10n/app_localizations.dart';
import 'figure_lab_screen.dart';
import 'place_panel.dart' show crewName;

/// The label of look attribute [key].
String lookLabel(AppLocalizations l, String key) => switch (key) {
  'gender' => l.lookGender,
  'ethnicity' => l.lookEthnicity,
  'build' => l.lookBuild,
  'height' => l.lookHeight,
  'hair_style' => l.lookHairStyle,
  'hair_color' => l.lookHairColor,
  'beard' => l.lookBeard,
  'outfit' => l.lookOutfit,
  'outfit_color' => l.lookOutfitColor,
  'headwear' => l.lookHeadwear,
  'glasses' => l.lookGlasses,
  _ => key,
};

/// The labels of [key]'s options, in the order of [lookAttributes].
List<String> lookOptionLabels(AppLocalizations l, String key) => switch (key) {
  'gender' => l.lookGenderOptions,
  'ethnicity' => l.lookEthnicityOptions,
  'build' => l.lookBuildOptions,
  'height' => l.lookHeightOptions,
  'hair_style' => l.lookHairStyleOptions,
  'hair_color' => l.lookHairColorOptions,
  'beard' => l.lookBeardOptions,
  'outfit' => l.lookOutfitOptions,
  'outfit_color' => l.lookOutfitColorOptions,
  'headwear' => l.lookHeadwearOptions,
  'glasses' => l.lookGlassesOptions,
  _ => '',
}.split(',');

/// The gang's name, or the default one in the player's language.
String gangName(AppLocalizations l, GangStyle g) => g.name.trim().isEmpty ? l.wardrobeGangDefault : g.name.trim();

/// The wardrobe (plan Z4 §5.2): the player's look, the gang and the crew, with a live
/// figure. Edits [wardrobe] in place. Before a new game ([fresh]) it ends with "Hit the
/// streets", which pops `true`; later it only closes.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key, required this.wardrobe, this.crew = const [], this.fresh = false, this.tab = 0});

  final Wardrobe wardrobe;

  /// Name indices of the crew members who can be dressed.
  final List<int> crew;
  final bool fresh;

  /// The tab to open: 0 the player, 1 the gang, 2 the crew.
  final int tab;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final TabController _tabs = TabController(length: 3, vsync: this, initialIndex: widget.tab)
    ..addListener(() => setState(() {}));
  late final TextEditingController _name = TextEditingController(text: widget.wardrobe.gang.name);
  double _t = 0;

  /// The crew member being dressed (a name index), or null for the first.
  int? _member;

  Wardrobe get _w => widget.wardrobe;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) => setState(() => _t = now.inMicroseconds / 1e6))..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tabs.dispose();
    _name.dispose();
    super.dispose();
  }

  int? get _dressing => widget.crew.isEmpty ? null : (_member ?? widget.crew.first);

  /// The recipe the look tab or the crew tab edits.
  Recipe get _recipe => _tabs.index == 2 && _dressing != null ? _w.crewMember(_dressing!) : _w.player(0);

  void _set(Recipe r) => setState(() {
    if (_tabs.index == 2 && _dressing != null) {
      _w.crew[_dressing!] = r;
    } else {
      _w.setPlayer(0, r);
    }
  });

  FigureLook get _look => _tabs.index == 0 ? FigureLook.fromAttrs(_recipe.full) : GangLook.crew(_recipe, _w.gang);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = _Preview(look: _look, t: _t, gang: _tabs.index == 1 ? _w.gang : null);
    final editor = Column(
      children: [
        TabBar(
          controller: _tabs,
          labelColor: Palette.text,
          unselectedLabelColor: Palette.muted,
          indicatorColor: Palette.accent,
          tabs: [
            Tab(key: const Key('wardrobeTabLook'), text: l.wardrobeTabLook),
            Tab(key: const Key('wardrobeTabGang'), text: l.wardrobeTabGang),
            Tab(key: const Key('wardrobeTabCrew'), text: l.wardrobeTabCrew),
          ],
        ),
        Expanded(
          child: TabBarView(controller: _tabs, children: [_attributes(l, hideColour: false), _gang(l), _crewTab(l)]),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(
        title: Text(l.wardrobeTitle),
        actions: [
          if (_tabs.index != 1)
            TextButton(
              key: const Key('wardrobeShuffle'),
              onPressed: () => _set(Recipe.random(DateTime.now().microsecondsSinceEpoch & 0xFFFFFF)),
              child: Text(l.wardrobeShuffle),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth > box.maxHeight;
            return Column(
              children: [
                Expanded(
                  child: wide
                      ? Row(
                          children: [
                            Expanded(flex: 2, child: preview),
                            Expanded(flex: 3, child: editor),
                          ],
                        )
                      : Column(
                          children: [
                            SizedBox(height: box.maxHeight * 0.3, child: preview),
                            Expanded(child: editor),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: Key(widget.fresh ? 'wardrobeStart' : 'wardrobeDone'),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: Text(widget.fresh ? l.wardrobeStart : l.wardrobeDone),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// One row of choices per attribute. The crew's clothes take the gang's colours.
  /// Takes the look of cast member [m] and their portrait.
  void _pickCast(CastMember m) => setState(() {
    _w
      ..setPlayer(0, Recipe(m.attrs))
      ..setFace(0, m.slug);
  });

  /// Reads an Avatar game pack (`.rajon`): its look, and its portrait as the own face.
  Future<void> _import(AppLocalizations l) async {
    final messenger = ScaffoldMessenger.of(context);
    // iOS and Android pick by type, not by the unknown extension.
    final byType = !kIsWeb && (Platform.isIOS || Platform.isAndroid);
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: 'Rajón',
          extensions: byType ? null : const ['rajon'],
          uniformTypeIdentifiers: const ['public.data'],
        ),
      ],
    );
    if (file == null) return;
    final pack = RajonPack.decode(await file.readAsBytes());
    if (pack == null || !await Portraits.saveOwn(pack.portrait)) {
      messenger.showSnackBar(SnackBar(content: Text(l.wardrobeImportBad)));
      return;
    }
    if (!mounted) return;
    setState(() {
      _w
        ..setPlayer(0, pack.recipe)
        ..setFace(0, Wardrobe.ownFace);
    });
    messenger.showSnackBar(
      SnackBar(content: Text(l.wardrobeImported(pack.name.isEmpty ? l.wardrobeOwnFace : pack.name))),
    );
  }

  Widget _faceTile({required Key key, required String face, required String label, required VoidCallback onTap}) {
    final selected = _w.face(0) == face;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 64,
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: selected ? Palette.accent : Colors.transparent, width: 2),
                ),
                child: Padding(padding: const EdgeInsets.all(2), child: Portrait(face, size: 56)),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: selected ? Palette.text : Palette.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The face picker: the cast, the own face, and import from Avatar.
  Widget _faces(AppLocalizations l) {
    final own = Portraits.ownFile?.existsSync() ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(l.wardrobeFace, style: const TextStyle(color: Palette.muted, fontSize: 12)),
            const Spacer(),
            TextButton.icon(
              key: const Key('wardrobeImport'),
              onPressed: () => _import(l),
              icon: const Icon(Icons.file_open, size: 16),
              label: Text(l.wardrobeImport),
            ),
          ],
        ),
        SizedBox(
          height: 84,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _faceTile(
                key: const Key('face_none'),
                face: '',
                label: l.wardrobeNoFace,
                onTap: () => setState(() => _w.setFace(0, '')),
              ),
              if (own)
                _faceTile(
                  key: const Key('face_own'),
                  face: Wardrobe.ownFace,
                  label: l.wardrobeOwnFace,
                  onTap: () => setState(() => _w.setFace(0, Wardrobe.ownFace)),
                ),
              for (final m in cast)
                _faceTile(key: Key('face_${m.slug}'), face: m.slug, label: m.name, onTap: () => _pickCast(m)),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _attributes(AppLocalizations l, {required bool hideColour}) {
    final r = _recipe;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hideColour) _faces(l),
          for (final e in lookAttributes.entries)
            if (!(hideColour && e.key == 'outfit_color'))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lookLabel(l, e.key), style: const TextStyle(color: Palette.muted, fontSize: 12)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final (i, o) in e.value.indexed)
                          ChoiceChip(
                            key: Key('look_${e.key}_$o'),
                            label: Text(lookOptionLabels(l, e.key).elementAtOrNull(i) ?? o),
                            selected: r[e.key] == o,
                            onSelected: (_) => _set(r.withAttr(e.key, o)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _gang(AppLocalizations l) {
    final g = _w.gang;
    void set(GangStyle s) => setState(() => _w.gang = s);
    Widget swatches(int selected, void Function(int) pick, String key) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < gangColourCount; i++)
          GestureDetector(
            key: Key('${key}_$i'),
            onTap: () => pick(i),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: GangLook.colour(i),
                shape: BoxShape.circle,
                border: Border.all(color: i == selected ? Palette.text : Colors.transparent, width: 3),
              ),
            ),
          ),
      ],
    );
    const caption = TextStyle(color: Palette.muted, fontSize: 12);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('gangName'),
            controller: _name,
            maxLength: GangStyle.nameMax,
            style: const TextStyle(color: Palette.text),
            decoration: InputDecoration(labelText: l.wardrobeGangName, hintText: l.wardrobeGangDefault),
            onChanged: (v) => set(_w.gang.copyWith(name: v)),
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
          ),
          Text(l.wardrobeColourA, style: caption),
          const SizedBox(height: 6),
          swatches(g.colourA, (i) => set(_w.gang.copyWith(colourA: i)), 'gangA'),
          const SizedBox(height: 12),
          Text(l.wardrobeColourB, style: caption),
          const SizedBox(height: 6),
          swatches(g.colourB, (i) => set(_w.gang.copyWith(colourB: i)), 'gangB'),
          const SizedBox(height: 12),
          Text(l.wardrobeEmblem, style: caption),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < gangEmblemCount; i++)
                GestureDetector(
                  key: Key('gangEmblem_$i'),
                  onTap: () => set(_w.gang.copyWith(emblem: i)),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: GangLook.colour(g.colourB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: i == g.emblem ? Palette.text : Colors.transparent, width: 3),
                    ),
                    child: CustomPaint(painter: EmblemPainter(i, GangLook.colour(g.colourA))),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _crewTab(AppLocalizations l) {
    if (widget.crew.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l.wardrobeCrewEmpty,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Palette.muted),
          ),
        ),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final n in widget.crew)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 6),
                  child: ChoiceChip(
                    key: Key('crewMember_$n'),
                    avatar: Portrait(_w.crewFace(n), size: 24, radius: 12),
                    label: Text(crewName(l, n)),
                    selected: _dressing == n,
                    onSelected: (_) => setState(() => _member = n),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(l.wardrobeCrewHint, style: const TextStyle(color: Palette.muted, fontSize: 12)),
        ),
        Expanded(child: _attributes(l, hideColour: true)),
      ],
    );
  }
}

/// The figure standing, walking and aiming, or the gang's emblem on its flag.
class _Preview extends StatelessWidget {
  const _Preview({required this.look, required this.t, this.gang});

  final FigureLook look;
  final double t;
  final GangStyle? gang;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final g = gang;
    if (g != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: GangLook.colour(g.colourB), borderRadius: BorderRadius.circular(16)),
                child: CustomPaint(painter: EmblemPainter(g.emblem, GangLook.colour(g.colourA))),
              ),
            ),
          ),
          Text(
            gangName(l, g),
            key: const Key('gangNamePreview'),
            style: const TextStyle(color: Palette.text, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
        ],
      );
    }
    return Row(
      children: [
        for (final (move, held) in const [
          (FigureMove.stand, Held.none),
          (FigureMove.walk, Held.none),
          (FigureMove.aim, Held.pistol),
        ])
          Expanded(
            child: CustomPaint(painter: LabPainter(move, t, look, held, scale: 0.26), size: Size.infinite),
          ),
      ],
    );
  }
}

/// An emblem filling its box.
class EmblemPainter extends CustomPainter {
  const EmblemPainter(this.emblem, this.colour);

  final int emblem;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) =>
      GangLook.paintEmblem(canvas, size.center(Offset.zero), size.shortestSide * 0.36, emblem, colour);

  @override
  bool shouldRepaint(EmblemPainter old) => old.emblem != emblem || old.colour != colour;
}
