#!/usr/bin/env python3
"""Makes all sounds of the game: python3 tools/make_sounds.py
Needs numpy only. The result is always the same. Files go to assets/sounds/.
Loops are periodic by construction: noise is filtered in a circle (FFT) and tones have whole cycles, so there is no click."""
import os, struct, sys, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds")
SR = 22050
TAU = 2 * np.pi
rng = np.random.default_rng(7)


# ---------- helpers ----------
def T(sec, sr=SR): return np.arange(int(sec * sr)) / sr
def noise(n): return rng.standard_normal(n)
def unit(x): return x / (np.max(np.abs(x)) + 1e-9)
def rms1(x): return x / (np.sqrt(np.mean(x * x)) + 1e-9)
def sat(x, k=1.5): return np.tanh(x * k) / np.tanh(k)


def shape(x, gain, sr=SR):
    """Filter in a circle: gain is a function of the frequency."""
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return np.fft.irfft(np.fft.rfft(x) * gain(f), len(x))


def band(x, lo=0, hi=0, order=2, sr=SR):
    def g(f):
        a = np.ones_like(f)
        if lo: a *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
        if hi: a *= 1 / np.sqrt(1 + (f / hi) ** (2 * order))
        return a
    return shape(x, g, sr)


def peak(x, f0, q, amount, sr=SR):
    """Lifts one frequency (a resonance of a body)."""
    return shape(x, lambda f: 1 + amount / np.sqrt(1 + (q * (f / f0 - f0 / np.maximum(f, 1e-3))) ** 2), sr)


def tilt(x, db_oct, ref=200, sr=SR):
    return shape(x, lambda f: (np.maximum(f, 20) / ref) ** (db_oct / 6.02), sr)


def dec(t, tau, attack=0.0015): return (1 - np.exp(-t / attack)) * np.exp(-t / tau)
def late(t, at): return np.maximum(t - at, 0), (t >= at)


def sweep(t, f0, f1, tau):
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    return np.sin(TAU * np.cumsum(f) / (1 / (t[1] - t[0])))


def modes(t, fs, taus, amps, at=0.0):
    u, on = late(t, at)
    return sum(a * np.sin(TAU * f * u + i * 1.7) * np.exp(-u / d) for i, (f, d, a) in enumerate(zip(fs, taus, amps))) * on


def nb(t, tau, lo, hi, amp=1.0, attack=0.0015, at=0.0, sr=SR):
    """A burst of filtered noise."""
    u, on = late(t, at)
    return amp * rms1(band(noise(len(t)), lo, hi, 2, sr)) * dec(u, tau, attack) * on


def crackle(t, rate, tau, lo, hi, amp, sr=SR):
    """Small pieces that fall: single clicks, fewer and fewer."""
    x = (rng.random(len(t)) < rate * np.exp(-t / tau) / sr) * rng.uniform(-1, 1, len(t))
    return amp * unit(band(x, lo, hi, 1, sr))


def echo(x, taps, sr=SR):
    y = x.copy()
    for d, a, hi in taps:
        k = int(d * sr)
        e = band(np.concatenate([x, np.zeros(k)]), 0, hi, 1, sr)[: len(x) - k] * a
        y[k:] += e
    return y


def fade(x, sec=0.03, sr=SR):
    n = min(len(x), int(sec * sr)); x = x.copy(); x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2; x[0] = 0
    return x


def wob(t, L, parts):
    """Slow movement of a loop. parts: (whole cycles per loop, depth, phase)."""
    return 1 + sum(d * np.sin(TAU * c * t / L + p) for c, d, p in parts)


def lock(f, L): return round(f * L) / L  # the nearest frequency with whole cycles in the loop


