# Paints every neon sign in the city onto one big picture, art/signs/signs.png (4096 x 4096).
#   top half:      32 tall signs, 256 x 1024 each (16 across, 2 down)
#   next 1536:     48 wide signs, 512 x 256 each (8 across, 6 down)
#   last 512:      32 square logos, 256 x 256 each (16 across, 2 down)
# All names and logos are invented for Afterglow. The letter shapes come from Noto Sans CJK (SIL Open Font
# License), which ships with Blender. Only the painted result is stored, not the font.
# Run: python3 tools/signs.py art/signs/signs.png
import sys, math, random
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
from skimage.morphology import skeletonize
random.seed(4); np.random.seed(4)
FONT = "/Applications/Blender.app/Contents/Resources/5.3/datafiles/fonts/Noto Sans CJK Regular.woff2"
RED, PINK, ORANGE, AMBER, YELLOW = (1, .10, .08), (1, .16, .55), (1, .36, .08), (1, .62, .18), (1, .88, .15)
GREEN, TEAL, CYAN, BLUE, VIOLET, WHITE = (.2, 1, .35), (.1, 1, .8), (.2, .85, 1), (.15, .35, 1), (.62, .25, 1), (.9, .96, 1)
VERT = str.maketrans("ー〜（）-", "︱︴︵︶︱")
cache = {}
def font(n):
    n = int(n)
    if n not in cache: cache[n] = ImageFont.truetype(FONT, n, index=0)
    return cache[n]

def grow(m, r): return (cv2.distanceTransform((m < .5).astype(np.uint8), cv2.DIST_L2, 5) <= r).astype(np.float32) if r > 0 else m
def letters(w, h, box, text, vertical, pad=.06, bold=0):
    im = Image.new("L", (w, h)); d = ImageDraw.Draw(im); x0, y0, x1, y1 = box; bw, bh = x1 - x0, y1 - y0
    if vertical:
        text = text.translate(VERT); s = min(bw * (1 - pad), bh / len(text) * .96); step = bh / len(text)
        for i, c in enumerate(text): d.text(((x0 + x1) / 2, y0 + step * (i + .5)), c, 255, font(s), anchor="mm")
    else:
        lines = text.split("\n"); s = bh / len(lines) * .82
        while max(d.textlength(l, font(s)) for l in lines) > bw * (1 - pad): s *= .95
        for i, l in enumerate(lines): d.text(((x0 + x1) / 2, y0 + bh / len(lines) * (i + .5)), l, 255, font(s), anchor="mm")
    m = (np.asarray(im) > 110).astype(np.float32)
    return grow(m, bold * min(1, s / 105))

