"""Synthesises the sounds of the support spells into assets/audio/magic (48 kHz stereo). Second 0 is the casting.

Nothing is sampled: noise shaped into wind, and sines. Needs numpy and scipy.
    python tools/magic_fx/sounds.py [--only protes,haste,gravity]
"""
import argparse
from pathlib import Path
import numpy as np
from scipy.signal import stft, istft, fftconvolve, butter, sosfilt
from scipy.io import wavfile
SR = 48000
OUT = Path(__file__).resolve().parents[2] / "assets/audio/magic"
rng = np.random.default_rng()

def T(d): return np.arange(int(d * SR)) / SR
def env(t, points):
    """Smooth curve through (time, value)."""
    x, y = zip(*points)
    e = np.interp(t, x, y)
    n = int(0.008 * SR)
    return np.convolve(np.pad(e, (n, n), "edge"), np.hanning(2 * n + 1) / np.hanning(2 * n + 1).sum(), "valid")[:len(t)]
def osc(f, phase=0.0): return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)
def pan(x, p):
    """p: -1 left .. 1 right, number or curve."""
    a = (np.clip(p, -1, 1) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)])
def air(d, centre, width):
    """Noise whose band follows `centre` (Hz) over time, `width` in octaves: wind, breath, sweep."""
    n = rng.standard_normal(int(d * SR) + 2048)
    f, tt, Z = stft(n, SR, nperseg=1024, noverlap=768)
    c = np.interp(tt, *zip(*centre)) if isinstance(centre, list) else np.full(len(tt), centre)
    w = np.interp(tt, *zip(*width)) if isinstance(width, list) else width
    Z *= np.exp(-0.5 * (np.log2(np.maximum(f, 20)[:, None] / c[None]) / w) ** 2)
    x = istft(Z, SR, nperseg=1024, noverlap=768)[1][:int(d * SR)]
    return x / (np.sqrt(np.mean(x ** 2)) * 4 + 1e-9)
