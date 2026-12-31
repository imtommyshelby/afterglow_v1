# Makes the sound of a cheering crowd out of nothing but numbers. Run: python3 tools/cheer.py art/sounds/cheer.wav
import sys, wave, numpy as np
from scipy.signal import lfilter, butter, fftconvolve
R = 32000; N = int(R * 7.0); g = np.random.default_rng(12); out = np.zeros((N + R, 2)); t = np.arange(N) / R
def formants(x, spots):          # what turns a buzz into a vowel
    y = np.zeros_like(x)
    for f, wide, loud in spots: r = np.exp(-np.pi * wide / R); y += loud * lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * f / R), r * r], x)
    return y
def add(x, at, pan, loud): i = int(at * R); n = min(len(x), len(out) - i); out[i:i + n, 0] += x[:n] * loud * np.sqrt(1 - pan); out[i:i + n, 1] += x[:n] * loud * np.sqrt(pan)
WOO = [(330, 70, 1.0), (850, 90, .5), (2500, 200, .10)]; YEAH = [(620, 90, 1.0), (1700, 120, .7), (2600, 200, .25)]; AH = [(760, 90, 1.0), (1250, 110, .7), (2700, 200, .2)]
for k in range(95):              # voices
    woman = g.random() < .55; long = g.uniform(.7, 2.4); n = int(long * R); s = np.arange(n) / n
    top = g.uniform(420, 720) if woman else g.uniform(200, 380); hz = top * (.72 + .28 * np.sin(np.pi * np.clip(s * 1.15, 0, 1)) ** .7) * (1 + .012 * np.sin(2 * np.pi * g.uniform(4.5, 6.5) * s * long + g.uniform(0, 6)))
    ph = np.cumsum(hz) / R; buzz = 2 * (ph % 1) - 1; buzz = buzz + g.normal(0, .22, n); size = g.uniform(1.05, 1.22) if woman else 1.0; v = [WOO, YEAH, AH][g.integers(3)]
    x = formants(buzz, [(f * size, w, l) for f, w, l in v]); x /= np.abs(x).max() + 1e-9; env = np.clip(s / .06, 0, 1) * np.clip((1 - s) / .35, 0, 1); add(x * env, min(g.exponential(1.1), 4.6), g.uniform(.1, .9), g.uniform(.25, 1.0) * .30)
for k in range(9):               # whistles
    long = g.uniform(.35, .8); n = int(long * R); s = np.arange(n) / n; hz = g.uniform(1900, 2700) * (1 + .22 * np.sin(np.pi * s * g.uniform(1, 2))); add(np.sin(2 * np.pi * np.cumsum(hz) / R) * np.sin(np.pi * s) ** .6, g.uniform(.3, 4.5), g.uniform(.1, .9), .045)
b = butter(2, [900 / (R / 2), 4200 / (R / 2)], "band")
for k in range(70):              # everybody claps in their own time
    at, gap, pan, loud = g.uniform(0, 1.2), g.uniform(.17, .30), g.uniform(.05, .95), g.uniform(.2, 1) * .5; n = int(.045 * R); tone = lfilter(*b, g.normal(0, 1, n)) * np.exp(-np.arange(n) / R * g.uniform(90, 190))
    while at < 6.4: add(tone, at, pan, loud * g.uniform(.6, 1)); at += gap * g.uniform(.9, 1.1)
echo = g.normal(0, 1, (int(1.1 * R), 2)) * np.exp(-np.arange(int(1.1 * R)) / R * 5.5)[:, None]; echo = lfilter(*butter(1, 3000 / (R / 2)), echo, axis=0)
wet = np.stack([fftconvolve(out[:, i], echo[:, i])[:N] for i in (0, 1)], 1); y = out[:N] / out.std() + .8 * wet / wet.std(); y *= (np.clip(t / .25, 0, 1) * np.clip((7.0 - t) / 3.4, 0, 1) ** 1.3)[:, None]; y = np.tanh(y / np.abs(y).max() * 2.0) * .62
with wave.open(sys.argv[1], "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((y * 32767).astype("<i2").tobytes())