class Sign:
    def __init__(s, w, h, back=(.012, .012, .018)):
        s.w, s.h = w, h; s.c = np.ones((h, w, 3), np.float32) * back
        s.c *= (.8 + .4 * np.random.rand(h // 8 + 1, w // 8 + 1).repeat(8, 0).repeat(8, 1)[:h, :w, None])
    def add(s, a, col): s.c += a[..., None] * np.array(col, np.float32)
    def over(s, a, col): s.c = s.c * (1 - a[..., None]) + a[..., None] * np.array(col, np.float32)
    # A bent glass tube: white-hot centre, colored edge, soft halo on the board behind
    def tube(s, line, col, r=2.6, halo=16):
        d = cv2.distanceTransform((line < .5).astype(np.uint8), cv2.DIST_L2, 5)
        s.add(np.exp(-(d / r) ** 2), col); s.add(np.exp(-(d / (r * .55)) ** 2) * .75, (1, 1, 1))
        s.add(np.exp(-d / halo) * .30, col)
    def neon(s, m, col, r=2.4): s.tube(skeletonize(m > .5).astype(np.float32), col, r)
    def outline(s, m, col, r=2.0): s.tube(((grow(m, 1) - m) > .5).astype(np.float32), col, r)
    def solid(s, m, col):
        d = cv2.distanceTransform((m < .5).astype(np.uint8), cv2.DIST_L2, 5)
        s.over(cv2.GaussianBlur(m, (0, 0), .8), [min(1, .25 + c) for c in col]); s.add(np.exp(-d / 12) * .35 * (m < .5), col)
    def frame(s, col, inset=12, rad=26, r=2.4, tube=True):
        im = Image.new("L", (s.w, s.h)); ImageDraw.Draw(im).rounded_rectangle((inset, inset, s.w - inset, s.h - inset), rad, outline=255, width=2)
        m = (np.asarray(im) > 90).astype(np.float32)
        s.tube(m, col, r) if tube else s.over(grow(m, 3), col)
    # A plastic box lit from inside by fluorescent lamps
    def lightbox(s, col, inset=8):
        y, x = np.mgrid[0:s.h, 0:s.w]; e = np.minimum(np.minimum(x, s.w - x), np.minimum(y, s.h - y))
        lamps = .82 + .18 * np.cos(x / s.w * math.tau * 2) ** 2; edge = np.clip((e - inset) / 26, 0, 1) ** .5
        g = (.55 + .45 * edge) * lamps * (e > inset); dirt = cv2.resize(np.random.rand(s.h // 32 + 2, s.w // 32 + 2).astype(np.float32), (s.w, s.h), interpolation=cv2.INTER_CUBIC)
        s.c = s.c * (e <= inset)[..., None] + (g * (.86 + .2 * dirt))[..., None] * np.array(col, np.float32)

def tall(text, style, a, b=None, icon=None):
    s = Sign(256, 1024); top = 40
    if style == "box": s.lightbox(a)
    if icon:
        m = ICONS[icon](180); full = np.zeros((1024, 256), np.float32); full[34:214, 38:218] = m; top = 232
        s.over(full, b) if style == "box" else s.neon(full, b or a)
    box = (34, top, 222, 984)
    if style == "box": s.over(cv2.GaussianBlur(letters(256, 1024, box, text, True, bold=5), (0, 0), 1), b)
    elif style == "neon": s.neon(letters(256, 1024, box, text, True), a); s.frame(b or a)
    elif style == "outline": s.outline(letters(256, 1024, box, text, True, .02, 5), a); s.frame(b, 10, 8) if b else None
    elif style == "solid": s.solid(letters(256, 1024, box, text, True, bold=5), a); s.frame(b, 10, 10, 1.8) if b else None
    return s.c

def wide(text, style, a, b=None, icon=None):
    s = Sign(512, 256); left = 30
    if style == "box": s.lightbox(a)
    if icon:
        m = ICONS[icon](190); full = np.zeros((256, 512), np.float32); full[33:223, 24:214] = m; left = 220
        s.over(full, b) if style == "box" else s.neon(full, b or a)
    box = (left, 34, 484, 222)
    if style == "box": s.over(cv2.GaussianBlur(letters(512, 256, box, text, False, bold=3), (0, 0), .8), b)
    elif style == "neon": s.neon(letters(512, 256, box, text, False), a, 2.2); s.frame(b or a, 10, 30)
    elif style == "outline": s.outline(letters(512, 256, box, text, False, bold=4), a, 1.7)
    elif style == "solid": s.solid(letters(512, 256, box, text, False, bold=3), a); s.frame(b, 9, 8, 1.8) if b else None
    return s.c

# Line drawings for logos, on a 100 x 100 grid. They become tubes, so only the lines matter.
def art(draw):
    def make(n, k=4):
        im = Image.new("L", (n * k, n * k)); d = ImageDraw.Draw(im); q = n * k / 100; w = int(q * 3.2)
        class P:
            def line(_, *p): d.line([(x * q, y * q) for x, y in p], 255, w, joint="curve"); [d.ellipse((x*q-w/2, y*q-w/2, x*q+w/2, y*q+w/2), 255) for x, y in (p[0], p[-1])]
            def curve(_, *p):
                f = lambda t: sum(np.array(c) * math.comb(len(p) - 1, i) * t ** i * (1 - t) ** (len(p) - 1 - i) for i, c in enumerate(p)); _.line(*[tuple(f(t / 24)) for t in range(25)])
            def arc(_, cx, cy, r, a=0, b=360, ry=None): ry = ry or r; _.line(*[(cx + r * math.cos(math.radians(a + (b - a) * t / 48)), cy + ry * math.sin(math.radians(a + (b - a) * t / 48))) for t in range(49)])
        draw(P()); return (np.asarray(im.resize((n, n), Image.LANCZOS)) > 110).astype(np.float32)
    return make
def ramen(p):
    p.arc(50, 52, 38, 0, 180, 34); p.line((10, 52), (90, 52)); p.line((36, 87), (64, 87)); p.line((58, 52), (84, 12)); p.line((66, 52), (92, 18))
    for x in (28, 40): p.curve((x, 44), (x - 9, 34), (x + 9, 26), (x, 14))
def fish(p): p.curve((8, 50), (35, 14), (62, 30), (76, 50)); p.curve((8, 50), (35, 86), (62, 70), (76, 50)); p.line((76, 50), (94, 28), (88, 50), (94, 72), (76, 50)); p.arc(26, 45, 3); p.arc(30, 50, 20, -55, 55); p.arc(44, 50, 18, -50, 50)
def cat(p):
    p.curve((18, 40), (16, 92), (84, 92), (82, 40)); p.line((18, 42), (20, 12), (40, 26), (60, 26), (80, 12), (82, 42)); p.arc(36, 50, 5); p.arc(64, 50, 5); p.line((46, 62), (50, 66), (54, 62))
    for s in (-1, 1): p.line((50 + s * 20, 62), (50 + s * 44, 57)); p.line((50 + s * 20, 68), (50 + s * 42, 72))
def cup(p): p.line((18, 40), (22, 84), (62, 84), (66, 40), (18, 40)); p.arc(68, 58, 14, -80, 95); [p.curve((x, 32), (x - 8, 24), (x + 8, 16), (x, 6)) for x in (32, 50)]
def moon(p): p.arc(50, 50, 40, 40, 320); p.curve((80.6, 24.3), (40, 20), (40, 80), (80.6, 75.7)); p.line((72, 42), (72, 58)); p.line((64, 50), (80, 50))
def torii(p): p.curve((6, 16), (50, 28), (94, 16)); p.line((14, 34), (86, 34)); p.line((28, 24), (24, 92)); p.line((72, 24), (76, 92)); p.line((50, 24), (50, 34))
def lantern(p): p.arc(50, 50, 30, 0, 360, 34); p.arc(50, 50, 13, 0, 360, 34); p.line((36, 14), (64, 14)); p.line((36, 86), (64, 86)); p.line((50, 2), (50, 14)); p.line((50, 86), (50, 98)); p.line((21, 40), (79, 40)); p.line((21, 60), (79, 60))
def record(p): p.arc(50, 50, 42); p.arc(50, 50, 14); p.arc(50, 50, 3); p.arc(50, 50, 32, 200, 260); p.arc(50, 50, 24, 20, 80)
def wave(p): p.curve((4, 80), (20, 10), (70, 0), (80, 36)); p.curve((80, 36), (70, 22), (52, 30), (56, 46)); p.curve((56, 46), (58, 72), (84, 76), (96, 70)); p.arc(50, 50, 47, 100, 440); p.line((14, 84), (86, 84))
def fox(p): p.line((14, 10), (22, 50), (50, 90), (78, 50), (86, 10), (62, 30), (38, 30), (14, 10)); p.line((28, 50), (42, 56)); p.line((72, 50), (58, 56)); p.line((46, 80), (54, 80)); p.line((50, 30), (50, 44))
def chip(p):
    p.line((26, 26), (74, 26), (74, 74), (26, 74), (26, 26)); p.arc(50, 50, 11)
    for k in (36, 50, 64): p.line((k, 26), (k, 8)); p.line((k, 74), (k, 92)); p.line((26, k), (8, k)); p.line((74, k), (92, k))
def crane(p): p.line((6, 40), (46, 58), (60, 8), (66, 60), (94, 44), (72, 72), (40, 84), (46, 58)); p.line((66, 60), (46, 58))
def bottle(p): p.line((40, 6), (60, 6), (60, 28)); p.curve((60, 28), (74, 40), (74, 50)); p.line((74, 50), (74, 94), (26, 94), (26, 50)); p.curve((26, 50), (26, 40), (40, 28)); p.line((40, 28), (40, 6)); p.line((26, 58), (74, 58)); p.line((26, 82), (74, 82))
def eye(p): p.curve((4, 50), (30, 10), (70, 10), (96, 50)); p.curve((4, 50), (30, 90), (70, 90), (96, 50)); p.arc(50, 50, 18); p.arc(50, 50, 6)
def lotus(p): [p.curve((50, 84), (50 + k * 34 - 16, 60), (50 + k * 40, 26), (50 + k * 38, 22 + abs(k) * 22)) for k in (-1, -.5, 0, .5, 1)]; [p.curve((50, 84), (50 + k * 34 + 16, 60), (50 + k * 40, 26), (50 + k * 38, 22 + abs(k) * 22)) for k in (-1, -.5, 0, .5, 1)]
def oni(p): p.curve((20, 36), (18, 94), (82, 94), (80, 36)); p.curve((20, 36), (50, 22), (80, 36)); p.curve((26, 32), (14, 24), (18, 6)); p.curve((74, 32), (86, 24), (82, 6)); p.line((30, 46), (44, 54)); p.line((70, 46), (56, 54)); p.line((32, 72), (68, 72)); p.line((38, 72), (41, 62)); p.line((62, 72), (59, 62))
def bolt(p): p.line((58, 4), (22, 56), (48, 56), (40, 96), (80, 40), (52, 40), (58, 4))
def fan(p): p.arc(50, 78, 62, 208, 332); p.arc(50, 78, 26, 208, 332); [p.line((50, 86), (50 + 62 * math.cos(math.radians(a)), 78 + 62 * math.sin(math.radians(a)))) for a in (208, 233, 258, 282, 307, 332)]
ICONS = {k: art(f) for k, f in dict(ramen=ramen, fish=fish, cat=cat, cup=cup, moon=moon, torii=torii, lantern=lantern, record=record, wave=wave, fox=fox, chip=chip, crane=crane, bottle=bottle, eye=eye, lotus=lotus, oni=oni, bolt=bolt, fan=fan).items()}

def square(icon, a, b=None, box=False):
    s = Sign(256, 256); full = np.zeros((256, 256), np.float32); full[38:218, 38:218] = ICONS[icon](180)
    if box: s.lightbox(a); s.over(cv2.GaussianBlur(grow(full, 2), (0, 0), 1), b); return s.c
    s.neon(full, a, 2.8)
    if b:
        im = Image.new("L", (256, 256)); ImageDraw.Draw(im).ellipse((12, 12, 244, 244), outline=255, width=2); s.tube((np.asarray(im) > 90).astype(np.float32), b, 2.4)
    return s.c

INK, PAPER = (.05, .02, .03), (1, .97, .9)
TALL = [("らーめん横丁","box",RED,PAPER), ("居酒屋","neon",RED,ORANGE,"lantern"), ("電脳部品","outline",CYAN,BLUE), ("カラオケ","box",(.95,.2,.7),PAPER), ("寿司","neon",WHITE,CYAN,"fish"), ("深夜食堂","box",YELLOW,INK), ("焼肉","solid",ORANGE,RED), ("喫茶月光","neon",AMBER,PINK,"cup"),
 ("ホテル雅","outline",PINK,VIOLET), ("銭湯","box",(.1,.4,1),PAPER), ("夜光繁華街","solid",TEAL,None), ("麻雀","neon",GREEN,RED), ("薬局","box",(.1,.9,.45),PAPER), ("質屋","solid",YELLOW,ORANGE), ("古書店","neon",AMBER,None), ("義体整備","box",(.08,.75,.95),INK,"chip"),
 ("餃子","box",RED,YELLOW), ("うどん","neon",CYAN,WHITE), ("黒鉄重工","outline",RED,None), ("占いの館","neon",VIOLET,PINK,"eye"), ("酒場龍神","solid",RED,AMBER), ("写真館","box",PAPER,INK), ("夢幻劇場","outline",VIOLET,CYAN), ("珈琲","neon",ORANGE,AMBER),
 ("天ぷら","box",ORANGE,PAPER), ("時計修理","solid",CYAN,None), ("たこ焼き","neon",RED,YELLOW), ("雨音","outline",BLUE,CYAN), ("鍼灸院","box",(.85,.95,.9),(.05,.4,.2)), ("中古レコード","solid",PINK,VIOLET), ("空中整備","outline",YELLOW,ORANGE), ("純米酒","box",(.98,.9,.7),RED,"bottle")]
WIDE = [("屋上寿司","neon",RED,WHITE), ("月光\nホテル","outline",PINK), ("黒鉄\nKUROGANE","solid",CYAN,None,"torii"), ("KOI & CRANE\nRAMEN","neon",RED,CYAN,"ramen"), ("KITSUNE\nSECURITY","solid",TEAL,None,"fox"), ("龍神 SYNTH","outline",ORANGE), ("AME TELECOM\n雨電信","box",(.1,.35,1),PAPER), ("夜市","solid",YELLOW,RED),
 ("世界へようこそ","neon",GREEN,None), ("MOON LEGENDS","outline",VIOLET), ("NEON NOODLE\n麺屋","solid",YELLOW,None,"ramen"), ("空車","solid",RED,None), ("満車","solid",GREEN,None), ("営業中","box",RED,PAPER), ("24時間営業","box",PAPER,RED), ("歓迎","neon",RED,AMBER),
 ("電気街","outline",CYAN), ("大衆酒場","box",(.95,.85,.6),RED,"bottle"), ("珈琲と音楽","neon",AMBER,None,"record"), ("本日休業","solid",WHITE,None), ("最終電車 0:42","solid",AMBER,None), ("足元注意","box",YELLOW,INK), ("立入禁止","box",RED,PAPER), ("出口 →","solid",GREEN,None),
 ("HOLO-SKIN\nLABS","outline",RED), ("YORU BANK\n夜銀行","box",(.05,.5,.45),PAPER), ("NEKO CAFE\n猫茶房","neon",PINK,VIOLET,"cat"), ("さくら湯","neon",PINK,WHITE), ("焼き鳥","box",RED,PAPER), ("自動販売機","solid",CYAN,None), ("電脳横丁","outline",TEAL), ("雷門電機","solid",YELLOW,None,"bolt"),
 ("TSUBAKI\nMOTORS","outline",WHITE), ("ゲームセンター","solid",PINK,CYAN), ("お好み焼き","box",ORANGE,PAPER), ("コインランドリー","neon",CYAN,WHITE), ("地下鉄","box",(.1,.3,.9),PAPER), ("星屑","neon",VIOLET,None), ("花屋","neon",PINK,GREEN,"lotus"), ("ASTRA FIZZ","solid",CYAN,None),
 ("鬼火","outline",ORANGE,None,"oni"), ("水無月","neon",CYAN,None), ("無限電力","solid",GREEN,None,"bolt"), ("千鶴書房","box",PAPER,(.1,.1,.4),"crane"), ("HANABI\nAIRLINES","outline",RED,None,"fan"), ("夜の海","neon",BLUE,CYAN,"wave"), ("眼科","box",(.8,.95,1),(.1,.2,.6),"eye"), ("終夜営業","solid",RED,YELLOW)]
SQ = [("torii",RED,RED),("fox",ORANGE,None),("chip",CYAN,None),("ramen",RED,CYAN),("cat",PINK,None),("moon",YELLOW,BLUE),("eye",VIOLET,PINK),("wave",CYAN,None),("oni",RED,None),("lotus",PINK,GREEN),("record",CYAN,PINK),("crane",WHITE,RED),("bolt",YELLOW,None),("fan",RED,AMBER),("fish",CYAN,None),("lantern",ORANGE,None),
 ("cup",AMBER,None),("bottle",GREEN,None),("torii",PAPER,RED,1),("fox",(.05,.5,.9),PAPER,1),("cat",YELLOW,INK,1),("ramen",RED,PAPER,1),("bolt",(.1,.8,.4),PAPER,1),("moon",(.15,.1,.5),YELLOW,1),("chip",TEAL,TEAL),("eye",RED,None),("record",AMBER,None),("lotus",VIOLET,CYAN),("crane",CYAN,None),("oni",PAPER,RED,1),("fish",(.95,.3,.2),PAPER,1),("fan",TEAL,None)]
if __name__ == "__main__":
    A = np.zeros((4096, 4096, 3), np.float32)
    for i, t in enumerate(TALL): A[i // 16 * 1024:i // 16 * 1024 + 1024, i % 16 * 256:i % 16 * 256 + 256] = tall(*t)
    for i, t in enumerate(WIDE): y, x = 2048 + i // 8 * 256, i % 8 * 512; A[y:y + 256, x:x + 512] = wide(*t)
    for i, t in enumerate(SQ): y, x = 3584 + i // 16 * 256, i % 16 * 256; A[y:y + 256, x:x + 256] = square(*t[:3], box=len(t) > 3)
    A = 1 - np.exp(-np.clip(A, 0, None) * 1.35)
    Image.fromarray((np.clip(A, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(sys.argv[1], optimize=True)
    # The main color of every sign, so the game knows what light it throws
    import json
    first = [t[2] if t[1] != "box" or max(t[2]) - min(t[2]) > .1 else (1, .95, .85) for t in TALL + WIDE] + [t[1] for t in SQ]
    json.dump([[round(float(v), 3) for v in c] for c in first], open(sys.argv[1].replace(".png", ".json"), "w"))
    print("signs", len(TALL), len(WIDE), len(SQ))
