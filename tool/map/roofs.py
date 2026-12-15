"""Roofs you can climb (plan §8.1): about 3 % of flat roofs and every Baba villa.

Each gets stairs at one outer wall: the foot outside, the top just inside.
"""

from __future__ import annotations

import struct

from shapely.geometry import Point

ROOF_SHARE = 3  # percent of flat roofs, by a stable hash of the building id
MIN_AREA, MAX_AREA = 80.0, 3000.0
MAX_HEIGHT = 20.0  # metres; higher roofs would leave the camera's drawn range
STAIR_OUT, STAIR_IN = 1.2, 1.0  # metres from the wall
MAX_POINTS = 64


def build_roofs(mb) -> None:
    import build as B

    tree_polys = [b.poly for b in mb.buildings]
    import shapely

    tree = shapely.STRtree(tree_polys)
    inner = mb.world_box.buffer(-20)
    roofs = []
    for b in sorted(mb.buildings, key=lambda b: b.id):
        if not b.flags & B.F_FLAT or b.kind == B.K_ROOF:
            continue
        if not (MIN_AREA <= b.poly.area <= MAX_AREA) or b.height > MAX_HEIGHT or b.height < 2.5:
            continue
        if not b.flags & B.F_BABA and B.stable_hash(f"roof {b.id}") % 100 >= ROOF_SHARE:
            continue
        if not inner.contains(b.poly.centroid):
            continue
        ring = list(b.poly.exterior.coords)[:-1]
        if len(ring) > MAX_POINTS:
            continue
        # Try both sides of each wall: the foot must be outside, the top inside.
        edges = sorted(range(len(ring)), key=lambda i: -_len(ring[i], ring[(i + 1) % len(ring)]))
        stairs = None
        for i in edges:
            p, q = ring[i], ring[(i + 1) % len(ring)]
            length = _len(p, q)
            if length < 3:
                break
            mx, my = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2
            nx, ny = (q[1] - p[1]) / length, -(q[0] - p[0]) / length
            for sign in (1, -1):
                foot = Point(mx + sign * nx * STAIR_OUT, my + sign * ny * STAIR_OUT)
                top = Point(mx - sign * nx * STAIR_IN, my - sign * ny * STAIR_IN)
                if b.poly.contains(foot) or not b.poly.contains(top):
                    continue
                if any(tree_polys[j].contains(foot) for j in tree.query(foot)):
                    continue
                stairs = (foot.x, foot.y, top.x, top.y)
                break
            if stairs:
                break
        if stairs is None:
            continue
        roofs.append((b.height, stairs, ring))
    mb.roofs = roofs
    mb.report.counts["roofs with stairs"] = len(roofs)


def _len(p, q) -> float:
    return ((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2) ** 0.5


def write_roofs(mb, out) -> None:
    import build as B

    out.write(struct.pack("<H", len(mb.roofs)))
    for h, (fx, fy, tx, ty), ring in mb.roofs:
        out.write(struct.pack("<Hhhhh", int(round(h * 10)), B.clamp16(B.q(fx)), B.clamp16(B.q(fy)),
                              B.clamp16(B.q(tx)), B.clamp16(B.q(ty))))
        out.write(struct.pack("<B", len(ring)))
        for x, y in ring:
            out.write(struct.pack("<hh", B.clamp16(B.q(x)), B.clamp16(B.q(y))))