made = {}
def save(name, x, level=0.89, sr=SR, loop=False, rms=None):
    x = x - np.mean(x)
    x = x * (rms / np.sqrt(np.mean(x * x))) if rms else unit(x) * level
    if np.max(np.abs(x)) > 0.95: x = 0.95 * np.tanh(x / 0.95)
    if not loop: x = fade(x, sr=sr)
    d = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    b = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, sr, sr * 2, 2, 16)
    if loop: b += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 1000000000 // sr, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
    b += b"data" + struct.pack("<I", len(d)) + d
    with open(os.path.join(OUT, name + ".wav"), "wb") as f: f.write(b"RIFF" + struct.pack("<I", 4 + len(b)) + b"WAVE" + b)
    made[name] = (x, sr, loop)


# ---------- guns ----------
def gun_big(seed):
    t = T(1.7); k = 1 + seed * 0.06
    x = 1.5 * sweep(t, 150 * k, 38 * k, 0.05) * dec(t, 0.24, 0.001) + nb(t, 0.012, 900, 0, 1.0, 0.0004) + nb(t, 0.09, 200, 2400, 0.9) + nb(t, 0.32, 50, 500, 0.8, 0.004) + nb(t, 0.7, 40, 220, 0.35, 0.02)
    x += modes(t, [212 * k, 347 * k, 563 * k], [0.12, 0.09, 0.05], [0.16, 0.12, 0.08])  # the steel mount rings
    return echo(sat(x, 1.5), [(0.11, 0.16, 900), (0.27, 0.13, 600), (0.46, 0.08, 400)])


def gun_small(seed):
    t = T(0.55); k = 1 + seed * 0.09
    x = 0.9 * sweep(t, 230 * k, 80, 0.02) * dec(t, 0.05, 0.0008) + nb(t, 0.006, 1800, 0, 1.0, 0.0003) + nb(t, 0.035, 400, 4500, 0.9, 0.0006) + nb(t, 0.11, 120, 1100, 0.35)
    return echo(sat(x, 1.7), [(0.07, 0.14, 1500), (0.16, 0.08, 800)])


def ciws():
    L = 1.15; t = T(L); x = np.zeros(len(t)); step = 1 / 62
    for i in range(int(0.82 / step)):
        u, on = late(t, i * step + rng.uniform(0, 0.0012)); a = rng.uniform(0.8, 1.1)
        x += a * on * (np.exp(-u / 0.004) * np.sin(TAU * 310 * u) * 1.2 + np.exp(-u / 0.007) * np.sin(TAU * 128 * u))
        k = int(i * step * SR); m = min(300, len(t) - k); x[k:k + m] += a * noise(m) * np.exp(-np.arange(m) / 60) * 0.8
    on = np.minimum(1, t / 0.01) * (t < 0.83) + (t >= 0.83) * np.exp(-(t - 0.83) / 0.05)
    x = peak(sat(x * on, 1.0), 820, 2.5, 1.5) + 0.35 * nb(t, 0.13, 100, 900, 1, 0.01, 0.82)
    spin = np.sin(TAU * np.cumsum(520 * np.minimum(1, t / 0.08) * np.exp(-np.maximum(t - 0.83, 0) / 0.2)) / SR) * 0.10  # the motor of the barrels
    return echo(x, [(0.09, 0.15, 1500), (0.21, 0.1, 700)]) + spin * np.exp(-np.maximum(t - 0.83, 0) / 0.12)


def rifles(seed):
    """Three rifles of a team, each with a short burst. The cracks are dry and high."""
    L = 0.75; t = T(L); x = np.zeros(len(t))
    for man, (at, gap) in enumerate([(0.0, 0.085), (0.05 + seed * 0.02, 0.1), (0.19, 0.092)]):
        k = 1 + (man - 1) * 0.12 + seed * 0.05
        for i in range(3 if man < 2 else 2):
            when = at + i * gap + rng.uniform(0, 0.012)
            u, on = late(t, when)
            x += 0.45 * on * np.sin(TAU * 320 * k * u) * np.exp(-u / 0.012) + nb(t, 0.004, 2600, 0, 0.8, 0.0002, when) + nb(t, 0.02, 700, 5200, 0.55, 0.0004, when)
    return echo(sat(x, 1.4), [(0.09, 0.16, 1700), (0.21, 0.09, 900)])


