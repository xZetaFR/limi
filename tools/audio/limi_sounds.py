"""LIMI — sons originaux du PhotoSystem (synthèse procédurale, aucune source tierce).
    python tools/audio/limi_sounds.py   → art/audio/*.ogg (via ffmpeg) + .wav
Déterministe (graine fixe). Mono 44,1 kHz.
"""
import os
import pathlib
import subprocess
import wave

import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[2] / "art" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(2026)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(n, a, r, curve=4.0):
    e = np.ones(n)
    na, nr = int(SR * a), int(SR * r)
    if na:
        e[:na] = np.linspace(0, 1, na)
    if nr:
        e[-nr:] *= np.exp(-curve * np.linspace(0, 1, nr))
    return e


def bandnoise(n, lo, hi):
    f = np.fft.rfft(rng.normal(size=n))
    fr = np.fft.rfftfreq(n, 1 / SR)
    f *= ((fr > lo) & (fr < hi))
    x = np.fft.irfft(f, n)
    return x / (np.abs(x).max() + 1e-9)


def click(n0, total, freq, decay, amp):
    x = np.zeros(total)
    k = t(decay)
    s = np.sin(2 * np.pi * freq * k) * np.exp(-k / (decay / 6)) + 0.6 * rng.normal(size=k.size) * np.exp(-k / (decay / 10))
    end = min(total, n0 + k.size)
    x[n0:end] += amp * s[: end - n0]
    return x


def shutter():
    n = int(SR * 0.35)
    x = click(0, n, 2400, 0.03, 0.8) + click(int(SR * 0.012), n, 900, 0.06, 0.6)
    x += click(int(SR * 0.09), n, 1600, 0.05, 0.7) + click(int(SR * 0.1), n, 420, 0.12, 0.5)
    return x


def eject():
    d = 1.1
    k = t(d)
    saw = 2 * ((k * 132) % 1) - 1
    motor = (0.55 * saw + 0.3 * np.sin(2 * np.pi * 264 * k)) * (0.75 + 0.25 * np.sin(2 * np.pi * 9 * k))
    paper = bandnoise(k.size, 2500, 7000) * 0.25
    x = (motor + paper) * env(k.size, 0.04, 0.18)
    x[: int(SR * 0.05)] += click(0, int(SR * 0.05), 700, 0.04, 0.5)
    return x * 0.7


def paper():
    d = 0.42
    n = int(SR * d)
    x = bandnoise(n, 1800, 9000) * env(n, 0.02, 0.25, 3) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t(d)))
    return x * 0.6


def place():
    d = 0.3
    k = t(d)
    thump = np.sin(2 * np.pi * (140 - 60 * k / d) * k) * np.exp(-k / 0.05)
    tap = bandnoise(k.size, 1500, 6000) * np.exp(-k / 0.02) * 0.4
    return (thump + tap) * 0.8


def rustle():
    d = 0.35
    n = int(SR * d)
    return bandnoise(n, 600, 5000) * env(n, 0.05, 0.2, 3) * 0.35


def portal():
    d = 1.3
    k = t(d)
    n = k.size
    sweep = np.zeros(n)
    base = rng.normal(size=n)
    # souffle filtré dont la bande monte puis redescend (air)
    for i, (lo, hi) in enumerate([(200, 900), (400, 1800), (800, 3200), (400, 1600)]):
        seg = slice(i * n // 4, (i + 1) * n // 4)
        f = np.fft.rfft(base[seg])
        fr = np.fft.rfftfreq(base[seg].size, 1 / SR)
        f *= (fr > lo) & (fr < hi)
        sweep[seg] = np.fft.irfft(f, base[seg].size)
    sweep /= np.abs(sweep).max()
    tone = 0.25 * np.sin(2 * np.pi * 220 * k) * np.sin(np.pi * k / d)
    return (sweep * np.sin(np.pi * k / d) ** 1.5 + tone) * 0.6


SOUNDS = {"Shutter": shutter, "Eject": eject, "Paper": paper, "Place": place, "Rustle": rustle, "Portal": portal}


def write(name, x):
    x = np.clip(x / (np.abs(x).max() + 1e-9) * 0.9, -1, 1)
    wav = OUT / f"{name}.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    ogg = OUT / f"{name}.ogg"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(ogg)], check=True)
    return ogg


if __name__ == "__main__":
    for k, fn in SOUNDS.items():
        print(write(k, fn()))
