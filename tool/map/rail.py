"""Rail graph for trams and trains (plan M7 §4.1).

Nodes are OSM nodes where tracks meet or end; edges run between them along the
track. Stops lie on edges (metres from node A). Level crossings are where a train
track cuts a road edge. Routes run between track ends (mostly at the world edge)
by the shortest path; the snapshot has no route relations, so they are derived.
"""

from __future__ import annotations

import heapq
import itertools
import struct
from collections import defaultdict

import shapely
from shapely.geometry import LineString, Point

# Edge kinds; keep in sync with lib/core/map/rail_graph.dart.
K_TRAM, K_TRAIN = 1, 2
KIND = {"tram": K_TRAM, "light_rail": K_TRAM, "rail": K_TRAIN, "narrow_gauge": K_TRAIN}

# Tracks a timetable never uses.
SKIP_SERVICE = ("yard", "siding", "spur")

# A stop node binds every track of its kind this close; a station, being a building, farther.
STOP_REACH = 12.0
STATION_REACH = 60.0

# Two stops on one edge closer than this are one.
STOP_MERGE = 30.0

# A track-road intersection is a level crossing only this close to an OSM level_crossing node
# (elsewhere one of them is on a bridge).
CROSSING_REACH = 15.0

# Routes shorter than this are depot tracks and loops, not lines.
ROUTE_MIN = 400.0
ROUTE_MAX_COUNT = 60


def _is_stop(tags: dict, kind: int) -> bool:
    rw, pt = tags.get("railway"), tags.get("public_transport")
    if kind == K_TRAM:
        return rw == "tram_stop" or (pt == "stop_position" and tags.get("tram") == "yes")
    return rw in ("station", "halt") or (pt == "stop_position" and tags.get("train") == "yes")


def build_rail_graph(mb) -> None:
    box = mb.world_box.buffer(-2)
    runs = []  # (kind, [osm node ids])
    for wid, (nds, tags) in sorted(mb.osm.ways.items()):
        kind = KIND.get(tags.get("railway", ""))
        if kind is None or tags.get("service") in SKIP_SERVICE:
            continue
        if tags.get("tunnel") not in (None, "no"):
            continue
        run: list[int] = []
        for n in nds:
            p = mb.geo.xy(n)
            if p is not None and box.contains(Point(p)):
                run.append(n)
            else:
                if len(run) >= 2:
                    runs.append((kind, run))
                run = []
        if len(run) >= 2:
            runs.append((kind, run))

    use = defaultdict(int)
    for _, run in runs:
        for n in run:
            use[n] += 1
    is_node = {n for n, c in use.items() if c >= 2}
    for _, run in runs:
        is_node.update((run[0], run[-1]))

    node_index: dict[int, int] = {}
    nodes: list[tuple[float, float]] = []

    def nid(n: int) -> int:
        if n not in node_index:
            node_index[n] = len(nodes)
            nodes.append(mb.geo.xy(n))
        return node_index[n]

    edges = []
    for kind, run in runs:
        start = 0
        for i in range(1, len(run)):
            if run[i] not in is_node:
                continue
            seg = run[start:i + 1]
            start = i
            pts = [mb.geo.xy(n) for n in seg]
            line = LineString(pts)
            if line.length < 0.5:
                continue
            edges.append({"a": nid(seg[0]), "b": nid(seg[-1]), "kind": kind, "pts": pts, "line": line})

    # Stops: on every track of their kind within reach.
    stops: dict[int, list[float]] = defaultdict(list)
    if edges:
        tree = shapely.STRtree([e["line"] for e in edges])
        for n, tags in sorted(mb.osm.node_tags.items()):
            p = mb.geo.xy(n)
            if p is None:
                continue
            for kind in (K_TRAM, K_TRAIN):
                if not _is_stop(tags, kind):
                    continue
                reach = STATION_REACH if tags.get("railway") in ("station", "halt") else STOP_REACH
                pt = Point(p)
                for i in tree.query(pt.buffer(reach)):
                    e = edges[i]
                    if e["kind"] == kind and e["line"].distance(pt) <= reach:
                        stops[int(i)].append(e["line"].project(pt))
    stop_list = []
    for i in sorted(stops):
        merged: list[float] = []
        for t in sorted(stops[i]):
            if merged and t - merged[-1] < STOP_MERGE:
                continue
            merged.append(t)
        stop_list.extend((i, t) for t in merged)

    # Level crossings: a train track over a road edge, at an OSM level crossing.
    crossings = []
    road_edges = getattr(mb, "road_edges", [])
    marks = [Point(mb.geo.xy(n)) for n, tags in sorted(mb.osm.node_tags.items())
             if tags.get("railway") == "level_crossing" and mb.geo.xy(n) is not None]
    if road_edges and edges and marks:
        rtree = shapely.STRtree([e["line"] for e in road_edges])
        for i, e in enumerate(edges):
            if e["kind"] != K_TRAIN:
                continue
            for j in rtree.query(e["line"]):
                hit = e["line"].intersection(road_edges[j]["line"])
                if hit.is_empty:
                    continue
                for g in getattr(hit, "geoms", [hit]):
                    p = g if g.geom_type == "Point" else g.representative_point()
                    if min(p.distance(m) for m in marks) <= CROSSING_REACH:
                        crossings.append((i, e["line"].project(p), int(j)))
    crossings.sort()

    # Routes between track ends, per kind, by the shortest path.
    adj = defaultdict(list)  # node -> [(other node, edge, forward)]
    for i, e in enumerate(edges):
        adj[e["a"]].append((e["b"], i, True))
        adj[e["b"]].append((e["a"], i, False))
    routes = []
    for kind in (K_TRAM, K_TRAIN):
        ends = sorted(n for n, links in adj.items()
                      if sum(1 for _, i, _ in links if edges[i]["kind"] == kind) == 1
                      and all(edges[i]["kind"] == kind for _, i, _ in links))
        for s, t in itertools.combinations(ends, 2):
            path = _shortest(adj, edges, kind, s, t)
            if path is None:
                continue
            length = sum(edges[i]["line"].length for i, _ in path)
            if length >= ROUTE_MIN:
                routes.append((-length, kind, path))
    routes.sort(key=lambda r: (r[0], r[1], r[2]))
    routes = [(kind, path) for _, kind, path in routes[:ROUTE_MAX_COUNT]]

    mb.rail_nodes = nodes
    mb.rail_edges = edges
    mb.rail_stops = stop_list
    mb.rail_crossings = crossings
    mb.rail_routes = routes
    c = mb.report.counts
    c["rail graph nodes"] = len(nodes)
    c["rail graph edges"] = len(edges)
    c["rail stops"] = len(stop_list)
    c["rail level crossings"] = len(crossings)
    c["rail routes"] = len(routes)


