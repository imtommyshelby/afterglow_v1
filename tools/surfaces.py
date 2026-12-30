# Paints the close-up surfaces: asphalt, concrete and worn metal. They repeat without a seam.
# In each picture: red and green = which way the surface leans, blue = roughness, alpha = light or dark patches.
# Run: python3 tools/surfaces.py art/surfaces
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
N = 1024; rng = np.random.default_rng(4); blur = lambda a, s: gaussian_filter(a, s, mode="wrap")
norm = lambda a: (a - a.min()) / (a.max() - a.min())
def cloud(beta, seed):   # smooth random patches that wrap around
    r = np.random.default_rng(seed); f = np.hypot(*np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N))); f[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * f ** -beta).real; return norm(np.clip((a - a.mean()) / a.std(), -2.5, 2.5))
def cells(count, seed):  # distance to the nearest and second nearest random point: stones and cracks
    from scipy.spatial import cKDTree
    p = np.random.default_rng(seed).uniform(0, N, (count, 2)); d, i = cKDTree(p, boxsize=N).query(np.stack(np.mgrid[0:N, 0:N], -1).reshape(-1, 2), k=2, workers=4)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N)
def cracks(count, seed, width):
    wob = lambda s: (cloud(1.7, s) - .5) * 60; d0, d1, _ = cells(count, seed); y, x = np.mgrid[0:N, 0:N]
    e = d1 - d0; e = e[(y + wob(seed + 1)).astype(int) % N, (x + wob(seed + 2)).astype(int) % N]; return np.clip(1 - e / width, 0, 1)
def save(name, height, strength, rough, tone):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength; gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength; l = np.sqrt(gx * gx + gy * gy + 1)
    im = np.stack([.5 - gx / l * .5, .5 - gy / l * .5, np.clip(rough, 0, 1), np.clip(tone, 0.004, 1)], -1); Image.fromarray((im * 255 + .5).astype(np.uint8), "RGBA").save(f"{sys.argv[1]}/{name}.png", optimize=True); print(name)
# asphalt: thousands of small stones pressed in tar, a few long cracks, tar repairs
d0, d1, who = cells(26000, 1); luck = rng.uniform(0, 1, 26000)[who]; stone = np.clip(1 - d0 / 4.2, 0, 1) ** .6 * (.35 + .65 * luck); low = cloud(1.6, 3); split = cracks(7, 5, 3.0) * (cloud(1.4, 8) > .5); split = blur(split, .7)
h = blur(stone, .8) + low * 1.6 - split * 2.2; save("asphalt", h, 1.15, .62 + .3 * (1 - stone) - .25 * (low > .62), .34 + .42 * stone * luck + .28 * low - .5 * split)
# concrete: pores, stains, hairline cracks, faint marks of the wooden mould
pores = blur((rng.uniform(size=(N, N)) > .9975).astype(float), 1.3) * 9; stain = cloud(1.5, 11); fine = cloud(.7, 12); y = np.mgrid[0:N, 0:N][0]; board = (np.abs((y / N * 6) % 1 - .5) > .488).astype(float); hair = blur(cracks(9, 14, 2.0) * (cloud(1.3, 15) > .55), .6)
h = fine * 1.1 + stain * 1.2 - np.clip(pores, 0, 1) * 1.4 - blur(board, 1) * 1.3 - hair * 1.6; save("concrete", h, 1.0, .72 + .2 * fine - .22 * (stain > .6), .42 + .42 * stain + .22 * fine - .35 * np.clip(pores, 0, 1) - .22 * board - .4 * hair)
# painted metal: orange peel, fine scratches, chips with rust edges
scr = np.zeros((N, N)); yy, xx = np.mgrid[0:N, 0:N]
for k in range(260):
    a = rng.normal(0, .35) + (np.pi / 2 if rng.random() < .3 else 0); x0, y0 = rng.uniform(0, N, 2); L = int(rng.uniform(30, 380)); t = np.arange(L); scr[(y0 + np.sin(a) * t).astype(int) % N, (x0 + np.cos(a) * t).astype(int) % N] += rng.uniform(.2, 1)
scr = np.clip(blur(scr, .6) * 2, 0, 1); chip = (cloud(1.25, 21) > .80).astype(float); chip = blur(chip, .8); peel = cloud(.9, 22); grime = cloud(1.6, 23)
h = peel * .5 - scr * .5 - chip * 1.5; save("metal", h, .8, .30 + .35 * grime + .25 * scr + .4 * chip, .62 + .30 * grime - .45 * chip + .15 * scr)