# ---------- explosions ----------
def boom(dur, low, body, bright, debris):
    t = T(dur)
    x = 1.7 * sweep(t, low * 2.6, low, 0.09) * dec(t, body, 0.002) + 0.7 * np.sin(TAU * low * 0.62 * t) * dec(t, body * 1.6, 0.03)
    x += nb(t, 0.02, 1200, 0, bright, 0.0005) + nb(t, body * 0.35, 300, 3200, bright * 0.8, 0.002) + nb(t, body * 0.9, 60, 700, 0.95, 0.006) + nb(t, body * 1.9, 25, 200, 0.7, 0.03)
    x = sat(x, 1.6)
    roll = 1 + 0.35 * unit(band(noise(len(t)), 0, 9, 2))  # the sound rolls
    return sat(unit(x * roll), 1.6) + crackle(t, 260, body * 1.1, 500, 5000, debris)


def splash(dur, big):
    t = T(dur); up = np.minimum(1, t / (0.05 * big))
    x = 0.8 * sweep(t, 170 / big, 55 / big, 0.05) * dec(t, 0.14 * big, 0.002) + nb(t, 0.08, 200, 1500, 0.7)
    x += up * nb(t, 0.30 * big, 900, 6500, 0.55, 0.02) + nb(t, 0.28 * big, 300, 2600, 0.4, 0.05, 0.10 * big)
    u, on = late(t, 0.32 * big)  # the water falls back
    x += on * rms1(band(noise(len(t)), 1300, 7000)) * np.minimum(1, u / 0.12) * np.exp(-u / (0.28 * big)) * 0.42 * (0.7 + 0.5 * unit(band(noise(len(t)), 5, 40)))
    return sat(x, 1.2)


# ---------- missiles, torpedoes, decoys ----------
def launch():
    t = T(2.6); u = 1 - np.exp(-t / 0.05)
    x = 1.1 * sweep(t, 120, 42, 0.1) * dec(t, 0.3) + nb(t, 0.03, 700, 0, 0.9)
    jet = rms1(band(noise(len(t)), 90, 1300)) * 0.9 + rms1(band(noise(len(t)), 1400, 8000)) * 0.4
    x += jet * u * np.exp(-np.maximum(t - 0.35, 0) / 0.75) * (1 + 0.45 * unit(band(noise(len(t)), 15, 70)))
    return echo(sat(x, 1.3), [(0.19, 0.12, 900)])


def missile_loop():
    L = 2.0; t = T(L); n = len(t)
    x = rms1(band(noise(n), 120, 900)) + 0.5 * rms1(band(noise(n), 1500, 6000)) + 0.6 * np.sin(TAU * lock(97, L) * t) + 0.22 * np.sin(TAU * lock(1460, L) * t + 1.5 * np.sin(TAU * 3 * t))
    return peak(x, 420, 2, 1.0) * (1 + 0.25 * unit(band(noise(n), 12, 60)))


def torp():
    t = T(1.9)
    x = nb(t, 0.16, 250, 3000, 1.0, 0.004) + nb(t, 0.07, 1500, 8000, 0.6) + modes(t, [148, 233, 371, 590], [0.22, 0.17, 0.1, 0.07], [0.6, 0.35, 0.2, 0.12]) * 1.3
    return sat(x, 1.2) + 0.75 * np.pad(splash(1.6, 0.9), (int(0.42 * SR), 0))[: len(t)] + nb(t, 0.5, 60, 300, 0.25, 0.1, 0.5)


def ping():
    t = T(1.9); f = 1150
    x = np.sin(TAU * f * t) * (1 - np.exp(-t / 0.004)) * np.where(t < 0.09, 1, np.exp(-(t - 0.09) / 0.16)) + 0.12 * np.sin(TAU * f * 2 * t) * dec(t, 0.05)
    return band(echo(x, [(0.21, 0.22, 2500), (0.38, 0.17, 2000), (0.61, 0.13, 1700), (0.93, 0.08, 1400)]), 250, 5000)


