"""World extras for M2: surface grid, boat berths, ferries and parking slots.

Kept apart from build.py to keep that file readable. Functions take the MapBuild.
"""

from __future__ import annotations

import math
import struct
from collections import defaultdict
from dataclasses import dataclass

import numpy as np
import shapely
from PIL import Image, ImageDraw
from scipy import ndimage
from shapely.geometry import Point

import graph
import roofs
import sites

SURFACE_CELL = 1.0  # metres
S_ROAD, S_FOOT, S_WATER = 1, 2, 4

# Boat hull used to place berths; keep in sync with Balance.vehicles[boat] in lib/core/balance.dart.
BOAT_LENGTH, BOAT_WIDTH = 8.0, 3.0
# A berth's hull edge is at most this far from the shore (plan M2: within 3 m of walkable ground).
BERTH_MAX_GAP = 2.0
BERTH_SEARCH = 45.0

PARK_CLASSES = {"residential", "unclassified", "living_street"}
PARK_STEP = 7.0
PARK_CAR_WIDTH = 1.8


@dataclass
class Berth:
    kind: int  # 0 boat, 1 ferry
    x: float
    y: float
    heading: float  # radians, 0 = north, clockwise
    shore: float  # metres from hull edge to the shore
    source: str

    @property
    def kind_name(self) -> str:
        return "přívoz" if self.kind == 1 else "loď"


def heading_of(dx: float, dy: float) -> float:
    return math.atan2(dx, -dy) % (2 * math.pi)


def build_extras(mb) -> None:
    surface_grid(mb)
    berths(mb)
    parking(mb)
    graph.build_graph(mb)
    pickup_spots(mb)
    sites.build_sites(mb)
    roofs.build_roofs(mb)


def surface_grid(mb) -> None:
    import build as B

    x0, y0, x1, y1 = mb.world
    w, h = int(math.ceil((x1 - x0) / SURFACE_CELL)), int(math.ceil((y1 - y0) / SURFACE_CELL))
    layers = {S_ROAD: [B.ROAD], S_FOOT: [B.SIDEWALK, B.PATH, B.STEPS, B.PLAZA, B.PIER, B.ZEBRA], S_WATER: [B.WATER]}
    grid = np.zeros((h, w), dtype=np.uint8)
    for flag, kinds in layers.items():
        img = Image.new("1", (w, h), 0)
        draw = ImageDraw.Draw(img)
        for (layer, kind), polys in sorted(mb.ground.items()):
            if kind not in kinds:
                continue
            for p in polys:
                draw.polygon([((x - x0) / SURFACE_CELL, (y - y0) / SURFACE_CELL) for x, y in p.exterior.coords], fill=1)
                for ring in p.interiors:
                    draw.polygon([((x - x0) / SURFACE_CELL, (y - y0) / SURFACE_CELL) for x, y in ring.coords], fill=0)
        mask = np.array(img, dtype=bool)
        grid[mask] |= flag
    # Boats sail on water but not over piers.
    pier = np.zeros((h, w), dtype=bool)
    img = Image.new("1", (w, h), 0)
    draw = ImageDraw.Draw(img)
    for (layer, kind), polys in mb.ground.items():
        if kind == B.PIER:
            for p in polys:
                draw.polygon([((x - x0) / SURFACE_CELL, (y - y0) / SURFACE_CELL) for x, y in p.exterior.coords], fill=1)
    pier = np.array(img, dtype=bool)
    grid[pier] &= ~np.uint8(S_WATER)
    mb.surface = grid
    mb.report.counts["surface cells road"] = int((grid & S_ROAD > 0).sum())
    mb.report.counts["surface cells water"] = int((grid & S_WATER > 0).sum())


