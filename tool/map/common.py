"""Shared constants for the map tools."""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# South, west, north, east (WGS84), see plan §5.1.
BBOX = (50.0945, 14.3620, 50.1285, 14.4180)
