# Sculpts our mechanical dragon: head, jaw, arm and a long straight body that the game bends along its flight.
# Run: python3 tools/dragon.py <folder for .npz> <art/dragon/circuits.png>     then tools/blender/pack.py
import sys, os, math, numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__)); from shapes import *; import signs
R = np.random.default_rng(3); INK = A(.010, .017, .050); BLUE = A(.030, .075, .20); PLUM = A(.10, .035, .20); HORN = A(.022, .040, .085); RED = (1, .05, .02, 0)
LONG, BACK = 17.0, .42                       # body length and thickness, in head sizes
def thick(t): return BACK * (np.interp(t, [0, .03, .10, .22, .45, .75, .93, 1], [.62, .66, .80, 1.0, .98, .62, .24, .05]))
def rgba(c, n): return np.column_stack([np.broadcast_to(c, (n, 3)), np.ones(n)])

# One scale: a pointed plate with a raised ridge. x across, y backwards, z out of the skin
PL = A((0, -.55, .02), (-.50, -.15, .0), (.50, -.15, .0), (0, -.10, .17), (-.36, .40, .10), (.36, .40, .10), (0, .72, .20), (0, .30, .22)); PF = [(0, 3, 1), (0, 2, 3), (1, 3, 7), (1, 7, 4), (3, 2, 7), (2, 5, 7), (4, 7, 6), (7, 5, 6)]
def plates(at, nrm, back, size, col, uv):
    n = len(at); nrm = nrm / np.linalg.norm(nrm, axis=1)[:, None]; b = back - nrm * (back * nrm).sum(1)[:, None]; b /= np.linalg.norm(b, axis=1)[:, None] + 1e-9; s = np.cross(b, nrm)
    P = PL[None] * size[:, None, None]; v = at[:, None] + s[:, None] * P[..., :1] + b[:, None] * P[..., 1:2] + nrm[:, None] * P[..., 2:]
    tip = np.array([.35, .6, .6, 1.0, .9, .9, 1.7, 1.3])[None, :, None]; c = np.clip(col[:, None] * tip, 0, 1); f = (np.array(PF)[None] + np.arange(n)[:, None, None] * 8).reshape(-1, 3)
    return v.reshape(-1, 3).astype(np.float32), f[:, ::-1].astype(np.int32), np.concatenate([c, np.ones((n, 8, 1))], -1).reshape(-1, 4), np.repeat(uv, 8, 0)
def skin(M, v, f, step_, col, back, uvf, move=(0, 0), keep_out=None):  # covers a sculpted surface with scales
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a); area = np.linalg.norm(n, axis=1); cen = (a + b + c) / 3; pick = R.choice(len(f), size=60000, p=area / area.sum()); seen = {}; got = []
    for i in pick:
        p = cen[i]; s = step_(p); k = tuple(np.floor(p / s).astype(int)); near = [q for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for q in seen.get((k[0] + dx, k[1] + dy, k[2] + dz), ())]
        if (keep_out is None or not keep_out(p)) and all(np.linalg.norm(p - q) > s * .78 for q in near): seen.setdefault(k, []).append(p); got.append(i)
    got = np.array(got); at = cen[got]; nr = -n[got]; nr *= np.sign((nr * (at - A(0, at[:, 1].mean() * 0, 0) - np.column_stack([at[:, 0] * 0, at[:, 1], at[:, 2] * 0])).sum(1))[:, None] + 1e-6) if False else 1
    size = np.array([step_(p) for p in at]) * 1.12; cc = col(at) * R.uniform(.6, 1.5, (len(at), 1)); pv, pf, pc, pu = plates(at, nr, np.broadcast_to(back, at.shape) if not callable(back) else back(at), size, cc, uvf(at)); M.add(pv, pf, (0, 0, 0, 1), move=move); M.p[-1]["c"][:] = pc; M.p[-1]["uv"][:] = uvf(pv); return len(got)
def horn(M, pts, r, ridges=26, col=HORN, move=(0, 0), flat=1.0, sides=9):
    n = 30; q = curve(pts, n); t = np.linspace(0, 1, n); w = r * (1 - t) ** .8 * (1 + .13 * np.sin(t * ridges * 2.4) * (1 - t)) + .002; up = np.gradient(np.gradient(q, axis=0), axis=0) + A(0, .001, .002); v, f, tt = sweep(q, w, w * flat, up, sides); M.add(v, f, (0, 0, 0, 1), move=move); c = col * (1 - tt[:, None]) + (BLUE * 2.6) * tt[:, None]; c = c * (.6 + .8 * (np.sin(tt * ridges * 2.4) > 0))[:, None]; M.p[-1]["c"][:, :3] = np.clip(c, 0, 1)
    if move == (2, 0): M.p[-1]["uv2"][:, 1] = tt
