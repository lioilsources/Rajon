import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/balance.dart';
import '../core/combat/weapons.dart';
import '../core/look/cast.dart';
import '../core/look/wardrobe.dart';
import '../core/map/world_data.dart';
import '../core/places/base.dart';
import '../core/places/jobs.dart';
import '../core/places/shops.dart';
import '../core/sim.dart';
import '../game/palette.dart';
import '../game/portraits.dart';
import '../game/rajon_game.dart';
import '../game/site_style.dart';
import '../l10n/app_localizations.dart';
import 'hud.dart';
import 'site_names.dart';
import 'wardrobe_screen.dart';

/// What each role sells, in panel order. The bar lists per member of the
/// [crew] and per fallen member waiting there ([back], indices into the records).
List<ShopOrder> ordersFor(SiteRole role, {int crew = 0, Iterable<int> back = const []}) => switch (role) {
  SiteRole.bistro => const [ShopOrder(ShopItem.food)],
  SiteRole.armory => [
    const ShopOrder(ShopItem.vest),
    for (var i = 0; i < handWeapons.length; i++) ShopOrder(ShopItem.ammo, i),
    for (var i = 0; i < handWeapons.length; i++) ShopOrder(ShopItem.upgrade, i),
    for (var i = 0; i < handWeapons.length; i++)
      if (Balance.priceMagazine[i] > 0) ...[ShopOrder(ShopItem.magazine, i), ShopOrder(ShopItem.fastReload, i)],
  ],
  SiteRole.fuel => const [ShopOrder(ShopItem.refuel), ShopOrder(ShopItem.jerrycan)],
  SiteRole.workshop => [
    const ShopOrder(ShopItem.newPlates),
    const ShopOrder(ShopItem.repair),
    const ShopOrder(ShopItem.plate),
    const ShopOrder(ShopItem.wash),
    for (var i = 0; i < Balance.paints.length; i++) ShopOrder(ShopItem.paint, i),
  ],
  SiteRole.bar => [
    const ShopOrder(ShopItem.recruit),
    for (final i in back) ShopOrder(ShopItem.rejoin, i),
    for (var i = 0; i < crew; i++) ...[
      ShopOrder(ShopItem.train, i),
      ShopOrder(ShopItem.arm, i),
      ShopOrder(ShopItem.dismiss, i),
    ],
  ],
  // The base's list depends on the game; see [baseOrders].
  SiteRole.police => const [ShopOrder(ShopItem.payFine)],
  SiteRole.dispatch || SiteRole.harbour || SiteRole.base => const [],
};

/// What the base at [siteIndex] offers (M9b): to buy it, or, when it is the
/// player's, the store, the garage, upgrades and guards.
List<ShopOrder> baseOrders(Sim sim, int siteIndex) {
  final base = sim.base;
  if (base.site == null) return const [ShopOrder(ShopItem.buyBase)];
  if (base.site != siteIndex) return const [];
  final crew = sim.combat.crew;
  return [
    const ShopOrder(ShopItem.stash),
    const ShopOrder(ShopItem.unstash),
    const ShopOrder(ShopItem.park),
    for (var i = 0; i < base.garage.length; i++) ShopOrder(ShopItem.fetch, i),
    for (final u in BaseUpgrade.values)
      if (!base.built.contains(u)) ShopOrder(ShopItem.build, u.index),
    for (var i = 0; i < crew.length; i++) ShopOrder(crew[i].guard ? ShopItem.recall : ShopItem.guard, i),
  ];
}

/// A crew member's name, after their cast member (plan Z4 §5.4); past the cast, names
/// repeat with a number. Names are the same in every language.
String crewName(AppLocalizations l, int i) {
  final n = Wardrobe.castFor(i).name;
  return i < cast.length ? n : '$n ${i ~/ cast.length + 1}';
}

/// The name index of the crew member order [o] is about, or null.
int? crewNameOf(ShopOrder o, Sim sim) {
  final crew = sim.combat.crew;
  final records = sim.combat.records;
  return switch (o.item) {
    ShopItem.train ||
    ShopItem.arm ||
    ShopItem.dismiss ||
    ShopItem.guard ||
    ShopItem.recall => o.arg >= 0 && o.arg < crew.length ? crew[o.arg].name : null,
    ShopItem.rejoin => o.arg >= 0 && o.arg < records.length ? records[o.arg].name : null,
    _ => null,
  };
}

/// Roman numeral for an upgrade tier: tier 1 is "II".
String tierMark(int tier) => const ['', 'II', 'III', 'IV'][tier.clamp(0, 3)];

