"""Generate the game's sounds, music and voice lines on SPARK (plan Prompts/08-PLAN-zvuk.md).

The AiStack audio orchestrator makes them: MOSS-SoundEffect (sfx), ACE-Step (music),
Piper / Kokoro (speech). Raw outputs are kept in run/audio/raw, so `process` can be re-run
without the GPU. Every file gets a line in assets/audio/CREDITS.md.

  SPARK_AUDIO_URL=http://<spark>:8093 .venv/bin/python tool/audio/gen_spark.py sfx [id …]
  … gen_spark.py music [id …]      needs the audio-sfx / audio-music add-ons (sparkctl lease)
  … gen_spark.py voice              voice lines from the ARB files (CPU TTS, always up)
  … gen_spark.py process            raw → assets/audio (ffmpeg, numpy)
  … gen_spark.py preview            run/audio/preview.mp3 to listen to everything at once
"""

from __future__ import annotations

import hashlib
import json
import os
import pathlib
import subprocess
import sys
import time
import urllib.request
import wave

import numpy as np
import yaml

ROOT = pathlib.Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "tool" / "audio" / "sounds.yaml"
RAW = ROOT / "run" / "audio" / "raw"
OUT = ROOT / "assets" / "audio"
CREDITS = OUT / "CREDITS.md"
RATE = 22050

# Voice of the player character per language, and of the radio hosts.
VOICES = {
    "cs": {"hero": "piper:cs_CZ-kasandra-medium", "host": "piper:cs_CZ-kasandra-medium", "thug": "piper:cs_CZ-kasandra-medium"},
    "en": {"hero": "kokoro:am_puck", "host": "kokoro:bf_emma", "thug": "kokoro:am_fenrir"},
}

# Hostiles' shouts (plan Z5c): the one clean Czech voice, pitched down to a rougher timbre;
# a share of the pitch per language (tempo kept).
THUG_PITCH = {"cs": 0.72, "en": 0.9}


def thug_filter(lang: str) -> str:
    k = THUG_PITCH[lang]
    return f"aresample=44100,asetrate={44100 * k:.0f},aresample=44100,atempo={1 / k:.4f},"


def base() -> str:
    url = os.environ.get("SPARK_AUDIO_URL")
    if not url:
        env = ROOT / ".env"
        if env.exists():
            for line in env.read_text().splitlines():
                if line.startswith("SPARK_AUDIO_URL="):
                    url = line.split("=", 1)[1].strip()
    if not url:
        sys.exit("SPARK_AUDIO_URL is not set (see .env.example)")
    return url.rstrip("/")


def call(path: str, body: dict | None = None) -> dict:
    req = urllib.request.Request(base() + path)
    if body is not None:
        req.data = json.dumps(body).encode()
        req.add_header("content-type", "application/json")
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


_catalog: dict | None = None


def catalog() -> dict:
    """Model name → licence, from the orchestrator (sfx and music jobs carry no manifest)."""
    global _catalog
    if _catalog is None:
        _catalog = {m["name"]: m for m in call("/v1/audio/models")}
    return _catalog


def seed_of(key: str) -> int:
    return int(hashlib.sha256(key.encode()).hexdigest()[:7], 16)


def manifest() -> dict:
    return yaml.safe_load(MANIFEST.read_text())


def submit_and_fetch(kind: str, jobs: list[tuple[str, dict, list[str]]]) -> None:
    """jobs: (endpoint, request, raw names per variation). Submits all, then downloads."""
    pending = []
    for endpoint, body, names in jobs:
        res = call(endpoint, body)
        pending.append((res["job_id"], names, body))
        print(f"queued {kind} {names[0]} … {res.get('queue_position')}", flush=True)
    while pending:
        time.sleep(5)
        left = []
        for job_id, names, request in pending:
            st = call(f"/v1/audio/jobs/{job_id}")
            if st["status"] in ("queued", "running"):
                left.append((job_id, names, request))
                continue
            if st["status"] != "done":
                print(f"FAILED {names[0]}: {st.get('error')}", flush=True)
                continue
            result = st.get("result") or {}
            model = st.get("model", "")
            lic = result.get("license") or catalog().get(model, {})
            for out, name in zip(st["outputs"], names):
                dest = RAW / kind / f"{name}{pathlib.Path(out['filename']).suffix}"
                dest.parent.mkdir(parents=True, exist_ok=True)
                urllib.request.urlretrieve(base() + out["url"], dest)
                meta = {
                    "model": model,
                    "license": lic.get("license", ""),
                    "attribution": lic.get("attribution", ""),
                    "seed": out.get("seed"),
                    "prompt": request.get("prompt") or request.get("text"),
                }
                dest.with_suffix(".json").write_text(json.dumps(meta, ensure_ascii=False))
                print(f"done {name} {out.get('duration')} s", flush=True)
        pending = left


