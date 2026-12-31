# Sculpts the karaoke spirit fox: a slender fox in full leap, with three flowing tails.
# Run: python3 tools/fox.py <folder for fox.npz>     then tools/blender/pack.py -- art/fox.glb <folder>/fox.npz
# Nose towards -Y, up is Z, one unit = one metre. uv2.x says what moves: 0 body, 1 front legs, 2 hind legs, 3 to 5 tails. uv2.y = how far along.
import sys, os, math, numpy as np
sys.path.insert(0, os.path.dirname(__file__)); from shapes import *
F = Model(9000); WHITE = A(.78, .93, 1.0); MARK = A(1.0, .10, .22)
both = lambda P: np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1)
def body(P):
    Q = both(P)
    d = blend(.10, egg(P, (0, -.26, .01), (.118, .235, .150)), cone(P, (0, -.10, .03), (0, .30, .055), .098, .100), egg(P, (0, .33, .05), (.105, .165, .120)))
    d = blend(.08, d, cone(P, (0, -.33, .06), (0, -.52, .20), .118, .100))                       # neck
    d = blend(.045, d, egg(P, (0, -.625, .265), (.132, .135, .108)))                              # head
    d = blend(.035, d, cone(P, (0, -.71, .238), (0, -.885, .200), .056, .018))                    # snout
    d = blend(.030, d, cone(Q, (.080, -.650, .215), (.165, -.545, .165), .050, .012))             # cheek fur
    ear = cone(Q, (.078, -.580, .320), (.130, -.520, .535), .082, .004); ear = np.maximum(ear, np.abs((Q[..., 0] - .080) * .96 - (P[..., 2] - .33) * .24) - .030)
    d = blend(.018, d, ear)
    return blend(.05, d, egg(P, (0, -.45, .03), (.095, .110, .130)))                              # chest fur
v, f = mesh(body, (-.24, -.96, -.25), (.24, .62, .68), .0095); F.add(v, f, (*WHITE, 1), keep=.6); c = F.p[-1]["c"]
x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
eye = np.hypot((y + .725) / .042, (z - .285 - (y + .725) * .40) / .0165) < 1; eye &= x > .04          # long, slanted eyes
line = np.hypot((y + .660) / .075, (z - .322 - (y + .660) * .42) / .0100) < 1; line &= x > .05; whisk = np.hypot((y + .665) / .055, (z - .222 + (y + .665) * .15) / .0085) < 1; whisk &= x > .07; line |= whisk        # painted red, as on festival masks
brow = np.hypot(x / .016, (y + .665) / .060) < 1; brow &= z > .32
c[eye] = (*A(.02, .0, .03), 1); c[line | brow] = (*MARK, 0); c[(z > .455) & (y > -.66) & (y < -.46)] = (*MARK * .9, 0)
c[(y < -.880), :] = (.03, .02, .05, 1)
def limb(pts, r0, r1, code, paw):
    P0 = np.array(pts, float); n = 5
    def d(P):
        e = cone(P, pts[0], pts[1], r0, (r0 + r1) / 2)
        for a, b, i in zip(pts[1:-1], pts[2:], range(9)): e = blend(.03, e, cone(P, a, b, (r0 + r1) / 2 if i == 0 else r1, r1))
        return blend(.02, e, egg(P, paw, (.026, .045, .020)))
    lo = np.minimum(P0.min(0), paw) - .1; hi = np.maximum(P0.max(0), paw) + .1; v, f = mesh(d, lo, hi, .009); t = np.clip(np.linalg.norm(v - P0[0], axis=1) / np.linalg.norm(P0[-1] - P0[0]), 0, 1)
    F.add(v, f, (*WHITE, 1), keep=.35); F.p[-1]["uv2"][:] = np.stack([np.full(len(v), code), t], 1); k = F.p[-1]["c"]; k[:, :3] = WHITE * (1 - t[:, None]) + A(.25, .75, 1.0) * t[:, None]; k[t > .93] = (*MARK, 0)
for s in (-1, 1):
    o = .05 * s   # the two sides are a little apart in the step
    limb([(s * .070, -.30, -.03), (s * .078, -.43 + o, -.17), (s * .074, -.62 + o, -.235), (s * .070, -.76 + o, -.215)], .058, .020, 1, (s * .070, -.79 + o, -.210))
    limb([(s * .066, .33, .02), (s * .080, .30 + o, -.15), (s * .076, .52 + o, -.205), (s * .072, .70 + o, -.300)], .076, .020, 2, (s * .072, .735 + o, -.315))
for k, (side, up) in enumerate(((0, .10), (-.42, -.03), (.42, -.03))):     # tails: thick in the middle, a fine tip
    q = curve([(0, .43, .09), (side * .35, .70, .13 + up), (side * .85, 1.10, .16 + up * 2.0), (side * 1.05, 1.52, .20 + up * 3.0), (side * 1.12, 1.92, .30 + up * 3.4)], 44); t = np.linspace(0, 1, 44)
    w = np.interp(t, [0, .10, .35, .62, .85, 1], [.022, .045, .105, .125, .070, .002]) * (1 + .05 * np.sin(t * 40)); v, f, tt = sweep(q, w, w * .82, (0, 0, 1), 12); F.add(v, f, (*WHITE, 1))
    tip = step(.62, .82, tt)[:, None]; F.p[-1]["c"][:, :3] = (WHITE * (1 - tt[:, None] * .5) + A(.10, .55, 1.0) * tt[:, None] * .5) * (1 - tip) + A(1.0, .30, .62) * tip; F.p[-1]["uv2"][:] = np.stack([np.full(len(v), 3 + k), tt], 1)
F.save(f"{sys.argv[1]}/fox.npz"); print("fox", sum(len(p["f"]) for p in F.p))
