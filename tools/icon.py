# Paints the app icon: the last light behind a city whose windows are an equalizer. Run: python3 tools/icon.py art/icon.png
import sys, numpy as np, cv2
N = 2048; y, x = np.mgrid[0:N, 0:N] / N; A = lambda *v: np.array(v, np.float32); mix = lambda a, b, t: a * (1 - t[..., None]) + b * t[..., None]
def box(x0, y0, x1, y1, r=.0, s=.0012): d = np.hypot(np.maximum(np.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2 + r, 0), np.maximum(np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2 + r, 0)) - r; return np.clip(.5 - d / s, 0, 1).astype(np.float32)
c = mix(A(.035, .03, .13), A(.36, .06, .42), np.clip((y - .08) / .42, 0, 1) ** 1.2); c = mix(c, A(1.0, .42, .30), np.clip((y - .42) / .26, 0, 1) ** 1.6)
r = np.hypot(x - .5, y - .47); sun = np.clip((.245 - r) / .0015, 0, 1); c += np.exp(-np.maximum(r - .245, 0) * 7)[..., None] * A(.50, .12, .30) * .8
for k in range(5): h = .50 + k * .043; sun = sun * (1 - np.clip(.5 - (np.abs(y - h) - .0035 - k * .0022) / .0015, 0, 1))      # the sun sinks into stripes
c = mix(c, mix(A(1.0, .86, .42), A(1.0, .20, .52), np.clip((y - .24) / .42, 0, 1)), sun.astype(np.float32))
g = np.random.default_rng(3); bars = [.30, .44, .36, .56, .47, .66, .40, .52, .33]; w = .80 / len(bars)
for i, b in enumerate(bars):          # towers. Their windows are the bars of an equalizer
    x0 = .10 + i * w; top = .90 - b * .62; t = box(x0 - .004, top - .022, x0 + w + .004, 1.0, .004); c = mix(c, A(.022, .020, .075), t)
    n = 3; rows = int((.90 - top) / .034)
    for k in range(rows):
        for j in range(n):
            a = x0 + .014 + j * (w - .028) / n; q = box(a + .003, top + .004 + k * .034, a + (w - .028) / n - .003, top + .004 + k * .034 + .020, .002); lit = 1 - k / max(rows, 1); hot = A(.20, .95, 1.0) * (1 - lit) + A(1.0, .30, .70) * lit
            c = mix(c, hot * (1.0 if g.random() > .10 else .18), q)
c = mix(c, A(.022, .020, .075), box(0, .895, 1, 1.1)); c = c + cv2.GaussianBlur(np.maximum(c - .55, 0).astype(np.float32), (0, 0), 22) * .7; c = np.clip(c, 0, 1)
a = box(.085, .085, .915, .915, .185, .0012); im = np.dstack([c[..., ::-1], a]); im = cv2.resize((im * [1, 1, 1, 1]).astype(np.float32), (1024, 1024), interpolation=cv2.INTER_AREA)
cv2.imwrite(sys.argv[1], (np.clip(im, 0, 1) * 255 + .5).astype(np.uint8))