def berths(mb) -> None:
    x0, y0, _, _ = mb.world
    water = (mb.surface & S_WATER) > 0
    dist = ndimage.distance_transform_edt(water) * SURFACE_CELL
    gy, gx = np.gradient(dist)
    half = BOAT_WIDTH / 2

    anchors = []  # (kind, x, y, source)
    for nid, tags in sorted(mb.osm.node_tags.items()):
        p = mb.geo.xy(nid)
        if p is None or not mb.world_box.contains(Point(p)):
            continue
        if tags.get("amenity") == "ferry_terminal":
            anchors.append((1, p[0], p[1], f"ferry_terminal {tags.get('name', nid)}"))
        elif tags.get("leisure") == "marina":
            anchors.append((0, p[0], p[1], f"marina {tags.get('name', nid)}"))
    ferry_lines = []
    for wid, (nds, tags) in sorted(mb.osm.ways.items()):
        geom = None
        if tags.get("route") == "ferry":
            ln = mb.geo.line(wid)
            if ln is not None and ln.intersects(mb.world_box):
                ferry_lines.append((wid, ln))
                for c in (ln.coords[0], ln.coords[-1]):
                    anchors.append((1, c[0], c[1], f"ferry way {wid}"))
            continue
        if tags.get("man_made") == "pier":
            ln = mb.geo.line(wid)
            if ln is None or not ln.intersects(mb.world_box):
                continue
            # The pier point farthest out into the water.
            best = max(ln.coords, key=lambda c: _dist_at(dist, c, x0, y0))
            anchors.append((0, best[0], best[1], f"pier {wid}"))
        elif tags.get("leisure") == "marina":
            geom = mb.geo.polygon(wid)
            if geom is not None and geom.intersects(mb.world_box):
                c = geom.representative_point()
                anchors.append((0, c.x, c.y, f"marina {wid}"))

    out: list[Berth] = []
    for kind, ax, ay, source in anchors:
        if any(math.hypot(b.x - ax, b.y - ay) < 15 and b.kind == kind for b in out):
            continue
        b = _place(dist, gx, gy, x0, y0, ax, ay, half)
        if b is None:
            mb.report.errors.append(f"no berth fits near {source} ({ax:.0f}, {ay:.0f})")
            continue
        bx, by, heading, shore = b
        if any(math.hypot(o.x - bx, o.y - by) < BOAT_LENGTH for o in out):
            continue
        out.append(Berth(kind, bx, by, heading, shore, source))
    mb.berths = out

    mb.ferries = []
    for wid, ln in ferry_lines:
        ends = []
        for c in (ln.coords[0], ln.coords[-1]):
            cands = [(math.hypot(b.x - c[0], b.y - c[1]), i) for i, b in enumerate(out) if b.kind == 1]
            if cands:
                ends.append(min(cands)[1])
        if len(ends) == 2 and ends[0] != ends[1]:
            mb.ferries.append((ends[0], ends[1]))
        else:
            mb.report.errors.append(f"ferry way {wid} has no berth at both ends")


def _dist_at(dist, c, x0, y0) -> float:
    i, j = int((c[1] - y0) / SURFACE_CELL), int((c[0] - x0) / SURFACE_CELL)
    if 0 <= i < dist.shape[0] and 0 <= j < dist.shape[1]:
        return float(dist[i, j])
    return 0.0


def _place(dist, gx, gy, x0, y0, ax, ay, half):
    """Nearest water spot to (ax, ay) where the hull fits and its edge is close to the shore."""
    h, w = dist.shape
    ci, cj = int((ay - y0) / SURFACE_CELL), int((ax - x0) / SURFACE_CELL)
    r = int(BERTH_SEARCH / SURFACE_CELL)
    best = None
    for i in range(max(1, ci - r), min(h - 1, ci + r + 1)):
        for j in range(max(1, cj - r), min(w - 1, cj + r + 1)):
            d = dist[i, j]
            if d < half + 0.5 or d > half + BERTH_MAX_GAP:
                continue
            nx, ny = gx[i, j], gy[i, j]
            n = math.hypot(nx, ny)
            if n == 0:
                continue
            # Boat axis along the shore.
            ux, uy = -ny / n, nx / n
            ok = True
            for t in np.arange(-BOAT_LENGTH / 2, BOAT_LENGTH / 2 + 0.01, 1.0):
                si, sj = int(round(i + uy * t)), int(round(j + ux * t))
                if not (0 <= si < h and 0 <= sj < w) or dist[si, sj] < half + 0.3:
                    ok = False
                    break
            if not ok:
                continue
            x, y = x0 + (j + 0.5) * SURFACE_CELL, y0 + (i + 0.5) * SURFACE_CELL
            score = math.hypot(x - ax, y - ay)
            if best is None or score < best[0]:
                best = (score, x, y, heading_of(ux, uy), float(d - half))
    return None if best is None else best[1:]


