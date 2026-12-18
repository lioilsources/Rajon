"""Road graph for traffic and pedestrians (plan §5.3 step 10, M3).

Nodes are OSM nodes where drivable ways meet or end; edges run between them along
the way geometry. Each edge carries its class rank, one-way flag, give-way and stop
signs at either end, sidewalk widths, kerbside parking sides and crossings. The game
derives lanes, junction connectors and sidewalk walks from this in Dart.
"""

from __future__ import annotations

import struct
from collections import defaultdict

import shapely
from shapely.geometry import LineString, Point

# Class rank for right of way: higher wins. Classes missing here carry no traffic.
RANK = {
    "motorway": 6, "trunk": 6, "motorway_link": 6, "trunk_link": 6,
    "primary": 5, "primary_link": 5,
    "secondary": 4, "secondary_link": 4,
    "tertiary": 3, "tertiary_link": 3,
    "unclassified": 2, "residential": 2, "road": 2,
    "living_street": 1,
}

# Edge flags; keep in sync with lib/core/map/road_graph.dart.
E_ONEWAY, E_YIELD_A, E_YIELD_B, E_STOP_A, E_STOP_B, E_PARK_LEFT, E_PARK_RIGHT = 1, 2, 4, 8, 16, 32, 64
E_TWO_LANES = 128  # two lanes per direction (world v9)
N_SIGNAL = 1
C_SIGNAL = 1

# A sign or signal on an edge belongs to the junction it is this close to (metres along).
SIGN_REACH = 40.0


def park_sides(info: dict) -> tuple[float | None, float | None]:
    """Kerbside parking offsets from the centre line for the (left, right) side, or None.

    Cars park half on the pavement where there is one; with no pavement only on
    wide streets, fully on the road.
    """
    import extras

    tags = info["tags"]
    if info["class"] not in extras.PARK_CLASSES or tags.get("bridge") or tags.get("tunnel"):
        return None, None
    if tags.get("parking:both") == "no" or tags.get("parking:lane:both") == "no_stopping":
        return None, None
    width = info["width"]
    if width < 5.5:
        return None, None
    out = []
    for sw in info.get("sidewalk", (0.0, 0.0)):
        if sw > 0:
            out.append(width / 2 + 0.1)
        elif width >= 8:
            out.append(width / 2 - (extras.PARK_CAR_WIDTH / 2 + 0.2))
        else:
            out.append(None)
    return out[0], out[1]