String itemName(AppLocalizations l, ShopOrder o, Sim sim, PlayerState p) {
  final crew = sim.combat.crew;
  final member = o.arg >= 0 && o.arg < crew.length ? crew[o.arg] : null;
  final record = o.arg >= 0 && o.arg < sim.combat.records.length ? sim.combat.records[o.arg] : null;
  final who = crewName(l, member?.name ?? 0);
  return switch (o.item) {
    ShopItem.train => l.itemTrain(who, '${(member?.level ?? 0) + 1}'),
    ShopItem.arm => l.itemArm(who),
    ShopItem.dismiss => l.itemDismiss(who),
    ShopItem.rejoin => l.itemRejoin(crewName(l, record?.name ?? 0), '${record?.level ?? 1}'),
    ShopItem.upgrade => l.itemUpgrade(
      weaponName(l, handWeapons[o.arg]),
      tierMark(math.min(Balance.weaponTierMax, p.tierOf(handWeapons[o.arg]) + 1)),
    ),
    ShopItem.magazine => l.itemMagazine(
      weaponName(l, handWeapons[o.arg]),
      tierMark(math.min(Balance.weaponTierMax, (p.magTier[handWeapons[o.arg]] ?? 0) + 1)),
    ),
    ShopItem.fastReload => l.itemFastReload(
      weaponName(l, handWeapons[o.arg]),
      tierMark(math.min(Balance.weaponTierMax, (p.reloadTier[handWeapons[o.arg]] ?? 0) + 1)),
    ),
    ShopItem.unstash => l.itemUnstash('${sim.base.stashed}'),
    ShopItem.fetch => l.itemFetch(o.arg < sim.base.garage.length ? vehicleName(l, sim.base.garage[o.arg].kind) : ''),
    ShopItem.build => switch (BaseUpgrade.values[o.arg]) {
      BaseUpgrade.turret => l.itemBuildTurret,
      BaseUpgrade.medic => l.itemBuildMedic,
      BaseUpgrade.garage => l.itemBuildGarage,
      BaseUpgrade.wall => l.itemBuildWall,
    },
    ShopItem.guard => l.itemGuard(who),
    ShopItem.recall => l.itemRecall(who),
    _ => _plainItemName(l, o),
  };
}

String _plainItemName(AppLocalizations l, ShopOrder o) => switch (o.item) {
  ShopItem.food => l.itemFood,
  ShopItem.vest => l.itemVest,
  ShopItem.ammo => l.itemAmmo(weaponName(l, handWeapons[o.arg])),
  ShopItem.refuel => l.itemRefuel,
  ShopItem.repair => l.itemRepair,
  ShopItem.plate => l.itemPlate,
  ShopItem.wash => l.itemWash,
  ShopItem.paint => l.itemPaint,
  ShopItem.recruit => l.itemRecruit,
  ShopItem.buyBase => l.itemBuyBase,
  ShopItem.stash => l.itemStash,
  ShopItem.park => l.itemPark,
  ShopItem.jerrycan => l.itemJerrycan,
  ShopItem.newPlates => l.itemNewPlates,
  ShopItem.payFine => l.itemPayFine,
  ShopItem.train ||
  ShopItem.arm ||
  ShopItem.dismiss ||
  ShopItem.rejoin ||
  ShopItem.upgrade ||
  ShopItem.magazine ||
  ShopItem.fastReload ||
  ShopItem.unstash ||
  ShopItem.fetch ||
  ShopItem.build ||
  ShopItem.guard ||
  ShopItem.recall => '',
};

String refusalText(AppLocalizations l, SimEvent e) => switch (e.refusal) {
  ShopRefusal.noMoney => l.msgNoMoney(e.amount.ceil().toString()),
  ShopRefusal.notHere => l.msgNotHere,
  ShopRefusal.notNeeded => l.msgNotNeeded,
  ShopRefusal.needVehicle => l.msgNeedVehicle,
  ShopRefusal.cannot || null => l.msgCannot,
};

/// The button that appears at a place's door.
class PlaceButton extends StatelessWidget {
  const PlaceButton({super.key, required this.game, required this.onOpen});

  final RajonGame game;
  final ValueChanged<Site> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        final site = game.sim.shops.siteAt(game.self);
        if (site == null) return const SizedBox.shrink();
        return FilledButton.icon(
          key: const Key('placeButton'),
          style: FilledButton.styleFrom(backgroundColor: SiteStyle.colour(site.role), foregroundColor: Palette.night),
          onPressed: () => onOpen(site),
          icon: Icon(SiteStyle.icon(site.role)),
          // With the controller in use, the button it is on (Prompts/07-PLAN-gamepad.md §1.6).
          label: Text('${game.padActive.value ? 'Ⓐ ' : ''}${l.placeOpen(siteName(l, site))}'),
        );
      },
    );
  }
}

/// A place's panel: what it sells, prices, money. The game is paused meanwhile.
class PlacePanel extends StatefulWidget {
  const PlacePanel({super.key, required this.game, required this.site});

  final RajonGame game;
  final Site site;

  @override
  State<PlacePanel> createState() => _PlacePanelState();
}

class _PlacePanelState extends State<PlacePanel> {
  String? _note;