def parking(mb) -> None:
    junction_use = defaultdict(int)
    for info in mb.road_info:
        nds = mb.osm.ways[info["id"]][0]
        for n in set(nds):
            junction_use[n] += 1
    avoid = [Point(mb.geo.xy(n)) for n, c in sorted(junction_use.items()) if c >= 2 and mb.geo.xy(n)]
    avoid += [Point(mb.geo.xy(n)) for n, t in sorted(mb.osm.node_tags.items())
              if t.get("highway") in ("crossing", "traffic_signals") and mb.geo.xy(n)]
    tree = shapely.STRtree(avoid) if avoid else None
    slots = []
    for info in mb.road_info:
        left, right = graph.park_sides(info)
        if left is None and right is None:
            continue
        ln = info["line"]
        t = 5.0
        while t < ln.length - 5.0:
            p = ln.interpolate(t)
            q = ln.interpolate(min(t + 0.5, ln.length))
            dx, dy = q.x - p.x, q.y - p.y
            d = math.hypot(dx, dy)
            if d > 0 and (tree is None or len(tree.query(p.buffer(14))) == 0):
                ux, uy = dx / d, dy / d
                # Right of travel direction in x-east/y-south numbers is (-uy, ux).
                for side, off in ((1, right), (-1, left)):
                    if off is None:
                        continue
                    x, y = p.x + side * -uy * off, p.y + side * ux * off
                    if mb.world_box.contains(Point(x, y)):
                        hd = heading_of(ux, uy) if side == 1 else heading_of(-ux, -uy)
                        slots.append((x, y, hd))
            t += PARK_STEP
    mb.parking = slots
    mb.report.counts["parking slots"] = len(slots)


# Pickup spot kinds; keep in sync with lib/core/map/world_data.dart.
SPOT_BENCH, SPOT_BIN, SPOT_BUSH = 1, 2, 3
BUSH_STEP = 28.0  # metres between seeded spots in parks and woods


def pickup_spots(mb) -> None:
    """Where weapons and ammunition can lie (plan §8.3): benches, bins and bushes in parks."""
    import build as B

    import random

    spots = []
    for kind, _, _, x, y in mb.props:
        if kind == B.P_BENCH:
            spots.append((SPOT_BENCH, x, y))
        elif kind == B.P_BIN:
            spots.append((SPOT_BIN, x, y))
    rng = random.Random(20261215)
    box = mb.world_box.buffer(-5)
    road = shapely.prepared.prep(mb.carriageways) if not mb.carriageways.is_empty else None
    for (layer, kind), polys in sorted(mb.ground.items()):
        if kind not in (B.GRASS, B.FOREST) or layer != 0:
            continue
        for poly in polys:
            if poly.area < 2500:
                continue
            pp = shapely.prepared.prep(poly)
            minx, miny, maxx, maxy = poly.bounds
            y = miny + BUSH_STEP / 2
            while y < maxy:
                x = minx + BUSH_STEP / 2
                while x < maxx:
                    jx, jy = x + rng.uniform(-6, 6), y + rng.uniform(-6, 6)
                    pt = Point(jx, jy)
                    if pp.contains(pt) and box.contains(pt) and (road is None or not road.contains(pt)):
                        spots.append((SPOT_BUSH, jx, jy))
                    x += BUSH_STEP
                y += BUSH_STEP
    mb.pickup_spots = spots
    mb.report.counts["pickup spots"] = len(spots)


def write_world_extras(mb, out) -> None:
    import build as B

    x0, y0, _, _ = mb.world
    h, w = mb.surface.shape
    out.write(struct.pack("<HHfff", w, h, x0, y0, SURFACE_CELL))
    out.write(mb.surface.astype(np.uint8).tobytes())
    out.write(struct.pack("<H", len(mb.berths)))
    for b in mb.berths:
        out.write(struct.pack("<Bxfff", b.kind, b.x, b.y, b.heading))
    out.write(struct.pack("<H", len(mb.ferries)))
    for a, b in mb.ferries:
        out.write(struct.pack("<HH", a, b))
    out.write(struct.pack("<I", len(mb.parking)))
    for x, y, hd in mb.parking:
        out.write(struct.pack("<hhB", B.clamp16(B.q(x)), B.clamp16(B.q(y)), int(round(hd / (2 * math.pi) * 256)) % 256))
    graph.write_graph(mb, out)
    out.write(struct.pack("<I", len(mb.pickup_spots)))
    for kind, x, y in mb.pickup_spots:
        out.write(struct.pack("<hhBx", B.clamp16(B.q(x)), B.clamp16(B.q(y)), kind))
    sites.write_sites(mb, out)
    roofs.write_roofs(mb, out)