def build_graph(mb) -> None:
    box = mb.world_box.buffer(-2)
    roundabout_nodes: set[int] = set()
    runs = []  # (info, [node ids])
    for info in mb.road_info:
        if info["class"] not in RANK:
            continue
        nds = mb.osm.ways[info["id"]][0]
        tags = info["tags"]
        if tags.get("junction") in ("roundabout", "circular"):
            roundabout_nodes.update(nds)
        run: list[int] = []
        for n in nds:
            p = mb.geo.xy(n)
            if p is not None and box.contains(Point(p)):
                run.append(n)
            else:
                if len(run) >= 2:
                    runs.append((info, run))
                run = []
        if len(run) >= 2:
            runs.append((info, run))

    use = defaultdict(int)
    for _, run in runs:
        for n in run:
            use[n] += 1
    is_node = {n for n, c in use.items() if c >= 2}
    for _, run in runs:
        is_node.add(run[0])
        is_node.add(run[-1])
        seen = set()
        for n in run:
            if n in seen:
                is_node.add(n)
            seen.add(n)

    node_index: dict[int, int] = {}
    nodes: list[list] = []  # [x, y, flags]

    def nid(n: int) -> int:
        if n not in node_index:
            x, y = mb.geo.xy(n)
            node_index[n] = len(nodes)
            nodes.append([x, y, 0])
        return node_index[n]

    edges = []
    for info, run in runs:
        tags = info["tags"]
        oneway = tags.get("oneway")
        reverse = oneway == "-1"
        one = oneway in ("yes", "1", "true", "-1") or (
            tags.get("junction") in ("roundabout", "circular") and oneway != "no")
        left_sw, right_sw = info.get("sidewalk", (0.0, 0.0))
        park_l, park_r = park_sides(info)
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
            sl, sr, pl, pr = left_sw, right_sw, park_l, park_r
            if reverse:
                seg, pts = seg[::-1], pts[::-1]
                sl, sr, pl, pr = sr, sl, pr, pl
            flags = (E_ONEWAY if one else 0) | (E_PARK_LEFT if pl is not None else 0) | (E_PARK_RIGHT if pr is not None else 0)
            if info.get("lanes2"):
                flags |= E_TWO_LANES
            edges.append({
                "a": nid(seg[0]), "b": nid(seg[-1]), "nodes": seg, "pts": pts, "line": LineString(pts),
                "rank": RANK[info["class"]], "flags": flags, "width": info["width"],
                "sw": (sl, sr), "roundabout": tags.get("junction") in ("roundabout", "circular"),
                "crossings": [], "name": tags.get("name", ""),
            })

    by_osm_node = defaultdict(list)  # osm node -> [(edge, index in edge nodes)]
    for e in edges:
        for k, n in enumerate(e["nodes"]):
            by_osm_node[n].append((e, k))

    def along(e: dict, k: int) -> float:
        return e["line"].project(Point(e["pts"][k]))

    tags_of = mb.osm.node_tags
    # Signs and signals.
    for n, tags in sorted(tags_of.items()):
        hw = tags.get("highway")
        if hw not in ("give_way", "stop", "traffic_signals") or n not in by_osm_node:
            continue
        for e, k in by_osm_node[n]:
            if k == 0 or k == len(e["nodes"]) - 1:
                end = "a" if k == 0 else "b"
                if hw == "traffic_signals":
                    nodes[e[end]][2] |= N_SIGNAL
                    continue
                # A sign tagged on the junction itself binds the lower-ranked approaches.
                top = max(o["rank"] for o, _ in by_osm_node[n])
                if e["rank"] < top:
                    e["flags"] |= (E_YIELD_A if end == "a" else E_YIELD_B) if hw == "give_way" else (
                        E_STOP_A if end == "a" else E_STOP_B)
                continue
            t = along(e, k)
            length = e["line"].length
            end, dist = ("a", t) if t < length - t else ("b", length - t)
            if dist > SIGN_REACH:
                continue
            if hw == "traffic_signals":
                nodes[e[end]][2] |= N_SIGNAL
            elif hw == "give_way":
                e["flags"] |= E_YIELD_A if end == "a" else E_YIELD_B
            else:
                e["flags"] |= E_STOP_A if end == "a" else E_STOP_B
    # Entering a roundabout means giving way to those in it.
    for e in edges:
        if e["roundabout"]:
            continue
        for end, k in (("a", 0), ("b", len(e["nodes"]) - 1)):
            if e["nodes"][k] in roundabout_nodes:
                e["flags"] |= E_YIELD_A if end == "a" else E_YIELD_B

    # Crossings: nodes on the road and crossing footways that cut it.
    for n, tags in sorted(tags_of.items()):
        if n not in by_osm_node:
            continue
        hw = tags.get("highway")
        if not (hw == "crossing" or ("crossing" in tags and hw in (None, "traffic_signals"))):
            continue
        sig = tags.get("crossing") == "traffic_signals" or tags.get("highway") == "traffic_signals" or tags.get(
            "crossing:signals") == "yes"
        for e, k in by_osm_node[n]:
            e["crossings"].append((along(e, k), sig))
    crossing_ways = [(wid, mb.geo.line(wid), tags) for wid, (nds, tags) in sorted(mb.osm.ways.items())
                     if tags.get("footway") == "crossing" or tags.get("highway") == "crossing"]
    crossing_ways = [(w, ln, t) for w, ln, t in crossing_ways if ln is not None]
    if crossing_ways and edges:
        tree = shapely.STRtree([e["line"] for e in edges])
        for _, ln, tags in crossing_ways:
            sig = tags.get("crossing") == "traffic_signals" or tags.get("crossing:signals") == "yes"
            for i in tree.query(ln):
                e = edges[i]
                hit = e["line"].intersection(ln)
                if hit.is_empty:
                    continue
                p = hit if hit.geom_type == "Point" else hit.representative_point()
                e["crossings"].append((e["line"].project(p), sig))
    for e in edges:
        merged: list[tuple[float, bool]] = []
        for t, sig in sorted(e["crossings"]):
            if merged and t - merged[-1][0] < 3:
                merged[-1] = (merged[-1][0], merged[-1][1] or sig)
            else:
                merged.append((t, sig))
        e["crossings"] = merged

    mb.road_nodes = nodes
    mb.road_edges = edges
    c = mb.report.counts
    c["road graph nodes"] = len(nodes)
    c["road graph edges"] = len(edges)
    c["road graph signal junctions"] = sum(1 for n in nodes if n[2] & N_SIGNAL)
    c["road graph crossings"] = sum(len(e["crossings"]) for e in edges)
    c["road graph yield ends"] = sum(bool(e["flags"] & E_YIELD_A) + bool(e["flags"] & E_YIELD_B) for e in edges)
    c["road graph stop ends"] = sum(bool(e["flags"] & E_STOP_A) + bool(e["flags"] & E_STOP_B) for e in edges)


def write_graph(mb, out) -> None:
    import build as B

    out.write(struct.pack("<I", len(mb.road_nodes)))
    for x, y, flags in mb.road_nodes:
        out.write(struct.pack("<hhBx", B.clamp16(B.q(x)), B.clamp16(B.q(y)), flags))
    out.write(struct.pack("<I", len(mb.road_edges)))
    for e in mb.road_edges:
        sl, sr = e["sw"]
        pts = e["pts"]
        out.write(struct.pack("<IIBBHBBH", e["a"], e["b"], e["rank"], e["flags"], int(round(e["width"] * 10)),
                              int(round(sl * 10)), int(round(sr * 10)), len(pts)))
        for x, y in pts:
            out.write(struct.pack("<hh", B.clamp16(B.q(x)), B.clamp16(B.q(y))))
        cr = e["crossings"][:255]
        out.write(struct.pack("<B", len(cr)))
        for t, sig in cr:
            out.write(struct.pack("<HBx", min(65535, int(round(t * 10))), C_SIGNAL if sig else 0))
    # Street names (world v9): the table, then one index per edge (0xFFFF = unnamed).
    names = sorted({e["name"] for e in mb.road_edges if e["name"]})
    index = {n: i for i, n in enumerate(names)}
    out.write(struct.pack("<H", len(names)))
    for n in names:
        raw = n.encode()[:255]
        out.write(struct.pack("<B", len(raw)) + raw)
    for e in mb.road_edges:
        out.write(struct.pack("<H", index.get(e["name"], 0xFFFF)))