TAKES = ["", ", another take", ", different recording", ", alternate version"]


def names(item: dict) -> list[str]:
    n = item.get("n", 1)
    return [item["id"]] if n == 1 else [f"{item['id']}_{k}" for k in range(1, n + 1)]


def cmd_sfx(ids: list[str]) -> None:
    jobs = []
    for it in manifest()["sfx"]:
        if ids and it["id"] not in ids:
            continue
        ns = names(it)
        if not ids and all((RAW / "sfx" / f"{n}.wav").exists() for n in ns):
            continue
        # MOSS ignores seed and variations: each variant is its own job with a reworded prompt.
        for k, name in enumerate(ns):
            body = {
                "prompt": it["prompt"] + TAKES[k],
                "duration_s": max(it["s"], 3.0),
                "variations": 1,
                "mono": True,
                "format": "wav",
            }
            jobs.append(("/v1/audio/sfx", body, [name]))
    submit_and_fetch("sfx", jobs)


def cmd_music(ids: list[str]) -> None:
    jobs = []
    for it in manifest()["music"]:
        if ids and it["id"] not in ids:
            continue
        if not ids and (RAW / "music" / f"{it['id']}.wav").exists():
            continue
        body = {
            "prompt": it["prompt"],
            "duration_s": it["s"],
            "seed": seed_of(it["id"]),
            "instrumental": True,
            "loop": bool(it.get("loop")),
            "format": "wav",
            "variations": 1,
        }
        if it.get("bpm"):
            body["bpm"] = it["bpm"]
        jobs.append(("/v1/audio/music", body, [it["id"]]))
    submit_and_fetch("music", jobs)


def voice_lines() -> dict[str, dict[str, str]]:
    """Voice lines per language from the ARB files: keys starting quip or radio."""
    out = {}
    for lang in VOICES:
        arb = json.loads((ROOT / "lib" / "l10n" / f"app_{lang}.arb").read_text())
        out[lang] = {k: v for k, v in arb.items() if k.startswith(("quip", "radioHost", "shout")) and isinstance(v, str)}
    return out


def cmd_voice(keys: list[str]) -> None:
    jobs = []
    for lang, lines in voice_lines().items():
        for key, text in lines.items():
            if keys and key not in keys:
                continue
            name = f"{lang}/{key}"
            raw = RAW / "voice" / f"{name}.wav"
            meta = raw.with_suffix(".json")
            if not keys and raw.exists() and json.loads(meta.read_text()).get("prompt") == text:
                continue
            who = "host" if key.startswith("radioHost") else "thug" if key.startswith("shout") else "hero"
            body = {"text": text, "language": lang, "voice": VOICES[lang][who], "format": "wav", "seed": seed_of(name)}
            jobs.append(("/v1/audio/tts", body, [name]))
    submit_and_fetch("voice", jobs)


def read_wav(path: pathlib.Path) -> np.ndarray:
    with wave.open(str(path)) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float32) / 32768


def write_wav(path: pathlib.Path, x: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def seamless(x: np.ndarray, fade: float = 0.5) -> np.ndarray:
    n = int(RATE * fade)
    w = np.linspace(0, 1, n)
    return np.concatenate([x[:n] * w + x[-n:] * (1 - w), x[n:-n]])


def ffmpeg(src: pathlib.Path, dst: pathlib.Path, af: str, extra: list[str]) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(src), "-af", af, *extra, str(dst)], check=True)


TRIM = (
    "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.01,"
    "areverse,silenceremove=start_periods=1:start_threshold=-52dB:start_silence=0.05,areverse"
)


