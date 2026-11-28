#!/usr/bin/env python3
"""Generate optional placeholder SFX WAV files for Foilbound.

These files are convenience drop-in assets for development/prototyping.
The game may also synthesize audio at runtime; these WAVs are not required.

Usage:
    python tools/synth_sfx.py

Outputs 22050 Hz, mono, 16-bit PCM WAV files under assets/audio/.
Uses only Python stdlib: math, random, wave, struct, pathlib.
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "audio"


def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if x < lo else hi if x > hi else x


def env(t: float, duration: float, attack: float = 0.005, release: float = 0.08) -> float:
    if t < 0 or t >= duration:
        return 0.0
    a = min(1.0, t / max(attack, 1e-6))
    r = min(1.0, (duration - t) / max(release, 1e-6))
    return max(0.0, min(a, r))


def tone(freq: float, t: float, kind: str = "sine") -> float:
    phase = 2.0 * math.pi * freq * t
    if kind == "square":
        return 1.0 if math.sin(phase) >= 0 else -1.0
    if kind == "triangle":
        return 2.0 * abs(2.0 * ((freq * t) % 1.0) - 1.0) - 1.0
    if kind == "saw":
        return 2.0 * ((freq * t) % 1.0) - 1.0
    return math.sin(phase)


def write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            v = int(clamp(s) * 32767)
            frames.extend(struct.pack("<h", v))
        wf.writeframes(bytes(frames))


def make_scratch(duration: float = 0.35, seed: int = 1) -> list[float]:
    rnd = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rnd.uniform(-1.0, 1.0)
        lp = lp * 0.85 + noise * 0.15  # simple low-pass for paper-ish noise
        hp = noise - lp
        grit = tone(90 + 30 * math.sin(t * 40), t, "saw") * 0.08
        e = env(t, duration, attack=0.01, release=0.12)
        wobble = 0.7 + 0.3 * math.sin(t * 55)
        out.append((hp * 0.55 + grit) * e * wobble)
    return out


def make_coin(duration: float = 0.28, seed: int = 2) -> list[float]:
    rnd = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env(t, duration, attack=0.001, release=0.16)
        s = 0.0
        s += tone(1200, t, "sine") * 0.35
        s += tone(1800 + rnd.uniform(-8, 8), t, "sine") * 0.25
        s += tone(2400, t, "triangle") * 0.12
        if t < 0.03:
            s += rnd.uniform(-0.3, 0.3) * (1 - t / 0.03)
        out.append(s * e)
    return out


def make_summon(duration: float = 0.5, seed: int = 3) -> list[float]:
    rnd = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    notes = [523.25, 659.25, 783.99, 1046.5]  # C5 E5 G5 C6
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for j, f0 in enumerate(notes):
            delay = j * 0.045
            tt = t - delay
            if tt < 0:
                continue
            e = env(tt, duration - delay, attack=0.003, release=0.22)
            det = rnd.uniform(-2.0, 2.0)
            s += tone(f0 + det, tt, "sine") * 0.18 * e
            s += tone((f0 + det) * 2, tt, "sine") * 0.04 * e
        out.append(s * env(t, duration, attack=0.002, release=0.2))
    return out


def make_skull(duration: float = 0.55, seed: int = 4) -> list[float]:
    rnd = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env(t, duration, attack=0.02, release=0.25)
        noise = rnd.uniform(-1.0, 1.0)
        lp = lp * 0.92 + noise * 0.08
        drone = tone(55 + 8 * math.sin(t * 6), t, "saw") * 0.25
        sub = tone(42, t, "sine") * 0.25
        growl = lp * 0.25
        out.append((drone + sub + growl) * e)
    return out


def make_wave_start(duration: float = 0.45, seed: int = 5) -> list[float]:
    _ = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env(t, duration, attack=0.005, release=0.18)
        sweep = 180 + (880 - 180) * (t / duration)
        s = tone(sweep, t, "saw") * 0.18
        s += tone(sweep * 0.5, t, "triangle") * 0.12
        s += tone(110, t, "sine") * 0.08 * (1 - t / duration)
        out.append(s * e)
    return out


def make_wall_hit(duration: float = 0.22, seed: int = 6) -> list[float]:
    rnd = random.Random(seed)
    n = int(SAMPLE_RATE * duration)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env(t, duration, attack=0.001, release=0.12)
        noise = rnd.uniform(-1.0, 1.0)
        lp = lp * 0.8 + noise * 0.2
        thump = tone(90 * (1 - t / duration) + 45, t, "sine") * 0.5
        crack = lp * 0.25
        out.append((thump + crack) * e)
    return out


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sounds = {
        "scratch.wav": make_scratch(),
        "coin.wav": make_coin(),
        "summon.wav": make_summon(),
        "skull.wav": make_skull(),
        "wave_start.wav": make_wave_start(),
        "wall_hit.wav": make_wall_hit(),
    }
    for name, samples in sounds.items():
        path = OUT_DIR / name
        write_wav(path, samples)
        print(f"wrote {path} ({len(samples) / SAMPLE_RATE:.3f}s)")


if __name__ == "__main__":
    main()