class Mix:
    def __init__(self, d): self.d = d; self.dry = np.zeros((2, int(d * SR))); self.wet = np.zeros_like(self.dry)
    def add(self, x, at=0.0, gain=1.0, p=0.0, send=0.3):
        if x.ndim == 1: x = pan(x, p)
        i = int(at * SR); n = min(x.shape[1], self.dry.shape[1] - i)
        self.dry[:, i:i + n] += gain * x[:, :n]; self.wet[:, i:i + n] += gain * send * x[:, :n]
    def done(self, room=1.6, dark=6000, drive=1.0, fade=0.5, low=35):
        t = T(room * 1.6)
        ir = rng.standard_normal((2, len(t))) * np.exp(-t * 6.9 / room) * np.minimum(t / 0.02, 1)
        ir = sosfilt(butter(1, [180, dark], "band", fs=SR, output="sos"), ir); ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
        x = self.dry + np.stack([fftconvolve(self.wet[c], ir[c])[:self.dry.shape[1]] for c in (0, 1)])
        x = sosfilt(butter(2, low, "high", fs=SR, output="sos"), x)
        x = np.tanh(x / np.abs(x).max() * 1.0 * drive)
        n = int(fade * SR); x[:, -n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
        return x / np.abs(x).max() * 0.84

def protes():
    m = Mix(2.2); land = .75
    t = T(.95)
    # A quiet breath closes in from both sides.
    for side in (-1, 1):
        m.add(air(.95, [(0, 320), (.72, 1150), (.95, 600)], .6) * env(t, [(0, 0), (.3, .25), (.7, 1), (.8, .35), (.95, 0)]) ** 1.3, 0, .8, side * np.linspace(.9, .1, len(t)), .15)
    # It settles: a muffled knock, felt more than heard.
    d = T(.5)
    m.add(osc(92 + 70 * np.exp(-d * 30)) * np.exp(-d * 11) * np.minimum(d / .006, 1), land, .55, 0, .1)
    m.add(osc(184 + 60 * np.exp(-d * 30)) * np.exp(-d * 13) * np.minimum(d / .006, 1), land, .28, 0, .15)
    m.add(air(.4, [(0, 1100), (.4, 450)], .8) * np.exp(-T(.4) * 11) * np.minimum(T(.4) / .008, 1), land, .6, 0, .2)
    # The film: a low hum, one note and its fifth, soon gone.
    e = T(1.3); shape = env(e, [(0, 0), (.12, 1), (.5, .5), (1.25, 0), (1.3, 0)])
    for f, g, p in ((220, .1, -.3), (220.7, .1, .3), (330, .05, 0), (440, .025, 0)):
        m.add(osc(np.full(len(e), f)) * shape, land, g, p, .3)
    m.add(air(1.3, 1800, .5) * shape, land, .16, 0, .3)
    return m.done(.8, 3800, .8, .45)

def haste():
    m = Mix(1.9)
    # Three passes of wind, each a little shorter and lighter; nothing else but a soft push of air under them.
    for w, (at, d) in enumerate(((0, .72), (.48, .58), (.96, .5))):
        t = T(d); up = 1 + .22 * w
        shape = env(t, [(0, 0), (d * .3, .3), (d * .55, 1), (d * .75, .35), (d, 0)]) ** 1.3
        way = (-1) ** w * np.linspace(-.8, .8, len(t))
        m.add(air(d, [(0, 420 * up), (d * .55, 1700 * up), (d, 650 * up)], .5) * shape, at, 1.0, way, .12)
        m.add(air(d, [(0, 200 * up), (d * .55, 520 * up), (d, 260 * up)], .5) * shape, at, .75, way * .5, .08)
    e = T(1.8)
    m.add(air(1.8, 900, .6) * env(e, [(0, 0), (.5, 1), (1.2, .7), (1.75, 0), (1.8, 0)]), 0, .13, 0, .2)
    return m.done(.6, 4200, .8, .4)

def gravity():
    m = Mix(3.1); e = T(3.0)
    life = env(e, [(0, 0), (.5, 1), (1.5, .85), (2.45, .06), (3, 0)])
    # Everything is drawn in: breath running backward into the opening.
    t = T(.62)
    for side in (-1, 1):
        m.add(air(.62, [(0, 3800), (.55, 380), (.62, 300)], .75) * np.linspace(0, 1, len(t)) ** 3 * env(t, [(0, 1), (.54, 1), (.61, 0)]), 0, 1.5, np.linspace(side, 0, len(t)), .3)
    # It opens: a fall of pitch deep enough to feel, folded so that small speakers carry it too.
    b = T(1.6)
    f = 36 + 115 * np.exp(-b * 5.5)
    blow = np.tanh(3.2 * osc(f) * np.exp(-b * 2.4)) * env(b, [(0, 0), (.006, 1), (1.3, .5), (1.6, 0)])
    m.add(blow, .5, .6, 0, .15)
    m.add(np.tanh(4 * osc(f * 3)) * np.exp(-b * 3.0) * np.minimum(b / .004, 1), .5, .2, 0, .3)
    m.add(air(.5, [(0, 900), (.5, 160)], 1.0) * np.exp(-T(.5) * 9), .5, .8, 0, .5)
    # The star turns: a growl that beats slowly, with the wind of its rim going round.
    turn = 2 * np.pi * np.cumsum(np.interp(e, [0, 1.5, 3], [2.6, 1.9, 1.1])) / SR
    for f, s in ((55, -.3), (55.9, .3), (82.6, -.6), (110.8, .6), (116.5, 0)):
        g = np.tanh(2.2 * osc(np.interp(e, [0, .6, 1.6, 3], [f * 1.5, f, f, f * .82])))
        m.add(g * life * (.65 + .35 * np.sin(turn + s * 4)), 0, .13, s, .25)
    m.add(air(3.0, [(0, 500), (.8, 420), (3, 230)], .5) * life * (.5 + .5 * np.sin(turn) ** 2), 0, 1.3, np.sin(turn) * .85, .35)
    m.add(air(3.0, [(0, 1500), (.8, 1150), (3, 600)], .28) * life * (.5 + .5 * np.sin(turn + 2) ** 2), 0, .7, -np.sin(turn) * .85, .5)
    # A thin, sour voice above it, going out with it.
    v = sum(osc(np.interp(e, [0, 1.4, 3], [q, q, q * .84]) * (1 + .006 * np.sin(2 * np.pi * 4.3 * e + q))) for q in (466.2, 493.9, 698.5))
    m.add(v * life ** 1.5, 0, .06, 0, .9)
    return m.done(2.2, 3200, 1.15, .55, 28)

# The state the dice are in as each begins, so that it comes out the same every time, and its loudness (dB).
GRAVITY_DICE = {"bit_generator": "PCG64", "state": {"state": 228498289667427409035530694206596185061, "inc": 261136684632268670825940853076396136793}, "has_uint32": 0, "uinteger": 0}
SOUNDS = {"protes": (protes, 21, -4.3), "haste": (haste, 22, -6.5), "gravity": (gravity, GRAVITY_DICE, -0.5)}

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default=",".join(SOUNDS))
    OUT.mkdir(parents=True, exist_ok=True)
    for name in parser.parse_args().only.split(","):
        make, dice, gain = SOUNDS[name]
        rng = np.random.default_rng(dice if isinstance(dice, int) else 0)
        if not isinstance(dice, int): rng.bit_generator.state = dice
        wavfile.write(OUT / f"{name}.wav", SR, (make().T * 32767 * 10 ** (gain / 20)).astype(np.int16))