  Future<void> _buy(ShopOrder o) async {
    final e = await widget.game.buy(o);
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _note = e == null
          ? null
          : e.kind == SimEventKind.paid
          ? (e.amount > 0 ? l.msgPaid(e.amount.round().toString()) : l.msgDone)
          : refusalText(l, e);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sim = widget.game.sim;
    final p = widget.game.self;
    final siteIndex = sim.world?.sites.indexOf(widget.site) ?? -1;
    final orders = widget.site.role == SiteRole.base
        ? baseOrders(sim, siteIndex)
        : ordersFor(
            widget.site.role,
            crew: sim.combat.crew.length,
            back: [
              for (final (i, r) in sim.combat.records.indexed)
                if (r.back) i,
            ],
          );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          key: const Key('placePanel'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(SiteStyle.icon(widget.site.role), color: SiteStyle.colour(widget.site.role)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    siteName(l, widget.site),
                    style: const TextStyle(color: Palette.text, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l.money(p.money.round().toString()),
                      style: const TextStyle(color: Palette.warm, fontSize: 16),
                    ),
                    Text(
                      l.reputation(p.reputation.round().toString()),
                      key: const Key('reputation'),
                      style: const TextStyle(color: Palette.muted, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.site.role == SiteRole.dispatch)
              _DispatchList(game: widget.game, site: widget.site, onChanged: () => setState(() {}))
            else if (widget.site.role == SiteRole.base && sim.base.site == siteIndex)
              Text(
                l.baseInfo('${sim.base.garage.length}', '${sim.base.stalls}', '${sim.base.stashed}'),
                key: const Key('baseInfo'),
                style: const TextStyle(color: Palette.muted),
              )
            else if (widget.site.role == SiteRole.base && sim.base.site != null)
              Text(l.baseOther, style: const TextStyle(color: Palette.muted))
            else if (orders.isEmpty)
              Text(l.placeNothing, style: const TextStyle(color: Palette.muted)),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in orders)
                    ListTile(
                      key: Key('buy_${o.item.name}_${o.arg}'),
                      dense: true,
                      leading: o.item == ShopItem.paint
                          ? CircleAvatar(radius: 10, backgroundColor: Color(Balance.paints[o.arg]))
                          : switch (crewNameOf(o, sim)) {
                              final n? => Portrait(sim.wardrobe.crewFace(n), size: 28),
                              null => null,
                            },
                      title: Text(itemName(l, o, sim, p), style: const TextStyle(color: Palette.text)),
                      trailing: Text(switch (sim.shops.price(p, o)) {
                        null => switch (sim.shops.reputationNeeded(p, o)) {
                          final r? => l.reputation(r.round().toString()),
                          null => '–',
                        },
                        0 => l.priceFree,
                        final c => l.money(c.round().toString()),
                      }, style: const TextStyle(color: Palette.warm)),
                      enabled: sim.shops.price(p, o) != null,
                      onTap: () => _buy(o),
                    ),
                ],
              ),
            ),
            if (_note != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _note!,
                  key: const Key('placeNote'),
                  style: const TextStyle(color: Palette.text),
                ),
              ),
            if (widget.site.role == SiteRole.bar ||
                (widget.site.role == SiteRole.base && sim.base.site == siteIndex && sim.base.site != null))
              TextButton(
                key: const Key('openWardrobe'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) => WardrobeScreen(
                      wardrobe: sim.wardrobe,
                      crew: [for (final a in sim.combat.crew) a.name],
                      tab: widget.site.role == SiteRole.bar ? 2 : 0,
                    ),
                  ),
                ),
                child: Text(widget.site.role == SiteRole.bar ? l.itemDressCrew : l.itemWardrobe),
              ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('placeClose'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.placeClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// A dispatch's three offers, or the running job with a way to drop it.
class _DispatchList extends StatelessWidget {
  const _DispatchList({required this.game, required this.site, required this.onChanged});

  final RajonGame game;
  final Site site;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sim = game.sim;
    final index = sim.world!.sites.indexOf(site);
    final active = sim.jobs.active;
    const text = TextStyle(color: Palette.text);
    if (active != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${jobName(l, active.offer.kind)}: ${jobObjective(l, active)}', style: text),
          const SizedBox(height: 8),
          Text(l.jobBusy, style: const TextStyle(color: Palette.muted)),
          TextButton(
            key: const Key('jobCancel'),
            onPressed: () {
              game.jobCommand(const JobCommand.cancel());
              onChanged();
            },
            child: Text(l.jobCancel),
          ),
        ],
      );
    }
    final offers = sim.jobs.offers(index);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.jobsTitle, style: const TextStyle(color: Palette.muted)),
        for (final (i, o) in offers.indexed)
          ListTile(
            key: Key('job_$i'),
            dense: true,
            title: Text(
              l.jobOfferLine(
                jobName(l, o.kind),
                ((o.a - site.door).length + (o.b - o.a).length).round().toString(),
                o.reward.round().toString(),
              ),
              style: text,
            ),
            trailing: FilledButton(
              onPressed: () {
                game.jobCommand(JobCommand.take(i));
                Navigator.of(context).pop();
              },
              child: Text(l.jobTake),
            ),
          ),
      ],
    );
  }
}
