import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import sync_attrs  # noqa: E402


def avatar(**attrs):
    return {"version": 2, "attributes": {k: {"options": v} for k, v in attrs.items()}}


def test_fits():
    assert sync_attrs.check({"glasses": ["none", "round"]}, avatar(glasses=["none", "glasses", "round"])) == []


def test_unknown_key_and_option():
    p = sync_attrs.check({"glasses": ["none", "monocle"], "wings": ["big"]}, avatar(glasses=["none"]))
    assert any("glasses.monocle" in x for x in p)
    assert any("wings" in x for x in p)


def test_rajon_keys_must_match():
    p = sync_attrs.check({"glasses": ["none"]}, avatar(glasses=["none"]), ["glasses", "beard"])
    assert p and "rajon.yaml" in p[0]


def test_dart_is_current():
    ours = sync_attrs.load_ours()
    assert sync_attrs.OUT.read_text() == sync_attrs.dart(ours)
    for options in ours.values():
        assert options and len(set(options)) == len(options)
