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
