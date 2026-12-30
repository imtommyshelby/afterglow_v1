# Sculpts our original adult characters, the same eight as on the billboards. Everything is made by this script.
# Run: python3 tools/people.py <folder for .npz> [names...]    then tools/blender/pack.py
# "faces" paints art/people/faces.png, "cast" writes art/people/cast.json
import sys, os, math, json, numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__)); from shapes import *; from portraits import CAST, rgb, smooth
NAMES = list(CAST)
BASE = 1.79      # height of the clay model with its long legs; every character is scaled from this
LEGS = 1.075     # legs are stretched by this
# coat: crop, bomber, long, vest (long, no sleeves). legs: slim or cargo. gear: what they carry
LOOK = dict(
    rei=dict(tall=1.70, coat="crop", legs="slim", gear=("thigh", "harness"), eye=dict(lid=.30, up=5)),
    aya=dict(tall=1.74, coat="vest", legs="slim", gear=("gloves", "thigh", "band"), eye=dict(lid=.42, up=8)),
    kaito=dict(tall=1.83, coat="bomber", legs="cargo", gear=("necklace", "sling"), eye=dict(lid=.34, up=3)),
    sen=dict(tall=1.86, coat="long", legs="cargo", gear=("armor", "shoulder", "bands", "knees"), eye=dict(lid=.44, up=4)),
    mio=dict(tall=1.71, coat="bomber", legs="cargo", gear=("harness", "phones"), eye=dict(lid=.24, up=6)),
    goro=dict(tall=1.88, coat="long", legs="slim", gear=("plates", "knees", "shades"), eye=dict(lid=.46, up=1)),
    yuki=dict(tall=1.72, coat="crop", legs="slim", gear=("knees", "gloves", "visor", "belts"), eye=dict(lid=.36, up=9)),
    jun=dict(tall=1.81, coat="vest", legs="cargo", gear=("metal arm", "armor", "thigh"), eye=dict(lid=.38, up=3)))
def lin(c): c = np.array(c); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def col(h, k=1, glow=False): return (*np.clip(lin(rgb(h)) * k, 0, 1), 0.0 if glow else 1.0)

# ---------------------------------------------------------------- faces
# 256 x 320 units, four pixels each. (0, 0) is between the eyes; the shader lowers the lids between LOW and TOP to blink
class Skin:
    def __init__(s): s.c = np.zeros((1280, 1024, 3), np.float32); s.a = np.zeros((1280, 1024), np.float32)
    def mask(s, pts): m = np.zeros((1280, 1024), np.uint8); cv2.fillPoly(m, [np.round((np.array(pts, float) + (128, 180)) * 64).astype(np.int32)], 255, cv2.LINE_AA, 4); return m / np.float32(255)
    def line(s, pts, w, color, a=1.0):   # a stroke that is thick in the middle and thin at its ends
        p = np.array(pts, float); d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-6; n = np.stack([-d[:, 1], d[:, 0]], 1); k = (np.sin(np.linspace(.12, 3.02, len(p))) * w / 2)[:, None]; s.over(s.mask(np.vstack([p + n * k, (p - n * k)[::-1]])) * a, color)
    def over(s, m, color):
        a = m + s.a * (1 - m); s.c = np.where(a[..., None] > 1e-4, (np.array(color) * m[..., None] + s.c * (s.a * (1 - m))[..., None]) / np.maximum(a, 1e-4)[..., None], s.c); s.a = a
soft = lambda m, r: cv2.GaussianBlur(m, (0, 0), r * 4)

