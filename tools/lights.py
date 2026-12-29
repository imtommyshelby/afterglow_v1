# Paints what you see through the windows at night: 64 x 64 rooms, each with its own lamp, blinds,
# curtains, furniture or person. Lights come in groups, with large dark areas between them.
# Run: python3 tools/lights.py art/facades
import sys, random
import numpy as np
from PIL import Image
N, S = 64, 32
WARM = [(1.0, .62, .30), (1.0, .70, .42), (1.0, .55, .22), (1.0, .78, .55)]
COOL = [(.80, .92, 1.0), (.62, .85, 1.0), (.92, .97, 1.0)]
NEON = [(.25, .85, 1.0), (.95, .25, .60), (.45, .40, 1.0), (.30, 1.0, .75)]

def room(rng, col, power):
    y, x = np.mgrid[0:S, 0:S] / (S - 1.0)
    lamp = rng.uniform(.2, .8)
    light = .28 + .75 * np.exp(-((x - lamp) ** 2 / .09 + (y - .06) ** 2 / .22))
    light *= 1.0 - .35 * y
    kind = rng.random()
    if kind < .30:                                      # blinds, partly down
        light = np.where((y < rng.uniform(.3, 1.0)) & ((y * 14) % 1 < .5), light * .35, light)
    elif kind < .55:                                    # curtains at the sides
        w = rng.uniform(.1, .38); light = np.where((x < w) | (x > 1 - w), light * (.30 + .12 * np.sin(x * 60)), light)
    for _ in range(rng.randint(1, 3)):                  # furniture along the floor
        a, w, h = rng.uniform(0, .8), rng.uniform(.12, .4), rng.uniform(.12, .42)
        light = np.where((x > a) & (x < a + w) & (y > 1 - h), light * .16, light)
    if rng.random() < .10:                              # someone at home
        c = rng.uniform(.25, .75)
        body = ((x - c) ** 2 / .012 + (y - .85) ** 2 / .09 < 1) | ((x - c) ** 2 + (y - .46) ** 2 < .006)
        light = np.where(body, light * .08, light)
    if rng.random() < .3: light += .8 * (((x - lamp) ** 2 + (y - .1) ** 2) < .004)
    return light[..., None] * np.array(col) * power

def sheet(seed, office):
    rng = random.Random(seed); img = np.zeros((N * S, N * S, 3), np.float32)
    def put(r, c, col, p): img[r * S:(r + 1) * S, (c % N) * S:(c % N + 1) * S] = room(rng, col, p)
    r = 0
    while r < N:
        tall = rng.choice([1, 1, 2, 3, 4, 6]); c = 0
        while c < N:
            wide = rng.randint(3, 14)
            if office: lit, inside = rng.random() < .24, .80
            else: lit, inside = rng.random() < .46, .40
            col = rng.choice(COOL * 4 + WARM * 2 if office else WARM * 2 + COOL * 2)
            if rng.random() < .12: col = rng.choice(NEON)
            p = rng.choice([.12, .2, .35, .6, .95])
            for rr in range(r, min(N, r + tall)):
                for cc in range(c, min(N, c + wide)):
                    if lit and rng.random() < inside: put(rr, cc, col if office else rng.choice([col, rng.choice(WARM)]), p * rng.uniform(.6, 1.25))
                    elif rng.random() < .035: put(rr, cc, rng.choice(WARM + COOL), rng.uniform(.15, .8))
            c += wide
        r += tall
    return Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))

for name, seed, office in (("lights_office", 3, True), ("lights_homes", 8, False)):
    sheet(seed, office).save(f"{sys.argv[1]}/{name}.png")
