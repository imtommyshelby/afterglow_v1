# Digital clay: describe a form as blended blobs, then turn it into a mesh. Used by people.py and dragon.py.
import numpy as np
from skimage.measure import marching_cubes
def A(*v): return np.array(v, np.float32)
def cone(P, a, b, ra, rb):          # a limb: thick at a, thin at b
    a, b = A(*a), A(*b); ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); return np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
def egg(P, c, r): q = (P - A(*c)) / A(*r); k = np.linalg.norm(q, axis=-1); return (k - 1) * min(r) * np.clip(k, .6, 1.4)
def brick(P, c, h, r=.01): q = np.abs(P - A(*c)) - A(*h) + r; return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
def blend(k, d, *rest):             # soft union
    for e in rest: h = np.clip(.5 + .5 * (e - d) / k, 0, 1); d = e + (d - e) * h - k * h * (1 - h)
    return d
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mesh(f, lo, hi, h):
    ax = [np.arange(l, u + h, h, dtype=np.float32) for l, u in zip(lo, hi)]; P = np.stack(np.meshgrid(*ax, indexing="ij"), -1); D = f(P)
    if D.min() >= 0: raise ValueError("empty shape")
    D = np.pad(D, 1, constant_values=h); v, t, n, _ = marching_cubes(D, 0, spacing=(h,) * 3); return v.astype(np.float32) + A(*lo) - h, t[:, ::-1].astype(np.int32)
def curve(pts, n):
    p = np.array(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []; k = len(p) - 3
    for u in np.linspace(0, k - 1e-6, n):
        i = int(u); t = u - i; a, b, c, d = p[i:i + 4]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)
def sweep(path, wide, thick, up, sides=6):   # a flattened tube along a path; up = which way its flat side faces
    n = len(path); T = np.gradient(path, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; U = np.broadcast_to(np.array(up, float), path.shape); W = np.cross(T, U); W /= np.linalg.norm(W, axis=1)[:, None] + 1e-9; N = np.cross(W, T)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False); wide = np.broadcast_to(wide, n); thick = np.broadcast_to(thick, n)
    v = (path[:, None] + W[:, None] * (np.cos(a)[None, :, None] * wide[:, None, None]) + N[:, None] * (np.sin(a)[None, :, None] * thick[:, None, None])).reshape(-1, 3); f = []
    for i in range(n - 1):
        for j in range(sides): p, q = i * sides + j, i * sides + (j + 1) % sides; f += [(p, q, q + sides), (p, q + sides, p + sides)]
    f += [(0, j + 1, j) for j in range(1, sides - 1)] + [((n - 1) * sides, (n - 1) * sides + j, (n - 1) * sides + j + 1) for j in range(1, sides - 1)]
    return v.astype(np.float32), np.array(f, np.int32), np.repeat(np.linspace(0, 1, n), sides)
class Model:   # collects pieces; every piece has points, faces, colors, picture place (uv) and moving info (uv2)
    def __init__(s, cap=3000): s.p = []; s.cap = cap
    def add(s, v, f, color, uv=(-1, -1), move=(0, 0), keep=1.0):
        n = len(v); s.p.append(dict(v=v, f=f[:, ::-1], c=np.broadcast_to(np.array(color, np.float32), (n, 4)).copy(), uv=np.broadcast_to(np.array(uv, np.float32), (n, 2)).copy(), uv2=np.broadcast_to(np.array(move, np.float32), (n, 2)).copy(), keep=keep))
    def save(s, path):
        for p in s.p:   # keep every piece light enough to draw a crowd
            if p["keep"] < 1: big = np.ptp(p["v"], axis=0).max() > .2; p["keep"] = min(p["keep"], (p.get("cap", 0) or s.cap if big else s.cap / 4) / len(p["f"]))
        np.savez(path, n=len(s.p), **{f"{k}_{i}": p[k] for i, p in enumerate(s.p) for k in p if k != "cap"})
