import '../balance.dart';
import '../map/world_data.dart';
import '../sim.dart';
import '../vec2.dart';

/// The player's influence by district (M9a, plan 06 §2).
///
/// Jobs and fights raise it where they happen; left alone it drifts back to
/// [Balance.influenceRest]. A district at [Balance.influenceOwned] or more is the
/// player's: cheaper shops, smaller patrols and a daily tribute.
class Influence {
  Influence(this.sim)
    : values = List.filled(sim.world?.districts.districts.length ?? 0, Balance.influenceRest),
      paidDay = sim.calendar.days.floor();

  final Sim sim;

  /// Influence per district, in the order of [DistrictMap.districts].
  final List<double> values;

  /// The last game day a tribute was paid for.
  int paidDay;

  DistrictMap get map => sim.world?.districts ?? DistrictMap.empty;

  /// District index at [p], or -1.
  int at(Vec2 p) => map.at(p.x, p.y);

  bool owned(int i) => i >= 0 && i < values.length && values[i] >= Balance.influenceOwned;

  bool ownedAt(Vec2 p) => owned(at(p));

  /// Below [Balance.influenceHated] the district hates the player (plan Z3).
  bool hated(int i) => i >= 0 && i < values.length && values[i] < Balance.influenceHated;

  bool hatedAt(Vec2 p) => hated(at(p));

  /// A district that hates the player comes back to rest ("make amends", plan Z3).
  void restore(int i) {
    if (i < 0 || i >= values.length || values[i] >= Balance.influenceRest) return;
    values[i] = Balance.influenceRest;
  }

  int get ownedCount => [for (var i = 0; i < values.length; i++) i].where(owned).length;

  /// Adds [amount] (may be negative) to the district at [p]; reports winning or losing it.
  void add(Vec2 p, double amount) {
    final i = at(p);
    if (i < 0 || i >= values.length) return;
    final was = owned(i), wasHated = hated(i);
    values[i] = (values[i] + amount).clamp(0, Balance.influenceMax);
    if (hated(i) && !wasHated) sim.events.add(SimEvent(SimEventKind.districtHated, district: map.districts[i].id));
    if (owned(i) != was) {
      sim.events.add(
        SimEvent(was ? SimEventKind.districtLost : SimEventKind.districtWon, district: map.districts[i].id),
      );
    }
  }

  /// Price factor for shopping at [p].
  double priceFactor(Vec2 p) => ownedAt(p)
      ? 1 - Balance.ownedDiscount
      : hatedAt(p)
      ? 1 + Balance.hatedMarkup
      : 1;

  /// Once a second: drift back to rest; at a new game day the owned districts pay.
  void step() {
    if (sim.tick % Balance.ticksPerSecond != 0) return;
    final drift = Balance.influenceDrift / Balance.dayLength;
    for (var i = 0; i < values.length; i++) {
      final was = owned(i);
      final v = values[i];
      // A district that hates the player does not forgive on its own.
      values[i] = v > Balance.influenceRest
          ? (v - drift).clamp(Balance.influenceRest, Balance.influenceMax)
          : hated(i)
          ? v
          : (v + drift).clamp(0, Balance.influenceRest);
      if (was && !owned(i)) sim.events.add(SimEvent(SimEventKind.districtLost, district: map.districts[i].id));
    }
    final day = sim.calendar.days.floor();
    if (day > paidDay) {
      paidDay = day;
      final n = ownedCount;
      if (n > 0 && sim.players.isNotEmpty) {
        final amount = Balance.tributePerDay * n;
        for (final p in sim.players) {
          p.money += amount / sim.players.length;
        }
        sim.events.add(SimEvent(SimEventKind.tribute, amount: amount));
      }
    }
  }

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(paidDay);
    values.forEach(addDouble);
  }

  Map<String, Object?> toJson() => {
    'day': paidDay,
    'v': {for (var i = 0; i < values.length; i++) map.districts[i].id: values[i]},
  };

  /// Restores by district id; districts the save lacks stay at rest.
  void loadJson(Map<String, Object?>? json) {
    paidDay = (json?['day'] as num?)?.toInt() ?? sim.calendar.days.floor();
    final saved = (json?['v'] as Map?) ?? const {};
    for (var i = 0; i < values.length; i++) {
      final v = saved[map.districts[i].id];
      if (v is num) values[i] = v.toDouble().clamp(0, Balance.influenceMax);
    }
  }
}