def flares():
    t = T(1.5); x = np.zeros(len(t))
    for i in range(6): x += nb(t, 0.03, 180, 1900, 1.0, 0.001, i * 0.095) + modes(t, [165 + i * 9], [0.05], [1.4], i * 0.095) + nb(t, 0.38, 2600, 9000, 0.22, 0.03, i * 0.095 + 0.02)
    return sat(x, 1.0)


# ---------- the hull ----------
def metal(seed):
    t = T(1.5); f = 178 * (1 + 0.13 * seed); r = [1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.37, 6.8]
    x = modes(t, [f * q for q in r], [0.42, 0.34, 0.26, 0.2, 0.15, 0.1, 0.07, 0.05], [1, .7, .75, .5, .45, .3, .25, .18]) * 0.5
    x += 1.3 * sweep(t, 130, 46, 0.04) * dec(t, 0.16) + nb(t, 0.012, 700, 0, 0.8, 0.0004) + nb(t, 0.10, 100, 900, 0.6)
    return echo(sat(x, 1.3), [(0.06, 0.2, 1600), (0.15, 0.13, 900)])


def groan():
    L = 3.6; t = T(L); x = np.zeros(len(t))
    # stick and slip: a rough saw through the resonances of long plates
    for f0, f1, a, at, d in [(78, 52, 1, 0, 3.2), (119, 88, .6, .5, 2.3), (163, 181, .3, 1.4, 1.7)]:
        u, on = late(t, at); p = np.clip(u / d, 0, 1); f = f0 + (f1 - f0) * p + 3 * unit(band(noise(len(t)), 0, 5))
        ph = np.cumsum(f) / SR; x += a * on * (2 * (ph % 1) - 1) * np.sin(np.pi * p) ** 1.3 * (1 + 0.5 * unit(band(noise(len(t)), 4, 18)))
    x = band(x, 40, 900)
    for f, q, a in [(147, 9, 3), (228, 12, 3.5), (391, 14, 4), (612, 16, 3)]: x = peak(x, f, q, a)
    return sat(unit(x), 1.4)


def alarm():
    sr = 22050; L = 1.6; t = T(L); x = np.zeros(len(t))
    for i in range(2):  # two rising whoops
        u, on = late(t, i * 0.8); on = on & (u < 0.72); f = 430 + 420 * (np.clip(u, 0, 0.72) / 0.72) ** 1.4
        ph = np.cumsum(f * on) / SR; s = sum(np.sin(TAU * k * ph) / k ** 1.1 for k in (1, 2, 3, 4, 5))
        x += on * s * np.minimum(1, u / 0.02) * np.minimum(1, np.maximum(0.72 - u, 0) / 0.05)
    x = band(peak(peak(sat(x, 0.7), 900, 2, 1.2), 1900, 3, 0.7), 260, 4200)  # a small horn speaker
    return echo(x, [(0.045, 0.22, 2500), (0.10, 0.14, 1800)])


def thunder():
    L = 5.5; t = T(L); x = nb(t, 0.07, 500, 5000, 0.55, 0.004)
    for at, a, tau in [(0, 1, .5), (.35, .8, .7), (.9, .95, .8), (1.7, .6, 1.0), (2.5, .4, 1.1)]: x += nb(t, tau, 25, 260, a, 0.05, at) + nb(t, tau * 0.4, 120, 900, a * 0.4, 0.03, at)
    return sat(x * (1 + 0.5 * unit(band(noise(len(t)), 0, 7))), 1.1)


# ---------- engines (loops) ----------
def ship_engine():
    L = 4.0; t = T(L); n = len(t); x = np.zeros(n)
    for f, a in [(23, .5), (46, 1), (69, .55), (92, .5), (138, .3), (184, .16), (276, .07)]: x += a * np.sin(TAU * lock(f, L) * t + f) * wob(t, L, [(1 + f % 3, .12, f), (5 + f % 4, .06, 1)])
    x += 0.7 * rms1(band(noise(n), 30, 170)) * wob(t, L, [(8, .3, 0), (3, .1, 1)]) + 0.10 * rms1(band(noise(n), 200, 900))
    return x