def headuv(p): return np.stack([np.clip((p[:, 0] + .62) / 1.24, 0, 1) * .5, .5 + .5 * np.clip((p[:, 1] + 1.22) / 1.74, 0, 1)], 1)
def headcol(p): t = np.clip((p[:, 1] + 1) / 1.2, 0, 1)[:, None]; return INK * 1.4 * (1 - t) + BLUE * t + PLUM * .5 * np.clip(np.abs(p[:, :1]) * 3 - .3, 0, 1)

def build(out):
    both = lambda P: np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1)
    # --- head, one unit long, nose towards -Y
    H = Model(9000)
    def skull(P):
        Q = both(P); d = blend(.10, cone(P, (0, .30, .06), (0, -.12, .10), .27, .235), cone(P, (0, -.22, .05), (0, -.98, -.05), .185, .105), cone(Q, (.12, .02, -.04), (.15, -.22, .0), .15, .10))
        d = blend(.035, d, cone(Q, (.12, .10, .27), (.150, -.42, .165), .060, .038), cone(P, (0, -.30, .205), (0, -.90, .055), .045, .035), cone(Q, (.075, -.97, .0), (.085, -1.03, .02), .052, .040), cone(Q, (.13, -.30, -.03), (.10, -.95, -.10), .055, .040))
        d = -blend(.03, -d, egg(Q, (.215, -.335, .095), (.055, .075, .040))); d = -blend(.02, -d, egg(Q, (.095, -1.075, .015), (.020, .035, .020)))
        return np.maximum(d, -.125 - P[..., 2] + .18 * step(-.15, .15, P[..., 1]) * -1)
    v, f = mesh(skull, (-.45, -1.2, -.42), (.45, .62, .45), .016); H.add(v, f, (*INK, 1), keep=.5); H.p[-1]["uv"][:] = headuv(v)
    n = skin(H, v, f, lambda p: .030 + .040 * np.clip((p[1] + .9) / 1.2, 0, 1), headcol, A(0, 1, .12), headuv, keep_out=lambda p: p[2] < -.11 and p[1] < -.1 or (abs(abs(p[0]) - .21) < .05 and abs(p[1] + .335) < .075 and abs(p[2] - .095) < .05)); print("head scales", n)
    for s in (-1, 1):
        H.add(*mesh(lambda P: egg(P, (s * .196, -.338, .098), (.030, .052, .026)), A(s * .196, -.338, .098) - .07, A(s * .196, -.338, .098) + .07, .007), RED, keep=.5)
        # the crown: two great horns, then smaller ones fanning out and back
        horn(H, [(s * .12, .10, .27), (s * .20, .30, .50), (s * .30, .52, .82), (s * .30, .62, 1.18)], .085, 34)
        for k, (a, L, w) in enumerate(((.10, .95, .062), (-.12, .98, .055), (-.34, .85, .046), (-.58, .68, .040), (.42, .60, .045))): d = A(s * math.cos(a), .75, math.sin(a) * .9 + .15); b = A(s * (.20 + .02 * k), .16 - .05 * k, .16 - .09 * k); horn(H, [b, b + d * L * .33, b + d * L * .68 + A(s * .03, 0, .03), b + d * L * .85 + A(s * .06, -.02, .24 * L)], w, 24)
        for k in range(16): a = 1.3 - k * .16; b = A(s * .23 * math.cos(a * .8), .10 + R.uniform(-.1, .1), .10 + .22 * math.sin(a)); horn(H, [b, b + A(s * .16 * math.cos(a), .20, .12 * math.sin(a)), b + A(s * .25 * math.cos(a), .42 + R.uniform(0, .12), .20 * math.sin(a) + .05)], .026, 10, PLUM * .7, sides=5)
        for k in range(5): b = A(s * (.17 - .012 * k), -.16 - .08 * k, .215 - .022 * k); horn(H, [b, b + A(s * .03, .06, .05), b + A(s * .05, .15, .075)], .022, 6, sides=5)
        # whiskers curl forward and round, chin beard hooks back
        horn(H, [(s * .10, -.93, -.04), (s * .30, -1.05, -.12), (s * .52, -.85, -.20), (s * .58, -.50, -.08), (s * .44, -.34, .10), (s * .34, -.46, .16)], .017, 4, BLUE, (2, 0), sides=5)
        horn(H, [(s * .11, -.80, -.09), (s * .30, -.78, -.28), (s * .46, -.45, -.42), (s * .62, .05, -.36), (s * .80, .35, -.18)], .013, 4, BLUE, (2, 0), sides=5)
        for k in range(9): y = -.98 + k * .085; horn(H, [(s * (.085 + .010 * k), y, -.115), (s * (.090 + .010 * k), y - .012, -.17), (s * (.082 + .010 * k), y + .008, -.205 - (.06 if k == 1 else 0))], .015 if k != 1 else .022, 2, A(.35, .40, .46), sides=5)
    horn(H, [(0, .02, .30), (0, .14, .46), (0, .34, .60)], .045, 16, flat=.5); horn(H, [(0, .22, .30), (0, .36, .48), (0, .60, .58)], .050, 16, flat=.5)
    H.save(f"{out}/head.npz")
    # --- lower jaw, turns around its hinge at the origin
    J = Model(3000); jaw = lambda P: np.maximum(blend(.05, cone(both(P), (.12, 0, -.02), (.055, -.78, -.06), .070, .040), cone(P, (0, -.70, -.07), (0, -.98, -.045), .075, .050), cone(P, (0, -.1, -.06), (0, -.8, -.09), .09, .05)), P[..., 2] - .015)
    v, f = mesh(jaw, (-.3, -1.1, -.25), (.3, .15, .08), .014); J.add(v, f, (*INK, 1), keep=.5); J.p[-1]["uv"][:] = 0; skin(J, v, f, lambda p: .042, headcol, A(0, 1, 0), lambda p: np.zeros((len(p), 2)), keep_out=lambda p: p[2] > -.01)
    for s in (-1, 1):
        for k in range(8): y = -.96 + k * .09; horn(J, [(s * (.040 + .009 * k), y, 0), (s * (.046 + .009 * k), y - .01, .05), (s * (.040 + .009 * k), y + .01, .085 + (.05 if k == 0 else 0))], .013, 2, A(.35, .40, .46), sides=5)
        for k in range(5): y = -.75 + k * .17; horn(J, [(s * .06, y, -.10), (s * .09, y + .10, -.20), (s * .10, y + .25, -.24 - .02 * k)], .020, 6, PLUM * .7, sides=5)
    J.add(*mesh(lambda P: egg(P, (0, -.42, -.005), (.055, .42, .018)), (-.1, -.9, -.05), (.1, .1, .05), .01), (.10, .01, .02, 1), keep=.5); J.save(f"{out}/jaw.npz")
    # --- body: straight along +Y; the game bends it
    D = Model(9000); rows, around = 300, 24; at = []; nr = []; size = []; uv = []; col = []
    for i in range(rows):
        t = (i + .5) / rows; r = float(thick(t)); w = 2 * math.pi * r / around
        for j in range(around):
            a = (j + (i % 2) * .5) / around * 2 * math.pi - math.pi   # a = 0 on top
            if abs(a) > 2.45: continue
            at.append((math.sin(a) * r, t * LONG, math.cos(a) * r * .95)); nr.append((math.sin(a), 0, math.cos(a))); size.append(max(w * 1.05, .010)); uv.append(((a / (2 * math.pi) + .5), t)); m = np.clip(math.cos(a), 0, 1); col.append(BLUE * (.5 + .5 * m) + PLUM * .9 * m ** 3)
    at, nr, uv = np.array(at, np.float32), np.array(nr, np.float32), np.array(uv, np.float32); size = np.array(size, np.float32); pu = np.stack([.5 + .5 * uv[:, 0], uv[:, 1]], 1)
    v, f, c, u = plates(at, nr, np.broadcast_to(A(0, 1, 0), at.shape), size * 1.25, np.array(col) * R.uniform(.55, 1.5, (len(at), 1)), pu); D.add(v, f, (0, 0, 0, 1)); D.p[-1]["c"][:] = c; D.p[-1]["uv"][:] = np.stack([.75 + np.arctan2(v[:, 0], v[:, 2]) / (4 * math.pi), v[:, 1] / LONG], 1)
    q = np.stack([np.zeros(200), np.linspace(0, LONG, 200), np.zeros(200)], 1); rr = thick(np.linspace(0, 1, 200)); v, f, _ = sweep(q, rr * .97, rr * .92, (0, 0, 1), 16); D.add(v, f[:, ::-1] if False else f, (*INK, 1)); D.p[-1]["uv"][:] = 0
    for i in range(150):   # belly bands
        t = (i + .5) / 150; r = float(thick(t)); a = np.linspace(math.pi - .75, math.pi + .75, 7); ring = [np.stack([np.sin(a) * r * k, np.full(7, t * LONG + y), np.cos(a) * r * .95 * k], 1) for k, y in ((1.0, -.03), (1.10, .075))]; v = np.concatenate(ring).astype(np.float32); f = [(j, j + 1, j + 8) for j in range(6)] + [(j, j + 8, j + 7) for j in range(6)]; D.add(v, np.array(f + [g[::-1] for g in f], np.int32), (*(INK * 2.2), 1)); D.p[-1]["uv"][:] = 0
    for i in range(64):    # blades along the back
        t = .004 + (i / 64) ** 1.05 * .93; r = float(thick(t)); L = r * (1.55 + .35 * math.sin(i * 1.7)) * (1.15 if i % 2 == 0 else .75); y = t * LONG; b = A(0, y, r * .85); horn(D, [b, b + A(0, L * .20, L * .55), b + A(0, L * .62, L * .95), b + A(0, L * 1.05, L * 1.02)], r * .26, 10, PLUM * 1.1, flat=.32, sides=6)
    for s in (-1, 1):
        for i in range(12): t = .95 + i * .004; b = A(0, t * LONG, 0); horn(D, [b, b + A(s * .10, .22, .05 * (i % 3 - 1)), b + A(s * .10 * (1 + i % 3), .55, .10 * (i % 3 - 1))], .022, 6, PLUM, flat=.4, sides=5)
    D.save(f"{out}/body.npz")
    # --- arm: shoulder at the origin, reaching forward and down
    L = Model(5000)
    def arm(P):
        d = blend(.09, egg(P, (0, 0, 0), (.24, .30, .26)), cone(P, (.06, .05, -.05), (.22, .28, -.62), .19, .115), cone(P, (.22, .28, -.62), (.20, -.10, -1.12), .115, .075)); w = A(.20, -.12, -1.16); d = blend(.05, d, egg(P, tuple(w), (.12, .13, .075)))
        for a in (-.75, -.15, .45): q = A(math.sin(a), -math.cos(a), 0); d = blend(.035, d, cone(P, tuple(w + q * .08), tuple(w + q * .26 + A(0, 0, .035)), .050, .042), cone(P, tuple(w + q * .26 + A(0, 0, .035)), tuple(w + q * .38 - A(0, 0, .05)), .042, .034))
        return blend(.035, d, cone(P, tuple(w + A(0, .08, 0)), tuple(w + A(.02, .24, -.04)), .045, .034))
    v, f = mesh(arm, (-.35, -.75, -1.45), (.60, .60, .35), .017); L.add(v, f, (*INK, 1), keep=.5); auv = lambda p: np.stack([np.clip((p[:, 1] + .7) / 1.3, 0, 1) * .5, np.clip((p[:, 2] + 1.4) / 1.7, 0, 1) * .5], 1); L.p[-1]["uv"][:] = 0
    skin(L, v, f, lambda p: .038 + .045 * np.clip((p[2] + 1.0) / 1.0, 0, 1), lambda p: np.broadcast_to(BLUE, p.shape) * .8 + PLUM * .4 * np.clip(p[:, 2:] + .4, 0, 1), A(.1, .3, -1), auv); w = A(.20, -.12, -1.16)
    for a in (-.75, -.15, .45): q = A(math.sin(a), -math.cos(a), 0); b = w + q * .37 - A(0, 0, .04); horn(L, [b, b + q * .10 - A(0, 0, .03), b + q * .14 - A(0, 0, .16)], .034, 6, INK * 1.5)
    b = w + A(.02, .24, -.04); horn(L, [b, b + A(0, .08, -.04), b + A(0, .09, -.15)], .030, 6, INK * 1.5)
    for k in range(6): b = A(.20 + .02 * (k % 2), .28 - .02 * k + .10, -.62 + (k - 2.5) * .10); horn(L, [b, b + A(.03, .12, .04), b + A(.05, .26, .13)], .030, 8, PLUM * .9, flat=.4, sides=5)
    L.save(f"{out}/arm.npz")

