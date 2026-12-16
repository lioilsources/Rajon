"""Districts (M9a): named quarters of the map whose borders follow main streets.

Each district grows from a seed point in `districts:` of overrides.yaml. A cell grid
over the world is shared out by a multi-source shortest path where stepping onto a
main street, a railway or the river costs much more than open ground, so borders
settle on those lines instead of on straight Voronoi edges.
"""

from __future__ import annotations

import heapq
import math
import struct

import numpy as np
from PIL import Image, ImageDraw

CELL = 16.0  # metres
MAIN_RANK = 4  # secondary and up (graph.py ranks)
BORDER_COST = 30.0  # a cell on a main street, a railway or water
STEPS = [(di, dj, math.hypot(di, dj)) for di in (-1, 0, 1) for dj in (-1, 0, 1) if di or dj]


def build_districts(mb) -> None:
    x0, y0, x1, y1 = mb.world
    w, h = int(math.ceil((x1 - x0) / CELL)), int(math.ceil((y1 - y0) / CELL))
    seeds = []
    for d in mb.overrides.get("districts") or []:
        lat, lon = d["at"]
        x, y = mb.proj(lon, lat)
        i, j = int((x - x0) / CELL), int((y - y0) / CELL)
        if 0 <= i < w and 0 <= j < h:
            seeds.append((d["id"], x, y, i, j))
        else:
            mb.report.warn(f"district {d['id']} lies outside the map")
    mb.districts = [(name, x, y) for name, x, y, _, _ in seeds]
    mb.district_grid = np.zeros((h, w), dtype=np.uint8)
    mb.district_cell = CELL
    if not seeds:
        return

    img = Image.new("1", (w, h), 0)
    draw = ImageDraw.Draw(img)

    def line(pts):
        draw.line([((x - x0) / CELL, (y - y0) / CELL) for x, y in pts], fill=1, width=1)

    for e in getattr(mb, "road_edges", []):
        if e["rank"] >= MAIN_RANK:
            line(e["pts"])
    for e in getattr(mb, "rail_edges", []):
        line(e["pts"])
    border = np.array(img, dtype=bool)
    surf = getattr(mb, "surface", None)
    if surf is not None and surf.size:
        # The surface grid is 1 m: a district cell is water when its centre is.
        sh, sw = surf.shape
        jj = np.clip(((np.arange(h) + 0.5) * CELL).astype(int), 0, sh - 1)
        ii = np.clip(((np.arange(w) + 0.5) * CELL).astype(int), 0, sw - 1)
        border |= (surf[np.ix_(jj, ii)] & 4) > 0
    cost = np.where(border, BORDER_COST, 1.0)

    dist = np.full((h, w), np.inf)
    owner = np.zeros((h, w), dtype=np.uint8)
    q = []
    for k, (_, _, _, i, j) in enumerate(seeds):
        dist[j, i] = 0.0
        owner[j, i] = k + 1
        q.append((0.0, k + 1, i, j))
    heapq.heapify(q)
    while q:
        d, k, i, j = heapq.heappop(q)
        if d > dist[j, i] or owner[j, i] != k:
            continue
        for di, dj, step in STEPS:
            ni, nj = i + di, j + dj
            if 0 <= ni < w and 0 <= nj < h:
                nd = d + cost[nj, ni] * step
                if nd < dist[nj, ni] - 1e-9 or (abs(nd - dist[nj, ni]) <= 1e-9 and k < owner[nj, ni]):
                    dist[nj, ni] = nd
                    owner[nj, ni] = k
                    heapq.heappush(q, (nd, k, ni, nj))
    mb.district_grid = owner
    counts = np.bincount(owner.ravel(), minlength=len(seeds) + 1)
    for k, (name, *_rest) in enumerate(seeds):
        mb.report.counts[f"district {name} km²"] = round(float(counts[k + 1]) * CELL * CELL / 1e6, 2)


def write_districts(mb, out) -> None:
    x0, y0, _, _ = mb.world
    out.write(struct.pack("<B", len(mb.districts)))
    for name, x, y in mb.districts:
        raw = name.encode()
        out.write(struct.pack("<B", len(raw)) + raw + struct.pack("<ff", x, y))
    h, w = mb.district_grid.shape
    out.write(struct.pack("<HHfff", w, h, x0, y0, mb.district_cell))
    out.write(mb.district_grid.astype(np.uint8).tobytes())