def pistons(L, fire, cyl, fs, rough, whine=0):
    """A combustion engine: one pulse per shot, each with its own strength, through the resonances of the body."""
    t = T(L); n = len(t); count = int(round(L * fire)); x = np.zeros(n); amp = 1 + rough * np.sin(np.arange(cyl) * 2.4)
    for i in range(count):
        at = (i / count) * n; k = np.arange(int(0.05 * SR)); p = np.exp(-k / (0.006 * SR)) * np.sin(TAU * 95 * k / SR) + np.exp(-k / (0.0025 * SR)) * noise(len(k)) * 0.5
        x[(int(at) + k) % n] += p * amp[i % cyl] * rng.uniform(0.9, 1.1)
    for f, q, a in fs: x = peak(x, f, q, a)
    x = rms1(x) + 0.16 * rms1(band(noise(n), 500, 3500))
    if whine: x += 0.13 * np.sin(TAU * lock(whine, L) * t + 0.6 * np.sin(TAU * lock(fire / cyl, L) * t))
    return x


def tank_engine():
    L = 3.0; n = int(L * SR); x = pistons(L, 38, 6, [(82, 3, 2), (190, 4, 1.5), (420, 4, 0.8)], 0.35, 690)
    clank = np.zeros(n)  # the tracks
    for i in range(int(L * 11)):
        k = np.arange(int(0.06 * SR)); f = 760 + 130 * (i % 3); at = int(i / (L * 11) * n)
        clank[(at + k) % n] += np.exp(-k / (0.012 * SR)) * (np.sin(TAU * f * k / SR) + 0.6 * np.sin(TAU * f * 1.63 * k / SR)) * (0.6 + 0.4 * (i % 2))
    return sat(0.42 * (x + 0.45 * rms1(clank)), 1.2)


def boat_engine():
    L = 3.0; t = T(L); x = pistons(L, 27, 4, [(64, 3, 2.5), (150, 4, 1.4)], 0.25)
    return sat(0.42 * (band(x, 0, 1400, 1) + 0.4 * rms1(band(noise(len(t)), 700, 5000)) * wob(t, L, [(4, .3, 0), (7, .2, 1)])), 1.1)


def propeller():
    L = 2.0; t = T(L); f = 84.0; x = np.zeros(len(t))
    for d, a in [(0, 1), (1.0, .55)]:  # two motors beat a little
        ph = (f + d) * t + 0.02 * np.sin(TAU * 1.5 * t); x += a * sum(np.sin(TAU * k * ph + k * k * 0.7) / k ** 0.85 for k in range(1, 16))
    return peak(peak(x, 340, 3, 1.2), 1150, 4, 0.6) / 3 + 0.3 * rms1(band(noise(len(t)), 300, 3000)) * (1 + 0.4 * np.sin(TAU * f * t))


def rotor():
    L = 2.0; t = T(L); chop = 11.0; p = (chop * t) % 1; e = np.exp(-p * 7) + 0.25
    x = rms1(band(noise(len(t)), 90, 900)) * e * 1.4 + np.sin(TAU * 58 * t) * np.exp(-p * 9) * 1.6 + 0.18 * np.sin(TAU * lock(910, L) * t) + 0.10 * np.sin(TAU * lock(1822, L) * t) + 0.25 * rms1(band(noise(len(t)), 1200, 6000))
    return x


# ---------- air and water (loops) ----------
def swell(n, k): return np.clip(0.5 + 0.5 * unit(shape(noise(n), lambda f: (f > 0) * (f < k))), 0, 1)