def face(n):
    c, lk = CAST[n], LOOK[n]; male = c.get("male", False); p = Skin(); dark = rgb(c["hair"][1]); sk2 = rgb(c["skin"][1]); ink = dark * .16 + .015; E1, E2 = rgb(c["eye"][0]), rgb(c["eye"][1]); T = rgb(c["trim"])
    w, h = (25.5, 12.5) if male else (31, 21.5); drop = 5 if male else 9; up = lk["eye"]["up"]; lid = lk["eye"]["lid"]
    for s in (-1, 1):
        cx = s * (44 if male else 45); at = lambda a, b: (cx + s * a, b + drop - up * (a / w) * .5)
        lo = [at(-w, 3.5), at(-w * .5, h * .72), at(2, h * .86), at(w * .62, h * .62), at(w, -2)]; topy = -h * (1 - lid * .55)
        hi = [at(-w, 3.5), at(-w * .62, topy * .72), at(-w * .1, topy), at(w * .5, topy * .88), at(w, -2)]
        eye = np.vstack([smooth(hi, False), smooth(lo, False)[::-1]]); m = p.mask(eye)
        if not male: p.over(soft(p.mask([at(-w * .4, topy - 1), at(w * .3, topy - 11), at(w + 9, -14), at(w + 3, 2)]), 3) * .42, sk2 * .55 + T * .12)   # eyeshadow
        else: p.over(soft(p.mask([at(-w - 4, 2), at(-w * .5, topy - 9), at(w, topy - 6), at(w, 0)]), 3) * .35, sk2 * .6)
        p.over(m, rgb("dfe4f0")); shade = soft(np.clip(m - np.roll(m, 22, 0), 0, 1), .6) * m; p.over(shade * .75, rgb("6d6a92"))
        r = h * (1.04 if male else 1.00); ix = cx + s * -.5; iy = drop - 1.5; disc = lambda rx, ry, ox=0, oy=0: p.mask([(ix + ox + rx * math.cos(t), iy + oy + ry * math.sin(t)) for t in np.linspace(0, math.tau, 48)])
        yy = (np.mgrid[0:1280, 0:1024][0] / 4 - 180 - iy) / r
        I = disc(r * .80, r) * m; p.over(I, E2 * .30); p.over(disc(r * .70, r * .88) * m, E2 * .9); p.over(disc(r * .66, r * .84) * m * np.clip(yy * .75 + .42, 0, 1), E1); p.over(disc(r * .42, r * .20, 0, r * .56) * m * .85, np.minimum(E1 * 1.3 + .25, 1))
        p.over(disc(r * .30, r * .40, 0, -r * .02) * m, E2 * .06); p.over(np.clip(m - np.roll(m, 14, 0), 0, 1) * disc(r * .8, r) * .7, E2 * .10)
        p.over(disc(r * .17, r * .20, -r * .30, -r * .30) * m, np.ones(3)); p.over(disc(r * .08, r * .09, r * .30, r * .32) * m * .9, np.ones(3))
        # upper lashes: one heavy line with a wing, thin lower line, crease above
        t = 3.4 if male else 5.0; out = [at(-w - 1.5, 5), at(-w * .60, topy * .72 - t * .55), at(-w * .05, topy - t), at(w * .55, topy * .88 - t * 1.1), at(w + (5 if male else 13), -7 if male else -14)]
        p.over(p.mask(np.vstack([smooth(out, False), smooth([at(w + 1, 0)] + hi[::-1][1:], False)])), ink)
        if not male:
            for q in (0, 1, 2): p.line([at(w * (.62 - q * .26) + k * 6, topy * (.86 + .10 * q) - t * .7 - k * (7 - q)) for k in np.linspace(0, 1, 6)], 2.4, ink)
            p.line([at(w * .55 + k * 9, h * .58 - k * 1 + k * k * 4) for k in np.linspace(0, 1, 6)], 1.8, ink, .8)
        p.line(smooth([at(-w * .3, h * .82), at(w * .3, h * .82), at(w, 0)], False), 1.6, sk2 * .32, .85)
        p.line(smooth([at(-w * .75, topy - t - 1.5), at(0, topy - t - 5), at(w * .9, topy - t - 2)], False), 1.5, sk2 * .45, .8)
        # brows: low and straight on the men, thin and arched on the women
        by = topy - (13 if male else 17); p.line(smooth([at(-w - (3 if male else -3), by + (6 if male else 1)), at(-w * .2, by + (1 if male else -2)), at(w * .6, by - (3 if male else 4)), at(w + 5, by + 5)], False), 7.5 if male else 4.0, dark * .42)
    # nose: only the shadow under it. mouth: calm, with a hint of a smile
    p.over(soft(p.mask([(-6, 62), (0, 58), (7, 62), (3, 66), (-3, 66)]), 1.0) * .55, sk2 * .50); p.line([(9, 36), (6, 50), (10, 58)], 1.8, sk2 * .8, .35)
    ly = 97 if male else 94; mw = 22 if male else 18.5
    if not male:
        lipc = rgb("b03048") * .72 + rgb(c["skin"][0]) * .10 + T * .06
        p.over(p.mask(smooth([(-mw, ly), (-8, ly - 4.6), (-2.5, ly - 6.2), (0, ly - 5), (2.5, ly - 6.2), (8, ly - 4.6), (mw, ly - 1.2), (9, ly + 7.0), (0, ly + 8.6), (-9, ly + 7.0)])), lipc); p.over(soft(p.mask(smooth([(-8, ly + 2.8), (6, ly + 2.4), (7, ly + 5), (-6, ly + 5.2)])), .7) * .65, rgb("ffb6bf"))
    p.line(smooth([(-mw - 1, ly - .5), (-6, ly + .6), (0, ly - .4), (6, ly + .6), (mw + 2, ly - 3)], False), 2.6 if male else 2.2, sk2 * .22); p.over(soft(p.mask([(-9, ly + 13), (9, ly + 13), (6, ly + 17), (-6, ly + 17)]), 1.2) * .5, sk2 * .8)
    for e in c["extra"]:
        if e == "seams":
            for s in (-1, 1): p.line([(s * 34, 46), (s * 50, 52), (s * 54, 70), (s * 74, 80)], 2.0, sk2 * .45); p.line([(s * 78, 34), (s * 74, 46), (s * 80, 58)], 1.8, sk2 * .45)
        if e == "paint": [p.over(p.mask([(s * 40, 47), (s * 72, 38), (s * 68, 44), (s * 42, 52)]), T) for s in (-1, 1)]
        if e == "scar": p.line([(30, -52), (43, -20), (49, 24), (44, 48)], 3.2, sk2 * .62, .9)
    return p

def faces(path):
    sheet = np.zeros((2048, 4096, 4), np.uint8)
    for i, n in enumerate(NAMES):
        p = face(n); im = np.dstack([p.c, p.a]); im[..., :3] *= im[..., 3:]; im = cv2.resize(im, (1024, 1024), interpolation=cv2.INTER_AREA); a = im[..., 3:]
        plain = rgb(CAST[n]["skin"][0]); im[..., :3] = np.where(a > .004, im[..., :3] / np.maximum(a, .004), plain); sheet[i // 4 * 1024:i // 4 * 1024 + 1024, i % 4 * 1024:i % 4 * 1024 + 1024] = (np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(sheet).save(path, optimize=True); print("faces")

# The colors each character was made with, so the game can swap them for others
def cast(path):
    num = lambda h: [round(float(x), 5) for x in col(h)[:3]]
    one = lambda n, c: dict(male=c.get("male", False), tall=LOOK[n]["tall"], size=round(LOOK[n]["tall"] / BASE, 5), hair=num(c["hair"][0]), coat=num(c["coat"][0]), coat2=num(c["coat"][1]), dark=num("2b2d40"), trim=num(c["trim"]), skin=num(c["skin"][0]))
    json.dump([one(n, CAST[n]) for n in NAMES], open(path, "w"), indent=1); print("cast")

# ---------------------------------------------------------------- sculpting
both = lambda P: np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1)
def shell(d, off, thick): return np.abs(d - off) - thick
def cut(*parts): return np.maximum.reduce(np.broadcast_arrays(*parts))

