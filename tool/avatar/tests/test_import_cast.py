import io
import json
import sys
import zipfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import import_cast  # noqa: E402

OURS = {"gender": ["man", "woman"], "glasses": ["none", "round"]}


def pack(meta: dict) -> bytes:
    png = io.BytesIO()
    Image.new("RGB", (512, 512), (30, 31, 36)).save(png, "PNG")
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as z:
        z.writestr("rajon.json", json.dumps(meta))
        z.writestr("portrait.png", png.getvalue())
    return out.getvalue()


def meta(**kw):
    return {"format": 1, "attrs_version": 2, "name": "Bára", "attrs": {"gender": "woman"}, **kw}


def test_reads_pack():
    m, png = import_cast.read_pack(pack(meta()))
    assert m["name"] == "Bára"
    assert Image.open(io.BytesIO(png)).size == (512, 512)


def test_member_fits():
    assert import_cast.check_member("bara", meta(), OURS) == []


def test_member_problems():
    p = import_cast.check_member("Bára!", meta(format=2, attrs={"glasses": "monocle", "age": "forties"}), OURS)
    assert any("bad slug" in x for x in p)
    assert any("format" in x for x in p)
    assert any("glasses.monocle" in x for x in p)
    assert not any("age" in x for x in p)


def test_jpeg_is_small_square():
    _, png = import_cast.read_pack(pack(meta()))
    img = Image.open(io.BytesIO(import_cast.jpeg(png)))
    assert img.format == "JPEG"
    assert img.size == (import_cast.PORTRAIT_PX, import_cast.PORTRAIT_PX)


def test_dart_keeps_game_keys_and_quotes():
    text = import_cast.dart([("o-brien", meta(name="O'Brien", attrs={"gender": "man", "age": "forties"}))], OURS)
    assert "CastMember('o-brien', 'O\\'Brien', {'gender': 'man'})," in text
    assert "age" not in text