def sea():
    L = 9.0; n = int(L * SR); a, b = swell(n, 0.5), swell(n, 0.8)
    return rms1(band(noise(n), 50, 420)) * (0.35 + 0.8 * a) + rms1(band(noise(n), 500, 2600, 1)) * (0.10 + 0.5 * a * b) + rms1(band(noise(n), 2500, 8000)) * 0.22 * b ** 2


def wind():
    L = 8.0; n = int(L * SR); t = T(L); x = np.zeros(n)
    for f, q, a in [(240, 5, 1.0), (410, 9, .7), (660, 14, .45), (1040, 16, .2)]: x += a * rms1(shape(noise(n), lambda F: 1 / np.sqrt(1 + (q * (F / f - f / np.maximum(F, 1e-3))) ** 2) ** 2)) * swell(n, 0.7) ** 1.3
    return x + 0.4 * rms1(band(noise(n), 60, 260)) * (0.5 + swell(n, 0.5))


def rain():
    L = 6.0; n = int(L * SR); d = np.zeros(n); k = np.arange(int(0.012 * SR))
    for i in range(2200): f = rng.uniform(900, 5200); d[(rng.integers(n) + k) % n] += rng.uniform(0.1, 1) ** 2.5 * np.exp(-k / (0.0022 * SR)) * np.sin(TAU * f * k / SR)
    return 0.55 * rms1(band(noise(n), 1400, 9000, 1)) + 0.75 * rms1(d) + 0.18 * rms1(band(noise(n), 150, 700))


def room():
    L = 8.0; t = T(L); n = len(t); x = 0.55 * rms1(band(noise(n), 45, 260)) + 0.20 * rms1(band(noise(n), 400, 2200, 1))  # air ducts
    for f, a in [(50, .5), (100, .5), (150, .12), (200, .2), (300, .08), (400, .05)]: x += a * np.sin(TAU * f * t + f) * wob(t, L, [(1, .15, f), (3, .1, 2)])
    x += 0.035 * np.sin(TAU * lock(3150, L) * t) * wob(t, L, [(2, .5, 0)]) + 0.02 * np.sin(TAU * lock(5230, L) * t)  # the screens
    for i in range(9):  # relays
        k = np.arange(int(0.02 * SR)); x[(rng.integers(n) + k) % n] += 0.8 * np.exp(-k / (0.0018 * SR)) * np.sin(TAU * rng.uniform(1200, 2400) * k / SR)
    return x


def step(seed):
    t = T(0.42); f = [310, 345, 285, 330][seed]; g = [0.055, 0.07, 0.062, 0.05][seed]
    x = 0.9 * sweep(t, 125, 62, 0.02) * dec(t, 0.045, 0.002) + nb(t, 0.02, 250, 1800, 0.45, 0.001) + modes(t, [f, f * 1.83, f * 2.71, f * 4.1], [0.09, 0.06, 0.04, 0.02], [.22, .16, .10, .06]) + 0.45 * nb(t, 0.018, 500, 3000, 0.8, 0.002, g)
    return echo(band(x, 50, 5000), [(0.035, 0.16, 1200)])


# ---------- UI, 44.1 kHz ----------
H = 44100
def ui_tone(notes, dur, bright=0.25, tau=0.12):
    """notes: (start, frequency, loudness). Soft electric tone with a small key click."""
    t = T(dur, H); x = np.zeros(len(t))
    for at, f, a in notes:
        u, on = late(t, at); e = (1 - np.exp(-u / 0.003)) * np.exp(-u / tau) * on
        x += a * e * (np.sin(TAU * f * u) + bright * np.sin(TAU * 2 * f * u) * np.exp(-u / 0.05) + bright * 0.5 * np.sin(TAU * 3.01 * f * u) * np.exp(-u / 0.03)) + on * 0.06 * a * np.exp(-u / 0.002) * np.sin(TAU * 2400 * u)
    return x


def click():
    t = T(0.09, H); return modes(t, [1850, 3100, 640], [0.006, 0.004, 0.012], [.6, .35, .7]) + nb(t, 0.0025, 1500, 9000, 0.35, 0.0003, sr=H)