def process_clip(
    src: pathlib.Path, dst: pathlib.Path, lufs: float, loop: bool, length: float | None = None, pre: str = ""
) -> None:
    """Trim silence, normalise loudness; a one-shot is cut to [length] seconds with a short fade.
    [pre] is an ffmpeg filter chain (ending in a comma) run first, e.g. a pitch shift."""
    tmp = RAW / "tmp.wav"
    af = f"{pre}loudnorm=I={lufs}:TP=-1.5:LRA=11" if loop else f"{pre}{TRIM},loudnorm=I={lufs}:TP=-1.5:LRA=11"
    ffmpeg(src, tmp, af, ["-ac", "1", "-ar", str(RATE)])
    x = read_wav(tmp)
    if loop:
        x = seamless(x)
    else:
        if length:
            x = x[: int(RATE * length)].copy()
        f = min(len(x), int(RATE * (0.06 if length else 0.02)))
        x[-f:] *= np.linspace(1, 0, f)
    write_wav(dst, x)
    tmp.unlink()


def cmd_process() -> None:
    m = manifest()
    credits = []
    for it in m["sfx"]:
        for n in names(it):
            src = RAW / "sfx" / f"{n}.wav"
            if not src.exists():
                print(f"missing raw {n}")
                continue
            process_clip(src, OUT / f"{n}.wav", it.get("lufs", -18), bool(it.get("loop")), it["s"])
            credits.append((f"{n}.wav", json.loads(src.with_suffix(".json").read_text())))
    for it in m["music"]:
        src = RAW / "music" / f"{it['id']}.wav"
        if not src.exists():
            print(f"missing raw {it['id']}")
            continue
        ffmpeg(src, OUT / "music" / f"{it['id']}.mp3", "loudnorm=I=-18:TP=-1.5:LRA=11", ["-ac", "2", "-b:a", "80k"])
        credits.append((f"music/{it['id']}.mp3", json.loads(src.with_suffix(".json").read_text())))
    for lang in VOICES:
        for src in sorted((RAW / "voice" / lang).glob("*.wav")):
            pre = thug_filter(lang) if src.name.startswith("shout") else ""
            process_clip(src, OUT / "voice" / lang / src.name, -16, False, pre=pre)
            credits.append((f"voice/{lang}/{src.name}", json.loads(src.with_suffix(".json").read_text())))
    write_credits(credits)


def write_credits(rows: list[tuple[str, dict]]) -> None:
    lines = [
        "# Zvuky a hudba",
        "",
        "Vygenerováno na vlastním GPU (`tool/audio/gen_spark.py`, `tool/audio/sounds.yaml`).",
        "Soubory, které tu nejsou, syntetizuje `tool/audio/make_sounds.py` (vlastní dílo).",
        "",
        "| Soubor | Model | Licence | Seed |",
        "|---|---|---|---|",
    ]
    attributions = set()
    for name, meta in rows:
        lines.append(f"| {name} | {meta['model']} | {meta['license']} | {meta['seed']} |")
        if meta.get("attribution"):
            attributions.add(meta["attribution"])
    if attributions:
        lines += ["", "## Uvedení autorů", ""] + [f"- {a}" for a in sorted(attributions)]
    CREDITS.write_text("\n".join(lines) + "\n")


def cmd_preview() -> None:
    """One file to listen to: every sound once, a short pause between."""
    files = sorted(p for p in OUT.glob("*.wav")) + sorted((OUT / "voice").rglob("*.wav"))
    gap = np.zeros(int(RATE * 0.6), np.float32)
    parts = []
    for f in files:
        x = read_wav(f)
        parts += [x[: RATE * 6], gap]
    dst = ROOT / "run" / "audio" / "preview.wav"
    write_wav(dst, np.concatenate(parts))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(dst), "-b:a", "96k", str(dst.with_suffix(".mp3"))], check=True)
    (ROOT / "run" / "audio" / "preview.txt").write_text("\n".join(f.name for f in files))
    print(dst.with_suffix(".mp3"))


def main() -> None:
    cmd, *args = sys.argv[1:] or ["help"]
    match cmd:
        case "sfx":
            cmd_sfx(args)
        case "music":
            cmd_music(args)
        case "voice":
            cmd_voice(args)
        case "process":
            cmd_process()
        case "preview":
            cmd_preview()
        case _:
            print(__doc__)


if __name__ == "__main__":
    main()
