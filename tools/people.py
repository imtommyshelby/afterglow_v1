# Sculpts our original adult characters, the same eight as on the billboards. Everything is made by this script.
# Run: python3 tools/people.py <folder for .npz> [names...]    then tools/blender/pack.py   ("faces" paints art/people/faces.png, "cast" writes art/people/cast.json)
import sys, os, math, json, numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__)); from shapes import *; from portraits import CAST, Paint, features, rgb, H, W, S
NAMES = list(CAST)
LOOK = dict(rei=dict(coat="crop", tall=1.66), aya=dict(coat="long", tall=1.70), kaito=dict(coat="bomber", tall=1.80), sen=dict(coat="long", tall=1.83), mio=dict(coat="bomber", tall=1.68), goro=dict(coat="long", tall=1.84), yuki=dict(coat="crop", tall=1.69), jun=dict(coat="bomber", tall=1.78))
def lin(c): c = np.array(c); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def col(h, k=1, glow=False): return (*np.clip(lin(rgb(h)) * k, 0, 1), 0.0 if glow else 1.0)

def faces(path):
    sheet = np.zeros((1024, 2048, 4), np.float32)
    for i, n in enumerate(NAMES):
        c = CAST[n]; sk = rgb(c["skin"][0]); sk2 = rgb(c["skin"][1]); p = Paint(sk, 1); y, x = np.mgrid[0:H * S, 0:W * S].astype(np.float32); x /= W * S; y /= H * S; p.place(384, 440)
        dark = rgb(c["hair"][1]); features(p, x, y, 384, 440, np.ones((H * S, W * S), np.float32), c["eye"], sk, sk2, sk2 * .35, dark * .32, dark, np.zeros(3), np.zeros(3), rgb(c["trim"]), c.get("male", False), [e for e in c["extra"] if e in ("seams", "paint", "mask", "scar")])
        cut = p.c[(440 - 128) * S:(440 + 192) * S, (384 - 128) * S:(384 + 128) * S]; cut = cv2.resize(cut, (512, 512), interpolation=cv2.INTER_AREA); a = np.clip(np.abs(cut - sk).max(-1) * 9, 0, 1)
        sheet[i // 4 * 512:i // 4 * 512 + 512, i % 4 * 512:i % 4 * 512 + 512] = np.dstack([cut, a])
    Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(path, optimize=True); print("faces")

# The colors each character was made with, so the game can swap them for others
def cast(path):
    num = lambda h: [round(float(x), 5) for x in col(h)[:3]]
    one = lambda n, c: dict(male=c.get("male", False), tall=LOOK[n]["tall"], hair=num(c["hair"][0]), coat=num(c["coat"][0]), coat2=num(c["coat"][1]), dark=num("2b2d40"), trim=num(c["trim"]), skin=num(c["skin"][0]))
    json.dump([one(n, CAST[n]) for n in NAMES], open(path, "w"), indent=1); print("cast")

def person(n, out):
    c, lk = CAST[n], LOOK[n]; male = c.get("male", False); M = Model(); r = np.random.default_rng(c["seed"]); skin, trim = col(c["skin"][0]), col(c["trim"], 1, True)
    C, C2 = col(c["coat"][0]), col(c["coat"][1]); dark, blk = col("2b2d40"), col("191a26"); sh, hipw = (.198, .080) if male else (.158, .078); G = 1.18 if male else 1.0
    both = lambda P: np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1)
    # head: skull, cheeks, small pointed chin, little nose, ears. k makes it a touch bigger than life, as anime heads are
    k = 1.10 if male else 1.16; O = A(0, 0, 1.475); at = lambda x, y, z: tuple(O + A(x, y, z) * k)
    def head(P):
        Q = both(P); d = egg(P, at(0, .012, .128), (.080 * k, .094 * k, .098 * k)); jaw = .030 if male else .021
        d = blend(.035 * k, d, cone(Q, at(.030, -.030, .068), at(.006, -.056, .018), .036 * k, jaw * k * .8), cone(Q, at(.040, -.005, .075), at(.020, -.030, .030), .030 * k, (.026 if male else .018) * k))
        d = blend(.020, d, cone(P, at(0, -.084, .080), at(0, -.0935, .060), .002, .004))
        return blend(.008, d, egg(Q, at(.083, .012, .078), (.009, .018, .028)))
    v, f = mesh(head, (-.12, -.14, 1.46), (.12, .14, 1.76), .0038); u = (v - O) / k; i = NAMES.index(n)
    uv = np.stack([(np.clip((u[:, 0] / .00076 + 128) / 256, .002, .998) + i % 4) / 4, 1 - (np.clip(1 - (u[:, 2] / .00068 - 172 + 192) / 320, .002, .998) + i // 4) / 2], 1); M.add(v, f, skin, uv, keep=.35)
    nk = .050 * G ** .5; M.add(*mesh(lambda P: blend(.03, cone(P, (0, .022, 1.36), (0, .008, 1.53), nk, nk * .9), cone(both(P), (.03, .01, 1.375), (.12, .012, 1.365), .03, .03)), (-.17, -.08, 1.30), (.17, .10, 1.56), .009), skin, keep=.5)
    # body under the coat
    def torso(P):
        Q = both(P); d = blend(.09, egg(P, (0, .004, 1.27), (.128 * G, .088 * G, .145)), egg(P, (0, 0, 1.06), ((.112 if male else .092), .072, .12)), egg(P, (0, .012, .93), ((.128 if male else .136), .098, .10)), cone(Q, (.03, .008, 1.37), (sh - .035, .008, 1.365), .045, .046))
        return d if male else blend(.045, d, egg(Q, (.052, -.055, 1.262), (.056, .050, .055)))
    v, f = mesh(torso, (-.25, -.16, .80), (.25, .16, 1.45), .009); M.add(v, f, blk, keep=.35)
    # trousers with soft folds, then heavy boots
    fold = lambda P, s=1: .004 * s * np.sin(P[..., 2] * 75 + 9 * P[..., 0] + 3 * np.sin(P[..., 1] * 30)) * step(.10, .22, P[..., 2])
    knee, ank = (.105, -.006, .485), (.112, .020, .10); leg = (.092, .066, .054) if male else (.090, .060, .048)
    v, f = mesh(lambda P: blend(.03, cone(both(P), (hipw, .012, .90), knee, leg[0], leg[1]), cone(both(P), knee, ank, leg[1], leg[2] + .008), egg(P, (0, .012, .935), (.140, .102, .085))) + fold(P), (-.23, -.14, .10), (.23, .16, 1.02), .009)
    M.add(v, f, dark, keep=.4); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 1, 2)
    boot = lambda P: blend(.03, cone(both(P), (.112, .022, .30), (.113, .024, .08), .083 if male else .074, .068 if male else .060), cone(both(P), (.113, .02, .055), (.118, -.105, .040), .050, .040))
    v, f = mesh(lambda P: np.maximum(np.maximum(boot(P) + .003 * np.sin(P[..., 2] * 130), .022 - P[..., 2]), P[..., 2] - .30), (-.21, -.18, .0), (.21, .12, .32), .008); M.add(v, f, C2 if sum(C2[:3]) < .5 else blk, keep=.4); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 1, 2)
    v, f = mesh(lambda P: np.maximum(np.abs(P[..., 2] - .016) - .016, boot(np.stack([P[..., 0], P[..., 1], np.full_like(P[..., 0], .05)], -1)) - .008), (-.21, -.18, -.01), (.21, .12, .05), .007); M.add(v, f, col("e8ecf5") if n in ("rei", "goro", "yuki") else col("30323f"), keep=.35); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 1, 2)
    # belt and pouches
    v, f = mesh(lambda P: np.abs(np.maximum(torso(P) - .012, -1)) - .006 + np.maximum(np.abs(P[..., 2] - .985) - .018, 0) * 3, (-.2, -.16, .94), (.2, .16, 1.03), .006); M.add(v, f, blk, keep=.35)
    for q, h in (((.155, -.005, .915), (.026, .046, .062)), ((-.150, .02, .930), (.022, .038, .045))): M.add(*mesh(lambda P: brick(P, q, h, .012), A(*q) - h - .02, A(*q) + h + .02, .007), blk, keep=.4); M.add(*mesh(lambda P: brick(P, (q[0] * 1.06, q[1] - .01, q[2] + .012), (h[0] * .95, h[1] * .6, .006), .003), A(*q) - h - .03, A(*q) + h + .03, .005), trim, keep=.5)
    # sleeves and hands, slightly bent and relaxed
    S0, E0, W0 = (sh, .008, 1.362), (sh + .068, .030, 1.115), (sh + .080, -.030, .895); fat = 1.12 if lk["coat"] == "bomber" else 1.0
    sleeve = lambda P: blend(.03, cone(both(P), S0, E0, .066 * G ** .5 * fat, .056 * fat), cone(both(P), E0, W0, .057 * fat, .048 * fat)) + .0045 * np.sin(P[..., 2] * 62 + 14 * np.sin(P[..., 1] * 18 + P[..., 0] * 9)) * step(1.36, 1.2, P[..., 2])
    v, f = mesh(sleeve, (-.36, -.13, .82), (.36, .13, 1.45), .009); M.add(v, f, C, keep=.4); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 3, 4)
    cuff = lambda P: np.abs(cone(both(P), tuple(A(*W0) + A(-.003, .014, .045)), W0, .052 * fat, .050 * fat)) - .005
    v, f = mesh(lambda P: np.maximum(cuff(P), .885 - P[..., 2]), (-.36, -.12, .84), (.36, .1, .97), .006); M.add(v, f, C2, keep=.35); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 3, 4)
    def hand(P):
        Q = both(P) - A(*W0); d = blend(.012, cone(Q, (0, 0, .03), (0, -.004, -.03), .022, .021), egg(Q, (0, -.008, -.062), (.017, .034, .040)))
        for j in range(4): y = .017 - j * .0155; d = blend(.006, d, cone(Q, (0, y - .008, -.085), (-.008, y - .012, -.125), .0088, .0080), cone(Q, (-.008, y - .012, -.125), (-.026, y - .012, -.158 + .006 * abs(j - 1.5)), .0080, .0062))
        return blend(.008, d, cone(Q, (-.004, -.030, -.050), (-.014, -.052, -.088), .0105, .0085), cone(Q, (-.014, -.052, -.088), (-.022, -.054, -.114), .0085, .0068))
    v, f = mesh(hand, (-.33, -.12, .71), (.33, .05, .95), .0055); M.add(v, f, skin if n not in ("sen", "yuki") else blk, keep=.4); M.p[-1]["uv2"][:, 0] = np.where(v[:, 0] > 0, 3, 4)
    # the coat: a shell around the body, open in front
    hem = dict(crop=1.06, bomber=.955, long=.50)[lk["coat"]]
    def coat(P):
        z = P[..., 2]; low = np.stack([P[..., 0], P[..., 1], np.maximum(z, .97)], -1); flare = np.maximum(.97 - z, 0) * .26; d = torso(low) - .026 - flare - (.012 if lk["coat"] == "bomber" else 0) * step(1.3, 1.05, z)
        a = np.arctan2(P[..., 0], -P[..., 1]); d = d + .010 * np.sin(a * 7 + z * 5) * step(1.0, .6, z) + .004 * np.sin(z * 58 + 5 * np.sin(a * 3)) * step(1.35, 1.2, z)
        gap = .030 + .045 * step(1.12, 1.40, z) + np.maximum(1.0 - z, 0) * .20; opening = np.where(P[..., 1] < 0, gap - np.abs(P[..., 0]), -1)
        return np.maximum.reduce([np.abs(d) - .0085, hem - z, opening, z - 1.425])
    v, f = mesh(coat, (-.36, -.30, hem - .02), (.36, .32, 1.44), .0085); inside = torso(np.column_stack([v[:, 0], v[:, 1], np.maximum(v[:, 2], .97)])) - .026 - np.maximum(.97 - v[:, 2], 0) * .26 < -.003; M.add(v, f, C, keep=.4); M.p[-1]["c"][inside] = C2; M.p[-1]["uv2"][:] = np.stack([np.full(len(v), 5), step(.98, .5, v[:, 2])], 1)
    if lk["coat"] == "bomber": v, f = mesh(lambda P: np.maximum(np.abs(torso(P) - .030 + .003 * np.sin(np.arctan2(P[..., 0], P[..., 1]) * 60)) - .012, np.maximum(np.abs(P[..., 2] - .955) - .024, .03 - np.where(P[..., 1] < 0, np.abs(P[..., 0]), 1))), (-.22, -.18, .92), (.22, .18, .99), .006); M.add(v, f, C2, keep=.35)
    # the tall open collar
    def collar(P):
        z = P[..., 2] - 1.385; x, y = P[..., 0], P[..., 1] - .016; a = np.abs(np.arctan2(x, y)); R = np.hypot(x / 1.12, y); top = .125 + .050 * step(.6, 2.0, a); rad = .078 + z * .36 + .030 * step(1.1, 2.3, a) * np.clip(z, 0, 1) / .1
        return np.maximum.reduce([np.abs(R - rad) - .0065, z - top, -z, a - (2.45 - z * 2.0)])
    v, f = mesh(collar, (-.22, -.20, 1.37), (.22, .20, 1.60), .0045); z = v[:, 2] - 1.385; a = np.abs(np.arctan2(v[:, 0], v[:, 1] - .016)); inn = np.hypot(v[:, 0] / 1.12, v[:, 1] - .016) < .078 + z * .36 + .030 * step(1.1, 2.3, a) * np.clip(z, 0, 1) / .1; M.add(v, f, C2, keep=.45); M.p[-1]["c"][inn] = (*(A(*trim[:3]) * .8), 1)
    # glowing lines: down the arms, along the coat's front edges, around the boots
    for s, m in ((1, 3), (-1, 4)):
        pts = curve([(s * (S0[0] + .045), -.02, 1.385), (s * (S0[0] + .092), .012, 1.26), (s * (E0[0] + .057), .022, 1.12), (s * (W0[0] + .054), -.018, .955)], 14); v, f, _ = sweep(pts, .0075, .0045, (s, 0, 0)); M.add(v, f, trim, move=(m, 0))
        v, f, _ = sweep(curve([(s * (S0[0] - .03), -.062 * G, 1.36), (s * (S0[0] + .022), -.070, 1.27), (s * (E0[0] - .012), -.032, 1.13)], 10), .004, .003, (0, -1, 0)); M.add(v, f, C2, move=(m, 0))
        v, f, _ = sweep(np.array([(s * .113 + (.086 if male else .077) * math.cos(t), .022 + (.086 if male else .077) * math.sin(t), .262) for t in np.linspace(0, math.tau, 20)]), .007, .004, (0, 0, 1)); M.add(v, f, trim, move=(1 if s > 0 else 2, 0))
    # hair: a cap and many separate locks
    base, shade, hi = (A(*col(h)[:3]) for h in c["hair"]); hc = O + A(0, .012, .128) * k; hr = A(.080, .094, .098) * k
    def cap(P): u = (P - O) / k; front = (u[..., 1] < -.028 + .25 * np.maximum(u[..., 2] - .17, 0)) & (u[..., 2] < .165); d = egg(P, tuple(hc + A(0, .004, .003)), tuple(hr + .010)); az = np.arctan2(np.abs(u[..., 0]), -u[..., 1] + .012); face = np.maximum(u[..., 2] - .166, (az - 1.02) * .08); return np.maximum(np.maximum(d, -face), .062 - u[..., 2] - .115 * step(-.01, .045, u[..., 1]))
    under = c["style"] == "slick" and n == "jun"; v, f = mesh(cap, (-.13, -.13, 1.47), (.13, .15, 1.76), .006); M.add(v, f, (*(shade * .6 + base * .4), 1), (2, .5), (6, 0), keep=.4)
    def lock(pts, w, th, tip=.10, up=None, sway=1.0, tint=None):
        q = curve(pts, 9); t = np.linspace(0, 1, 9); prof = np.where(t < .35, .6 + .4 * np.sin(t / .35 * math.pi / 2), np.maximum(tip, np.cos((t - .35) / .65 * math.pi / 2) ** .75)); o = q - hc; o[:, 2] *= .35; o /= np.linalg.norm(o, axis=1)[:, None] + 1e-6
        v, f, tt = sweep(q, w * prof, th * prof, o if up is None else up); j = r.uniform(.86, 1.12); g = np.clip(tt * 1.1, 0, 1)[:, None]; cc = (base * (1 - g * .55) + shade * g * .55) * j if tint is None else base * (1 - g ** 2) + tint * g ** 2
        M.add(v, f, (0, 0, 0, 1), move=(6, 0)); p = M.p[-1]; p["c"][:, :3] = np.clip(cc, 0, 1); p["uv"][:] = np.stack([np.full(len(v), 2 + r.uniform(0, .9)), 1 - tt], 1); p["uv2"][:, 1] = tt * tt * sway * np.clip(np.linalg.norm(q[-1] - q[0]) / .6, .1, 1)
    def on(az, el, g=.012): return hc + (hr + g) * A(math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))   # a point on the skull: az 0 = front, el up
    j = lambda a: r.uniform(-a, a); st = c["style"]; tint = None
    def hang(az, end, w, wave=0, curl=0, g=.014):
        p = [on(az * .35, 1.35, g), on(az, .75, g + .004), on(az, .12, g + .006)]; e = p[-1]; out_ = A(math.sin(az), -math.cos(az), 0); n_ = max(2, int((e[2] - end) / .11))
        for q in range(1, n_ + 1): t = q / n_; z = e[2] + (end - e[2]) * t; p.append(np.array([*(e[:2] + out_[:2] * (.012 * math.sin(t * 2.6) - curl * t * t + wave * math.sin(t * 9 + az * 3)) + np.array([0, .018 * t if abs(az) > 1.4 else 0])), z]))
        lock(p, w, .0085, up=None)
    def fringe(count, spread, low, side=0.0, w=.020):
        for i in range(count): u = i / (count - 1) * 2 - 1; az = u * spread; lock([on(az * .3 + side * .4, 1.35), on(az * .85 + side * .15, .85, .016), on(az, .40, .017), O + k * A(math.sin(az) * .094, -math.cos(az) * .108, low + .030 + .010 * abs(u) + j(.005) + side * u * .02)], w, .006, tip=.22, up=(0, -1, .25), sway=.2)
    if st in ("bob", "long", "wavy", "tail"):
        end = dict(bob=1.475, long=.98, wavy=1.08, tail=1.50)[st]
        for i in range(34 if st != "tail" else 24): az = 1.05 + (i / (33 if st != "tail" else 23)) * (2 * math.pi - 2.1); hang(az, end + j(.025) + (.02 * abs(math.cos(az)) if st == "bob" else 0), .024, .010 if st == "wavy" else 0, .022 if st == "bob" else 0)
        for i in range(16): az = 1.3 + i / 15 * (2 * math.pi - 2.6); hang(az, end + .02 + j(.03), .026, .010 if st == "wavy" else 0, .030 if st == "bob" else 0, .004)
        for s in (-1, 1):
            for q in range(3): hang(s * (.80 + q * .12), (1.50 if st == "bob" else 1.36 if st == "tail" else 1.22) + j(.02) + q * .02, .015, 0, 0, .017)
        fringe(13, .80, .098, side=0 if st in ("bob", "long") else .5)
    if st == "tail":
        root = on(math.pi, .95, .02); M.add(*mesh(lambda P: egg(P, tuple(root), (.026, .026, .024)), root - .04, root + .04, .006), trim, keep=.5)
        for i in range(18): a = i / 18 * math.tau; e = A(math.cos(a), math.sin(a) * .7, 0); lock([root, root + A(0, .055, .055) + e * .018, root + A(0, .150, -.02) + e * .040, root + A(0, .185, -.24) + e * .048, root + A(0, .15 + j(.02), -.50 + j(.07)) + e * .022], .024, .011, up=(0, 1, .3))
    if st == "spiky":
        for i in range(120): az = r.uniform(-math.pi, math.pi); el = r.uniform(.12 if abs(az) < 1.7 else -.55, 1.5); b = on(az, el, .004); o_ = b - hc; o_ /= np.linalg.norm(o_); L = (.052 + .036 * step(.2, 1.2, el)) * r.uniform(.75, 1.25); d = o_ * .75 + A(.16, .30, .32 if el > .3 else -.40); lock([b - o_ * .008, b + (o_ * .8 + A(0, .1, .15)) * L * .5, b + d * L], .021, .012, tip=.03, sway=.25) if not (abs(az) < .75 and el < .55) else None
        fringe(9, .72, .112, side=.4, w=.018)
        for s in (-1, 1):
            for q in range(3): az = s * (.95 + q * .22); lock([on(az, .5), on(az, .1, .014), O + k * A(math.sin(az) * .088, -math.cos(az) * .098, .055 + q * .012)], .013, .006, tip=.1, sway=.1)
    if st == "slick":
        for i in range(27): u = i / 26 * 2 - 1; az = u * .95; lock([on(az, .50, .006), on(az * .95, .85, .030 if n == "jun" else .024), on(az * .5 + math.pi * (1 if u > 0 else -1) * .25, 1.25, .026), on(math.pi - u * 1.1, .75, .020), on(math.pi - u * 1.0, .15, .016), on(math.pi - u * .9, -.35 + j(.1), .014)], .021, .011, tip=.15, sway=.15)
        if not under: [hang(s * (1.25 + q * .27), 1.50 + j(.02), .020) for s in (-1, 1) for q in range(7)]
        for q in range(3): lock([on(-.35, .62, .016), on(-.42 - q * .05, .45, .024), O + k * A(-.045 - q * .010, -.110, .118 - q * .012)], .007, .004, tip=.1, up=(0, -1, .2), sway=.2)
    # accessories
    X = c["extra"]
    if "visor" in X: v, f = mesh(lambda P: np.maximum(np.maximum(np.abs(egg(P, tuple(hc), tuple(hr + .010))) - .0035, np.abs((P[..., 2] - O[2]) / k - .110 + .10 * np.abs(P[..., 0])) - .021), P[..., 1] + .005), (-.13, -.15, 1.55), (.13, .02, 1.68), .0055); M.add(v, f, (*(A(*trim[:3]) * .22), 0), keep=.45)
    if "glasses" in X:
        for s in (-1, 1):
            q = O + k * A(s * .040, -.106, .113); ring = np.array([q + A(.027 * math.cos(t), .010 * abs(math.cos(t)) * (1 if s * math.cos(t) > 0 else -.2), .020 * math.sin(t)) * k for t in np.linspace(0, math.tau, 22)]); v, f, _ = sweep(ring, .0022, .0022, (0, -1, .01)); M.add(v, f, blk); n0 = len(ring); M.add(np.vstack([q[None], ring]).astype(np.float32), np.array([(0, a_ + 1, a_ + 2) for a_ in range(n0 - 1)] + [(0, a_ + 2, a_ + 1) for a_ in range(n0 - 1)], np.int32), (*(A(*trim[:3]) * .35), 0))
            v, f, _ = sweep(curve([q + A(s * .027, .010, .004) * k, on(s * 1.3, .05, .010), on(s * 1.7, -.05, .008)], 6), .002, .002, (0, 0, 1)); M.add(v, f, blk)
    if "phones" in X:
        for s in (-1, 1):
            q = O + k * A(s * .098, .012, .080); M.add(*mesh(lambda P: np.maximum(np.hypot(P[..., 1] - q[1], P[..., 2] - q[2]) - .040, np.abs(P[..., 0] - q[0]) - .016) - .004, q - .06, q + .06, .006), blk, keep=.4); ring = np.array([q + A(s * .021, .027 * math.cos(t), .027 * math.sin(t)) for t in np.linspace(0, math.tau, 20)]); v, f, _ = sweep(ring, .004, .004, (1, 0, 0)); M.add(v, f, trim)
        v, f, _ = sweep(np.array([hc + (hr + .026) * A(math.sin(t), .05, math.cos(t)) for t in np.linspace(-1.55, 1.55, 24)]), .013, .007, np.array([A(math.sin(t), 0, math.cos(t)) for t in np.linspace(-1.55, 1.55, 24)])); M.add(v, f, blk)
    if "clip" in X: [M.add(*mesh(lambda P: brick(P, on(.75 + q * .16, .62 - q * .05, .030), (.004, .016, .005), .002), on(.75 + q * .16, .62 - q * .05, .03) - .03, on(.75 + q * .16, .62 - q * .05, .03) + .03, .003), trim, keep=.5) for q in range(2)]
    # full height
    size = lk["tall"] / 1.72
    for p in M.p: p["v"] = p["v"] * size
    M.save(f"{out}/{n}.npz"); print(n, sum(len(p["f"]) * p["keep"] for p in M.p), flush=True)
if __name__ == "__main__":
    for n in sys.argv[2:] or NAMES: {"faces": faces, "cast": cast}[n](sys.argv[1]) if n in ("faces", "cast") else person(n, sys.argv[1])
