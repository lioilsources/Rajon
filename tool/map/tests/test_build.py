"""Map build tests: determinism and basic content on a small sample."""

from __future__ import annotations

import hashlib
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))

import build  # noqa: E402

FIXTURE = HERE.parent / "fixtures" / "sample.json.gz"
OVERRIDES = HERE.parent / "fixtures" / "overrides.yaml"


def digest(folder: Path) -> dict[str, str]:
    return {str(p.relative_to(folder)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(folder.rglob("*")) if p.is_file() and p.suffix in (".bin", ".png")}


def test_build_is_deterministic(tmp_path: Path) -> None:
    a, b = tmp_path / "a", tmp_path / "b"
    ra = build.build(FIXTURE, OVERRIDES, a, tmp_path / "ra.md")
    rb = build.build(FIXTURE, OVERRIDES, b, tmp_path / "rb.md")
    assert not ra.errors and not rb.errors
    da, db = digest(a), digest(b)
    assert da and da == db


def test_sample_has_streets_sidewalks_and_buildings(tmp_path: Path) -> None:
    report = build.build(FIXTURE, OVERRIDES, tmp_path / "out", tmp_path / "r.md")
    c = report.counts
    assert c["buildings"] > 50
    assert c[f"ground:{build.ROAD}"] > 10
    assert c[f"ground:{build.SIDEWALK}"] > 10
    assert c["barrier polylines"] > 50


def test_default_sidewalks_fit_three_people() -> None:
    # Most streets without OSM widths get 3 m: three people of 0.9 m side by side.
    widths = [build.sidewalk_width({"name": f"Ulice {i}"}, i) for i in range(400)]
    assert sum(1 for w in widths if w >= 2.7) / len(widths) > 0.6


def test_sample_has_surface_and_parking(tmp_path: Path) -> None:
    import extras

    import yaml

    osm, bbox = build.load_snapshot(FIXTURE)
    mb = build.MapBuild(osm, bbox, yaml.safe_load(OVERRIDES.read_text(encoding="utf-8")), build.Report())
    mb.run()
    assert (mb.surface & extras.S_ROAD).any()
    assert (mb.surface & extras.S_FOOT).any()
    assert len(mb.parking) > 20


def test_sample_has_road_graph(tmp_path: Path) -> None:
    import graph

    import yaml

    osm, bbox = build.load_snapshot(FIXTURE)
    mb = build.MapBuild(osm, bbox, yaml.safe_load(OVERRIDES.read_text(encoding="utf-8")), build.Report())
    mb.run()
    assert len(mb.road_nodes) > 10 and len(mb.road_edges) > 10
    for e in mb.road_edges:
        assert 0 <= e["a"] < len(mb.road_nodes) and 0 <= e["b"] < len(mb.road_nodes)
        assert len(e["pts"]) >= 2
        assert all(0 <= t <= e["line"].length + 1e-6 for t, _ in e["crossings"])
    # Edges meet: some node joins three or more edges.
    degree = [0] * len(mb.road_nodes)
    for e in mb.road_edges:
        degree[e["a"]] += 1
        degree[e["b"]] += 1
    assert max(degree) >= 3
    assert graph.RANK["primary"] > graph.RANK["residential"]


def test_parking_sits_half_on_the_pavement() -> None:
    import graph

    info = {"class": "residential", "width": 6.0, "tags": {}, "sidewalk": (3.0, 0.0)}
    left, right = graph.park_sides(info)
    assert left == 3.1 and right is None
    info["width"] = 9.0
    left, right = graph.park_sides(info)
    assert left == 4.6 and right is not None and right < 4.5


def test_sample_has_pickup_spots() -> None:
    import extras

    import yaml

    osm, bbox = build.load_snapshot(FIXTURE)
    mb = build.MapBuild(osm, bbox, yaml.safe_load(OVERRIDES.read_text(encoding="utf-8")), build.Report())
    mb.run()
    assert mb.pickup_spots
    kinds = {k for k, _, _ in mb.pickup_spots}
    assert kinds <= {extras.SPOT_BENCH, extras.SPOT_BIN, extras.SPOT_BUSH}
    from shapely.geometry import Point

    for kind, x, y in mb.pickup_spots:
        if kind == extras.SPOT_BUSH:
            assert not mb.carriageways.contains(Point(x, y))


def test_sites_spread_and_doors() -> None:
    import sites

    items = [(0.0, 0.0, "a", 0, 0), (10.0, 0.0, "b", 0, 0), (500.0, 0.0, "c", 0, 0), (250.0, 300.0, "d", 0, 0)]
    picked = sites._spread(items, 3, [])
    assert [p[2] for p in picked] == ["a", "c", "d"]
    fixed = [items[1]]
    assert sites._spread(items, 2, fixed)[0] == items[1]


def test_sample_has_rail_graph(monkeypatch) -> None:
    import rail

    import yaml

    # The sample's tracks are short; let short routes through.
    monkeypatch.setattr(rail, "ROUTE_MIN", 100.0)
    osm, bbox = build.load_snapshot(FIXTURE)
    mb = build.MapBuild(osm, bbox, yaml.safe_load(OVERRIDES.read_text(encoding="utf-8")), build.Report())
    mb.run()
    assert len(mb.rail_edges) > 3
    assert all(e["kind"] == rail.K_TRAM for e in mb.rail_edges)
    # Every stop lies on its edge.
    assert mb.rail_stops
    for i, t in mb.rail_stops:
        assert 0 <= t <= mb.rail_edges[i]["line"].length + 1e-6
    # Each route is a connected walk from one track end to another.
    assert mb.rail_routes
    for kind, path in mb.rail_routes:
        at = None
        for i, fwd in path:
            e = mb.rail_edges[i]
            a, b = (e["a"], e["b"]) if fwd else (e["b"], e["a"])
            assert at is None or at == a
            at = b


def test_sample_districts_cover_the_map() -> None:
    import districts

    import yaml

    osm, bbox = build.load_snapshot(FIXTURE)
    overrides = yaml.safe_load(OVERRIDES.read_text(encoding="utf-8"))
    overrides["districts"] = [
        {"id": "west", "at": [50.1005, 14.3925]},
        {"id": "east", "at": [50.1005, 14.3970]},
        {"id": "far", "at": [50.2, 14.5]},  # outside: dropped with a warning
    ]
    report = build.Report()
    mb = build.MapBuild(osm, bbox, overrides, report)
    mb.run()
    assert [d[0] for d in mb.districts] == ["west", "east"]
    assert any("far" in w for w in report.warnings)
    grid = mb.district_grid
    assert grid.min() == 1 and grid.max() == 2
    # Each seed owns its own cell and the west seed lies west of the east one.
    x0, y0, _, _ = mb.world
    for k, (_, x, y) in enumerate(mb.districts):
        assert grid[int((y - y0) / districts.CELL), int((x - x0) / districts.CELL)] == k + 1


def test_road_through_a_building_is_a_passage() -> None:
    """A building drawn across a road (an untagged gateway) must not wall the road off."""
    import yaml
    from shapely.geometry import Point

    osm, bbox = build.load_snapshot(FIXTURE)
    probe = build.MapBuild(osm, bbox, {}, build.Report())
    # The longest street segment inside the sample, and its midpoint.
    best = None
    for w, (nds, t) in sorted(osm.ways.items()):
        if t.get("highway") not in ("residential", "tertiary", "secondary"):
            continue
        for a, b in zip(nds, nds[1:]):
            (lo0, la0), (lo1, la1) = osm.nodes[a], osm.nodes[b]
            if not all(bbox[0] < la < bbox[2] and bbox[1] < lo < bbox[3] for lo, la in ((lo0, la0), (lo1, la1))):
                continue
            length = ((lo1 - lo0) * 0.64) ** 2 + (la1 - la0) ** 2
            if best is None or length > best[0]:
                best = (length, w, ((lo0 + lo1) / 2, (la0 + la1) / 2))
    _, wid, (lon, lat) = best
    # A 30 x 30 m building centred on it.
    d_lat, d_lon = 15 / 111_320, 15 / (111_320 * 0.64)
    base = max(osm.nodes) + 1
    corners = [(lon - d_lon, lat - d_lat), (lon + d_lon, lat - d_lat), (lon + d_lon, lat + d_lat), (lon - d_lon, lat + d_lat)]
    for i, c in enumerate(corners):
        osm.nodes[base + i] = c
    osm.ways[max(osm.ways) + 1] = ([base, base + 1, base + 2, base + 3, base], {"building": "yes"})
    mb = build.MapBuild(osm, bbox, yaml.safe_load(OVERRIDES.read_text(encoding="utf-8")), build.Report())
    mb.run()
    road = probe.geo.line(wid)
    box = Point(*probe.proj(lon, lat)).buffer(16)
    crossing = road.intersection(box)
    walls = [ln for kind, ln in mb.barriers if kind == build.B_BUILDING and ln.intersects(box)]
    assert walls, "the test building is missing"
    assert not crossing.is_empty
    for ln in walls:
        assert ln.distance(crossing) > 0.5
