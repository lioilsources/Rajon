"""Synthesise the game's interface tones (plan M6) into assets/audio/*.wav.

Every sound is made here from noise and oscillators, so all of it is original.
Deterministic: a fixed seed per sound. Run: .venv/bin/python tool/audio/make_sounds.py
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio"


def t(seconds: float) -> np.ndarray:
    return np.arange(int(RATE * seconds)) / RATE


def env(n: int, attack: float, decay: float) -> np.ndarray:
    """Fast attack, exponential decay (seconds)."""
    x = np.arange(n) / RATE
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x / decay)


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def noise(rng: np.random.Generator, seconds: float) -> np.ndarray:
    return rng.uniform(-1, 1, int(RATE * seconds))


def gunshot(seed: int, length: float, body: float, cutoff: float, decay: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = noise(rng, length)
    crack = n * env(len(n), 0.0005, decay * 0.25)
    boom = lowpass(n, cutoff) * env(len(n), 0.001, decay) * 3
    thump = np.sin(2 * np.pi * body * t(length) * np.exp(-t(length) * 8)) * env(len(n), 0.001, decay * 0.6)
    return crack * 0.5 + boom + thump * 0.6


def explosion(seed: int, length: float = 1.4) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = noise(rng, length)
    rumble = lowpass(lowpass(n, 180), 180) * env(len(n), 0.004, 0.45) * 9
    blast = lowpass(n, 1400) * env(len(n), 0.001, 0.08) * 2
    sub = np.sin(2 * np.pi * 45 * t(length)) * env(len(n), 0.003, 0.35)
    return rumble + blast + sub * 0.8


def tone(freqs: list[float], each: float, shape: str = "sine", decay: float = 0.12) -> np.ndarray:
    parts = []
    for f in freqs:
        x = t(each)
        w = np.sin(2 * np.pi * f * x) if shape == "sine" else np.sign(np.sin(2 * np.pi * f * x)) * 0.5
        parts.append(w * env(len(x), 0.003, decay))
    return np.concatenate(parts)


def sounds() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(7)
    s: dict[str, np.ndarray] = {}
    s["pistol"] = gunshot(1, 0.35, 140, 2200, 0.07)
    s["smg"] = gunshot(2, 0.18, 170, 2600, 0.04)
    s["mg"] = gunshot(3, 0.28, 110, 1800, 0.06)
    s["cannon"] = gunshot(4, 0.9, 55, 700, 0.25) * 1.3
    # Rocket: a hiss that rises.
    x = t(0.6)
    hiss = lowpass(noise(rng, 0.6), 3000) * env(len(x), 0.02, 0.35)
    s["rocket"] = hiss * 1.5 + np.sin(2 * np.pi * (200 + 300 * x) * x) * env(len(x), 0.01, 0.2) * 0.3
    s["throw"] = lowpass(noise(rng, 0.25), 900) * np.sin(np.pi * t(0.25) / 0.25) * 1.2
    # Flamer: a roaring burst.
    s["flame"] = lowpass(noise(rng, 0.45), 900) * env(len(t(0.45)), 0.03, 0.25) * 2.5
    s["explosion"] = explosion(5)
    s["hit"] = lowpass(noise(rng, 0.12), 1500) * env(len(t(0.12)), 0.001, 0.03) * 2 + np.sin(
        2 * np.pi * 320 * t(0.12)
    ) * env(len(t(0.12)), 0.001, 0.025)
    s["hurt"] = np.sin(2 * np.pi * (180 - 120 * t(0.25)) * t(0.25)) * env(len(t(0.25)), 0.005, 0.1)
    s["metal"] = sum(np.sin(2 * np.pi * f * t(0.4)) for f in (410, 690, 1130)) / 3 * env(len(t(0.4)), 0.001, 0.08) + (
        lowpass(noise(rng, 0.4), 2500) * env(len(t(0.4)), 0.001, 0.03)
    )
    s["click"] = tone([1800], 0.04, decay=0.008)
    s["pickup"] = tone([660, 990], 0.09, decay=0.06)
    s["cash"] = tone([1320, 1760, 2640], 0.07, decay=0.05)
    s["refuse"] = tone([220, 180], 0.12, "square", decay=0.08)
    s["done"] = tone([523, 659, 784, 1046], 0.1, decay=0.09)
    s["fail"] = tone([392, 330, 262], 0.14, "square", decay=0.1)
    s["door"] = lowpass(noise(rng, 0.2), 600) * env(len(t(0.2)), 0.001, 0.04) * 3
    s["splash"] = lowpass(noise(rng, 0.7), 1200) * env(len(t(0.7)), 0.02, 0.22) * 2
    s["beep"] = tone([880], 0.08, "square", decay=0.05)
    # Tram bell: two strokes of a small bell (M7b).
    x = t(0.45)
    ding = sum(np.sin(2 * np.pi * f * x) * a for f, a in ((1180, 1.0), (2830, 0.5), (3950, 0.25))) * env(len(x), 0.002, 0.14)
    s["bell"] = np.concatenate([ding[: int(RATE * 0.22)], ding])
    # Engine loop: a seamless 1 s buzz at 40 Hz with harmonics (pitch is changed in play).
    x = t(1.0)
    eng = sum(np.sin(2 * np.pi * 40 * k * x) / k for k in (1, 2, 3, 4, 6))
    eng = eng + lowpass(noise(rng, 1.0), 300) * 0.4
    s["engine"] = eng * 0.35
    # Weather (M8): thunder, and loops of rain and of wind in snow. Own seeds,
    # so the sounds above stay as they were.
    s["thunder"] = explosion(11, 3.0) * 0.8 + lowpass(noise(np.random.default_rng(12), 3.0), 90) * env(
        len(t(3.0)), 0.25, 1.1
    ) * 6
    rain = noise(np.random.default_rng(13), 3.0)
    rain = lowpass(rain, 5000) - lowpass(rain, 600) * 0.7
    drops = np.random.default_rng(14).uniform(0, 1, len(rain)) > 0.9993
    s["rain"] = seamless(rain * 0.5 + lowpass(drops.astype(float), 2500) * 6)
    wind = lowpass(lowpass(noise(np.random.default_rng(15), 4.0), 400), 400)
    s["wind"] = seamless(wind * (0.6 + 0.4 * np.sin(2 * np.pi * t(4.0) / 4.0)))
    # Police siren (plan Z3): the two-tone horn, 0.5 s a tone, a seamless 2 s loop.
    x = t(0.5)
    hi = sum(np.sin(2 * np.pi * 585 * k * x) / k for k in (1, 3, 5))
    lo = sum(np.sin(2 * np.pi * 440 * k * x) / k for k in (1, 3, 5))
    s["siren"] = lowpass(np.concatenate([hi, lo, hi, lo]), 3500) * 0.6
    # Fists (plan Z2a): a dull thud with a slap on top, and the swish of a blow or a roll.
    x = t(0.14)
    thud = np.sin(2 * np.pi * (140 - 60 * x) * x) * env(len(x), 0.001, 0.035)
    slap = lowpass(noise(np.random.default_rng(21), 0.14), 2400) * env(len(x), 0.0005, 0.012)
    s["punch"] = thud * 1.4 + slap * 0.9
    x = t(0.22)
    s["whoosh"] = lowpass(noise(np.random.default_rng(22), 0.22), 1400) * np.sin(np.pi * x / 0.22) ** 2
    return s


LOOPS = ("engine", "rain", "wind", "siren")


def seamless(x: np.ndarray, fade: float = 0.3) -> np.ndarray:
    """A loop without a click: the tail is cross-faded into the head."""
    n = int(RATE * fade)
    w = np.linspace(0, 1, n)
    head = x[:n] * w + x[-n:] * (1 - w)
    return np.concatenate([head, x[n:-n]])


def write(name: str, x: np.ndarray, loop: bool = False) -> None:
    peak = np.max(np.abs(x)) or 1
    y = x / peak * 0.85
    if not loop:
        fade = min(len(y), int(RATE * 0.01))
        y[-fade:] *= np.linspace(1, 0, fade)
    pcm = (y * 32767).astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


# Since the sound plan (Prompts/08-PLAN-zvuk.md) only the interface tones come from here; the
# rest is generated on SPARK by gen_spark.py and must not be overwritten.
TONES = ("click", "pickup", "cash", "refuse", "done", "fail", "beep", "siren", "punch", "whoosh")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    made = sounds()
    for name in TONES:
        write(name, made[name], loop=name in LOOPS)
    print(f"{len(TONES)} tones -> {OUT}")


if __name__ == "__main__":
    main()
