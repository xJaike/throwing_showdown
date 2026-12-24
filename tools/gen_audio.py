#!/usr/bin/env python3
"""Synthesizes every sound and both music loops into assets/audio/*.wav (numpy, deterministic).
Run: python3 tools/gen_audio.py"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


def T(dur):
    return np.arange(int(SR * dur)) / SR


def noise(n, lo=20, hi=10000):
    """White noise band-passed with soft edges."""
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.fft.rfft(rng.uniform(-1, 1, n))
    s *= 1 / (1 + (f / hi) ** 4) * (1 - 1 / (1 + (f / max(lo, 1)) ** 4))
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def sweep(freq):
    """Sine whose frequency follows the array `freq`."""
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def hz(n):
    return 440 * 2 ** ((n - 69) / 12)


def fade(x, a=0.003, r=0.02):
    x = x.copy()
    i, o = max(1, int(SR * a)), max(1, int(SR * r))
    x[:i] *= np.linspace(0, 1, i)
    x[-o:] *= np.linspace(1, 0, o)
    return x


def write(name, x, peak=0.85):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


# ------------------------------------------------------------------ effects

def thud(f, dur, grit=0.5, drop=2.5):
    t = T(dur)
    return fade(sweep(f * (1 + drop * np.exp(-t * 40))) * np.exp(-t * 16) + noise(len(t), 100, 2500) * grit * np.exp(-t * 28))


def swish(dur, lo, hi):
    t = T(dur)
    k = t / dur
    a, b = noise(len(t), lo, lo * 2.5), noise(len(t), hi * 0.5, hi)
    return fade((a * (1 - k) + b * k) * np.sin(np.pi * k) ** 1.5)


def bell(notes, dur, gap=0.0, decay=7.0):
    out = np.zeros(int(SR * (dur + gap * len(notes))))
    for i, n in enumerate(notes):
        t = T(dur)
        x = (np.sin(2 * np.pi * hz(n) * t) + 0.35 * np.sin(4 * np.pi * hz(n) * t) * np.exp(-t * 8)) * np.exp(-t * decay)
        s = int(SR * gap * i)
        out[s:s + len(x)] += x
    return fade(out)


def boom(dur, low=45, bright=2500):
    t = T(dur)
    return fade(noise(len(t), 200, bright) * np.exp(-t * 7) + noise(len(t), 25, 160) * 1.1 * np.exp(-t * 3) + sweep(low * (1 + 1.5 * np.exp(-t * 20))) * np.exp(-t * 5))


def crack():
    x = thud(180, 0.35, 0.9)
    for _ in range(7):          # splinters
        s = int(rng.uniform(0.01, 0.2) * SR)
        n = noise(int(SR * 0.05), 700, 5000) * np.exp(-T(0.05)[:int(SR * 0.05)] * 80)
        x[s:s + len(n)] += n * rng.uniform(0.3, 0.7)
    return fade(x)


def effects():
    t = T(0.18)
    write("pickup", fade(sweep(260 + 1500 * t) * np.exp(-t * 14) + noise(len(t), 300, 1500) * 0.25 * np.exp(-t * 40)), 0.6)
    write("reach", swish(0.2, 250, 1600), 0.4)
    t = T(0.36)
    write("windup", fade(noise(len(t), 200, 900) * (t / 0.36) ** 2 + 0.25 * sweep(120 + 260 * t) * (t / 0.36), 0.02, 0.03), 0.4)
    write("throw", swish(0.3, 400, 4500), 0.75)
    write("hit", thud(105, 0.3, 0.8))
    write("land", thud(75, 0.18, 0.35, 1.2), 0.5)
    write("break", crack())
    write("explode", boom(1.3))
    write("quake", boom(1.1, 34, 700))
    write("crumble", boom(1.8, 30, 1100), 0.8)
    write("recoil", thud(60, 0.5, 0.9))
    t = T(0.5)
    write("burn", fade(noise(len(t), 1500, 8000) * np.exp(-t * 7) * (0.7 + 0.3 * noise(len(t), 5, 40))), 0.6)
    t = T(1.4)
    bolt = noise(len(t), 1200, 9000) * np.exp(-t * 22) * 1.3 + noise(len(t), 40, 500) * np.exp(-t * 3.2)
    write("bolt", fade(bolt, 0.001, 0.2))
    t = T(0.22)
    write("spikes", fade((np.sin(2 * np.pi * 2350 * t) + 0.7 * np.sin(2 * np.pi * 3170 * t)) * np.exp(-t * 26) + noise(len(t), 1500, 7000) * np.exp(-t * 60)), 0.5)
    t = T(0.85)
    write("fall", fade(sweep(1100 * np.exp(-t * 1.9) + 14 * np.sin(2 * np.pi * 9 * t)) * (1 - t / 0.85)), 0.5)
    t = T(0.24)
    write("grab", fade(sweep(520 + 330 * np.sin(np.pi * t / 0.24)) * np.exp(-t * 7) + 0.4 * thud(120, 0.24)), 0.6)
    t = T(0.2)
    write("miss", fade(sweep(300 - 600 * t) * np.exp(-t * 10)), 0.35)
    write("escape", bell([67, 74, 79], 0.2, 0.05, 14), 0.6)
    t = T(0.3)
    write("blink", fade(sweep(400 + 9000 * t ** 1.4) * np.sin(np.pi * t / 0.3)), 0.45)
    write("power", bell([72, 79], 0.35, 0.06, 9), 0.55)
    t = T(0.4)
    write("bounce", fade(sweep(330 + 240 * np.exp(-t * 6) * np.cos(2 * np.pi * 11 * t)) * np.exp(-t * 7)), 0.6)
    write("catch", bell([84, 91], 0.3, 0.03, 12), 0.55)
    write("respawn", bell([72, 76, 79, 84], 0.4, 0.07, 7), 0.5)
    t = T(0.7)
    ko = np.sign(sweep(700 * np.exp(-t * 3.5))) * 0.25 * np.exp(-t * 5)
    h = thud(80, 0.7, 1.0)
    write("ko", fade(ko + h))
    alarm = np.concatenate([bell([76], 0.16, 0, 4), bell([70], 0.16, 0, 4)] * 3)
    write("alarm", alarm, 0.6)
    write("count", bell([69], 0.16, 0, 14), 0.5)
    write("go", bell([81, 85, 88], 0.6, 0.0, 5), 0.7)
    write("ui", bell([88], 0.06, 0, 50), 0.35)
    write("win", bell([72, 76, 79, 84, 79, 84, 88], 0.7, 0.11, 4), 0.75)


# ------------------------------------------------------------------ music

class Song:
    """Notes are added to a loop buffer; tails wrap to the start, so the loop has no seam."""

    def __init__(self, bpm, bars):
        self.beat = 60.0 / bpm
        self.buf = np.zeros(int(round(SR * self.beat * 4 * bars)))

    def add(self, beat, x, vol):
        i = int(SR * beat * self.beat) + np.arange(len(x))
        np.add.at(self.buf, i % len(self.buf), x * vol)

    def pluck(self, beat, n, vol, decay=9.0):
        t = T(0.6)
        x = np.sin(2 * np.pi * hz(n) * t) + 0.4 * np.sin(8 * np.pi * hz(n) * t) * np.exp(-t * 30)
        self.add(beat, fade(x * np.exp(-t * decay)), vol)

    def bass(self, beat, n, length, vol):
        t = T(length * self.beat)
        x = sum(np.sin(2 * np.pi * hz(n) * k * t) / k for k in (1, 2, 3, 4))
        self.add(beat, fade(x * np.exp(-t * 4), 0.004, 0.03), vol)

    def chord(self, beat, notes, length, vol):
        t = T(length * self.beat)
        x = sum(np.sin(2 * np.pi * hz(n) * d * t) + 0.3 * np.sin(4 * np.pi * hz(n) * d * t) for n in notes for d in (0.998, 1.002))
        self.add(beat, fade(x, 0.02, 0.08), vol)

    def drums(self, bar, kicks, claps, hats, vol=1.0):
        for b in kicks:
            t = T(0.25)
            self.add(bar * 4 + b, fade(sweep(48 + 130 * np.exp(-t * 35)) * np.exp(-t * 12)), 0.55 * vol)
        for b in claps:
            t = T(0.18)
            self.add(bar * 4 + b, fade(noise(len(t), 700, 5000) * np.exp(-t * 24)), 0.3 * vol)
        for b in hats:
            t = T(0.05)
            self.add(bar * 4 + b, fade(noise(len(t), 5000, 10000) * np.exp(-t * 80)), 0.1 * vol)


C, AM, F, G, DM, EM = [0, 4, 7], [-3, 0, 4], [5, 9, 12], [7, 11, 14], [2, 5, 9], [4, 7, 11]


def battle():
    s = Song(138, 16)
    hook = [[(0, 7), (0.5, 9), (1, 12), (2, 9), (2.5, 7), (3.5, 4)], [(0, 4), (0.5, 7), (1.5, 9), (2.5, 4), (3, 2)],
            [(0, 5), (0.5, 9), (1, 12), (2, 14), (2.5, 12), (3.5, 9)], [(0, 11), (0.5, 7), (1.5, 11), (2, 14), (3, 11), (3.5, 14)]]
    for bar, ch in enumerate(([C, AM, F, G] * 2 + [DM, G, C, AM, F, G, C, G])):
        for k in range(8):
            s.bass(bar * 4 + k * 0.5, 36 + ch[0] + (12 if k % 2 else 0), 0.45, 0.2)
        for b in (0.5, 1.5, 2.5, 3.5):
            s.chord(bar * 4 + b, [60 + n for n in ch], 0.25, 0.028)
        if 8 <= bar < 12:                       # breakdown: arpeggio instead of the hook
            for k in range(16):
                s.pluck(bar * 4 + k * 0.25, 72 + ch[[0, 1, 2, 1][k % 4]], 0.13, 14)
        else:
            for b, n in hook[bar % 4]:
                s.pluck(bar * 4 + b, 72 + n, 0.24)
        s.drums(bar, [0, 1, 2, 3] if bar < 8 or bar > 11 else [0, 2.5], [1, 3], [k * 0.5 + 0.25 for k in range(8)])
    return s.buf


def menu():
    s = Song(100, 8)
    tune = [(0, 4), (1, 7), (1.5, 9), (2.5, 7)], [(0, 4), (1.5, 0), (2, 2)], [(0, 5), (1, 9), (1.5, 12), (3, 9)], [(0, 7), (1.5, 11), (2.5, 14)]
    for bar, ch in enumerate([C, EM, F, G, AM, EM, F, G]):
        s.bass(bar * 4, 36 + ch[0], 1.4, 0.24)
        s.bass(bar * 4 + 2.5, 43 + ch[0], 0.9, 0.18)
        s.chord(bar * 4, [60 + n for n in ch], 3.8, 0.022)
        for b, n in tune[bar % 4]:
            s.pluck(bar * 4 + b, 72 + n, 0.2, 6)
        s.drums(bar, [0, 2.5], [1, 3], [0.5, 1.5, 2.5, 3.5], 0.55)
    return s.buf


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    effects()
    write("music_battle", battle(), 0.8)
    write("music_menu", menu(), 0.7)
