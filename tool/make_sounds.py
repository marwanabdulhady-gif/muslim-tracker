"""Makes the app's sounds: android/app/src/main/res/raw/paper_*.wav and coach_*.wav.

    pip install numpy scipy && python3 tool/make_sounds.py

What keeps them light: every sound swells in rather than clicking, the sharp
top is taken off, and each has a ceiling of loudness (LEVEL, dB). They are
things from the notebook and the room (paper, pencil, cloth, water, a broom);
there are no notes or instruments.
"""
import pathlib

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, sosfiltfilt

RATE = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "android/app/src/main/res/raw"

# How loud the loudest 50 ms of each sound is.
LEVEL = dict(write=-32, rustle=-35, check=-28, crinkle=-30, page=-26,
             land=-29, drink=-26, pour=-29, clap=-28, sweep=-30, brush=-32, steps=-30, scribble=-32, cloth=-30)


def noise(rng, seconds, low, high):
    """Hiss between two pitches, soft at both edges."""
    x = rng.standard_normal(int(seconds * RATE) + 2000)
    x = sosfilt(butter(2, [low, high], "band", fs=RATE, output="sos"), x)[2000:]
    return x / np.abs(x).max()


def swell(n, rise, power=2.0):
    """From nothing up to 1 at [rise] of the way, and slowly back to nothing."""
    t = np.linspace(0, 1, n)
    up = np.sin(np.clip(t / rise, 0, 1) * np.pi / 2) ** 2
    return up * (np.cos(np.clip((t - rise) / (1 - rise), 0, 1) * np.pi / 2) ** power)


def put(into, at, x, gain=1.0):
    i = int(at * RATE)
    x = x[: max(0, len(into) - i)]
    into[i:i + len(x)] += x * gain


def silence(seconds):
    return np.zeros(int(seconds * RATE))


def brushed(rng, seconds, low, high, rise=0.4, grain=0.0):
    """One stroke of something soft over paper; [grain] is how rough it is."""
    x = noise(rng, seconds, low, high) * swell(int(seconds * RATE), rise)
    if grain:
        slow = sosfiltfilt(butter(2, 45, fs=RATE, output="sos"), rng.standard_normal(len(x)))
        x *= 1 - grain + grain * np.abs(slow) / np.abs(slow).max()
    return x