def hover():
    t = T(0.05, H); return modes(t, [2300, 1200], [0.005, 0.007], [.5, .4]) * (1 - np.exp(-t / 0.0008))
def no():
    t = T(0.34, H); s = sum(np.sin(TAU * k * 165 * t) / k for k in (1, 2, 3, 5)); e = ((t < .11) | ((t > .15) & (t < .30))).astype(float); k = np.hanning(int(0.012 * H)); return band(s * np.convolve(e, k / k.sum(), "same"), 90, 1800, sr=H)
def radio():
    t = T(0.5, H); e = np.minimum(1, t / 0.004) * (t < 0.36) + (t >= 0.36) * np.exp(-(t - 0.36) / 0.008); sq = nb(t, 0.03, 900, 3400, 0.7, 0.001, 0.36, sr=H)
    return band(rms1(noise(len(t))) * 0.25 * e * (0.6 + 0.4 * np.exp(-t / 0.05)) + 0.55 * np.sin(TAU * 1320 * t) * (t > 0.03) * (t < 0.11) + 0.55 * np.sin(TAU * 990 * t) * (t > 0.13) * (t < 0.21) + sq, 420, 3300, 3, H)
def notch():
    t = T(0.22, H); return modes(t, [410, 980, 1720, 2850], [0.03, 0.022, 0.012, 0.007], [.6, .5, .35, .2]) + nb(t, 0.004, 800, 6000, 0.5, 0.0004, sr=H) + 0.6 * (modes(t, [330, 1240], [0.02, 0.012], [.5, .4], 0.045) + nb(t, 0.003, 600, 5000, 0.4, 0.0004, 0.045, H)) + 0.4 * sweep(t, 140, 80, 0.02) * dec(t, 0.03)
def switch():
    t = T(0.13, H); return modes(t, [2650, 4200, 900], [0.005, 0.003, 0.014], [.5, .3, .5]) + nb(t, 0.002, 2000, 12000, 0.5, 0.0002, sr=H) + 0.7 * modes(t, [1900, 3300, 700], [0.006, 0.004, 0.012], [.5, .3, .4], 0.028)


# ---------- hits by the hand of the player, and shells that miss him ----------
def hit_mark():
    t = T(0.24, H); return 0.8 * sweep(t, 420, 150, 0.015) * dec(t, 0.03) + modes(t, [1180, 1870, 2930, 4350], [0.05, 0.035, 0.02, 0.01], [.55, .4, .25, .15]) + nb(t, 0.003, 1200, 9000, 0.5, 0.0003, sr=H)  # a shell on a steel plate
def kill_mark():
    t = T(0.95, H); x = 1.3 * sweep(t, 210, 48, 0.05) * dec(t, 0.2) + nb(t, 0.09, 150, 1800, 0.7, sr=H) + modes(t, [470, 760, 1240, 1910], [0.2, 0.15, 0.09, 0.05], [.4, .35, .25, .15], 0.05)
    return sat(x, 1.3) + crackle(t, 120, 0.25, 700, 6000, 0.3, H)  # the plate breaks, and pieces fall
