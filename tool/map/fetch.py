"""Cut the game map's OSM extract out of a regional PBF and store it as data/osm/snapshot.json.gz.

Run rarely and by hand. The snapshot is committed, so the map build never touches the network.

    curl -o run/osm/Prag.osm.pbf https://download.bbbike.org/osm/bbbike/Prag/Prag.osm.pbf
    .venv/bin/python tool/map/fetch.py run/osm/Prag.osm.pbf

The public Overpass API is not used: it is overloaded and refuses bulk queries.
The PBF is a regional extract (ODbL, © OpenStreetMap contributors).
"""

from __future__ import annotations

import gzip
import json
import sys
from pathlib import Path

import osmium

from common import BBOX, ROOT

AREA_KEYS = ("building", "landuse", "leisure", "natural", "water", "waterway", "amenity", "man_made",
             "tourism", "historic", "military", "place", "area:highway")
LINE_KEYS = ("highway", "railway", "waterway", "barrier", "natural", "man_made", "route", "public_transport")
NODE_KEYS = ("highway", "railway", "barrier", "amenity", "man_made", "tourism", "historic", "leisure",
             "public_transport", "place")


def wanted(tags) -> bool:
    keys = {t.k for t in tags}
    if keys & set(AREA_KEYS) or keys & set(LINE_KEYS):
        return True
    return tags.get("shop") == "car_repair"


def wanted_node(tags) -> bool:
    keys = {t.k for t in tags}
    if keys & set(NODE_KEYS):
        return True
    return tags.get("natural") in ("tree", "rock", "peak") or tags.get("shop") == "car_repair"


def inside(lon: float, lat: float) -> bool:
    s, w, n, e = BBOX
    return s <= lat <= n and w <= lon <= e


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    pbf = sys.argv[1]

    # Pass 1: relations we might need, and their member ways.
    rel_members: dict[int, set[int]] = {}
    relations = {}
    for rel in osmium.FileProcessor(pbf, osmium.osm.RELATION):
        tags = dict(rel.tags)
        if tags.get("type") not in ("multipolygon", "boundary") and "building" not in tags:
            continue
        if not wanted(rel.tags):
            continue
        members = [{"type": {"n": "node", "w": "way", "r": "relation"}[m.type],
                    "ref": m.ref, "role": m.role} for m in rel.members]
        relations[rel.id] = {"type": "relation", "id": rel.id, "members": members, "tags": tags}
        rel_members[rel.id] = {m.ref for m in rel.members if m.type == "w"}
    member_ways = set().union(*rel_members.values()) if rel_members else set()

    # Pass 2: ways with their node locations, and tagged nodes inside the box.
    ways, nodes, used_nodes = {}, {}, set()
    in_box_ways = set()
    for obj in osmium.FileProcessor(pbf, osmium.osm.NODE | osmium.osm.WAY).with_locations():
        if obj.is_node():
            if obj.location.valid() and inside(obj.location.lon, obj.location.lat) and wanted_node(obj.tags):
                nodes[obj.id] = {"type": "node", "id": obj.id, "lon": round(obj.location.lon, 7),
                                 "lat": round(obj.location.lat, 7), "tags": dict(obj.tags)}
            continue
        is_member = obj.id in member_ways
        if not is_member and not wanted(obj.tags):
            continue
        refs, hit = [], False
        for nr in obj.nodes:
            if not nr.location.valid():
                continue
            refs.append((nr.ref, nr.location.lon, nr.location.lat))
            hit = hit or inside(nr.location.lon, nr.location.lat)
        if not hit and not is_member:
            continue
        ways[obj.id] = {"type": "way", "id": obj.id, "nodes": [r[0] for r in refs], "tags": dict(obj.tags),
                        "_coords": refs}
        if hit:
            in_box_ways.add(obj.id)

    # Keep relations that touch the box, with all their member ways (rings must close).
    keep_rel = {rid for rid, mem in rel_members.items() if mem & in_box_ways}
    keep_ways = set(in_box_ways)
    for rid in keep_rel:
        keep_ways |= rel_members[rid] & ways.keys()
    elements = []
    for wid in sorted(keep_ways):
        way = ways[wid]
        for ref, lon, lat in way.pop("_coords"):
            if ref not in nodes:
                nodes[ref] = {"type": "node", "id": ref, "lon": round(lon, 7), "lat": round(lat, 7)}
            used_nodes.add(ref)
        if not way["tags"]:
            del way["tags"]
        elements.append(way)
    for nid, node in nodes.items():
        if not node.get("tags"):
            node.pop("tags", None)
            if nid not in used_nodes:
                continue
        elements.append(node)
    elements.extend(relations[rid] for rid in sorted(keep_rel))
    elements.sort(key=lambda el: (el["type"], el["id"]))

    snapshot = {
        "bbox": list(BBOX),
        "source": Path(pbf).name,
        "copyright": "© OpenStreetMap contributors, ODbL",
        "elements": elements,
    }
    out = ROOT / "data" / "osm" / "snapshot.json.gz"
    payload = json.dumps(snapshot, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
    with open(out, "wb") as fh:
        with gzip.GzipFile(fileobj=fh, mode="wb", mtime=0, compresslevel=9) as gz:
            gz.write(payload)
    counts = {t: sum(1 for e in elements if e["type"] == t) for t in ("node", "way", "relation")}
    print(f"{counts}, {out.stat().st_size / 1e6:.1f} MB -> {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