def paint(path):   # circuits and signs of light. Left top: head. Left bottom: arm. Right half: body, unrolled
    N = 2048; img = np.zeros((N, N, 3), np.float32); teal = A(.10, .85, 1.0); red = A(1.0, .09, .05); pink = A(1.0, .18, .55); amber = A(1, .42, .08)
    def trace(x, y, n, stepn, col, w, box):
        m = np.zeros((N, N), np.uint8); d = R.integers(0, 4); D4 = [(1, 0), (0, 1), (-1, 0), (0, -1)]; pts = [(x, y)]
        for _ in range(n): d = (d + R.choice([-1, 0, 1])) % 4; l = R.integers(1, 4) * stepn; dx, dy = D4[d]; e = R.random() < .4; q = (pts[-1][0] + dx * l + (dy * l if e else 0), pts[-1][1] + dy * l + (dx * l if e else 0)); pts.append((float(np.clip(q[0], box[0], box[2])), float(np.clip(q[1], box[1], box[3]))))
        cv2.polylines(m, [np.array(pts, np.int32)], False, 255, w, cv2.LINE_AA); cv2.circle(m, tuple(int(v) for v in pts[-1]), w * 2, 255, -1, cv2.LINE_AA); cv2.circle(m, tuple(int(v) for v in pts[0]), w * 2, 255, 2, cv2.LINE_AA); img[:] = np.maximum(img, m[..., None] / 255. * col)
    def glyph(word, x, y, s, col, vertical=True, panel=True):
        h = s * (len(word) if vertical else 1); wd = s * (1 if vertical else len(word)); m = signs.letters(N, N, (x, y, x + wd, y + h), "\n".join(word) if vertical else word, False, bold=max(2, int(s * .045))); img[:] = np.maximum(img, m[..., None] * col)
        if panel: k = np.zeros((N, N), np.uint8); cv2.rectangle(k, (int(x - s * .12), int(y - s * .12)), (int(x + wd + s * .12), int(y + h + s * .12)), 255, max(1, int(s * .03)), cv2.LINE_AA); img[:] = np.maximum(img, k[..., None] / 255. * col * .5)
    for _ in range(150): trace(R.uniform(1040, 2030), R.uniform(0, N), R.integers(3, 8), 16, teal * R.uniform(.35, 1), R.integers(2, 4), (1030, 0, 2040, N))
    for _ in range(50): trace(R.uniform(1040, 2030), R.uniform(0, N), R.integers(2, 5), 12, [pink, amber, red][R.integers(3)] * .8, 2, (1030, 0, 2040, N))
    words = ["龍神", "雷電", "夜空", "炎", "星光", "未来", "龍", "黒鉄", "月", "風"]
    for i in range(26): glyph(words[i % 10], R.uniform(1200, 1780), i * 78 + 8, R.uniform(44, 62) / (1 if len(words[i % 10]) == 1 else 1.7), red if i % 3 else pink)
    # head: mirrored left and right. y in the picture runs from the neck (top) to the nose (bottom)
    for _ in range(26): trace(R.uniform(330, 500), R.uniform(20, 700), R.integers(3, 6), 14, teal * R.uniform(.5, 1), 3, (240, 10, 505, 760))
    img[:1024, 512:1024] = img[:1024, 512:0:-1]
    for k, w in enumerate(("龍", "神")): glyph(w, 480, 190 + k * 105, 64, red)
    for s in (0, 1):
        for k, w in enumerate("雷炎星"): glyph(w, 388 - k * 12 if not s else 592 + k * 12, 200 + k * 92, 44, red)
    for _ in range(26): trace(R.uniform(20, 1000), R.uniform(1050, 2030), R.integers(3, 7), 18, teal * R.uniform(.5, 1), 4, (10, 1035, 1010, 2040))
    glyph("雷", 520, 1210, 120, red); glyph("龍", 380, 1210, 120, red); glyph("炎", 430, 1560, 80, pink)
    soft = cv2.GaussianBlur(img, (0, 0), 7); Image.fromarray((np.clip(np.maximum(img, soft * .7), 0, 1) * 255).astype(np.uint8)).save(path, optimize=True); print("circuits")
if __name__ == "__main__": (paint(sys.argv[2]) if len(sys.argv) > 2 else build(sys.argv[1]))