def pat(rng, pitch=300, seconds=0.11):
    """A soft hand, or a small foot, on something padded."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    body = np.sin(2 * np.pi * (pitch * t + pitch * 0.012 * (1 - np.exp(-t * 40))))
    return (body * 0.7 + noise(rng, seconds, 350, 1500) * 0.6) * swell(n, 0.09, 5)


def drop(pitch, seconds=0.12, rise=0.7):
    """A round drop of water: its pitch goes up as it closes."""
    n = int(seconds * RATE)
    t = np.linspace(0, 1, n)
    f = pitch * (1 + rise * t ** 1.6)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * swell(n, 0.16, 4)


def write(rng):
    s = rng.uniform(0.07, 0.1)
    return brushed(rng, s, 900, 2800, 0.45, 0.4)


def rustle(rng):
    return brushed(rng, 0.17, 700, 2600, 0.35, 0.5)


def check(rng):
    x = silence(0.3)
    put(x, 0, brushed(rng, 0.08, 900, 2500, 0.5, 0.3), 0.6)
    put(x, 0.095, brushed(rng, rng.uniform(0.15, 0.19), 800, 2900, 0.35, 0.3))
    return x


def crinkle(rng):
    x = silence(0.36)
    for at in np.sort(rng.uniform(0, 0.24, 7)):
        put(x, at, brushed(rng, rng.uniform(0.05, 0.1), 700, 2700, 0.35, 0.3), rng.uniform(0.35, 0.8))
    return x * swell(len(x), 0.3, 1.2)


def page(rng):
    x = silence(0.52)
    put(x, 0, brushed(rng, 0.44, 450, 1900, 0.55, 0.35))
    put(x, 0.24, brushed(rng, 0.26, 500, 1300, 0.3, 0.15), 0.6)
    return x


def land(rng):
    x = silence(0.26)
    put(x, 0, pat(rng, rng.uniform(250, 290), 0.13))
    put(x, 0.02, brushed(rng, 0.2, 500, 1700, 0.3, 0.2), 0.35)
    return x


def drink(rng):
    x = silence(1.15)
    for at, pitch, gain in ((0.0, 500, 0.8), (0.36, 545, 1.0), (0.72, 475, 0.75)):
        pitch *= rng.uniform(0.96, 1.04)
        put(x, at, drop(pitch, 0.13), gain)
        put(x, at + 0.085, drop(pitch * 1.35, 0.1), gain * 0.45)
    return x


def pour(rng):
    x = silence(1.9)
    for at in np.sort(rng.uniform(0, 1.7, 34)):
        put(x, at, drop(rng.uniform(420, 980), rng.uniform(0.05, 0.1), 0.4), rng.uniform(0.15, 0.6))
    x += noise(rng, 1.9, 600, 1900)[: len(x)] * 0.08
    return x * swell(len(x), 0.3, 1.0)


def clap(rng):
    # with the hands: poseClap meets 21 times in its loop of 4.2 s
    x = silence(1.4)
    for k in range(6):
        put(x, k * 0.2, pat(rng, rng.uniform(390, 450), 0.1), 0.95 - k * 0.12)
    return x


def sweep(rng):
    # poseSweep: 5 there and back in its loop
    x = silence(2.2)
    for k in range(5):
        put(x, k * 0.42, brushed(rng, 0.4, 600, 2300 if k % 2 else 1900, 0.5, 0.4), 1 - k * 0.14)
    return x


def brush(rng):
    # poseBrush: 14 there and back
    x = silence(1.55)
    for k in range(9):
        put(x, k * 0.15, brushed(rng, 0.15, 1000, 2900 if k % 2 else 2500, 0.5, 0.2), swell(9, 0.35, 0.8)[k] * 0.8 + 0.2)
    return x


def steps(rng):
    # poseRun: 28 steps in its loop
    x = silence(1.6)
    for k in range(9):
        put(x, k * 0.15, pat(rng, 270 if k % 2 else 245, 0.09), 1 - k * 0.09)
    return x


def scribble(rng):
    # poseWrite: a line every 1.4 s
    x = silence(1.15)
    at = 0.0
    while at < 1.0:
        s = rng.uniform(0.07, 0.15)
        put(x, at, brushed(rng, s, 900, 2700, 0.45, 0.4), rng.uniform(0.5, 1))
        at += s * rng.uniform(0.8, 1.15)
    return x * swell(len(x), 0.25, 0.8)


def cloth(rng):
    return brushed(rng, 0.42, 350, 1500, 0.4, 0.25)


def finish(x, level):
    """No click at either end, nothing sharp, and as quiet as it should be."""
    x = sosfilt(butter(2, 3400, fs=RATE, output="sos"), x)
    x = sosfilt(butter(2, 160, "high", fs=RATE, output="sos"), x)
    fade = int(0.012 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade) ** 2
    x[:64] *= np.linspace(0, 1, 64)
    win = int(0.05 * RATE)
    loud = np.sqrt(np.convolve(x ** 2, np.ones(win) / win, "same").max())
    x *= 10 ** (level / 20) / loud
    return (np.clip(x, -1, 1) * 32767).round().astype(np.int16)


TAKES = [("paper", write, 3), ("paper", rustle, 3), ("paper", check, 3), ("paper", crinkle, 1), ("paper", page, 2),
         ("coach", land, 3), ("coach", drink, 2), ("coach", pour, 1), ("coach", clap, 2), ("coach", sweep, 1),
         ("coach", brush, 1), ("coach", steps, 1), ("coach", scribble, 1), ("coach", cloth, 2)]

if __name__ == "__main__":
    for kind, make, takes in TAKES:
        for i in range(takes):
            name = f"{kind}_{make.__name__}" + (f"_{i + 1}" if takes > 1 else "")
            rng = np.random.default_rng(sum(map(ord, name)))
            wavfile.write(OUT / f"{name}.wav", RATE, finish(make(rng), LEVEL[make.__name__]))
