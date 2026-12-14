"""Cut a small sample of the snapshot for the build tests (tool/map/fixtures/sample.json.gz).

    .venv/bin/python tool/map/make_fixture.py
"""

from __future__ import annotations

import gzip
import json

from common import ROOT

# About 450 × 330 m around Vítězné náměstí.
SAMPLE_BBOX = (50.0990, 14.3915, 50.1020, 14.3978)


def main() -> None:
    with gzip.open(ROOT / "data/osm/snapshot.json.gz", "rt", encoding="utf-8") as fh:
        snap = json.load(fh)
    s, w, n, e = SAMPLE_BBOX
    nodes = {el["id"]: el for el in snap["elements"] if el["type"] == "node"}

    def inside(nid):
        nd = nodes.get(nid)
        return nd is not None and s <= nd["lat"] <= n and w <= nd["lon"] <= e

    ways = [el for el in snap["elements"] if el["type"] == "way" and any(inside(x) for x in el["nodes"])]
    keep_nodes = {x for way in ways for x in way["nodes"]}
    keep_nodes |= {nid for nid in nodes if inside(nid) and nodes[nid].get("tags")}
    elements = [nodes[nid] for nid in sorted(keep_nodes) if nid in nodes] + ways
    out = {"bbox": list(SAMPLE_BBOX), "copyright": snap["copyright"], "elements": elements}
    payload = json.dumps(out, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
    path = ROOT / "tool/map/fixtures/sample.json.gz"
    with open(path, "wb") as fh, gzip.GzipFile(fileobj=fh, mode="wb", mtime=0, compresslevel=9) as gz:
        gz.write(payload)
    print(f"{len(elements)} elements -> {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