def person(n, out):
    c, lk = CAST[n], LOOK[n]; male = c.get("male", False); gear = lk["gear"]; M = Model(2600); r = np.random.default_rng(c["seed"])
    skin, trim, lining = col(c["skin"][0]), col(c["trim"], 1, True), None; lining = (*(A(*trim[:3]) * .8), 1); C, C2 = col(c["coat"][0]), col(c["coat"][1]); dark, blk = col("2b2d40"), col("191a26"); steel = col("9aa2b4")
    side = lambda v, a, b: np.where(v[:, 0] > 0, a, b)
    def put(f, lo, hi, h, color, limb=None, keep=.4, weight=None):   # one piece of clay; limb "leg" or "arm" makes it follow that limb
        v, t = mesh(f, lo, hi, h); M.add(v, t, color, keep=keep); q = M.p[-1]["uv2"]
        if limb: q[:, 0] = side(v, 1, 2) if limb == "leg" else side(v, 3, 4)
        if weight: q[:] = np.stack([np.full(len(v), 5), weight(v)], 1)
        return v
    # ---- head: flat anime face, high cheeks, narrow jaw, small nose
    k = 1.06 if male else 1.09; O = A(0, 0, 1.480); at = lambda x, y, z: tuple(O + A(x, y, z) * k)
    def head(P):
        Q = both(P); d = egg(P, at(0, .014, .132), (.077 * k, .096 * k, .097 * k)); j = .024 if male else .0125
        d = blend(.030 * k, d, cone(Q, at(.036, -.040, .080), at(.010 if male else 0, -.068, .018 if male else .0135), (.034 if male else .033) * k, j * k), cone(Q, at(.050 if male else .041, .002, .066 if male else .070), at(.014 if male else .002, -.056, .014), (.026 if male else .020) * k, j * k))
        d = blend(.012, d, egg(P, at(0, -.074, .008), (.016, .012, .010))) if male else blend(.024 * k, d, cone(Q, at(.031, -.034, .056), at(.006, -.058, .022), .027 * k, .014 * k))
        d = blend(.012, d, egg(P, at(0, -.0785, .036), (.020, .013, .013)))                                   # mouth
        for s in (-1, 1): e = egg(P, at(s * .033, -.112, .102), (.026, .020, .017)); q = np.clip(.5 - .5 * (d + e) / .010, 0, 1); d = d + (-e - d) * q + .010 * q * (1 - q)   # eye sockets
        d = blend(.010 if male else .016, d, cone(P, at(0, -.0835, .092 if male else .078), at(0, -.0985 if male else -.0900, .072), .0030, .0062 if male else .0040))
        return blend(.008, d, egg(Q, at(.080, .014, .092), (.008, .017, .029)))
    v, f = mesh(head, (-.11, -.13, 1.46), (.11, .13, 1.74), .0031); u = (v - O) / k; i = NAMES.index(n)
    uv = np.stack([(np.clip((u[:, 0] / .00076 + 128) / 256, .002, .998) + i % 4) / 4, 1 - (np.clip((.108 - u[:, 2]) / .00068 / 320 + 180 / 320, .002, .998) + i // 4) / 2], 1); M.add(v, f, skin, uv, keep=.42); M.p[-1]["cap"] = 7000
    # ---- body
    sh, G = (.182, 1.0) if male else (.146, 1.0); nk = .053 if male else .038
    neck = lambda P: blend(.030, cone(P, (0, .026, 1.36), (0, .010, 1.54), nk + .004, nk), cone(both(P), (.022, .022, 1.425 if male else 1.405), (.11, .014, 1.372), .030 if male else .020, .030 if male else .026))
    def torso(P):
        Q = both(P)
        if male: return blend(.07, egg(P, (0, .004, 1.265), (.146, .096, .150)), egg(P, (0, .002, 1.07), (.106, .074, .12)), egg(P, (0, .012, .935), (.120, .094, .095)), egg(Q, (.062, -.052, 1.290), (.066, .040, .046)), cone(Q, (.03, .010, 1.372), (sh - .030, .010, 1.366), .042, .052))
        return blend(.06, egg(P, (0, .004, 1.255), (.110, .078, .125)), egg(P, (0, .002, 1.078), (.080, .061, .115)), egg(P, (0, .012, .935), (.124, .092, .092)), egg(Q, (.050, -.046, 1.262), (.050, .044, .050)), cone(Q, (.03, .008, 1.365), (sh - .025, .008, 1.355), .034, .040))
    front = lambda x, z, off=0: next((y for y in np.linspace(-.30, .05, 351) if torso(A(x, y, z)[None])[0] < off), 0.0)
    trace = lambda pts, off: np.array([(x, front(x, z) - off, z) for x, z in pts])
    put(torso, (-.26, -.17, .82), (.26, .17, 1.46), .0075, blk, keep=.45)
    M.add(*mesh(neck, (-.17, -.08, 1.34), (.17, .10, 1.56), .0075), skin, keep=.5)
    put(lambda P: cut(shell(neck(P), .004, .0035), 1.375 - P[..., 2], P[..., 2] - (1.452 if n in ("rei", "aya", "yuki", "sen", "goro") else 1.402) - .10 * np.clip(P[..., 1], 0, 1)), (-.18, -.10, 1.36), (.18, .12, 1.47), .0045, blk, keep=.5)
    for s in (-1, 1):   # glowing seams on the suit
        if not {"armor"} & set(gear): v, f, _ = sweep(curve(trace([(s * .030, 1.385), (s * (.088 if male else .072), 1.300), (s * .050, 1.16), (s * .060, 1.03)], .001), 16), .0035, .0022, (0, -1, 0)); M.add(v, f, trim)
    # ---- legs
    hipx = .080 if male else .076; K, N = (.092, -.010, .485), (.096, .020, .10); a, b, d_, e_ = (.090, .056, .054, .040) if male else (.083, .047, .047, .033)
    bare = lambda P: blend(.030, cone(both(P), (hipx, .012, .895), K, a, b), egg(both(P), (.094, .024, .350), (d_, d_ + .004, .110)), cone(both(P), K, N, b - .004, e_), egg(P, (0, .012, .930), (.128 if not male else .124, .098, .085)))
    loose = .020 if lk["legs"] == "cargo" else .004; wrinkle = lambda z, at_, wide: np.exp(-((z - at_) / wide) ** 2)
    def trousers(P):
        z = P[..., 2]; g = np.arctan2(np.abs(P[..., 0]) - .092, P[..., 1]); folds = np.sin(z * 95 + 2.2 * g + 1.6 * np.sin(g * 2 + z * 21)); size = .0052 if loose > .01 else .0022
        return bare(P) - loose * step(.93, .70, z) * (1 - .35 * step(.42, .30, z)) + size * folds * (wrinkle(z, .345, .075) + .75 * wrinkle(z, .50, .045) + .5 * wrinkle(z, .84, .05))
    put(lambda P: cut(trousers(P), P[..., 2] - .985), (-.25, -.16, .12), (.25, .18, 1.0), .0082, dark, "leg", .42)
    if lk["legs"] == "cargo":
        for s in (-1, 1): q, h = (s * (.092 + a + .010), .012, .655), (.017, .052, .068); put(lambda P: brick(P, q, h, .010), A(*q) - h - .02, A(*q) + h + .02, .0065, dark, "leg"); put(lambda P: brick(P, (q[0] + s * .005, q[1], q[2] + .056), (h[0], .056, .017), .006), A(*q) - h - .03, A(*q) + h + .03, .0055, blk, "leg")
    for s in (-1, 1): v, f, _ = sweep(curve([(s * (hipx + a + loose - .004), .008, .86), (s * (.090 + (a + b) * .5 + loose + .001), .004, .66), (s * (.092 + b + loose * .9 + .003), -.004, .50)], 12), .0042, .0030, (s, 0, 0)); M.add(v, f, trim, move=(1 if s > 0 else 2, 0))
    # ---- boots: high and slim for the women, heavy for the men
    top = .30 if male or lk["legs"] == "cargo" else .425; fat = .016 if loose > .01 else .009
    foot = lambda P: blend(.022, cone(both(P), (.096, .024, .16), (.097, .030, .062), e_ + .010, .040), cone(both(P), (.097, .034, .050), (.101, -.062, .046), .039, .036), cone(both(P), (.101, -.062, .046), (.104, -.116, .036), .036, .028))
    boot = lambda P: blend(.022, foot(P), np.maximum(bare(P) - fat - .004 * np.sin(P[..., 2] * 120 + 3 * P[..., 1]) * wrinkle(P[..., 2], .135, .035), P[..., 2] - .60))
    put(lambda P: cut(boot(P), .026 - P[..., 2], P[..., 2] - top), (-.20, -.17, .01), (.20, .12, top + .02), .0066, C2 if sum(C2[:3]) > .02 and n not in ("rei",) else blk, "leg", .42)
    sole = lambda P: foot(np.stack([P[..., 0], P[..., 1], np.full_like(P[..., 0], .048)], -1)) - .005
    put(lambda P: cut(sole(P), P[..., 2] - .034, -P[..., 2], np.where(np.abs(P[..., 1] + .004) < .022, .016 - P[..., 2], -1)), (-.20, -.18, -.01), (.20, .12, .05), .0055, steel if n in ("rei", "yuki", "goro") else blk, "leg", .45)
    put(lambda P: cut(shell(boot(P), .004, .004), np.minimum.reduce([np.abs(P[..., 2] - z) for z in ((.115, .185, top - .018) if male else (.12, top - .020, top - .055))]) - .0085), (-.21, -.10, .08), (.21, .14, top + .02), .0052, blk if n != "rei" else C, "leg", .45)
    for s in (-1, 1): z = top - .001; t = np.linspace(0, math.tau, 22); m_ = [next(q for q in np.linspace(.02, .14, 121) if boot(A(s * .0945 + q * math.cos(w), .014 + q * math.sin(w), z - .012)[None])[0] > .006) for w in t]; v, f, _ = sweep(np.array([(s * .0945 + q * math.cos(w), .014 + q * math.sin(w), z) for q, w in zip(m_, t)]), .0045, .0030, (0, 0, 1)); M.add(v, f, trim, move=(1 if s > 0 else 2, 0))
    # ---- belt, buckle, pouches, straps
    put(lambda P: cut(shell(torso(P), .010, .005), np.abs(P[..., 2] - .985 - .10 * P[..., 1]) - .017), (-.19, -.16, .94), (.19, .16, 1.03), .0055, blk, keep=.45); y = front(0, .985); M.add(*mesh(lambda P: brick(P, (0, y - .016, .980), (.022, .005, .014), .004), (-.04, y - .04, .955), (.04, y + .01, 1.005), .004), steel, keep=.6)
    if "belts" in gear or "harness" in gear: put(lambda P: cut(shell(blend(.03, torso(P), bare(P)), .010, .0042), np.abs(P[..., 2] - .925 - .28 * P[..., 0]) - .0105), (-.20, -.16, .84), (.20, .18, 1.0), .0055, C2, keep=.45)
    if "thigh" in gear:
        for z in (.785, .715): put(lambda P: cut(shell(trousers(P), .004, .0042), np.abs(P[..., 2] - z) - .010, .012 - P[..., 0]), (.0, -.13, z - .03), (.22, .16, z + .03), .005, blk, "leg", .45)
        put(lambda P: brick(P, (.085 + a + .020, .012, .750), (.018, .038, .060), .010), (.12, -.05, .67), (.24, .08, .83), .006, blk, "leg"); put(lambda P: brick(P, (.085 + a + .036, .012, .765), (.0045, .024, .006), .002), (.17, -.03, .74), (.24, .05, .79), .004, trim, "leg", .6)
    if "knees" in gear:   # armor plates on the knees
        put(lambda P: cut(shell(trousers(P), .012, .007), ((np.abs(P[..., 0]) - .092) / .052) ** 2 * .05 + (np.abs(P[..., 2] - .490) - .070), P[..., 1] + .006), (-.18, -.13, .38), (.18, .04, .60), .0058, C if n != "goro" else steel, "leg", .45)
        put(lambda P: cut(shell(trousers(P), .021, .004), np.abs(np.abs(P[..., 0]) - .092) - .010, np.abs(P[..., 2] - .490) - .040, P[..., 1]), (-.16, -.14, .43), (.16, .02, .55), .0045, trim, "leg", .5)
    # ---- arms
    S0, E0, W0 = (sh, .010, 1.352), (sh + .046, .026, 1.108), (sh + .056, -.026, .880); g1, g2, g3, g4 = (.050, .043, .044, .030) if male else (.0365, .031, .032, .0225)
    arm = lambda P: blend(.022, egg(both(P), (sh + .004, .010, 1.338), (g1 + .008, g1 + .010, .062)), cone(both(P), S0, E0, g1, g2), cone(both(P), E0, W0, g3, g4))
    sleeves = lk["coat"] != "vest"; puff = .020 if lk["coat"] == "bomber" else .012; hands = blk if {"gloves"} & set(gear) or n == "sen" else skin
    if sleeves:
        def sleeve(P):
            z = P[..., 2]; g = np.arctan2(np.abs(P[..., 0]) - sh - .04, P[..., 1]); folds = np.sin(z * 88 + 2.4 * g + 1.5 * np.sin(g * 2 + z * 17)); return arm(P) - puff * (.75 + .45 * step(1.10, .95, z)) + (.0052 if puff > .015 else .0036) * folds * (wrinkle(z, 1.10, .050) + wrinkle(z, .955, .045) + .4 * wrinkle(z, 1.25, .04))
        put(lambda P: cut(sleeve(P), .905 - P[..., 2]), (-.34, -.12, .88), (.34, .13, 1.45), .0078, C, "arm", .45)
        put(lambda P: cut(shell(sleeve(P), .002, .006), np.abs(P[..., 2] - .918) - .017), (-.34, -.12, .88), (.34, .11, .95), .0055, C2, "arm", .45)
        bands = ((1.215, .012), (1.180, .012)) if "bands" in gear else ((1.235, .016),)
        for z, w in bands: put(lambda P: cut(shell(sleeve(P), .0015, .0035), np.abs(P[..., 2] - z) - w), (-.34, -.12, z - .03), (.34, .13, z + .03), .005, trim if "bands" in gear else C2, "arm", .45)
        for s in (-1, 1): v, f, _ = sweep(curve([(s * (sh + g1 + puff + .003), .012, 1.33), (s * (E0[0] + g2 + puff + .006), .024, 1.12), (s * (W0[0] + g4 + puff * 1.2 + .009), -.016, .945)], 14), .0042, .0030, (s, 0, 0)); M.add(v, f, trim, move=(3 if s > 0 else 4, 0))
    else:
        put(arm, (-.31, -.10, .86), (.31, .10, 1.43), .0070, skin, "arm", .5)
        if "gloves" in gear:
            put(lambda P: cut(arm(P) - .004, P[..., 2] - 1.185), (-.31, -.10, .86), (.31, .10, 1.20), .0066, blk, "arm", .45); put(lambda P: cut(shell(arm(P), .006, .0032), np.abs(P[..., 2] - 1.178) - .0060), (-.31, -.10, 1.15), (.31, .10, 1.20), .0045, trim, "arm", .5)
        if "metal arm" in gear:   # one arm is a machine
            put(lambda P: cut(arm(P) - .005 + .004 * (np.abs(np.sin(P[..., 2] * 60)) > .97), P[..., 2] - 1.20, .02 - P[..., 0]), (.10, -.10, .86), (.31, .10, 1.21), .0055, steel, "arm", .45); put(lambda P: cut(shell(arm(P), .006, .004), np.minimum(np.abs(P[..., 2] - 1.195), np.abs(P[..., 2] - 1.03)) - .006, .02 - P[..., 0]), (.10, -.10, 1.0), (.31, .10, 1.22), .0045, trim, "arm", .5)
        put(lambda P: cut(shell(arm(P), .005, .004), np.abs(P[..., 2] - .905) - .012), (-.31, -.10, .88), (.31, .10, .93), .0045, blk, "arm", .45)
    kh = 1.0 if male else .88
    def hand(P):
        Q = (both(P) - A(*W0)) / kh; d = blend(.012, cone(Q, (0, 0, .03), (0, -.004, -.03), .022, .020), egg(Q, (0, -.008, -.062), (.015, .034, .040)))
        for j in range(4): y = .017 - j * .0155; curl_ = .004 + .004 * (3 - j); d = blend(.005, d, cone(Q, (0, y - .008, -.085), (-.008 - curl_, y - .012, -.126), .0084, .0074), cone(Q, (-.008 - curl_, y - .012, -.126), (-.024 - curl_ * 2, y - .012, -.158 + .006 * abs(j - 1.5)), .0074, .0054))
        return blend(.008, d, cone(Q, (-.004, -.030, -.050), (-.014, -.050, -.088), .0100, .0080), cone(Q, (-.014, -.050, -.088), (-.022, -.052, -.114), .0080, .0060)) * kh
    if "metal arm" in gear: put(lambda P: cut(hand(P), P[..., 0]), (-.31, -.12, .70), (0, .05, .93), .0048, skin, "arm", .5); put(lambda P: cut(hand(P), -P[..., 0]), (0, -.12, .70), (.31, .05, .93), .0048, steel, "arm", .5)
    else: put(hand, (-.31, -.12, .70), (.31, .05, .93), .0048, hands, "arm", .5)
    # ---- the coat: a shell around the body, open in front
    kind = lk["coat"]; hem = dict(crop=1.105, bomber=.975, long=.40, vest=.52)[kind]; off = .017 if kind == "bomber" else .012; low_ = 1.0
    body = lambda P: blend(.03, torso(P), egg(both(P), (sh - .012, .010, 1.345), (g1 + .006, g1 + .006, .050)))
    skirt = lambda P: np.hypot(P[..., 0] * (.62 if male else .64), P[..., 1] - .014) - (.134 if male else .124)   # hangs around both legs together
    def cloth(P):
        z = P[..., 2]; q = np.stack([P[..., 0], P[..., 1], np.maximum(z, low_)], -1); an = np.arctan2(P[..., 0], -P[..., 1]); d = body(q) - off - np.maximum(low_ - z, 0) * (.20 if male else .23)
        if hem < .9: d = np.where(z < 1.10, blend(.03, d, np.where(z < 1.09, skirt(P) + .075 * step(.90, 1.05, z) - np.maximum(.87 - z, 0) * .16, 1.0)), d)
        if kind == "bomber": d = d - .010 * step(1.22, 1.05, z) + .0045 * np.sin(z * 80 + 3 * np.sin(an * 2)) * wrinkle(z, 1.03, .05)
        return d + .013 * np.sin(an * 6 + 1.3 * np.sin(z * 6)) * step(.98, .60, z)
    def coat(P):
        z = P[..., 2]; gap = .040 + (.050 if male else .036) * step(1.10, 1.40, z) + np.maximum(low_ - z, 0) * .22; opening = np.where(P[..., 1] < 0, gap - np.abs(P[..., 0]), -1); slit = np.where((P[..., 1] > 0) & (z < .86), .006 + (.86 - z) * .05 - np.abs(P[..., 0]), -1)
        arms = (.030 - (sh + .012 - np.abs(P[..., 0]))) if not sleeves else -1.0; return cut(hem - z, opening, slit, z - 1.405, arms)
    wave = lambda v: step(1.0, .45, v[:, 2])
    v = put(lambda P: cut(shell(cloth(P), .002, .0062), coat(P)), (-.38, -.32, hem - .02), (.38, .34, 1.43), .0078, C, keep=.45, weight=wave)
    put(lambda P: cut(shell(cloth(P), -.0140, .0040), coat(P) + .004), (-.38, -.32, hem - .02), (.38, .34, 1.43), .0060, C2, keep=.32, weight=wave)
    if kind == "bomber": put(lambda P: cut(shell(cloth(P), .004, .009), np.abs(P[..., 2] - .985) - .020, np.where(P[..., 1] < 0, .046 - np.abs(P[..., 0]), -1)), (-.24, -.20, .95), (.24, .20, 1.02), .006, C2, keep=.42)
    for s in (-1, 1):   # glowing edge along the opening
        zs = np.linspace(1.37, hem + .012, 14); pts = []
        for z in zs:
            x = s * (.044 + (.050 if male else .036) * step(1.10, 1.40, z) + max(low_ - z, 0) * .22); ys = np.linspace(-.34, .02, 241); D = cloth(np.stack([np.full(241, x), ys, np.full(241, z)], -1).astype(np.float32)); pts.append((x, ys[np.argmax(D < .010)], z))
        v, f, _ = sweep(np.array(pts), .0050, .0034, (0, -1, 0)); M.add(v, f, trim); M.p[-1]["uv2"][:] = np.stack([np.full(len(v), 5), wave(v)], 1)
    # ---- collar: tall, open, with a colored lining
    tall_ = dict(rei=.085, aya=.070, kaito=.120, sen=.135, mio=.075, goro=.125, yuki=.100, jun=.085)[n]
    def collar(P, off_, thick, less=0):
        z = P[..., 2] - 1.378; x, y = P[..., 0], P[..., 1] - .018; an = np.abs(np.arctan2(x, y)); R = np.hypot(x / 1.18, y); topc = tall_ * (.72 + .42 * step(.5, 2.1, an)) - less; rad = (.086 if male else .068) + z * .42 + .26 * np.clip(z, 0, 1) * step(1.2, 2.4, an); return cut(np.abs(R - rad - off_) - thick, z - topc, -z, an - (2.50 - z * 2.6) + less * 9)
    put(lambda P: collar(P, 0, .0050), (-.24, -.20, 1.365), (.24, .20, 1.56), .0045, C if n in ("kaito", "goro", "mio") else C2, keep=.5); put(lambda P: collar(P, -.0088, .0026, .009), (-.24, -.20, 1.365), (.24, .20, 1.56), .0036, lining, keep=.5)
    # ---- gear on the body
    if "harness" in gear:
        for s in (-1, 1): put(lambda P: cut(shell(torso(P), .006, .0035), np.abs((P[..., 0] * s - .060) * .93 + (P[..., 2] - 1.22) * .28) - .0095, 1.02 - P[..., 2], P[..., 2] - 1.36), (-.17, -.15, 1.0), (.17, .13, 1.38), .0052, blk if n != "rei" else C2, keep=.42)
        y = front(0, 1.115); put(lambda P: cut(shell(torso(P), .006, .0035), np.abs(P[..., 2] - 1.115) - .010), (-.16, -.14, 1.09), (.16, .13, 1.14), .005, C2, keep=.45); M.add(*mesh(lambda P: np.maximum(np.hypot(P[..., 0], P[..., 2] - 1.115) - .017, np.abs(P[..., 1] - y + .012) - .005), (-.03, y - .03, 1.09), (.03, y + .01, 1.14), .0035), steel, keep=.6)
    if "sling" in gear: put(lambda P: cut(shell(torso(P), .007, .0045), np.abs(P[..., 0] * .64 + (P[..., 2] - 1.21) * .77) - .014), (-.20, -.17, 1.0), (.20, .16, 1.42), .0056, C2, keep=.42)
    if "armor" in gear:   # tactical vest with pouches
        put(lambda P: cut(shell(torso(P), .011, .008), 1.075 - P[..., 2], P[..., 2] - 1.335 + .5 * np.maximum(.06 - np.abs(P[..., 0]), 0), np.abs(P[..., 0]) - .128), (-.16, -.17, 1.05), (.16, .15, 1.36), .0065, col("2b2d40"), keep=.45)
        for x in (-.062, 0, .062): y = front(x, 1.135); put(lambda P: brick(P, (x, y - .026, 1.132), (.026, .013, .038), .006), (x - .05, y - .06, 1.08), (x + .05, y + .01, 1.19), .0055, blk); M.add(*mesh(lambda P: brick(P, (x, y - .040, 1.152), (.012, .003, .004), .001), (x - .03, y - .055, 1.135), (x + .03, y - .025, 1.17), .0032), trim, keep=.6)
        for s in (-1, 1): put(lambda P: cut(shell(torso(P), .012, .006), np.abs(P[..., 0] - s * .075) - .017, 1.30 - P[..., 2]), (s * .075 - .04, -.13, 1.28), (s * .075 + .04, .13, 1.45), .0058, blk, keep=.45)
    if "plates" in gear:   # segmented chest armor
        for z0, z1, w in ((1.235, 1.345, .118), (1.165, 1.225, .098), (1.100, 1.155, .088), (1.040, 1.090, .086)): put(lambda P: cut(shell(torso(P), .008, .007), z0 - P[..., 2], P[..., 2] - z1, .004 - np.abs(P[..., 0]), np.abs(P[..., 0]) - w, P[..., 1] - .02), (-.15, -.17, z0 - .02), (.15, .05, z1 + .02), .0055, col("2b2d40"), keep=.42)
    if "shoulder" in gear:
        for s in (-1, 1): put(lambda P: cut(shell(arm(P), .024 if s < 0 else .020, .006), 1.285 - P[..., 2] - .35 * np.abs(P[..., 1] - .01), .125 - s * P[..., 0]), (min(s * .10, s * .30), -.12, 1.24), (max(s * .10, s * .30), .13, 1.46), .006, C2 if n != "sen" else dark, "arm", .45); v, f, _ = sweep(np.array([(s * (sh + .088 * math.cos(t) * .98), .010 + .088 * math.sin(t), 1.292 + .032 * abs(math.sin(t))) for t in np.linspace(-1.2, 1.2, 14)]), .0045, .0035, (s, 0, 0)); M.add(v, f, trim, move=(3 if s > 0 else 4, 0))
    if "necklace" in gear:
        v, f, _ = sweep(curve(trace([(-.062, 1.395), (-.044, 1.33), (-.016, 1.275), (0, 1.262), (.016, 1.275), (.044, 1.33), (.062, 1.395)], .004), 26), .0018, .0018, (0, -1, 0)); M.add(v, f, steel); y = front(0, 1.24); M.add(*mesh(lambda P: np.maximum(np.abs(P[..., 0]) * .9 + np.abs(P[..., 2] - 1.240) * .55 - .013, np.abs(P[..., 1] - y + .007) - .0035), (-.03, y - .02, 1.20), (.03, y + .005, 1.28), .0028), trim, keep=.7)
    # ---- hair: a cap under broad, flat locks
    first = len(M.p); base, shade, hi = (A(*col(h)[:3]) for h in c["hair"]); hc = O + A(0, .014, .130) * k; hr = A(.079, .097, .099) * k
    line_ = .172 if male else .176   # hairline above the chin
    def cap(P): u = (P - O) / k; d = egg(P, tuple(hc + A(0, .004, .003)), tuple(hr + .009)); az = np.arctan2(np.abs(u[..., 0]), -u[..., 1] + .012); facehole = np.maximum(u[..., 2] - line_ + .02 * az, (az - 1.10) * .08); return np.maximum(np.maximum(d, -facehole), .070 - u[..., 2] - .115 * step(-.01, .045, u[..., 1]))
    under = c["style"] in ("spiky", "slick"); v, f = mesh(cap, (-.12, -.13, 1.46), (.12, .15, 1.74), .0055); M.add(v, f, (*(shade * .55 + base * (.20 if under else .45)), 1), (2, .5), (6, 0), keep=.42)
    if under: z = (v[:, 2] - O[2]) / k; M.p[-1]["c"][:, :3] = shade * .45 + base * .10 + (base * .45) * step(.12, .19, z)[:, None]
    def lock(pts, w, th, tip=.04, up=None, sway=1.0, swell=.35, segs=10, taper=.8):
        q = curve(pts, segs); t = np.linspace(0, 1, segs); prof = np.maximum(tip, np.minimum(t / swell * .4 + .6, 1) * np.clip((1 - t) / (1 - swell), 0, 1) ** .85) if taper > 1 else np.where(t < swell, .62 + .38 * np.sin(t / swell * math.pi / 2), np.maximum(tip, np.cos((t - swell) / (1 - swell) * math.pi / 2) ** taper)); o = q - hc; o[:, 2] *= .35; o /= np.linalg.norm(o, axis=1)[:, None] + 1e-6
        v, f, tt = sweep(q, w * prof, th * np.maximum(prof, .3), o if up is None else up); g = np.clip(tt * 1.1, 0, 1)[:, None]; long_ = np.linalg.norm(q[-1] - q[0])
        M.add(v, f, (0, 0, 0, 1), move=(6, 0)); p = M.p[-1]; p["c"][:, :3] = np.clip((base * (1 - g * .35) + shade * g * .35) * r.uniform(.93, 1.05), 0, 1); p["uv"][:] = np.stack([np.full(len(v), 2 + r.uniform(0, .9)), 1 - tt], 1); p["uv2"][:, 1] = tt * tt * sway * np.clip(long_ / .55, .05, 1.1)
    def on(az, el, g=.012): return hc + (hr + g) * A(math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))   # a point on the skull: az 0 = front, el up
    j = lambda a: r.uniform(-a, a); st = c["style"]
    def hang(az, end, w, wave=0, curl=0, g=.012, part=0.0):
        p = [on(part + (az - part) * .12, 1.42, g), on(az * .92, .80, g + .005), on(az, .15, g + .007)]; e = p[-1]; o_ = A(math.sin(az), -math.cos(az), 0); m_ = max(2, int((e[2] - end) / .12))
        for q in range(1, m_ + 1): t = q / m_; z = e[2] + (end - e[2]) * t; body_ = .030 * step(1.44, 1.30, z) if abs(az) > 1.2 else 0; p.append(np.array([*(e[:2] + o_[:2] * (.006 * math.sin(t * 2.6) - curl * t * t + wave * math.sin(t * 8 + az * 3) + body_)), z]))
        lock(p, w, .0075)
    def bangs(items, w=.020):   # each item: angle, where the tip ends (x, height above the chin)
        for az, x, z in items: lock([on(az * .25, 1.38), on(az * .80, .92, .017), on(az, .50, .020), O + k * A((x + math.sin(az) * .094) * .5, -math.sqrt(max(.0, 1 - min(1, abs(x) / .098) ** 2)) * .100 - .016, (z + .175) * .5), O + k * A(x, -math.sqrt(max(.0, 1 - min(1, abs(x) / .098) ** 2)) * .104 - .010, z)], w, .0058, up=(0, -1, .25), sway=.25, swell=.45)
    if st in ("bob", "long", "wavy", "tail"):
        end = dict(bob=1.492, long=1.02, wavy=1.13, tail=1.535)[st]; count = 20 if st != "tail" else 16
        for layer, (cnt, w, g) in enumerate(((count, .034, .004), (count - 3, .030, .013))):
            for q in range(cnt): az = 1.12 + (q + .5 * (layer % 2)) / (cnt - .5) * (math.tau - 2.24); hang(az, end + j(.018) + .030 * layer * (st != "bob") + (.022 * step(1.6, 3.1, min(az, math.tau - az)) if st == "bob" else 0), w, .012 if st == "wavy" else 0, .020 if st == "bob" else 0, g)
        for s in (-1, 1):   # strands in front of the ears frame the face
            for q in range(3): hang(s * (.92 + q * .13), dict(bob=1.488 - .02 * (s > 0), long=1.24, wavy=1.26, tail=1.40)[st] + q * .020 + j(.01), .017, .008 if st == "wavy" else 0, .006, .017)
        if st == "bob": bangs([(-.92, -.078, .098), (-.66, -.060, .112), (-.40, -.040, .121), (-.14, -.018, .124), (.12, .006, .122), (.38, .032, .116), (.64, .056, .106), (.90, .078, .090)], .021)
        if st == "long": bangs([(-.95, -.080, .088), (-.70, -.062, .112), (-.46, -.043, .120), (-.22, -.022, .123), (0, -.002, .118), (.22, .020, .123), (.46, .042, .120), (.70, .062, .112), (.95, .080, .088)], .019)
        if st == "wavy": bangs([(-.98, -.088, .062), (-.74, -.080, .092), (-.48, -.066, .118), (-.22, -.046, .136), (.10, .040, .140), (.36, .064, .122), (.62, .080, .098), (.90, .090, .066)], .023)
        if st == "tail": bangs([(-.95, -.088, .070), (-.68, -.074, .100), (-.40, -.052, .122), (-.12, -.026, .128), (.16, .018, .134), (.44, .052, .124), (.70, .076, .098), (.95, .090, .064)], .020)
    if st == "tail":
        root = on(math.pi, .95, .022); M.add(*mesh(lambda P: egg(P, tuple(root), (.024, .024, .020)), root - .04, root + .04, .005), trim, uv=(-1, -1), move=(6, 0), keep=.5)
        for q in range(15): a_ = q / 15 * math.tau; e = A(math.cos(a_), math.sin(a_) * .7, 0); lock([root, root + A(0, .055, .050) + e * .016, root + A(0, .135, -.03) + e * .042, root + A(0, .160, -.26) + e * .050, root + A(0, .125 + j(.02), -.56 + j(.07)) + e * .018], .026, .009, up=(0, 1, .3))
    if st == "spiky":   # long spikes swept up and back, shaved sides
        for q in range(70):
            u = q / 69; ring_ = int(q % 5); el = (.62, .85, 1.08, 1.28, 1.48)[ring_] + j(.05); az = ((q // 5) / 13. * 2 - 1) * (2.1 if ring_ < 3 else 2.9) + j(.10); b_ = on(az, el, .002); o_ = b_ - hc; o_ /= np.linalg.norm(o_)
            lift = .30 if n == "kaito" else .12; d = o_ * .55 + A(.22 + j(.25), .20 + j(.2), lift + .12) if n == "kaito" else o_ * .50 + A(.30 + j(.2), .80 + j(.2), .16 + j(.15)); d /= np.linalg.norm(d); L = (.098 if n == "kaito" else .135) * r.uniform(.70, 1.25); lock([b_ - o_ * .012, b_ + (o_ * .75 + d * .35) * L * .38, b_ + d * L * .78 + o_ * L * .10, b_ + d * L + A(0, .010, -.006)], .0185, .0100, tip=.01, sway=.18, swell=.22, segs=8, taper=1.25)
        for q in range(10): az = math.pi + (q / 9 * 2 - 1) * 1.1; lock([on(az, .55, .004), on(az, .10, .014), on(az, -.25, .018 + j(.006)), on(az, -.52 + j(.08), .026)], .022, .008, sway=.2, segs=7)
        bangs([(-.62, -.052, .150), (-.36, -.040, .136), (-.10, -.016, .142), (.18, .026, .132), (.46, .058, .144)] if n == "kaito" else [(-.70, -.080, .118), (-.45, -.064, .134), (.50, .066, .138)], .017)
    if st == "slick":   # combed back, one or two loose strands
        for layer, (cnt, g) in enumerate(((17, .010), (14, .020))):
            for q in range(cnt): u = (q + .5 * layer) / (cnt - 1) * 2 - 1; az = u * .98; lock([on(az, .56, .004), on(az * .96, .84, g + .012 * (1 - u * u)), on(az * .6 + (math.pi * .30 if u > 0 else -math.pi * .30) * (abs(u) > .02), 1.28, g + .008), on(math.pi - u * 1.15, .72, g), on(math.pi - u * 1.05, .10, g), on(math.pi - u * .95, -.42 + j(.08), g)], .023, .0085, tip=.10, sway=.12)
        for q in range(2 if n == "goro" else 4): lock([on(-.30 - .08 * q, .72, .014), on(-.42 - q * .10, .62, .030), O + k * A(-.050 - q * .010, -.112, .150 - q * .006), O + k * A(-.056 - q * .009, -.106, .116 - q * .010)], .0085, .0045, up=(0, -1, .2), sway=.25)
        if n == "jun": root = on(math.pi, .35, .020); M.add(*mesh(lambda P: egg(P, tuple(root), (.019, .017, .017)), root - .03, root + .03, .005), trim, uv=(-1, -1), move=(6, 0), keep=.5); [lock([root, root + A(e, .030, .004), root + A(e * 1.8, .045, -.05), root + A(e, .035, -.115 + j(.02))], .015, .008, up=(0, 1, .2), sway=.6) for e in (-.014, -.005, .005, .014)]
    # ---- things on the head
    if "clip" in c["extra"]: [M.add(*mesh(lambda P: brick(P, on(.80 + q * .17, .66 - q * .06, .032), (.0045, .016, .005), .002), on(.80 + q * .17, .66 - q * .06, .032) - .03, on(.80 + q * .17, .66 - q * .06, .032) + .03, .003), trim, move=(6, 0), keep=.6) for q in range(2)]
    if "band" in gear: ts = np.linspace(-1.62, 1.62, 26); v, f, _ = sweep(np.array([hc + (hr + .0215) * A(math.sin(t), -.10 * math.cos(t), math.cos(t)) for t in ts]), .010, .0045, np.array([A(math.sin(t), 0, math.cos(t)) for t in ts])); M.add(v, f, blk, move=(6, 0)); v, f, _ = sweep(np.array([hc + (hr + .0265) * A(math.sin(t), -.10 * math.cos(t), math.cos(t)) for t in ts]), .0028, .0022, np.array([A(math.sin(t), 0, math.cos(t)) for t in ts])); M.add(v, f, trim, move=(6, 0))
    if "mask" in c["extra"]:   # a real half mask instead of a painted one
        v, f = mesh(lambda P: cut(shell(head(P), .005, .0035), P[..., 2] - O[2] - (.066 + .10 * np.clip(-P[..., 1] - .06, 0, 1)) * k, P[..., 1] - .012, O[2] - .010 - P[..., 2]), (-.11, -.13, 1.45), (.11, .04, 1.58), .0036); M.add(v, f, blk, move=(6, 0), keep=.45)
        for s in (-1, 1): [M.add(*mesh(lambda P: cut(shell(head(P), .0095, .002), np.abs(P[..., 2] - O[2] - .046 + q * .011) - .0025, np.abs(np.abs(P[..., 0]) - .040) - .011, -s * P[..., 0], P[..., 1]), (min(0, s * .07), -.12, 1.48), (max(0, s * .07), .0, 1.55), .0030), trim, move=(6, 0), keep=.6) for q in range(3)]
    if "shades" in gear:   # narrow, angular glasses
        for s in (-1, 1): M.add(*mesh(lambda P: brick(P, O + k * A(s * .0345, -.106, .1045), (.0290, .0035, .0135), .005), O + k * A(s * .0345, -.106, .1045) - .038, O + k * A(s * .0345, -.106, .1045) + .038, .0030), (*(A(*trim[:3]) * .15), 0), move=(6, 0), keep=.6); v, f, _ = sweep(curve([O + k * A(s * .004, -.110, .1165), O + k * A(s * .064, -.103, .1205), O + k * A(s * .082, -.040, .114), O + k * A(s * .083, .010, .104)], 10), .0022, .0030, (0, 0, 1)); M.add(v, f, blk, move=(6, 0))
    if "visor" in gear: v, f = mesh(lambda P: cut(shell(egg(P, tuple(hc), tuple(hr + .031)), 0, .0038), np.abs((P[..., 2] - O[2]) / k - .192 + .9 * (P[..., 1] + .09)) - .017, P[..., 1] + .015), (-.14, -.17, 1.60), (.14, .02, 1.78), .0048); M.add(v, f, blk, move=(6, 0), keep=.45); ts = np.linspace(-1.35, 1.35, 26); v, f, _ = sweep(np.array([hc + (hr + .036) * A(math.sin(t) * .86, -math.cos(t) * .86, .50 - .35 * (1 - math.cos(t))) for t in ts]), .0040, .0030, np.array([A(math.sin(t), -math.cos(t), .4) for t in ts])); M.add(v, f, trim, move=(6, 0))
    if "phones" in gear:   # headphones around the neck
        ts = np.linspace(.55, math.tau - .55, 26); v, f, _ = sweep(np.array([(.098 * math.sin(t), .012 - .092 * math.cos(t), 1.424 + .018 * math.cos(t)) for t in ts]), .010, .0065, (0, 0, 1)); M.add(v, f, blk); body_first = M.p.pop(); M.p.insert(first, body_first)
        for s in (-1, 1): q = A(s * .056, -.090, 1.412); w = mesh(lambda P: cut(np.hypot(P[..., 0] - q[0], P[..., 2] - q[2]) - .033, np.abs(P[..., 1] - q[1] - .02 * np.abs(P[..., 0]) / .05) - .015) - .004, q - .055, q + .055, .0055); M.add(*w, blk, keep=.45); M.p.insert(first, M.p.pop()); v, f, _ = sweep(np.array([q + A(.021 * math.cos(t), -.018, .021 * math.sin(t)) for t in np.linspace(0, math.tau, 20)]), .0035, .003, (0, 1, 0)); M.add(v, f, trim); M.p.insert(first, M.p.pop())
    for p in M.p[1:first]: p["keep"] *= 1.0 if hem < .9 and (p["uv2"][:, 0] == 5).any() else .62   # smooth clothes need fewer triangles, but long coats bend
    # ---- long legs, then the right height
    for p in M.p: v = p["v"]; v[:, 2] = np.where(v[:, 2] < .93, v[:, 2] * LEGS, v[:, 2] + .93 * (LEGS - 1)); p["v"] = v * (lk["tall"] / BASE)
    M.save(f"{out}/{n}.npz"); print(n, int(sum(len(p["f"]) * p["keep"] for p in M.p)), flush=True)
if __name__ == "__main__":
    for n in sys.argv[2:] or NAMES: {"faces": faces, "cast": cast}[n](sys.argv[1]) if n in ("faces", "cast") else person(n, sys.argv[1])
