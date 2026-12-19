"""Places with a role (plan §8.6): dispatch, fuel, workshop, bistro, bar, armoury, harbour, base (M9b),
police station (plan Z3).

Candidates come from OSM tags and from `sites:` in overrides.yaml. Each role keeps
a spread-out selection; every site gets a door on the main connected road network,
so it can be reached by road.
"""

from __future__ import annotations

import math
import struct
from collections import defaultdict

from shapely.geometry import Point

# Roles; keep in sync with SiteRole in lib/core/map/world_data.dart.
DISPATCH, FUEL, WORKSHOP, BISTRO, BAR, ARMORY, HARBOUR, BASE, POLICE = 1, 2, 3, 4, 5, 6, 7, 8, 9
ROLE_NAMES = {"dispatch": DISPATCH, "fuel": FUEL, "workshop": WORKSHOP, "bistro": BISTRO, "bar": BAR,
              "armory": ARMORY, "harbour": HARBOUR, "base": BASE, "police": POLICE}

# How many of each role to keep (the most spread-out ones); at least MIN_PER_ROLE must exist.
TARGET = {DISPATCH: 3, FUEL: 8, WORKSHOP: 4, BISTRO: 6, BAR: 4, ARMORY: 3, HARBOUR: 4, BASE: 4, POLICE: 4}
MIN_PER_ROLE = 3
DOOR_REACH = 90.0  # a site farther from the main road network is dropped
# Berths lie out on the river, often down a footpath from the nearest road.
DOOR_REACH_HARBOUR = 360.0
MARGIN = 40.0  # metres inside the world box
# Every district centre has a pump within this distance; where OSM has none, one is added
# by the nearest main road (plan Z1).
FUEL_REACH = 1200.0
FUEL_SETBACK = 8.0  # the added pump stands this far off the road


def _osm_role(tags: dict) -> int | None:
    a, s = tags.get("amenity"), tags.get("shop")
    if a == "fuel":
        return FUEL
    if s == "car_repair":
        return WORKSHOP
    if a in ("fast_food", "restaurant"):
        return BISTRO
    if a in ("pub", "bar"):
        return BAR
    if a == "police":
        return POLICE
    return None


def _candidates(mb) -> dict[int, list[tuple[float, float, str]]]:
    inner = mb.world_box.buffer(-MARGIN)
    out: dict[int, list] = defaultdict(list)

    def add(role, x, y, source):
        if inner.contains(Point(x, y)):
            out[role].append((x, y, source))

    for nid, tags in sorted(mb.osm.node_tags.items()):
        role = _osm_role(tags)
        if role is None:
            continue
        p = mb.geo.xy(nid)
        if p is not None:
            add(role, p[0], p[1], f"node {nid}")
    for wid, (_, tags) in sorted(mb.osm.ways.items()):
        role = _osm_role(tags)
        if role is None:
            continue
        g = mb.geo.polygon(wid)
        if g is not None and not g.is_empty:
            c = g.representative_point()
            add(role, c.x, c.y, f"way {wid}")
    for b in mb.berths:
        add(HARBOUR, b.x, b.y, "berth")
    for entry in mb.overrides.get("sites") or []:
        lat, lon = entry["at"]
        x, y = mb.proj(lon, lat)
        add(ROLE_NAMES[entry["role"]], x, y, f"override {entry.get('note', '')}".strip())
    return out


def _spread(items: list, n: int, fixed: list) -> list:
    """Farthest-point selection, starting from the manual ones, in a stable order."""
    chosen = list(fixed)
    rest = [c for c in items if c not in fixed]
    if not chosen and rest:
        chosen.append(rest.pop(0))
    while rest and len(chosen) < n:
        best = max(rest, key=lambda c: min(math.hypot(c[0] - d[0], c[1] - d[1]) for d in chosen))
        chosen.append(best)
        rest.remove(best)
    return chosen


def _main_component(mb) -> set[int]:
    adj = defaultdict(set)
    for e in mb.road_edges:
        adj[e["a"]].add(e["b"])
        adj[e["b"]].add(e["a"])
    seen: set[int] = set()
    best: set[int] = set()
    for start in sorted(adj):
        if start in seen:
            continue
        comp, stack = {start}, [start]
        while stack:
            n = stack.pop()
            for m in adj[n]:
                if m not in comp:
                    comp.add(m)
                    stack.append(m)
        seen |= comp
        if len(comp) > len(best):
            best = comp
    return best


def _district_pumps(mb, pumps: list, lines: list) -> list:
    """Pumps for district centres with none in reach, on the nearest main road (rank 3 and up)."""
    comp = _main_component(mb)
    main = [e["line"] for e in mb.road_edges if e["a"] in comp and e["rank"] >= 3] or lines
    added: list = []
    for d in mb.overrides.get("districts") or []:
        lat, lon = d["at"]
        x, y = mb.proj(lon, lat)
        c = Point(x, y)
        if any(math.hypot(p[3] - x, p[4] - y) <= FUEL_REACH for p in pumps + added):
            continue
        line = min(main, key=lambda ln: ln.distance(c))
        door = line.interpolate(line.project(c))
        dx, dy = c.x - door.x, c.y - door.y
        n = math.hypot(dx, dy) or 1.0
        added.append((door.x + dx / n * FUEL_SETBACK, door.y + dy / n * FUEL_SETBACK,
                      f"district {d['id']}", door.x, door.y))
        mb.report.notes.append(f"fuel: added a pump for district {d['id']}")
    return added


def build_sites(mb) -> None:
    comp = _main_component(mb)
    lines = [e["line"] for e in mb.road_edges if e["a"] in comp and e["rank"] <= 4]
    cands = _candidates(mb)
    sites = []
    for role in sorted(TARGET):
        items = []
        for x, y, source in cands.get(role, []):
            p = Point(x, y)
            line = min(lines, key=lambda ln: ln.distance(p))
            if line.distance(p) > (DOOR_REACH_HARBOUR if role == HARBOUR else DOOR_REACH):
                mb.report.notes.append(f"site {role} at {source} is {line.distance(p):.0f} m from the road network, dropped")
                continue
            door = line.interpolate(line.project(p))
            items.append((x, y, source, door.x, door.y))
        if role == FUEL:
            items += _district_pumps(mb, items, lines)
        fixed = [c for c in items if c[2].startswith(("override", "district"))]
        picked = _spread(items, max(TARGET[role], len(fixed)), fixed)
        # Only a map with configured sites must have them all (the small test sample has none).
        if len(picked) < MIN_PER_ROLE and mb.overrides.get("sites"):
            mb.report.errors.append(f"role {role}: only {len(picked)} sites (need {MIN_PER_ROLE}); add some to overrides.yaml")
        picked.sort(key=lambda c: (round(c[1]), round(c[0])))
        for k, (x, y, _, dx, dy) in enumerate(picked):
            sites.append((role, k, x, y, dx, dy))
        mb.report.counts[f"sites role {role}"] = len(picked)
    mb.sites = sites


def write_sites(mb, out) -> None:
    import build as B

    out.write(struct.pack("<H", len(mb.sites)))
    for role, k, x, y, dx, dy in mb.sites:
        out.write(struct.pack("<hhhhBB", B.clamp16(B.q(x)), B.clamp16(B.q(y)), B.clamp16(B.q(dx)), B.clamp16(B.q(dy)),
                              role, k))