def dirt():
    t = T(1.0); return sat(1.2 * sweep(t, 130, 44, 0.04) * dec(t, 0.11, 0.002) + nb(t, 0.05, 200, 1800, 0.7) + nb(t, 0.2, 90, 700, 0.5, 0.006), 1.4) + crackle(t, 500, 0.22, 500, 4000, 0.35)  # earth goes up and falls


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(3): save(f"gun_big_{i + 1}", gun_big(i - 1))
    for i in range(3): save(f"gun_small_{i + 1}", gun_small(i - 1), 0.8)
    save("ciws", ciws(), 0.8)
    for i in range(2): save(f"boom_near_{i + 1}", boom(2.4, 48 - i * 5, 0.42 + i * 0.08, 0.9, 0.35))
    save("boom_far", band(boom(2.8, 40, 0.6, 0.12, 0.0), 0, 520, 1), 0.8); save("boom_huge", echo(boom(4.6, 30, 1.0, 1.0, 0.55), [(0.34, 0.3, 900), (0.8, 0.22, 500), (1.4, 0.14, 300)]), 0.93)
    save("splash", splash(1.5, 1.0), 0.8); save("splash_big", splash(2.6, 1.8), 0.85)
    save("missile_launch", launch()); save("missile_loop", missile_loop(), loop=True, rms=0.18)
    save("torpedo", torp(), 0.85); save("sonar", ping(), 0.7); save("flares", flares(), 0.8)
    for i in range(3): save(f"metal_{i + 1}", metal(i - 1))
    save("groan", groan(), 0.8); save("alarm", alarm(), 0.7); save("thunder", thunder(), 0.9)
    save("ship_loop", ship_engine(), loop=True, rms=0.2); save("tank_loop", tank_engine(), loop=True, rms=0.18); save("boat_loop", boat_engine(), loop=True, rms=0.18)
    save("prop_loop", propeller(), loop=True, rms=0.17); save("rotor_loop", rotor(), loop=True, rms=0.17)
    save("sea_loop", sea(), loop=True, rms=0.13); save("wind_loop", wind(), loop=True, rms=0.13); save("rain_loop", rain(), loop=True, rms=0.13); save("room_loop", room(), loop=True, rms=0.12)
    for i in range(4): save(f"step_{i + 1}", step(i), 0.7)
    save("ui_click", click(), 0.5, H); save("ui_hover", hover(), 0.25, H); save("ui_order", ui_tone([(0, 494, .8), (0.075, 740, 1)], 0.32, .3, .07), 0.5, H); save("ui_no", no(), 0.45, H)
    save("ui_ready", ui_tone([(0, 523, .8), (0.11, 784, 1)], 0.6), 0.5, H); save("ui_good", ui_tone([(0, 440, .7), (.11, 554, .75), (.22, 659, .85), (.33, 880, 1)], 1.2, .3, .24), 0.55, H)
    save("ui_bad", ui_tone([(0, 392, 1), (.15, 330, .9), (.3, 247, 1)], 0.95, .55, .17), 0.55, H); save("ui_radio", radio(), 0.45, H); save("ui_notch", notch(), 0.6, H); save("ui_switch", switch(), 0.5, H)
    for i in range(3): save(f"rifles_{i + 1}", rifles(i - 1), 0.7)  # last, so that the others stay the same
    save("hit", hit_mark(), 0.6, H); save("kill", kill_mark(), 0.75, H); save("dirt", dirt(), 0.8)  # new sounds last: the noise of the others stays the same
    report()


def report():
    """Numbers to check, because the author cannot listen."""
    total = 0; print(f"{'name':16}{'sec':>5} {'peak':>5} {'rms dB':>7} {'mid Hz':>7}  low<120 120-500 .5-2k 2k-8k  join")
    for k, (x, sr, loop) in made.items():
        p = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / sr); s = p.sum(); mid = f[np.searchsorted(np.cumsum(p), s / 2)]
        parts = [p[(f >= a) & (f < b)].sum() / s for a, b in ((0, 120), (120, 500), (500, 2000), (2000, 8000))]
        # join: the step at the seam compared with the usual step. About 1 to 3 is clean
        j = f"{abs(x[0] - x[-1]) / (np.sqrt(np.mean(np.diff(x) ** 2)) + 1e-9):.2f}" if loop else ""
        total += len(x) * 2 + 44; print(f"{k:16}{len(x) / sr:5.2f} {np.max(np.abs(x)):5.2f} {20 * np.log10(np.sqrt(np.mean(x * x))):7.1f} {mid:7.0f}  " + "  ".join(f"{100 * q:5.1f}" for q in parts) + f"  {j}")
    print(f"{len(made)} files, {total / 1e6:.2f} MB")


if __name__ == "__main__": main()
