# Paints the anime faces on the giant billboards: original adult characters, drawn entirely by this script.
# Run: python3 tools/portraits.py <output folder> [names...]      Each picture is 768 x 1024.
import sys, math, os
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__)); import signs
S, W, H = 2, 768, 1024
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)

def smooth(pts, closed=True, n=10):
    p = np.array(pts, float); out = []; N = len(p)
    for i in range(N if closed else N - 1):
        a, b, c, d = (p[(i + k) % N] if closed else p[min(max(i + k, 0), N - 1)] for k in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(p[-1])
    return np.array(out)
def bez(*p): p = [np.array(q, float) for q in p]; t = np.linspace(0, 1, 26)[:, None]; n = len(p) - 1; return sum(math.comb(n, i) * t ** i * (1 - t) ** (n - i) * q for i, q in enumerate(p))
def lock(w, *p, tip=0.0, swell=.35):   # a tapered lock of hair
    c = bez(*p); d = np.gradient(c, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-6; nrm = np.stack([-d[:, 1], d[:, 0]], 1); t = np.linspace(0, 1, len(c))
    k = (w * np.where(t < swell, .55 + .45 * np.sin(t / swell * math.pi / 2), np.maximum(tip, np.clip(np.cos((t - swell) / (1 - swell) * math.pi / 2), 0, 1) ** .8)))[:, None]
    return np.concatenate([c + nrm * k, (c - nrm * k)[::-1]])

class Paint:
    def __init__(s, bg, seed):
        s.c = np.zeros((H * S, W * S, 3), np.float32) + bg; s.rng = np.random.default_rng(seed); s.cx, s.cy, s.a, s.k = 0, 0, 0, 1
    def place(s, cx, cy, tilt=0, k=1): s.cx, s.cy, s.a, s.k = cx, cy, math.radians(tilt), k
    def pt(s, p): p = np.array(p, float) * s.k; c, q = math.cos(s.a), math.sin(s.a); return np.stack([p[:, 0] * c - p[:, 1] * q + s.cx, p[:, 0] * q + p[:, 1] * c + s.cy], 1)
    def mask(s, *polys):
        m = np.zeros((H * S, W * S), np.uint8)
        for p in polys: cv2.fillPoly(m, [np.round(s.pt(p) * S * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
        return m.astype(np.float32) / 255
    def line(s, pts, w, col, a=1.0): m = np.zeros((H * S, W * S), np.uint8); cv2.polylines(m, [np.round(s.pt(pts) * S * 16).astype(np.int32)], False, 255, max(1, int(round(w * S))), cv2.LINE_AA, 4); s.over(m / 255. * a, col)
    def over(s, m, col): s.c += m[..., None] * (col - s.c)
    def add(s, m, col): s.c += m[..., None] * col
    def shift(s, m, dx, dy): return cv2.warpAffine(m, np.float32([[1, 0, dx * S], [0, 1, dy * S]]), (W * S, H * S))
    # Flat color, one hard shadow, a dark outline, and colored light on both edges
    def cel(s, m, col, shade, ink, light, sh=(14, -10), rim=6, line=1.6):
        s.over(cv2.dilate(m, np.ones((int(line * 2 * S) | 1,) * 2)), ink); s.over(m, col)
        s.over(m * (1 - s.shift(m, *sh)), shade); L, R = light
        s.add(m * (1 - s.shift(m, rim, 2)) * .85, L); s.add(m * (1 - s.shift(m, -rim, 2)) * .85, R)

# Eyes, brows, nose, mouth and face paint. Also used by tools/people.py for the 3D characters.
def features(p, x, y, fx, fy, face, eye, sk, sk2, skink, ink, dark, L, R, T, male, extra):
    for s in (-1, 1):
        if not male: b = np.exp(-(((x * W - fx - s * 66) / 26) ** 2 + ((y * H - fy - 66) / 12) ** 2)); p.over(face * b * .35, rgb("ff5a6e"))
        ex, w, h = s * 52, 33, (17 if male else 24); q = lambda pts: [(ex + s * a, 12 + b) for a, b in pts]
        white = p.mask(smooth(q([(-w + 3, 3), (-14, -h + 3), (12, -h), (w, -8), (w - 6, 8), (8, h - 6), (-16, h - 9)]))); p.over(white, rgb("e9eef8")); p.over(white * (1 - p.shift(white, 0, 9)), rgb("8d92b8"))
        E1, E2 = rgb(eye[0]), rgb(eye[1]); a = np.linspace(0, math.tau, 40); ir = lambda rx, ry, ox=0, oy=0: [(ex + ox + rx * math.cos(t), 11 + oy + ry * math.sin(t)) for t in a]
        I = p.mask(ir(16, h + 1)) * white; p.over(I, E2 * .45); g = np.clip((y * H - fy - 0) / 30, 0, 1); p.over(I * p.mask(ir(13.5, h - 2)) * (.25 + .75 * g), E1)
        p.over(I * p.mask(ir(6.5, h * .42)), E2 * .12); p.over(I * p.mask(ir(9, 4, 0, h * .52)) * .8, np.minimum(E1 * 1.5 + .2, 1)); p.over(white * p.mask(ir(5.2, 6, -6, -h * .42)), np.ones(3)); p.over(white * p.mask(ir(2.6, 3, 7, 7)), np.ones(3))
        lash = p.mask(smooth(q([(-w - 1, 6), (-20, -h + 2), (6, -h - 4), (30, -14), (w + 13, -15), (w + 3, -1), (24, -8), (6, -h + 5), (-16, -h + 9)]))); p.over(lash, ink * .5)
        if not male:
            for k in (0, 1): p.over(p.mask(lock(3, (ex + s * (w - 2 - k * 9), -4 - k * 7), (ex + s * (w + 8 - k * 8), -10 - k * 8), (ex + s * (w + 15 - k * 9), -20 - k * 9))), ink * .5)
        p.line(q([(-14, h - 6), (6, h - 4), (w - 6, 8)]), 1.4, skink); p.line(smooth(q([(-22, -h - 5), (4, -h - 12), (30, -h - 2)]), False), 1.3, sk2 * .6)
        by = -h - (13 if male else 24); p.over(p.mask(lock(5.5 if male else 3.6, (ex - s * 30, 12 + by + (9 if male else 3)), (ex + s * 2, 8 + by - 5), (ex + s * 40, 12 + by + 5))), dark * .55)
    p.line([(-3, 62), (-7, 82), (2, 86)], 1.8, sk2 * .55); p.over(p.mask([(-6, 84), (6, 88), (14, 80), (6, 70)]) * .5, sk2 * .8)
    lip = 122 if male else 118; mw = 27 if male else 20
    if not male: p.over(p.mask(smooth([(-mw + 2, lip), (-6, lip - 5), (0, lip - 3), (6, lip - 5), (mw - 2, lip), (8, lip + 9), (-8, lip + 9)])), rgb("c23a55")); p.over(p.mask(smooth([(-8, lip + 3), (4, lip + 3), (5, lip + 6), (-6, lip + 6)])) * .7, rgb("ffb0bd"))
    p.line(smooth([(-mw, lip + 1), (-6, lip), (2, lip + 1), (mw, lip - 3)], False), 2.0, skink * .7); p.line([(-7, lip + 17), (8, lip + 17)], 1.6, sk2 * .75)
    for e in extra:
        if e == "seams":
            for s in (-1, 1): p.line([(s * 34, 52), (s * 50, 60), (s * 50, 84), (s * 78, 98)], 1.8, sk2 * .55); p.line([(s * 88, 20), (s * 74, 34), (s * 74, 52)], 1.8, sk2 * .55)
        if e == "paint": [p.over(p.mask([(s * 40, 48), (s * 74, 40), (s * 70, 50), (s * 42, 57)]), T) for s in (-1, 1)]
        if e == "mask":
            m = p.mask(smooth([(-107, 34), (-60, 56), (0, 50), (60, 56), (107, 34), (92, 100), (56, 150), (0, 188), (-56, 150), (-92, 100)])); p.cel(m, rgb("1a1d2a"), rgb("0c0d15"), rgb("020204"), (L * .7, R * .7), (16, -6), 6)
            for s in (-1, 1): p.over(p.mask([(s * a + (s * 58), 104 + b) for a, b in ((-16, -9), (16, -14), (18, 6), (-13, 12))]), rgb("07070c")); [p.line([(s * (46 + k * 9), 97), (s * (47 + k * 9), 113)], 2.2, T) for k in range(3)]
            p.line([(0, 52), (0, 184)], 1.6, rgb("33384c"))
        if e == "visor": m = p.mask(smooth([(-116, -14), (0, -22), (116, -14), (112, 34), (40, 42), (0, 28), (-40, 42), (-112, 34)])); p.over(m * .82, T * .55); p.add(m * (1 - p.shift(m, 0, 5)), T * .9); p.add(m * ((((x * 1.2 + y) * 9) % 1) < .12) * .55, np.ones(3)); p.line(smooth([(-116, -14), (0, -22), (116, -14)], False), 4, rgb("0a0a10"))
        if e == "glasses":
            for s in (-1, 1): m = p.mask([(s * 52 + 34 * math.cos(t), 13 + 24 * math.sin(t)) for t in np.linspace(0, math.tau, 40)]); p.over(m * .62, T); p.add(m * (((x - y) * 14 % 1) < .2) * .35, np.ones(3)); p.line([(s * 52 + 34 * math.cos(t), 13 + 24 * math.sin(t)) for t in np.linspace(0, math.tau, 40)], 3, rgb("0b0b10"))
            p.line([(-19, 8), (19, 8)], 3, rgb("0b0b10"))
        if e == "scar": p.line([(38, -44), (52, -8), (58, 44), (54, 62)], 2.6, sk2 * .7)

def portrait(name, seed, bg, hair, style, eye, skin, coat, trim, light, title, tilt=0, male=False, extra=()):
    p = Paint(rgb(bg[0]), seed); r = p.rng; y, x = np.mgrid[0:H * S, 0:W * S].astype(np.float32); x /= W * S; y /= H * S
    p.over(np.clip(y * 1.1 + .1 * np.sin(x * 5), 0, 1), rgb(bg[1]))
    p.over((((x * 3 + y * 4) * 6 % 1) < .5) * .10 * (1 - y), rgb(bg[2])); d = np.hypot((x - .5) * .75, y - .40); p.over((np.abs(d - .30) < .008) * .9 + (d < .27) * .35, rgb(bg[2]))
    L, R = rgb(light[0]), rgb(light[1]); base, dark, hi = rgb(hair[0]), rgb(hair[1]), rgb(hair[2]); ink = dark * .32
    sk, sk2 = rgb(skin[0]), rgb(skin[1]); skink = sk2 * .35; C, C2 = rgb(coat[0]), rgb(coat[1]); T = rgb(trim)
    fx, fy = 384, 440; p.place(fx, fy, tilt, 1.14)
    def hairs(locks, sh=.55):
        for q in locks:
            m = p.mask(q); p.over(cv2.dilate(m, np.ones((3, 3))), ink); g = np.clip((y * H - (fy - 200)) / 420, 0, 1); p.over(m, base); p.over(m * g * sh, dark)
            p.over(m * (1 - p.shift(m, 5, -2)) * .75, dark); p.over(m * (1 - p.shift(m, -3, 3)) * .35, hi)
    j = lambda a: r.uniform(-a, a)
    # hair behind the head
    back = []
    if style in ("bob", "long", "wavy", "tail"):
        end = dict(bob=170, long=560, wavy=470, tail=120)[style]
        for i in range(30):
            u = (i / 29 * 2 - 1); u = u if i % 2 else -u; e = end + j(26) - (30 if style == "bob" else 0) * abs(u)
            cur = 60 if style == "wavy" else 0
            back.append(lock(24, (u * 60, -210), (u * 215, -170), (u * 190 + cur * math.sin(i), end * .45), (u * (150 if style == "bob" else 185) + j(16), e), tip=.18))
    elif style == "slick": back = [lock(26, (u * 60, -190), (u * 170, -160), (u * 160, 0), (u * 128 + j(10), 110 + j(20))) for u in np.linspace(-1, 1, 18)]
    if style == "tail": back += [lock(26, (70, -230), (250 + j(30), -330), (330 + j(40), -60), (250 + i * 12 + j(20), 330 + j(60))) for i in range(12)]
    hairs(back, .9)
    if back: bm = p.mask(*back); p.add(bm * (1 - p.shift(bm, 9, 2)) * .7, L); p.add(bm * (1 - p.shift(bm, -9, 2)) * .7, R)
    # neck and body
    p.place(fx, fy - 46, 0, 1.14); nk = 46 if male else 33
    neck = p.mask([(-nk, 110), (nk, 110), (nk + 6, 270), (nk + 60, 330), (-nk - 60, 330), (-nk - 6, 270)]); p.cel(neck, sk, sk2, skink, (L * .5, R * .5)); p.over(neck * np.clip((x * W - fx + 60) / 90, 0, 1) * (y * H < fy + 235), sk2 * .8)
    sw = 330 if male else 268
    top = p.mask(smooth([(-nk - 26, 262), (0, 330), (nk + 26, 262), (120, 350), (150, 620), (-150, 620), (-120, 350)])); p.cel(top, rgb("15141c"), rgb("08080e"), rgb("020204"), (L * .3, R * .3))
    for s in (-1, 1):
        body = p.mask(smooth([(s * (nk + 34), 268), (s * 130, 292), (s * (sw - 20), 340), (s * sw, 430), (s * (sw + 40), 640), (s * 60, 640), (s * 74, 460), (s * 92, 360)])); p.cel(body, C, C2, C2 * .25, (L, R), (20, -14), 9)
        for a, b, w in (((s * 215, 352), (s * 250, 640), 15), ((s * 120, 420), (s * 112, 640), 6)): p.line([a, b], w + 5, C2 * .3); p.line([a, b], w, T)
        for k in range(5): p.line(bez((s * (150 + k * 32), 360 + k * 16), (s * (140 + k * 30), 450), (s * (165 + k * 30), 560 + 10 * k)), 2.2, C2 * .5)
        pk = p.mask([(s * 140, 500), (s * 190, 494), (s * 196, 560), (s * 142, 566)]); p.cel(pk, C * .85, C2, C2 * .25, (L * .5, R * .5)); p.line([(s * 141, 516), (s * 192, 510)], 3, T)
        # tall open collar
        col = p.mask(smooth([(s * (nk + 22), 300), (s * (nk + 34), 220), (s * (nk + 66), 150), (s * (nk + 128), 128), (s * (nk + 122), 210), (s * (nk + 96), 290), (s * (nk + 58), 372)])); p.cel(col, C2, C2 * .6, C2 * .2, (L, R), (10, -6), 7)
        inn = p.mask(smooth([(s * (nk + 34), 296), (s * (nk + 50), 224), (s * (nk + 74), 172), (s * (nk + 100), 158), (s * (nk + 88), 226), (s * (nk + 60), 330)])); p.over(inn, T); p.over(inn * (1 - p.shift(inn, 8, -8)), T * .45)
    p.line(smooth([(-nk - 4, 196), (0, 214), (nk + 4, 196)], False), 9, rgb("0a0a10")); p.line([(-4, 212), (4, 212)], 7, T)
    # face
    p.place(fx, fy, tilt, 1.14); jw = 1.10 if male else 1.0; ch = 186 if male else 172
    half = [(0, ch), (24 * jw, ch - 7), (62 * jw, ch - 48), (96 * jw, 78), (108, 20), (110, -60), (86, -150), (0, -190)]
    for s in (-1, 1): e = p.mask(smooth([(s * 104, -18), (s * 126, -30), (s * 130, 0), (s * 118, 38), (s * 102, 44)])); p.cel(e, sk, sk2, skink, (L, R), (6, -4), 4)
    face = p.mask(smooth(half + [(-a, b) for a, b in half[-2:0:-1]])); p.cel(face, sk, sk2, skink, (L, R), (22, -4), 9)
    p.over(face * np.clip((-(y * H) + fy - 62) / 40, 0, .8), sk2)   # shadow of the fringe
    features(p, x, y, fx, fy, face, eye, sk, sk2, skink, ink, dark, L, R, T, male, extra)
    # fringe
    f = []
    if style in ("bob", "long"):
        for u in np.linspace(-1, 1, 17): f.append(lock(17, (u * 22 + 8, -212), (u * 120, -200), (u * 112, -90), (u * 98 + j(5), -26 + j(8) - 14 * (1 - abs(u))), tip=.35, swell=.6))
        for s in (-1, 1):
            for k in range(4): f.append(lock(17, (s * 30, -206), (s * 170, -170), (s * (134 + k * 7), 20), (s * (104 + k * 14) + j(5), (150 if style == "bob" else 330) + j(20)), tip=.12))
    elif style in ("wavy", "tail"):
        for k in range(9): f.append(lock(20, (-34 + k * 3, -214), (90 + k * 14 - 150, -190 + k * 4), (-150 + k * 34, -100), (-122 + k * 31 + j(6), -8 + 34 * abs(k - 4) / 4 + j(8))))
        for s in (-1, 1): f += [lock(17, (s * 20, -206), (s * 180, -170), (s * (150 - k * 6), 40), (s * (112 + k * 10) + 18 * math.sin(k * 2), 190 + k * 24), tip=.06) for k in range(4)]
    elif style == "spiky":
        for k in range(34): u = k / 33 * 2 - 1; u = u if k % 2 else -u; f.append(lock(25, (u * 88, -112 + 26 * u * u), (u * 130, -190), (u * 170 + j(16), -270 + 100 * u * u), (u * 215 + 22 + j(20), -338 + 230 * u * u + j(30))))
        for k in range(11): u = k / 10 * 2 - 1; f.append(lock(20, (u * 60, -196), (u * 108 - 20, -170), (u * 104 - 8, -100), (u * 104 + j(12), -46 + 28 * u * u + j(16))))
        for s in (-1, 1): f += [lock(13, (s * 100, -120), (s * 124, -80), (s * 122, -30), (s * (112 + k * 5), 22 - k * 24)) for k in range(4)]
    elif style == "slick":
        for k in range(20): u = k / 19 * 2 - 1; f.append(lock(19, (u * 104, -96 - 34 * (1 - u * u)), (u * 126, -190), (u * 110 + 24, -240), (u * 96 + 46, -196 + j(10)), tip=.2))
        f += [lock(9, (-20, -170), (-70, -170), (-84, -90), (-62 + k * 14, -40 + k * 10)) for k in range(3)]; f += [lock(12, (s * 104, -100), (s * 122, -70), (s * 118, -30), (s * 110, 22)) for s in (-1, 1)]
    hairs(f, .45)
    hm = p.mask(*f); ang = np.arctan2(x * W - fx, -(y * H - fy) + 40); rad = np.hypot(x * W - fx, y * H - fy + 20); ring = np.exp(-((rad - 172 + 7 * np.sin(ang * 46)) / 9) ** 2) * (np.abs(ang) < 1.15)
    p.over(hm * ring * .8, np.minimum(hi * 1.1 + .1, 1)); allh = hm; p.add(allh * (1 - p.shift(allh, 8, 3)) * .7, L); p.add(allh * (1 - p.shift(allh, -8, 3)) * .7, R)
    for e in extra:
        if e == "phones":
            for s in (-1, 1): m = p.mask([(s * 128 + 24 * math.cos(t), 8 + 40 * math.sin(t)) for t in np.linspace(0, math.tau, 40)]); p.cel(m, rgb("1b1c28"), rgb("0b0b12"), rgb("020204"), (L, R), (8, -6), 5); p.line([(s * 130 + 13 * math.cos(t), 8 + 25 * math.sin(t)) for t in np.linspace(0, math.tau, 40)], 4, T)
            p.line(smooth([(-134, -26), (-120, -150), (0, -228), (120, -150), (134, -26)], False), 15, rgb("0b0b12")); p.line(smooth([(-134, -26), (-120, -150), (0, -228), (120, -150), (134, -26)], False), 3, T)
        if e == "clip": [p.line([(88 + k * 11, -108 + k * 8), (112 + k * 11, -76 + k * 8)], 6, T) for k in range(2)]
    # title
    p.place(0, 0); img = np.clip(p.c, 0, 1); img = cv2.resize(img, (W, H), interpolation=cv2.INTER_AREA)
    m = signs.letters(W, H, (40, 846, W - 40, 992), title, False, bold=6); sh = cv2.GaussianBlur(signs.grow(m, 5), (0, 0), 7); img *= (1 - .75 * sh)[..., None]; m = cv2.GaussianBlur(m, (0, 0), .8)[..., None]
    img = img * (1 - m) + m * np.minimum(rgb(bg[3]) * 1.05, 1); return img

CAST = {
 "rei":   dict(seed=1, bg=("c9407f", "5b1f6e", "ff8ab8", "ffe04a"), hair=("dfe9ff", "8fa0dd", "ffffff"), style="bob", eye=("66e0ff", "1c4fa8"), skin=("ffe9e2", "d99bb0"), coat=("f3f4fb", "8b90b8"), trim="ff2a4f", light=("ff6ab0", "59d7ff"), title="YORU\nLEGENDS", tilt=-5, extra=("clip",)),
 "aya":   dict(seed=2, bg=("0c2a4a", "071226", "1fb8d8", "8ff7ff"), hair=("ff8fb4", "b93a7c", "ffd9e6"), style="long", eye=("7dffc4", "137a62"), skin=("ffe6dc", "cf8fa6"), coat=("23263a", "0f101c"), trim="ff3355", light=("ff4f9a", "2fe0ff"), title="夜光\nDENKI", tilt=4, extra=("paint",)),
 "kaito": dict(seed=3, bg=("1b0f33", "0a0616", "7a2bff", "ffd21f"), hair=("ff7a2a", "7d1f3e", "ffc27a"), style="spiky", eye=("ffd84a", "8a4a10"), skin=("f0b090", "9a4a6a"), coat=("f2c81a", "8d5a10"), trim="2f9bff", light=("ff2fa8", "ffe23a"), title="TSUBAKI\nMOTORS", tilt=5, male=True, extra=("scar",)),
 "sen":   dict(seed=4, bg=("0a1c4a", "050a1e", "2a62ff", "d8ff3a"), hair=("9fdcff", "3a6fc4", "eaffff"), style="spiky", eye=("baff4a", "3a7a1a"), skin=("e8c4bc", "8f6a92"), coat=("1c2a3c", "0b111c"), trim="d8ff2a", light=("3a7bff", "9ff3ff"), title="黒鉄\nSECURITY", tilt=-4, male=True, extra=("mask", "scar")),
 "mio":   dict(seed=5, bg=("0d3a3a", "06181c", "1fd8b0", "ff5a8a"), hair=("2a2f55", "11132a", "7f8ae0"), style="wavy", eye=("ff9a4a", "a02a2a"), skin=("ffe2d2", "c98a94"), coat=("d83a4a", "6e1230"), trim="ffd24a", light=("ff7a5a", "3affd8"), title="ASTRA\nFIZZ", tilt=-6, extra=("phones",)),
 "goro":  dict(seed=6, bg=("4a1420", "16060c", "ff4a3a", "fff0d0"), hair=("e9e2c8", "9a8a6a", "ffffff"), style="slick", eye=("ff5a3a", "7a1a10"), skin=("eec2a4", "a06a62"), coat=("e6dfd2", "8f8578"), trim="ff3a2a", light=("ffb04a", "ff3a4a"), title="龍神\nSYNTH", tilt=3, male=True, extra=("glasses",)),
 "yuki":  dict(seed=7, bg=("2a1060", "0c0626", "a24aff", "7affea"), hair=("8ff0e8", "2a8aa8", "eaffff"), style="tail", eye=("ff6ab0", "8a1a5a"), skin=("fff0ea", "c79ad0"), coat=("7a3aff", "2f1478"), trim="4affea", light=("ff4ae0", "4affff"), title="HOLO-SKIN\nLABS", tilt=6, extra=("visor", "seams")),
 "jun":   dict(seed=8, bg=("c8821a", "5a2408", "ffc94a", "fff6d8"), hair=("1c1c26", "08080e", "6a7ab8"), style="slick", eye=("4ad8ff", "1a5a8a"), skin=("f2c0a0", "a86a5e"), coat=("2a4a3a", "10201a"), trim="ffb02a", light=("ffd24a", "ff5a2a"), title="KOI & CRANE\nRAMEN", tilt=-3, male=True, extra=()),
}
if __name__ == "__main__":
    for n in (sys.argv[2:] or CAST): Image.fromarray((portrait(n, **CAST[n]) * 255).astype(np.uint8)).save(f"{sys.argv[1]}/{n}.png", optimize=True); print(n, flush=True)