def _shortest(adj, edges, kind, s, t):
    dist = {s: 0.0}
    prev: dict[int, tuple[int, int, bool]] = {}
    q = [(0.0, s)]
    while q:
        d, n = heapq.heappop(q)
        if n == t:
            break
        if d > dist.get(n, float("inf")):
            continue
        for m, i, fwd in adj[n]:
            if edges[i]["kind"] != kind:
                continue
            nd = d + edges[i]["line"].length
            if nd < dist.get(m, float("inf")) - 1e-9:
                dist[m] = nd
                prev[m] = (n, i, fwd)
                heapq.heappush(q, (nd, m))
    if t not in prev:
        return None
    path = []
    n = t
    while n != s:
        p, i, fwd = prev[n]
        path.append((i, fwd))
        n = p
    return path[::-1]


def write_rail(mb, out) -> None:
    import build as B

    def xy(x, y):
        return struct.pack("<hh", B.clamp16(B.q(x)), B.clamp16(B.q(y)))

    out.write(struct.pack("<H", len(mb.rail_nodes)))
    for x, y in mb.rail_nodes:
        out.write(xy(x, y))
    out.write(struct.pack("<H", len(mb.rail_edges)))
    for e in mb.rail_edges:
        out.write(struct.pack("<HHBxH", e["a"], e["b"], e["kind"], len(e["pts"])))
        for x, y in e["pts"]:
            out.write(xy(x, y))
    out.write(struct.pack("<H", len(mb.rail_stops)))
    for i, t in mb.rail_stops:
        out.write(struct.pack("<HH", i, min(65535, int(round(t * 10)))))
    out.write(struct.pack("<H", len(mb.rail_crossings)))
    for i, t, road in mb.rail_crossings:
        out.write(struct.pack("<HHI", i, min(65535, int(round(t * 10))), road))
    out.write(struct.pack("<H", len(mb.rail_routes)))
    for kind, path in mb.rail_routes:
        out.write(struct.pack("<BxH", kind, len(path)))
        for i, fwd in path:
            out.write(struct.pack("<h", (i + 1) if fwd else -(i + 1)))
