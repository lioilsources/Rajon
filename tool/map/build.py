"""Build the game map from the OSM snapshot.

    .venv/bin/python tool/map/build.py            # full map into assets/map/
    .venv/bin/python tool/map/build.py --snapshot tool/map/fixtures/sample.json.gz --out /tmp/x

Input: data/osm/snapshot.json.gz and data/osm/overrides.yaml.
Output: assets/map/world.bin, assets/map/tiles/t_<ix>_<iy>.bin, assets/map/overview.png
and run/map-report.md. Same input gives the same bytes (see tests/test_build.py).

The binary formats are described in docs/map-format.md.
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import io
import json
import math
import random
import struct
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path

import mapbox_earcut
import numpy as np
import shapely
import yaml
from PIL import Image, ImageDraw
from shapely.geometry import LineString, MultiLineString, MultiPolygon, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import polygonize, unary_union

import districts
import extras
import rail
from common import ROOT

FORMAT_VERSION = 1  # tiles
WORLD_VERSION = 9  # world.bin
UNITS_PER_METRE = 10  # coordinates are stored as int16 decimetres
TILE_SIZE = 256  # metres
OVERVIEW_M_PER_PX = 2
MAX_DRAW_TUNNEL = 150  # longer tunnels are underground and not drawn

# Ground mesh kinds. The Dart side (lib/game/map_style.dart) maps them to colours;
# keep the numbers in sync.
GRASS, FOREST, PITCH, RAIL_AREA, PARKING, WATER, PLAZA, PATH, STEPS, SIDEWALK = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
BALLAST, ROAD, MARKING, ZEBRA, RAIL, CLIFF, FENCE, WALL, HEDGE, PIER = 11, 12, 13, 14, 15, 16, 17, 18, 19, 20
GARDEN, CEMETERY, SAND, KERB = 21, 22, 23, 24

# Order of drawing inside one layer group.
DRAW_ORDER = [GARDEN, CEMETERY, GRASS, SAND, FOREST, PITCH, RAIL_AREA, PARKING, WATER, PIER, PLAZA, PATH, STEPS,
              SIDEWALK, BALLAST, RAIL, ROAD, KERB, MARKING, ZEBRA, CLIFF, HEDGE, FENCE, WALL]

# Overview colours (RGB); the same palette as lib/game/map_style.dart.
OVERVIEW_COLOURS = {
    GARDEN: (34, 38, 28), CEMETERY: (33, 40, 31), GRASS: (35, 46, 30), SAND: (60, 55, 42), FOREST: (27, 40, 26),
    PITCH: (38, 52, 36), RAIL_AREA: (36, 32, 29), PARKING: (40, 37, 34), WATER: (22, 42, 58), PIER: (70, 58, 45),
    PLAZA: (56, 51, 45), PATH: (66, 58, 48), STEPS: (74, 66, 55), SIDEWALK: (62, 57, 51), BALLAST: (48, 43, 39),
    RAIL: (90, 86, 80), ROAD: (44, 42, 41), MARKING: (44, 42, 41), ZEBRA: (44, 42, 41), CLIFF: (80, 72, 60),
    HEDGE: (30, 52, 30), FENCE: (35, 46, 30), WALL: (60, 55, 50), KERB: (62, 57, 51),
}
OVERVIEW_GROUND = (24, 22, 19)
OVERVIEW_BUILDING = (92, 80, 66)
OVERVIEW_BUILDING_BABA = (200, 196, 186)

# Barrier kinds for collision (lib/core/map/collision_map.dart).
B_BUILDING, B_FENCE, B_WALL, B_HEDGE, B_CLIFF, B_RAIL, B_WATER, B_BOUND = 1, 2, 3, 4, 5, 6, 7, 8

# Building kinds (lib/core/map/world_data.dart).
K_HOUSE, K_TERRACE, K_BLOCK, K_HIGHRISE, K_INDUSTRIAL, K_SPECIAL, K_GARAGE, K_ROOF = 1, 2, 3, 4, 5, 6, 7, 8
F_BABA, F_RELATION, F_CHURCH, F_STATION, F_STADIUM, F_FLAT = 1, 2, 4, 8, 16, 32

# Prop kinds.
P_TREE, P_BENCH, P_BIN, P_SIGNAL, P_BUSH, P_LAMP = 1, 2, 3, 4, 5, 6

ROAD_WIDTH = {
    "motorway": 14, "trunk": 13, "primary": 12, "secondary": 9, "tertiary": 7.5, "unclassified": 6,
    "residential": 6, "living_street": 5, "service": 4, "road": 6, "busway": 6, "track": 3,
    "motorway_link": 5, "trunk_link": 5, "primary_link": 5, "secondary_link": 5, "tertiary_link": 5,
}
PATH_WIDTH = {"footway": 2, "path": 1.5, "cycleway": 2, "bridleway": 2, "steps": 2, "pedestrian": 5, "platform": 3}
# Roads are drawn wider than in reality so cars fit the top-down view (dogfood 17. 12.):
# by [ROAD_WIDEN] where the houses leave room, keeping [KERB_ROOM] metres beside the sidewalk.
# Main roads tagged with 2+ lanes per direction get two lanes each of [LANE_WIDTH].
ROAD_WIDEN, KERB_ROOM, LANE_WIDTH = 1.33, 0.6, 3.5
KERB_WIDTH = 0.25
SIDEWALK_CLASSES = {"primary", "secondary", "tertiary", "unclassified", "residential"}
MARKED_CLASSES = {"primary", "secondary", "tertiary"}
RAIL_BARRIER = {"rail", "light_rail", "narrow_gauge"}
FENCE_KINDS = {
    "fence": B_FENCE, "wall": B_WALL, "hedge": B_HEDGE, "retaining_wall": B_WALL, "city_wall": B_WALL,
    "guard_rail": B_FENCE, "jersey_barrier": B_WALL, "chain": B_FENCE, "railing": B_FENCE,
}
GATE_NODES = {"gate", "lift_gate", "swing_gate", "kissing_gate", "entrance", "stile", "turnstile", "bollard",
              "cycle_barrier", "sliding_gate", "wicket_gate", "hampshire_gate", "chain", "block", "border_control"}


# ---------------------------------------------------------------- projection

@dataclass
class Projection:
    lat0: float
    lon0: float

    def __post_init__(self) -> None:
        phi = math.radians(self.lat0)
        self.m_lat = 111132.954 - 559.822 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
        self.m_lon = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)

    def __call__(self, lon: float, lat: float) -> tuple[float, float]:
        """Local metres: x east, y south (screen down)."""
        return (lon - self.lon0) * self.m_lon, -(lat - self.lat0) * self.m_lat


# ---------------------------------------------------------------- OSM model

@dataclass
class Osm:
    nodes: dict[int, tuple[float, float]]
    node_tags: dict[int, dict]
    ways: dict[int, tuple[list[int], dict]]
    relations: dict[int, tuple[list[dict], dict]]


def load_snapshot(path: Path) -> tuple[Osm, list[float]]:
    with gzip.open(path, "rt", encoding="utf-8") as fh:
        snap = json.load(fh)
    nodes, node_tags, ways, relations = {}, {}, {}, {}
    for el in snap["elements"]:
        t = el["type"]
        if t == "node":
            nodes[el["id"]] = (el["lon"], el["lat"])
            if el.get("tags"):
                node_tags[el["id"]] = el["tags"]
        elif t == "way":
            ways[el["id"]] = (el["nodes"], el.get("tags", {}))
        elif t == "relation":
            relations[el["id"]] = (el.get("members", []), el.get("tags", {}))
    return Osm(nodes, node_tags, ways, relations), snap["bbox"]


@dataclass
class Report:
    counts: Counter = field(default_factory=Counter)
    warnings: list[str] = field(default_factory=list)
    errors: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)


def stable_hash(text: str) -> int:
    return int.from_bytes(hashlib.sha1(text.encode()).digest()[:4], "little")


def num(value, default=None):
    if value is None:
        return default
    try:
        return float(str(value).split(";")[0].replace(",", ".").replace("m", "").strip())
    except ValueError:
        return default


# ---------------------------------------------------------------- geometry helpers

class Geo:
    def __init__(self, osm: Osm, proj: Projection, report: Report) -> None:
        self.osm, self.proj, self.report = osm, proj, report
        self._xy = {nid: proj(lon, lat) for nid, (lon, lat) in osm.nodes.items()}

    def xy(self, nid: int) -> tuple[float, float] | None:
        return self._xy.get(nid)

    def coords(self, wid: int) -> list[tuple[float, float]]:
        nds, _ = self.osm.ways[wid]
        return [p for p in (self._xy.get(n) for n in nds) if p is not None]

    def line(self, wid: int) -> LineString | None:
        pts = self.coords(wid)
        return LineString(pts) if len(pts) >= 2 else None

    def polygon(self, wid: int):
        nds, _ = self.osm.ways[wid]
        pts = self.coords(wid)
        if len(pts) < 4 or nds[0] != nds[-1]:
            return None
        poly = Polygon(pts)
        if not poly.is_valid:
            poly = shapely.make_valid(poly)
        return poly

    def multipolygon(self, rid: int):
        members, _ = self.osm.relations[rid]
        outer, inner = [], []
        for m in members:
            if m["type"] != "way" or m["ref"] not in self.osm.ways:
                continue
            ln = self.line(m["ref"])
            if ln is None:
                continue
            (inner if m.get("role") == "inner" else outer).append(ln)
        if not outer:
            return None
        outer_poly = unary_union(list(polygonize(unary_union(outer))))
        if outer_poly.is_empty:
            self.report.warn(f"relation {rid}: outer ring does not close")
            return None
        if inner:
            inner_poly = unary_union(list(polygonize(unary_union(inner))))
            outer_poly = outer_poly.difference(inner_poly)
        return shapely.make_valid(outer_poly) if not outer_poly.is_valid else outer_poly


def polygons_of(geom) -> list[Polygon]:
    if geom is None or geom.is_empty:
        return []
    if isinstance(geom, Polygon):
        return [geom]
    if isinstance(geom, MultiPolygon):
        return list(geom.geoms)
    if hasattr(geom, "geoms"):
        out = []
        for g in geom.geoms:
            out.extend(polygons_of(g))
        return out
    return []


def lines_of(geom) -> list[LineString]:
    if geom is None or geom.is_empty:
        return []
    if isinstance(geom, LineString):
        return [geom]
    if isinstance(geom, Polygon):
        return [LineString(geom.exterior.coords)] + [LineString(r.coords) for r in geom.interiors]
    if hasattr(geom, "geoms"):
        out = []
        for g in geom.geoms:
            out.extend(lines_of(g))
        return out
    return []


def dashes(line: LineString, dash: float, gap: float) -> list[LineString]:
    out, pos, length = [], gap / 2, line.length
    while pos < length:
        end = min(pos + dash, length)
        seg = shapely.ops.substring(line, pos, end)
        if isinstance(seg, LineString) and seg.length > 0.2:
            out.append(seg)
        pos += dash + gap
    return out


# ---------------------------------------------------------------- the build

@dataclass
class Building:
    id: int
    kind: int
    flags: int
    height: float
    poly: Polygon


class MapBuild:
    def __init__(self, osm: Osm, bbox: list[float], overrides: dict, report: Report) -> None:
        s, w, n, e = bbox
        self.osm, self.report, self.overrides = osm, report, overrides
        self.proj = Projection((s + n) / 2, (w + e) / 2)
        self.geo = Geo(osm, self.proj, report)
        x0, y1 = self.proj(w, s)
        x1, y0 = self.proj(e, n)
        self.world = (x0, y0, x1, y1)
        self.world_box = box(x0, y0, x1, y1)
        self.tiles_x = math.ceil((x1 - x0) / TILE_SIZE)
        self.tiles_y = math.ceil((y1 - y0) / TILE_SIZE)
        # (layer, kind) -> list of polygons
        self.ground: dict[tuple[int, int], list[Polygon]] = defaultdict(list)
        self.barriers: list[tuple[int, LineString]] = []
        self.buildings: list[Building] = []
        self.props: list[tuple[int, int, int, float, float]] = []
        self.places: dict[str, tuple[float, float]] = {}
        self.passable: list = []  # areas that cut water and rail barriers (bridges, crossings)
        self.road_info: list[dict] = []

    # -- helpers

    def add_ground(self, kind: int, geom, layer: int = 0) -> None:
        for p in polygons_of(geom):
            p = p.intersection(self.world_box) if not self.world_box.contains(p) else p
            for q in polygons_of(p):
                if q.area > 0.05:
                    self.ground[(layer, kind)].append(q)
                    self.report.counts[f"ground:{kind}"] += 1

    def area_geom(self, kind: str, oid: int):
        if kind == "way":
            return self.geo.polygon(oid)
        return self.geo.multipolygon(oid)

    def tagged_areas(self):
        """All closed ways and multipolygon relations with their tags, in id order."""
        for wid, (nds, tags) in self.osm.ways.items():
            if tags and len(nds) >= 4 and nds[0] == nds[-1]:
                yield "way", wid, tags
        for rid, (_, tags) in self.osm.relations.items():
            if tags.get("type") in ("multipolygon", "boundary") or tags.get("building"):
                yield "relation", rid, tags

    # -- steps

    def build_areas(self) -> None:
        water_polys = []
        for typ, oid, tags in self.tagged_areas():
            kind = area_kind(tags)
            if kind is None:
                continue
            geom = self.area_geom(typ, oid)
            if geom is None or geom.is_empty:
                continue
            if not geom.intersects(self.world_box):
                continue
            if kind == WATER:
                water_polys.append(geom.intersection(self.world_box.buffer(50)))
            self.add_ground(kind, geom)
        # Streams and ditches as thin water strips; the river itself is an area.
        for wid, (_, tags) in self.osm.ways.items():
            ww = tags.get("waterway")
            if ww in ("stream", "ditch", "drain", "canal", "river") and tags.get("tunnel") not in ("yes", "culvert"):
                ln = self.geo.line(wid)
                if ln is None or not ln.intersects(self.world_box):
                    continue
                width = num(tags.get("width"), {"stream": 1.5, "ditch": 1.0, "drain": 1.0}.get(ww, 6))
                self.add_ground(WATER, ln.buffer(width / 2, cap_style="flat"))
        # Piers mapped as lines get a deck, so they cut the shore and can be walked on.
        for wid, (nds, tags) in self.osm.ways.items():
            if tags.get("man_made") == "pier" and nds[0] != nds[-1]:
                ln = self.geo.line(wid)
                if ln is None or not ln.intersects(self.world_box):
                    continue
                width = num(tags.get("width"), 2.5)
                self.add_ground(PIER, ln.buffer(width / 2, cap_style="flat"))
                self.report.counts["pier lines"] += 1
        self.water = unary_union(water_polys) if water_polys else Polygon()

    def build_roads(self) -> None:
        carriageways = []
        sidewalk_ways = []
        nodes_use: dict[int, list[int]] = defaultdict(list)
        for wid, (nds, tags) in self.osm.ways.items():
            hw = tags.get("highway")
            if not hw:
                continue
            if tags.get("footway") == "sidewalk" or tags.get("footway") == "crossing":
                ln = self.geo.line(wid)
                if ln is not None:
                    sidewalk_ways.append((wid, ln, tags))
                continue
            if hw in ROAD_WIDTH:
                for n in nds:
                    nodes_use[n].append(wid)
        sidewalk_index = shapely.STRtree([ln for _, ln, _ in sidewalk_ways]) if sidewalk_ways else None
        sidewalk_lines = [ln for _, ln, _ in sidewalk_ways]

        houses = self.house_index()
        bands_by_layer: dict[int, list] = defaultdict(list)
        kerbs_by_layer: dict[int, list] = defaultdict(list)
        corner_radius: dict[int, float] = {}
        sidewalk_widths = Counter()
        for wid, (nds, tags) in self.osm.ways.items():
            hw = tags.get("highway")
            if not hw or tags.get("footway") in ("sidewalk", "crossing") or tags.get("area") == "yes":
                continue
            if tags.get("indoor") == "yes" or hw in ("corridor", "elevator", "proposed", "construction", "raceway"):
                continue
            ln = self.geo.line(wid)
            if ln is None or not ln.intersects(self.world_box.buffer(30)):
                continue
            tunnel = tags.get("tunnel")
            if tunnel in ("yes", "culvert") and ln.length > MAX_DRAW_TUNNEL:
                self.report.counts["skipped long tunnel"] += 1
                continue
            layer = int(num(tags.get("layer"), 0) or 0)
            layer = max(0, min(layer, 3)) if tunnel != "building_passage" else 0
            bridge = tags.get("bridge") not in (None, "no")
            if hw in ROAD_WIDTH:
                width = road_width(hw, tags)
                lanes2 = two_lanes(tags)
                if lanes2:
                    width = max(width, LANE_WIDTH * (2 if is_oneway(tags) else 4))
                elif not bridge and not tunnel:
                    kerb = sidewalk_width(tags, wid) if hw in SIDEWALK_CLASSES else 0.0
                    room = 2 * (self.clearance(ln, houses) - kerb - KERB_ROOM)
                    width = max(width, min(width * ROAD_WIDEN, room))
                cw = ln.buffer(width / 2, cap_style="flat", join_style="round")
                end_caps = shapely.union_all([Point(ln.coords[0]).buffer(width / 2), Point(ln.coords[-1]).buffer(width / 2)])
                cw = cw.union(end_caps)
                carriageways.append(cw)
                self.add_ground(ROAD, cw, layer)
                self.road_info.append({"id": wid, "class": hw, "width": width, "line": ln, "tags": tags,
                                       "lanes2": lanes2})
                if hw in MARKED_CLASSES and not is_oneway(tags) and width >= 6:
                    for d in dashes(ln, 3, 6):
                        self.add_ground(MARKING, d.buffer(0.08, cap_style="flat"), layer)
                if lanes2:
                    # Dashed lines between the two lanes of each direction.
                    for off in ([0.0] if is_oneway(tags) else [-width / 4, width / 4]):
                        side = ln if off == 0 else ln.offset_curve(off, join_style="mitre", mitre_limit=2)
                        if isinstance(side, LineString) and not side.is_empty:
                            for d in dashes(side, 2, 4):
                                self.add_ground(MARKING, d.buffer(0.07, cap_style="flat"), layer)
                left, right = sidewalk_sides(tags)
                info = self.road_info[-1]
                info["sidewalk"] = (0.0, 0.0)
                if hw in SIDEWALK_CLASSES:
                    if left is None and right is None:
                        left, right = self.detect_separate(ln, width, sidewalk_index, sidewalk_lines)
                    if left is None and right is None:
                        left, right = default_sidewalks(tags, wid)
                    sw = sidewalk_width(tags, wid)
                    info["sidewalk"] = (sw if left else 0.0, sw if right else 0.0)
                    for side, has in (("left", left), ("right", right)):
                        if not has:
                            continue
                        # Shapely's positive offset is to the left with y up, which is to the
                        # right on our y-south map.
                        sign = -1 if side == "left" else 1
                        try:
                            off = ln.offset_curve(sign * width / 2, join_style="mitre", mitre_limit=2)
                        except shapely.errors.GEOSException:
                            continue
                        band = off.buffer(sign * sw, single_sided=True, cap_style="flat")
                        bands_by_layer[layer].append(band)
                        kerbs_by_layer[layer].append(off)
                        sidewalk_widths[sw] += 1
                    if left or right:
                        reach = width / 2 + sw
                        for n in (nds[0], nds[-1]):
                            if len(nodes_use.get(n, ())) >= 2:
                                corner_radius[n] = max(corner_radius.get(n, 0), reach)
                    if bridge or tunnel:
                        self.passable.append(ln.buffer(width / 2 + (sw if (left or right) else 0) + 0.3))
                elif bridge or tunnel:
                    self.passable.append(ln.buffer(width / 2 + 0.3))
                if not bridge and not tunnel:
                    self.passable.append(("rail_only", ln.buffer(width / 2 + 0.5)))
            elif hw in PATH_WIDTH:
                width = num(tags.get("width"), PATH_WIDTH[hw])
                width = max(1.0, min(width, 8.0))
                kind = STEPS if hw == "steps" else (PLAZA if hw == "pedestrian" else PATH)
                self.add_ground(kind, ln.buffer(width / 2, cap_style="round"), layer)
                if bridge or tunnel:
                    self.passable.append(ln.buffer(width / 2 + 0.3))
                else:
                    self.passable.append(("rail_only", ln.buffer(width / 2 + 0.5)))
                if hw == "steps":
                    self.report.counts["steps"] += 1
        for layer, bands in sorted(bands_by_layer.items()):
            for band in bands:
                self.add_ground(SIDEWALK, band, layer)
        for n, r in sorted(corner_radius.items()):
            p = self.geo.xy(n)
            if p:
                self.add_ground(SIDEWALK, Point(p).buffer(r, quad_segs=6))
        self.report.counts["sidewalk sides"] = sum(sidewalk_widths.values())
        self.sidewalk_widths = sidewalk_widths
        self.carriageways = unary_union(carriageways) if carriageways else Polygon()
        # Kerbs: a light edge where a sidewalk meets the road, cut where another road crosses.
        inner = self.carriageways.buffer(-KERB_WIDTH)
        for layer, lines in sorted(kerbs_by_layer.items()):
            kerb = unary_union([ln.buffer(KERB_WIDTH / 2, cap_style="flat") for ln in lines])
            self.add_ground(KERB, kerb.difference(inner), layer)
        # Separately mapped sidewalks are drawn only where no band covers them.
        bands_all = unary_union([b for bs in bands_by_layer.values() for b in bs]) if bands_by_layer else Polygon()
        cover = bands_all.buffer(3)
        for wid, ln, tags in sidewalk_ways:
            if tags.get("footway") == "crossing":
                self.add_zebra(ln)
                self.passable.append(("rail_only", ln.buffer(1.5)))
                continue
            inside = ln.intersection(cover).length if not cover.is_empty else 0
            if inside < 0.7 * ln.length:
                width = num(tags.get("width"), 2)
                self.add_ground(PATH, ln.buffer(width / 2, cap_style="round"))
                self.passable.append(("rail_only", ln.buffer(width / 2 + 0.5)))
                self.report.counts["separate sidewalk drawn as path"] += 1
        # Crossing nodes that have no crossing way: stripes across the road at the node.
        for nid, tags in sorted(self.osm.node_tags.items()):
            if tags.get("highway") == "crossing" and nid in nodes_use:
                self.add_node_zebra(nid, nodes_use[nid])

    def house_index(self):
        """Building footprints (before build_buildings), to see how wide a street may grow."""
        polys = []
        for typ, oid, tags in self.tagged_areas():
            b = tags.get("building")
            if not b or b in ("no", "roof", "carport") or tags.get("location") == "underground":
                continue
            for poly in polygons_of(self.area_geom(typ, oid)):
                if poly.area >= 4 and poly.intersects(self.world_box):
                    polys.append(poly)
        return (shapely.STRtree(polys), polys) if polys else None

    @staticmethod
    def clearance(ln: LineString, houses) -> float:
        """Distance from the centre line to the houses along it (a low percentile, so one
        corner sticking out does not keep the whole street narrow)."""
        if houses is None:
            return 99.0
        tree, polys = houses
        steps = max(2, int(ln.length / 5))
        dists = []
        for i in range(steps + 1):
            p = ln.interpolate(ln.length * i / steps)
            near = tree.query(p.buffer(20))
            dists.append(min((polys[k].distance(p) for k in near), default=99.0))
        dists.sort()
        return dists[len(dists) // 10]

    def detect_separate(self, ln: LineString, width: float, index, lines) -> tuple[bool | None, bool | None]:
        if index is None:
            return None, None
        res = []
        for sign in (1, -1):
            try:
                probe = ln.offset_curve(sign * (width / 2 + 2))
            except shapely.errors.GEOSException:
                res.append(None)
                continue
            near = [lines[i] for i in index.query(probe.buffer(4))]
            if not near or probe.length == 0:
                res.append(None)
                continue
            covered = probe.intersection(unary_union(near).buffer(4)).length / probe.length
            res.append(True if covered > 0.3 else None)
        if res[0] is None and res[1] is None:
            return None, None
        # Probes went to shapely's left first, which is the map's right.
        return bool(res[1]), bool(res[0])

    def add_zebra(self, ln: LineString) -> None:
        if ln.length < 2:
            return
        (x0, y0), (x1, y1) = ln.coords[0], ln.coords[-1]
        length = math.hypot(x1 - x0, y1 - y0)
        if length < 1:
            return
        ux, uy = (x1 - x0) / length, (y1 - y0) / length
        stripes = []
        t = 0.5
        while t < length - 0.3:
            cx, cy = x0 + ux * t, y0 + uy * t
            # A stripe runs along the road, i.e. across the crossing line.
            px, py = -uy * 1.5, ux * 1.5
            stripes.append(LineString([(cx - px, cy - py), (cx + px, cy + py)]).buffer(0.25, cap_style="flat"))
            t += 1.0
        self.add_ground(ZEBRA, unary_union(stripes))

    def add_node_zebra(self, nid: int, way_ids: list[int]) -> None:
        p = self.geo.xy(nid)
        if p is None:
            return
        wid = way_ids[0]
        nds, tags = self.osm.ways[wid]
        i = nds.index(nid)
        a = self.geo.xy(nds[max(0, i - 1)])
        b = self.geo.xy(nds[min(len(nds) - 1, i + 1)])
        if a is None or b is None or a == b:
            return
        dx, dy = b[0] - a[0], b[1] - a[1]
        d = math.hypot(dx, dy)
        ux, uy = dx / d, dy / d
        half = road_width(tags.get("highway", "residential"), tags) / 2
        start = (p[0] - uy * half, p[1] + ux * half)
        end = (p[0] + uy * half, p[1] - ux * half)
        self.add_zebra(LineString([start, end]))

    def build_rail(self) -> None:
        for wid, (_, tags) in self.osm.ways.items():
            rw = tags.get("railway")
            if rw not in ("rail", "light_rail", "narrow_gauge", "tram", "disused", "subway"):
                continue
            ln = self.geo.line(wid)
            if ln is None or not ln.intersects(self.world_box):
                continue
            if tags.get("tunnel") not in (None, "no") or rw == "subway":
                continue
            bridge = tags.get("bridge") not in (None, "no")
            layer = 1 if bridge else 0
            if rw != "tram":
                self.add_ground(BALLAST, ln.buffer(1.6, cap_style="flat"), layer)
            for off in (-0.72, 0.72):
                try:
                    r = ln.offset_curve(off)
                except shapely.errors.GEOSException:
                    continue
                self.add_ground(RAIL, r.buffer(0.06, cap_style="flat"), layer)
            if rw in RAIL_BARRIER and not bridge:
                self.barriers.append((B_RAIL, ln))
                self.report.counts["rail barrier ways"] += 1

    def build_barriers(self) -> None:
        for wid, (_, tags) in self.osm.ways.items():
            kind = FENCE_KINDS.get(tags.get("barrier", ""))
            ln = None
            if kind is not None:
                ln = self.geo.line(wid)
                ground = {B_FENCE: FENCE, B_WALL: WALL, B_HEDGE: HEDGE}[kind]
                # Drawn wider than built so that they read at play zoom (plan Z1).
                width = {B_FENCE: 0.22, B_WALL: 0.45, B_HEDGE: 0.9}[kind]
            elif tags.get("natural") == "cliff" or tags.get("man_made") == "embankment" and tags.get("barrier"):
                ln = self.geo.line(wid)
                kind, ground, width = B_CLIFF, CLIFF, 0.6
            if ln is None or not ln.intersects(self.world_box):
                continue
            self.add_ground(ground, ln.buffer(width / 2, cap_style="flat"))
            self.barriers.append((kind, ln))
            self.report.counts[f"barrier:{kind}"] += 1

    def build_buildings(self) -> None:
        baba = self.overrides.get("baba_area")
        baba_box = None
        if baba:
            (la0, lo0), (la1, lo1) = baba
            bx0, by0 = self.proj(lo0, la1)
            bx1, by1 = self.proj(lo1, la0)
            baba_box = box(bx0, by0, bx1, by1)
        heights = {int(k): float(v) for k, v in (self.overrides.get("heights") or {}).items()}
        levels_known = 0
        total = 0
        for typ, oid, tags in self.tagged_areas():
            b = tags.get("building")
            if not b or b == "no" or tags.get("location") == "underground":
                continue
            if num(tags.get("layer"), 0) < 0:
                continue
            geom = self.area_geom(typ, oid)
            for poly in polygons_of(geom):
                if poly.area < 4 or not poly.intersects(self.world_box):
                    continue
                poly = orient(poly.simplify(0.15, preserve_topology=True), sign=1.0)
                if poly.is_empty or not isinstance(poly, Polygon):
                    continue
                total += 1
                kind, flags = building_kind(b, tags, poly.area)
                h, known = building_height(b, tags, kind, poly.area)
                levels_known += known
                if oid in heights:
                    h = heights[oid]
                if typ == "relation":
                    flags |= F_RELATION
                if baba_box is not None and kind in (K_HOUSE, K_TERRACE) and baba_box.contains(poly.centroid):
                    flags |= F_BABA | F_FLAT
                self.buildings.append(Building(oid, kind, flags, h, poly))
        self.report.counts["buildings"] = total
        self.report.counts["buildings with levels or height"] = levels_known
        self.report.counts["baba villas"] = sum(1 for b in self.buildings if b.flags & F_BABA)

    def building_barriers(self) -> None:
        # A road or path through a building is a passage, tagged or not: a courtyard
        # reached only through a gateway would otherwise be walled in.
        passages = []
        for wid, (_, tags) in sorted(self.osm.ways.items()):
            hw = tags.get("highway")
            if not hw or hw == "corridor" or tags.get("indoor") == "yes" or tags.get("area") == "yes":
                continue
            ln = self.geo.line(wid)
            if ln is not None:
                passages.append(ln)
        tree = shapely.STRtree(passages) if passages else None
        opened = 0
        for b in self.buildings:
            if b.kind == K_ROOF:
                continue
            outline = lines_of(b.poly)
            if tree is not None:
                hits = [passages[i] for i in sorted(tree.query(b.poly.boundary, predicate="intersects"))]
                if hits:
                    cut = unary_union([h.intersection(b.poly.buffer(2.0)).buffer(1.6) for h in hits])
                    outline = lines_of(unary_union(outline).difference(cut))
                    opened += 1
            for ln in outline:
                self.barriers.append((B_BUILDING, ln))
        self.report.counts["buildings with a passage"] = opened

    def finish_barriers(self) -> None:
        # Gates and road crossings open fences, walls and cliffs.
        gates = [Point(self.geo.xy(n)).buffer(1.0) for n, t in sorted(self.osm.node_tags.items())
                 if t.get("barrier") in GATE_NODES and self.geo.xy(n)]
        crossing = [g[1] if isinstance(g, tuple) else g for g in self.passable]
        openers = unary_union(gates + crossing) if gates or crossing else Polygon()
        bridges = unary_union([g for g in self.passable if not isinstance(g, tuple)]) if self.passable else Polygon()
        piers = unary_union(self.ground.get((0, PIER), [])) if self.ground.get((0, PIER)) else Polygon()
        out = []
        for kind, ln in self.barriers:
            if kind in (B_FENCE, B_WALL, B_HEDGE, B_CLIFF, B_RAIL):
                ln2 = ln.difference(openers)
            else:
                ln2 = ln
            for part in lines_of(ln2.intersection(self.world_box)):
                if part.length > 0.05:
                    out.append((kind, part))
        # Water: the shore of water minus bridges and piers. Bridge sides become railings.
        water = self.water.difference(bridges).difference(piers)
        for part in lines_of(water.boundary.intersection(self.world_box) if not water.is_empty else None):
            if part.length > 0.05:
                out.append((B_WATER, part))
        x0, y0, x1, y1 = self.world
        out.append((B_BOUND, LineString([(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)])))
        self.barriers = out
        self.report.counts["barrier polylines"] = len(out)

    def build_props(self) -> None:
        rng = random.Random(20261214)
        for nid, tags in sorted(self.osm.node_tags.items()):
            p = self.geo.xy(nid)
            if p is None or not self.world_box.contains(Point(p)):
                continue
            if tags.get("natural") == "tree":
                r = num(tags.get("diameter_crown"), 0) / 2 or rng.uniform(2.0, 3.5)
                h = num(tags.get("height"), 0) or rng.uniform(7, 12)
                self.props.append((P_TREE, int(min(r, 12) * 10), int(min(h, 30)), p[0], p[1]))
            elif tags.get("amenity") == "bench" or tags.get("leisure") == "picnic_table":
                ang = num(tags.get("direction"), None)
                a = int(((ang or rng.uniform(0, 360)) % 360) / 360 * 255)
                self.props.append((P_BENCH, a, 0, p[0], p[1]))
            elif tags.get("amenity") in ("waste_basket", "recycling", "waste_disposal"):
                self.props.append((P_BIN, 0, 0, p[0], p[1]))
            elif tags.get("highway") == "traffic_signals":
                self.props.append((P_SIGNAL, 0, 0, p[0], p[1]))
            elif tags.get("highway") == "street_lamp":
                self.props.append((P_LAMP, 0, 0, p[0], p[1]))
        # Woods get generated trees so they read as woods; the seed keeps them stable.
        blocked = self.carriageways
        for (layer, kind), polys in sorted(self.ground.items()):
            if kind != FOREST:
                continue
            for poly in polys:
                minx, miny, maxx, maxy = poly.bounds
                pp = shapely.prepared.prep(poly)
                y = miny + 2.5
                while y < maxy:
                    x = minx + 2.5
                    while x < maxx:
                        jx, jy = x + rng.uniform(-2, 2), y + rng.uniform(-2, 2)
                        if pp.contains(Point(jx, jy)):
                            self.props.append((P_TREE, int(rng.uniform(2.5, 4.0) * 10), int(rng.uniform(10, 18)), jx, jy))
                        x += 6.5
                    y += 6.5
        self.report.counts["props"] = len(self.props)
        self.report.counts["trees"] = sum(1 for p in self.props if p[0] == P_TREE)
        self.report.counts["street lamps"] = sum(1 for p in self.props if p[0] == P_LAMP)

    def build_places(self) -> None:
        for name, (lat, lon) in sorted((self.overrides.get("places") or {}).items()):
            self.places[name] = self.proj(lon, lat)

    def run(self) -> None:
        self.build_places()
        self.build_areas()
        self.build_roads()
        self.build_rail()
        self.build_barriers()
        self.build_buildings()
        self.building_barriers()
        self.finish_barriers()
        self.build_props()
        extras.build_extras(self)
        rail.build_rail_graph(self)
        districts.build_districts(self)


# ---------------------------------------------------------------- tag logic

def area_kind(tags: dict) -> int | None:
    if tags.get("building"):
        return None
    lu, nat, lei, am = tags.get("landuse"), tags.get("natural"), tags.get("leisure"), tags.get("amenity")
    if nat == "water" or tags.get("waterway") in ("riverbank", "dock") or lu in ("reservoir", "basin") or tags.get("water"):
        return WATER
    if lu == "forest" or nat in ("wood", "scrub"):
        return FOREST
    if lei in ("pitch", "track", "playground", "sports_centre", "dog_park"):
        return PITCH
    if lu in ("grass", "meadow", "village_green", "recreation_ground", "greenfield", "orchard", "vineyard") or \
            lei in ("park", "common", "golf_course") or nat in ("grassland", "heath"):
        return GRASS
    if lu in ("allotments", "farmland") or lei == "garden":
        return GARDEN
    if lu == "cemetery" or am == "grave_yard":
        return CEMETERY
    if nat in ("sand", "beach", "bare_rock", "scree") or lu in ("construction", "brownfield"):
        return SAND
    if lu == "railway":
        return RAIL_AREA
    if am in ("parking",) and tags.get("parking") not in ("underground", "multi-storey"):
        return PARKING
    if tags.get("highway") in ("pedestrian", "footway") and tags.get("area") == "yes" or tags.get("area:highway"):
        return PLAZA if tags.get("area:highway") not in ROAD_WIDTH else ROAD
    if tags.get("man_made") == "pier":
        return PIER
    if tags.get("place") == "square":
        return PLAZA
    return None


def is_oneway(tags: dict) -> bool:
    return tags.get("oneway") in ("yes", "1", "true", "-1") or (
        tags.get("junction") in ("roundabout", "circular") and tags.get("oneway") != "no")


def two_lanes(tags: dict) -> bool:
    """Two lanes per direction: a main road tagged with 2+ lanes each way."""
    lanes = num(tags.get("lanes"))
    # A roundabout keeps one lane: from an inner lane traffic could never leave it.
    if tags.get("junction") in ("roundabout", "circular"):
        return False
    if not lanes or tags.get("highway") not in ("primary", "secondary", "trunk", "primary_link", "secondary_link"):
        return False
    return lanes >= (2 if is_oneway(tags) else 4)


def road_width(hw: str, tags: dict) -> float:
    w = num(tags.get("width"))
    if w and 2 <= w <= 30:
        return w
    lanes = num(tags.get("lanes"))
    if lanes and 1 <= lanes <= 8:
        return max(lanes * 3.25, 3.5)
    return ROAD_WIDTH.get(hw, 6)


def sidewalk_sides(tags: dict) -> tuple[bool | None, bool | None]:
    def val(v):
        if v in ("yes", "separate", "both"):
            return True
        if v in ("no", "none"):
            return False
        return None

    left = right = None
    sw = tags.get("sidewalk")
    if sw in ("both", "yes", "separate"):
        left = right = True
    elif sw in ("no", "none"):
        left = right = False
    elif sw == "left":
        left, right = True, False
    elif sw == "right":
        left, right = False, True
    both = val(tags.get("sidewalk:both"))
    if both is not None:
        left = right = both
    lv, rv = val(tags.get("sidewalk:left")), val(tags.get("sidewalk:right"))
    if lv is not None:
        left = lv
        right = right if right is not None else False if rv is None else right
    if rv is not None:
        right = rv
        left = left if left is not None else False
    return left, right


def street_key(tags: dict, wid: int) -> str:
    return tags.get("name") or f"way{wid}"


def default_sidewalks(tags: dict, wid: int) -> tuple[bool, bool]:
    r = stable_hash("sides:" + street_key(tags, wid)) % 100
    if r < 88:
        return True, True
    return (True, False) if r % 2 else (False, True)


def sidewalk_width(tags: dict, wid: int) -> float:
    w = num(tags.get("sidewalk:width")) or num(tags.get("sidewalk:both:width"))
    if w and 1.2 <= w <= 8:
        return w
    r = stable_hash("width:" + street_key(tags, wid)) % 100
    return 3.0 if r < 75 else 2.0


def building_kind(b: str, tags: dict, area: float) -> tuple[int, int]:
    flags = 0
    if b in ("roof", "carport"):
        return K_ROOF, F_FLAT
    if b in ("garage", "garages", "shed", "hut", "kiosk", "service", "toilets", "greenhouse", "cabin"):
        return K_GARAGE, F_FLAT
    if b in ("church", "chapel", "cathedral") or tags.get("amenity") == "place_of_worship":
        return K_SPECIAL, F_CHURCH
    if b in ("train_station", "transportation") or tags.get("railway") in ("station", "halt"):
        return K_SPECIAL, F_STATION | F_FLAT
    if b in ("stadium", "grandstand") or tags.get("leisure") == "stadium":
        return K_SPECIAL, F_STADIUM | F_FLAT
    if b in ("hotel", "government", "university", "college", "public", "civic", "museum", "townhall", "hospital",
             "school") or tags.get("amenity") in ("townhall", "university", "police"):
        levels = num(tags.get("building:levels"), 0)
        return (K_HIGHRISE if levels >= 9 else K_SPECIAL), F_FLAT
    if b in ("industrial", "warehouse", "factory", "manufacture", "commercial", "retail", "supermarket"):
        return K_INDUSTRIAL, F_FLAT
    levels = num(tags.get("building:levels"), 0)
    if levels >= 9:
        return K_HIGHRISE, F_FLAT
    if b in ("terrace", "semidetached_house"):
        return K_TERRACE, flags
    if b == "residential" and not levels and area < 350:
        # Hanspaulka and Baba villas are often tagged just "residential".
        return K_HOUSE, F_FLAT if tags.get("roof:shape") == "flat" else 0
    if b in ("apartments", "residential", "dormitory", "office") or (b == "yes" and area > 600) or levels >= 4:
        return K_BLOCK, F_FLAT if tags.get("roof:shape") == "flat" else 0
    return K_HOUSE, F_FLAT if tags.get("roof:shape") == "flat" else 0


def building_height(b: str, tags: dict, kind: int, area: float) -> tuple[float, bool]:
    h = num(tags.get("height"))
    if h and 2 <= h <= 150:
        return h, True
    levels = num(tags.get("building:levels"))
    if levels and 0 < levels <= 40:
        return levels * 3 + num(tags.get("roof:levels"), 0) * 2, True
    if kind == K_GARAGE or kind == K_ROOF:
        return 3, False
    if kind == K_HOUSE:
        return (7 if area < 400 else 10), False
    if kind == K_TERRACE:
        return 9, False
    if kind == K_INDUSTRIAL:
        return 8, False
    if kind == K_SPECIAL:
        return 14, False
    return 16, False


# ---------------------------------------------------------------- writing

def q(v: float) -> int:
    return int(round(v * UNITS_PER_METRE))


def clamp16(v: int) -> int:
    if not -32768 <= v <= 32767:
        raise ValueError(f"coordinate {v} does not fit int16")
    return v


def triangulate(poly: Polygon, ox: float, oy: float) -> tuple[np.ndarray, np.ndarray] | None:
    rings = [poly.exterior] + list(poly.interiors)
    pts, ends = [], []
    for ring in rings:
        c = list(ring.coords)[:-1]
        if len(c) < 3:
            continue
        pts.extend(((x - ox) * UNITS_PER_METRE, (y - oy) * UNITS_PER_METRE) for x, y in c)
        ends.append(len(pts))
    if len(pts) < 3:
        return None
    verts = np.round(np.array(pts, dtype=np.float64))
    idx = mapbox_earcut.triangulate_float64(verts, np.array(ends, dtype=np.uint32))
    if len(idx) == 0:
        return None
    return verts.astype(np.int16), idx.astype(np.uint32)


class TileWriter:
    def __init__(self, mb: MapBuild) -> None:
        self.mb = mb
        x0, y0, _, _ = mb.world
        self.x0, self.y0 = x0, y0
        self.ground_items = []  # (sort_key, kind, layer, polygon)
        for (layer, kind), polys in mb.ground.items():
            for p in polys:
                self.ground_items.append(((layer, DRAW_ORDER.index(kind)), kind, layer, p))
        self.ground_tree = shapely.STRtree([it[3] for it in self.ground_items])
        self.b_tree = shapely.STRtree([b.poly.centroid for b in mb.buildings]) if mb.buildings else None
        self.p_tree = shapely.STRtree([Point(p[3], p[4]) for p in mb.props]) if mb.props else None

    def tile_box(self, ix: int, iy: int) -> tuple[float, float, float, float]:
        ox, oy = self.x0 + ix * TILE_SIZE, self.y0 + iy * TILE_SIZE
        return ox, oy, ox + TILE_SIZE, oy + TILE_SIZE

    def write_tile(self, ix: int, iy: int) -> bytes:
        ox, oy, ex, ey = self.tile_box(ix, iy)
        tb = box(ox, oy, ex, ey)
        out = io.BytesIO()
        out.write(b"RJTL")
        out.write(struct.pack("<HBBhhHH", FORMAT_VERSION, 0, 0, ix, iy, TILE_SIZE, UNITS_PER_METRE))
        # Meshes, grouped by (layer, kind) in draw order and split at 65535 vertices.
        groups: dict[tuple, list] = defaultdict(list)
        for i in sorted(self.ground_tree.query(tb)):
            key, kind, layer, poly = self.ground_items[i]
            clipped = shapely.clip_by_rect(poly, ox, oy, ex, ey)
            for part in polygons_of(clipped):
                if part.area < 0.01:
                    continue
                tri = triangulate(part, ox, oy)
                if tri is not None:
                    groups[(key, kind, layer)].append(tri)
        meshes = []
        for (key, kind, layer) in sorted(groups):
            verts, idx, base = [], [], 0
            for v, ix_ in groups[(key, kind, layer)]:
                if base + len(v) > 65535:
                    meshes.append((kind, layer, np.concatenate(verts), np.concatenate(idx)))
                    verts, idx, base = [], [], 0
                verts.append(v)
                idx.append(ix_ + base)
                base += len(v)
            if verts:
                meshes.append((kind, layer, np.concatenate(verts), np.concatenate(idx)))
        out.write(struct.pack("<H", len(meshes)))
        for kind, layer, v, idx in meshes:
            out.write(struct.pack("<BBII", kind, layer, len(v), len(idx)))
            out.write(v.astype("<i2").tobytes())
            out.write(idx.astype("<u2").tobytes())
        # Buildings whose centroid is in this tile, in id order.
        blds = []
        if self.b_tree is not None:
            for i in self.b_tree.query(tb):
                b = self.mb.buildings[i]
                c = b.poly.centroid
                if ox <= c.x < ex and oy <= c.y < ey:
                    blds.append(b)
        blds.sort(key=lambda b: (b.id, b.poly.centroid.x, b.poly.centroid.y))
        out.write(struct.pack("<I", len(blds)))
        for b in blds:
            rings = [b.poly.exterior] + list(b.poly.interiors)
            out.write(struct.pack("<IBBHH", b.id & 0xFFFFFFFF, b.kind, b.flags, int(round(b.height * 10)), len(rings)))
            for ring in rings:
                c = list(ring.coords)[:-1]
                out.write(struct.pack("<H", len(c)))
                out.write(np.array([(clamp16(q(x - ox)), clamp16(q(y - oy))) for x, y in c], dtype="<i2").tobytes())
        props = []
        if self.p_tree is not None:
            for i in sorted(self.p_tree.query(tb)):
                p = self.mb.props[i]
                if ox <= p[3] < ex and oy <= p[4] < ey:
                    props.append(p)
        out.write(struct.pack("<I", len(props)))
        for kind, a, bb, x, y in props:
            out.write(struct.pack("<BBBxhh", kind, a, bb, q(x - ox), q(y - oy)))
        self.mb.report.counts["meshes"] += len(meshes)
        return out.getvalue()

    def write_world(self) -> bytes:
        mb = self.mb
        x0, y0, x1, y1 = mb.world
        out = io.BytesIO()
        out.write(b"RJWD")
        out.write(struct.pack("<HH", WORLD_VERSION, 0))
        out.write(struct.pack("<dd", mb.proj.lat0, mb.proj.lon0))
        out.write(struct.pack("<ffff", x0, y0, x1, y1))
        out.write(struct.pack("<HHHHf", TILE_SIZE, mb.tiles_x, mb.tiles_y, UNITS_PER_METRE, OVERVIEW_M_PER_PX))
        out.write(struct.pack("<H", len(mb.places)))
        for name, (x, y) in sorted(mb.places.items()):
            raw = name.encode()
            out.write(struct.pack("<B", len(raw)) + raw + struct.pack("<ff", x, y))
        out.write(struct.pack("<I", len(mb.barriers)))
        for kind, ln in mb.barriers:
            c = list(ln.coords)
            # Split very long polylines so a count fits u16.
            for start in range(0, len(c) - 1, 60000):
                part = c[start:start + 60001]
                out.write(struct.pack("<BxH", kind, len(part)))
                out.write(np.array([(clamp16(q(x)), clamp16(q(y))) for x, y in part], dtype="<i2").tobytes())
        extras.write_world_extras(mb, out)
        rail.write_rail(mb, out)
        districts.write_districts(mb, out)
        return out.getvalue()


def write_overview(mb: MapBuild, path: Path) -> None:
    x0, y0, x1, y1 = mb.world
    scale = 1.0  # render at 1 m per pixel, then shrink for smooth edges
    w, h = int(math.ceil((x1 - x0) / scale)), int(math.ceil((y1 - y0) / scale))
    img = Image.new("RGB", (w, h), OVERVIEW_GROUND)
    draw = ImageDraw.Draw(img)

    def px(coords):
        return [((x - x0) / scale, (y - y0) / scale) for x, y in coords]

    items = sorted(((layer, DRAW_ORDER.index(kind)), kind, i, p)
                   for (layer, kind), polys in mb.ground.items() for i, p in enumerate(polys))
    for _, kind, _, poly in items:
        if kind in (MARKING, ZEBRA, RAIL, FENCE, KERB):
            continue
        colour = OVERVIEW_COLOURS[kind]
        draw.polygon(px(poly.exterior.coords), fill=colour)
        for ring in poly.interiors:
            draw.polygon(px(ring.coords), fill=OVERVIEW_GROUND)
    for b in mb.buildings:
        colour = OVERVIEW_BUILDING_BABA if b.flags & F_BABA else OVERVIEW_BUILDING
        draw.polygon(px(b.poly.exterior.coords), fill=colour)
        for ring in b.poly.interiors:
            draw.polygon(px(ring.coords), fill=OVERVIEW_GROUND)
    small = img.resize((int(w / OVERVIEW_M_PER_PX), int(h / OVERVIEW_M_PER_PX)), Image.Resampling.BOX)
    small = small.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    small.save(path, format="PNG", optimize=True)


REACH_M_PER_PX = 0.5
REACH_TARGETS = ("baba_ruin", "ferry_podbaba", "kamycka_roundabout", "dejvice_station", "podbaba_station")


def check_reach(mb: MapBuild, debug_png: Path | None = None) -> None:
    """Flood fill on rasterised barriers from the start; reports places a person cannot reach."""
    from scipy import ndimage

    x0, y0, x1, y1 = mb.world
    w, h = int((x1 - x0) / REACH_M_PER_PX) + 1, int((y1 - y0) / REACH_M_PER_PX) + 1
    img = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(img)
    width = max(1, int(math.ceil(2 * 0.45 / REACH_M_PER_PX)))
    for _, ln in mb.barriers:
        pts = [((x - x0) / REACH_M_PER_PX, (y - y0) / REACH_M_PER_PX) for x, y in ln.coords]
        draw.line(pts, fill=255, width=width)
    blocked = np.array(img) > 0
    labels, _ = ndimage.label(~blocked)

    def label_at(name):
        return label_xy(*mb.places[name])

    def label_xy(x, y):
        cx, cy = int((x - x0) / REACH_M_PER_PX), int((y - y0) / REACH_M_PER_PX)
        best = None
        for rad in range(0, 120):
            win = labels[max(0, cy - rad):cy + rad + 1, max(0, cx - rad):cx + rad + 1]
            vals = win[win > 0]
            if len(vals):
                best = int(np.bincount(vals).argmax())
                break
        return best

    if "spawn" not in mb.places:
        return
    start = label_at("spawn")
    reach = labels == start
    area = reach.sum() * REACH_M_PER_PX ** 2
    mb.report.notes.append(f"z místa spawn je pěšky dosažitelných {area / 1e6:.2f} km²")
    for name in REACH_TARGETS:
        if name in mb.places and label_at(name) != start:
            mb.report.errors.append(f"{name} is not reachable on foot from spawn")
    # Every place's door must be reachable too: a player could never enter it.
    for role, k, _, _, dx, dy in getattr(mb, "sites", []):
        if label_xy(dx, dy) != start:
            mb.report.errors.append(f"door of site role {role} #{k} at {dx:.0f},{dy:.0f} is not reachable on foot from spawn")
    if debug_png is not None:
        rgb = np.zeros((h, w, 3), dtype=np.uint8)
        rgb[reach] = (40, 90, 40)
        rgb[blocked] = (230, 80, 40)
        Image.fromarray(rgb).resize((w // 2, h // 2), Image.Resampling.NEAREST).save(debug_png)


def gz(data: bytes) -> bytes:
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb", mtime=0, compresslevel=9) as fh:
        fh.write(data)
    return buf.getvalue()


def write_report(mb: MapBuild, out_dir: Path, sizes: dict[str, int], path: Path) -> None:
    r = mb.report
    lines = ["# Mapa: zpráva ze stavby", ""]
    lines.append(f"Svět: {mb.world[2] - mb.world[0]:.0f} × {mb.world[3] - mb.world[1]:.0f} m, "
                 f"dlaždice {mb.tiles_x} × {mb.tiles_y} po {TILE_SIZE} m.")
    total = sum(sizes.values())
    lines.append(f"Velikost: {total / 1e6:.2f} MB (limit 15 MB).")
    lines.append("")
    lines.append("## Počty")
    for k, v in sorted(r.counts.items()):
        lines.append(f"- {k}: {v}")
    lines.append("")
    lines.append("## Chodníky")
    for w, n in sorted(mb.sidewalk_widths.items()):
        lines.append(f"- {w:g} m: {n} stran ulic")
    lines.append("")
    lines.append("## Místa")
    for name, (x, y) in sorted(mb.places.items()):
        lines.append(f"- {name}: {x:.1f}, {y:.1f}")
    lines.append("")
    lines.append("## Lodě a parkování")
    for b in getattr(mb, "berths", []):
        lines.append(f"- stání {b.kind_name} ({b.source}): {b.x:.1f}, {b.y:.1f}, od břehu {b.shore:.1f} m")
    lines.append(f"- přívozy: {len(getattr(mb, 'ferries', []))}, parkovacích míst: {len(getattr(mb, 'parking', []))}")
    lines.append("")
    lines.append("## Poznámky")
    lines.extend(f"- {n}" for n in r.notes)
    lines.append("")
    lines.append(f"## Chyby ({len(r.errors)})")
    lines.extend(f"- {e}" for e in r.errors)
    lines.append("")
    lines.append(f"## Varování ({len(r.warnings)})")
    lines.extend(f"- {w}" for w in r.warnings[:200])
    if len(r.warnings) > 200:
        lines.append(f"- … a dalších {len(r.warnings) - 200}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def build(snapshot: Path, overrides_path: Path, out_dir: Path, report_path: Path, overview: bool = True) -> Report:
    osm, bbox = load_snapshot(snapshot)
    overrides = yaml.safe_load(overrides_path.read_text(encoding="utf-8")) if overrides_path.exists() else {}
    report = Report()
    mb = MapBuild(osm, bbox, overrides, report)
    mb.run()
    tw = TileWriter(mb)
    tiles_dir = out_dir / "tiles"
    tiles_dir.mkdir(parents=True, exist_ok=True)
    for old in tiles_dir.glob("t_*.bin"):
        old.unlink()
    sizes = {}
    for iy in range(mb.tiles_y):
        for ix in range(mb.tiles_x):
            data = gz(tw.write_tile(ix, iy))
            name = f"tiles/t_{ix}_{iy}.bin"
            (out_dir / name).write_bytes(data)
            sizes[name] = len(data)
    world = gz(tw.write_world())
    (out_dir / "world.bin").write_bytes(world)
    sizes["world.bin"] = len(world)
    if overview:
        write_overview(mb, out_dir / "overview.png")
        sizes["overview.png"] = (out_dir / "overview.png").stat().st_size
    check_reach(mb, report_path.parent / "map-reach.png")
    if sum(sizes.values()) > 15e6:
        report.errors.append(f"map is {sum(sizes.values()) / 1e6:.1f} MB, over the 15 MB limit")
    write_report(mb, out_dir, sizes, report_path)
    return report


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--snapshot", type=Path, default=ROOT / "data/osm/snapshot.json.gz")
    ap.add_argument("--overrides", type=Path, default=ROOT / "data/osm/overrides.yaml")
    ap.add_argument("--out", type=Path, default=ROOT / "assets/map")
    ap.add_argument("--report", type=Path, default=ROOT / "run/map-report.md")
    ap.add_argument("--no-overview", action="store_true")
    args = ap.parse_args()
    report = build(args.snapshot, args.overrides, args.out, args.report, overview=not args.no_overview)
    print(f"done: {len(report.errors)} errors, {len(report.warnings)} warnings -> {args.report}")
    if report.errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
