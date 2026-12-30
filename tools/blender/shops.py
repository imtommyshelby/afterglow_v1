# Models twelve shopfronts with lamps inside, and renders them into one picture, art/shops.png (4 x 3 shops).
# Each is 5.2 m wide and 4 m tall. Run: Blender --background --factory-startup --python tools/blender/shops.py -- <folder> <signs.png> <numbers>
import bpy, sys, random, math
OUT, SIGNS = sys.argv[sys.argv.index("--") + 1:][:2]; WHICH = [int(n) for n in sys.argv[sys.argv.index("--") + 3:]]
W, H = 5.2, 4.0
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True); mats.clear()
mats = {}
def mat(c, glow=0, rough=.6, metal=0, glass=False):
    k = (c, glow, rough, metal, glass)
    if k in mats: return mats[k]
    m = bpy.data.materials.new("m"); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if glow: b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = glow
    if glass: b.inputs["Alpha"].default_value = .10; b.inputs["Roughness"].default_value = .05
    mats[k] = m; return m
def add(o, m): o.data.materials.append(m); return o
# x across from 0, z up, y = depth: 0 is the shop window, positive is inside
def box(x0, x1, z0, z1, y0, y1, c, **k):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); o = bpy.context.object; o.scale = (x1 - x0, y1 - y0, z1 - z0); return add(o, mat(c, **k))
def cyl(x, z, y, r, d, c, axis="Y", **k):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, vertices=24, location=(x, y, z), rotation=(math.pi / 2, 0, 0) if axis == "Y" else (0, math.pi / 2, 0) if axis == "X" else (0, 0, 0)); return add(bpy.context.object, mat(c, **k))
def ball(x, z, y, r, c, sz=1, **k): bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, y, z), segments=20, ring_count=12); o = bpy.context.object; o.scale.z = sz; return add(o, mat(c, **k))
def lamp(x, z, y, c, power, size=.5): l = bpy.data.lights.new("l", "POINT"); l.color = c; l.energy = power; l.shadow_soft_size = size; o = bpy.data.objects.new("l", l); o.location = (x, y, z); bpy.context.collection.objects.link(o)
def sign(x0, x1, z0, z1, y, px, glow=1.2):   # part of the sign picture: px = left, top, width, height in 4096
    me = bpy.data.meshes.new("s"); me.from_pydata([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], [], [(0, 1, 2, 3)]); u = me.uv_layers.new()
    a, b, w, h = [v / 4096 for v in px]
    for l, q in zip(u.data, ((a, 1 - b - h), (a + w, 1 - b - h), (a + w, 1 - b), (a, 1 - b))): l.uv = q
    o = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(o); m = bpy.data.materials.new("s"); m.use_nodes = True; nt = m.node_tree; b_ = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(SIGNS, check_existing=True); nt.links.new(t.outputs[0], b_.inputs["Emission Color"]); b_.inputs["Emission Strength"].default_value = glow; b_.inputs["Base Color"].default_value = (.02, .02, .02, 1); me.materials.append(m)
def tall(i): return (i % 16 * 256, i // 16 * 1024, 256, 1024)
def wide(i): return (i % 8 * 512, 2048 + i // 8 * 256, 512, 256)
def square(i): return (i % 16 * 256, 3584 + i // 16 * 256, 256, 256)
R = random.uniform
def shell(wall, floor=(.15, .13, .12), deep=3.2, sill=.0, frame=(.03, .03, .035), top=3.2):
    box(0, W, 0, H, deep, deep + .1, wall); box(0, W, -.1, 0, 0, deep, floor); box(0, W, top + .02, top + .1, 0, deep, wall); box(-.1, 0, 0, H, 0, deep, wall); box(W, W + .1, 0, H, 0, deep, wall)
    box(0, W, top, H, -.12, .05, frame); box(0, .14, 0, top, -.12, .1, frame); box(W - .14, W, 0, top, -.12, .1, frame)
    if sill: box(0, W, 0, sill, -.08, .1, frame)
def shelf(x0, x1, y, rows, colors, z0=.2, gap=.42, glow=0):
    for k in range(rows):
        z = z0 + k * gap; box(x0, x1, z - .03, z, y, y + .35, (.5, .5, .5)); x = x0 + .03
        while x < x1 - .1: w = R(.06, .16); box(x, x + w, z, z + R(.16, gap - .08), y + .03, y + .3, random.choice(colors), glow=glow); x += w + R(.005, .03)
BRIGHT = [(.8, .1, .08), (.9, .6, .1), (.1, .5, .2), (.1, .25, .7), (.85, .85, .8), (.9, .3, .5), (.95, .8, .2), (.05, .5, .6)]
WOOD, RED, WARM, COOL = (.16, .07, .03), (.55, .03, .02), (1, .62, .28), (.8, .92, 1)
def person(x, y, c, h=1.65): cyl(x, h * .42, y, .20, h * .84, c, "Z"); ball(x, h * .93, y, .12, (.03, .02, .02))
def noren(c, n=5, mark=None):
    for k in range(n): a = .3 + k * (W - .6) / n; box(a + .02, a + (W - .6) / n - .02, 2.15 + R(-.03, .03), 2.95, -.1 + R(-.03, .03), -.07 + R(0, .02), c, glow=.10)
def ramen():
    shell((.35, .2, .1)); noren(RED); box(.2, W - .2, 0, 1.0, .9, 1.4, WOOD); box(.1, W - .1, 1.0, 1.06, .75, 1.45, (.3, .14, .06)); shelf(.4, W - .4, 2.8, 4, [(.7, .68, .6), (.5, .1, .06), (.1, .14, .3)], 1.2, .4)
    for x in (.8, 1.8, 2.8, 3.8): cyl(x, .35, .4, .17, .7, (.25, .04, .03), "Z")
    person(2.2, .45, (.05, .06, .1), 1.4); person(3.9, 1.9, (.7, .7, .66)); [lamp(x, 2.7, 1.2, WARM, 65) for x in (1.2, 2.6, 4)]; sign(.4, W - .4, 3.25, 3.95, -.14, wide(10), 1.5); [ball(x, 2.55, -.35, .22, (1, .12, .04), 1.35, glow=2.2) for x in (.3, W - .3)]
def konbini():
    shell((.8, .82, .85), (.6, .6, .62), frame=(.5, .5, .5)); [shelf(.3, W - 1.7, y, 4, BRIGHT) for y in (1.2, 2.6)]; box(3.7, 5, 0, 1, 1.3, 1.8, (.7, .7, .7)); person(4.3, 2.1, (.1, .35, .6)); [box(.4, W - .4, 3.05, 3.1, y, y + .15, COOL, glow=9) for y in (.6, 1.6, 2.5)]
    lamp(2.6, 2.7, .7, COOL, 120); box(0, W, 3.25, 3.9, -.2, -.1, (.9, .95, .9), glow=1.5); box(0, W, 3.3, 3.45, -.22, -.2, (.05, .5, .25), glow=1.6); box(0, W, 3.7, 3.85, -.22, -.2, (.9, .3, .05), glow=1.6); sign(1.9, 3.3, 3.42, 3.76, -.24, wide(14), 1.2); [box(x, x + .05, 0, 3.2, -.06, .02, (.3, .3, .3)) for x in (1.7, 3.4)]
def shutter(vend=False):
    box(0, W, 0, H, .1, .2, (.05, .05, .055)); [box(.2, W - .2, .1 + k * .11, .1 + k * .11 + .085, .0, .08, (.13 + .02 * (k % 3), .14, .15), rough=.4, metal=.6) for k in range(27)]; box(0, W, 3.05, 3.5, -.25, .1, (.07, .07, .08)); box(1.6, 3.6, 3.62, 3.72, -.4, -.1, (.7, .7, .6), glow=3); lamp(2.6, 3.5, -.6, WARM, 14, .1)
    if not vend: [sign(x, x + w, z, z + w * r, -.004, px, .10) for x, w, z, r, px in ((.7, 1.9, .9, .5, wide(20)), (3.2, 1.1, 1.2, 1, square(8)))]
    if vend:
        for i, c in enumerate(((.7, .05, .04), (.75, .78, .8), (.04, .15, .5))):
            x = .35 + i * 1.5; box(x, x + 1.3, .05, 2.1, -.8, -.05, c); box(x + .08, x + 1.05, .95, 2.0, -.82, -.8, (.9, .97, 1), glow=2.6); [box(x + .13 + a * .15, x + .23 + a * .15, 1.02 + b * .33, 1.24 + b * .33, -.86, -.82, random.choice(BRIGHT), glow=.5) for a in range(6) for b in range(3)]; box(x + .2, x + 1, .2, .42, -.83, -.8, (.02, .02, .02)); lamp(x + .6, 1.4, -1.5, COOL, 14)
def izakaya():
    shell(WOOD, deep=2.5); [box(x, x + .05, 0, 3.2, -.05, .03, (.10, .045, .02)) for x in [k * .26 for k in range(21)] if not 1.9 < x < 3.3]; [box(0, W, z, z + .06, -.06, .04, (.10, .045, .02)) for z in (.9, 2.2)]
    box(.1, W - .1, .1, 3.1, .12, .14, (.95, .72, .42), glow=.55); box(1.95, 3.3, 0, 2.15, .05, .1, (.2, .1, .05)); [box(1.95 + k * .34, 2.25 + k * .34, 1.75, 2.5, -.14, -.12, (.05, .08, .25), glow=.12) for k in range(4)]
    [ball(.35 + k * .9, 2.75, -.45, .23, (1, .16, .05) if k % 2 else (1, .75, .45), 1.4, glow=2.4) for k in range(6)]; [lamp(x, 2.4, -.9, (1, .45, .18), 22) for x in (.8, 2.6, 4.4)]; sign(.8, W - .8, 3.25, 3.92, -.14, wide(17), 1.2); box(4.2, 4.9, 0, .8, -.7, -.3, (.25, .13, .05)); cyl(.6, .45, -.5, .22, .9, (.2, .28, .1), "Z")
def arcade():
    shell((.06, .03, .12), (.05, .04, .1))
    for r in range(2):
        for k in range(5): x = .3 + k * .95 + r * .3; box(x, x + .7, 0, 1.75, 1.0 + r, 1.6 + r, (.05, .05, .08)); c = random.choice([(.1, .8, 1), (1, .2, .6), (.5, .2, 1), (1, .7, .1), (.2, 1, .5)]); box(x + .08, x + .62, .95, 1.45, .98 + r, 1.0 + r, c, glow=4); box(x, x + .7, 1.55, 1.75, .97 + r, 1 + r, c, glow=2)
    person(1.6, .6, (.1, .1, .16)); person(3.4, .65, (.3, .06, .1), 1.6); [box(.2, W - .2, z, z + .05, -.1, -.05, c, glow=9) for z, c in ((3.1, (1, .15, .6)), (.1, (.1, .7, 1)))]; lamp(1.5, 2.8, .6, (1, .2, .7), 60); lamp(4, 2.8, .6, (.2, .5, 1), 70); sign(.5, W - .5, 3.22, 3.96, -.14, wide(33), 1.6)
def posters():
    box(0, W, 0, H, .1, .2, (.03, .02, .02)); box(.1, W - .1, .9, 3.3, .05, .1, (.25, .03, .02)); x = .2
    for i in (0, 4, 16, 6): sign(x, x + .55, 1.0, 3.2, .02, tall(i), .55); x += .6
    for k, i in enumerate((24, 38, 9, 45)): sign(x, x + 1.15 if k % 2 == 0 else x + 1.15, 1.0 + k * .56, 1.5 + k * .56, .02, wide(i), .5)
    for k, i in enumerate((19, 21, 23, 29)): sign(3.98, 4.9, 1.0 + k * .56, 1.5 + k * .56, .02, square(i), .5)
    box(0, W, 3.35, 3.5, -.7, .1, (.05, .05, .055)); [(cyl(x, 3.25, -.45, .1, .1, (1, .8, .5), "Z", glow=9), lamp(x, 3.1, -.5, WARM, 26, .08)) for x in (1, 2.6, 4.2)]; box(0, W, .0, .85, -.02, .1, (.045, .045, .05)); box(0, W, .82, .92, -.12, .1, (.12, .12, .12))
def flowers():
    shell((.12, .2, .14)); 
    for st in range(3): box(.2, W - .2, .3 + st * .5, .36 + st * .5, .1 + st * .5, .55 + st * .5, WOOD); [cyl(.45 + k * .55, .48 + st * .5, .3 + st * .5, .15, .24, (.3, .3, .3), 'Z') for k in range(8 if st else 0)]
    for k in range(230): st = random.randrange(3); x = .45 + random.randrange(8) * .55 + random.gauss(0, .12); ball(x, .72 + st * .5 + random.gauss(0, .07) - (.25 if not st else 0), .2 + st * .5 + R(-.12, .1), R(.04, .085), random.choice([(.8, .1, .2), (.9, .5, .6), (.9, .8, .2), (.6, .3, .8), (.95, .9, .9), (.05, .3, .08), (.08, .4, .1)]))
    [cyl(.4 + k * .6, .2, -.2, .18, .4, (.25, .27, .28), "Z", metal=.6) for k in range(8)]; person(4.2, 1.8, (.15, .3, .2)); [lamp(x, 2.8, .3, (.95, 1, .85), 70) for x in (1.4, 3.8)]; sign(.9, W - .9, 3.24, 3.94, -.14, wide(38), 1.4)
def laundry():
    shell((.55, .75, .8), (.4, .45, .5), frame=(.1, .25, .4))
    for r in range(2):
        for k in range(5): x, z = .7 + k * .95, .6 + r * 1.05; box(x - .45, x + .45, z - .5, z + .5, 1.6, 2.4, (.8, .83, .85)); cyl(x, z, 1.58, .33, .06, (.3, .33, .36), metal=.7); cyl(x, z, 1.54, .26, .06, (.04, .08, .12), rough=.1); box(x + .15, x + .35, z + .38, z + .44, 1.57, 1.6, (.2, 1, .5), glow=3)
    box(.8, 3.4, .4, .5, .6, 1, (.6, .3, .1)); person(1.5, .9, (.2, .2, .28), 1.3); [box(.4, W - .4, 3.08, 3.13, y, y + .12, COOL, glow=8) for y in (.8, 1.8)]; lamp(2.6, 2.7, .7, COOL, 110); sign(.9, W - .9, 3.24, 3.94, -.14, wide(35), 1.4)
def books():
    shell((.2, .11, .06), sill=.5); [shelf(.2, W - .2, y, 6, [(.4, .1, .06), (.6, .5, .3), (.1, .2, .2), (.05, .08, .2), (.7, .6, .45), (.3, .25, .1)], .55, .4) for y in (2.6,)]; [shelf(a, a + 1.3, .5, 2, BRIGHT, .6, .4) for a in (.3, 3.5)]; person(2.4, 1.4, (.25, .15, .1)); [(ball(x, 2.5, .8, .13, (1, .75, .4), glow=9), lamp(x, 2.4, .8, WARM, 45)) for x in (1.2, 2.6, 4)]; [box(x, x + .06, .5, 3.2, -.06, .02, (.06, .03, .02)) for x in (1.75, 3.4)]; sign(.9, W - .9, 3.24, 3.94, -.14, wide(43), .9)
def back():
    box(0, W, 0, H, .1, .2, (.055, .05, .05)); [box((k % 8) * .66 + (r % 2) * .33 - .3, (k % 8) * .66 + (r % 2) * .33 + .32, r * .25, r * .25 + .23, .06, .1, (R(.05, .10), R(.04, .06), R(.035, .05))) for r in range(16) for k in range(9)]
    box(1.9, 2.95, 0, 2.2, .02, .08, (.12, .13, .14), metal=.6, rough=.4); box(2.75, 2.85, 1, 1.1, -.04, .02, (.5, .5, .5)); [cyl(x, 2, -.12, r, 4, c, "Z", metal=.5) for x, r, c in ((.4, .09, (.2, .1, .06)), (.65, .05, (.15, .15, .16)), (4.7, .12, (.12, .12, .13)))]; box(3.3, 4.2, 2.4, 3.05, -.45, .0, (.45, .45, .42)); cyl(3.62, 2.72, -.47, .25, .04, (.03, .03, .03)); box(.95, 1.6, 1.0, 1.7, -.2, .05, (.25, .27, .27)); box(2.1, 2.75, 2.42, 2.55, -.2, .05, (1, .5, .2), glow=6); lamp(2.4, 2.3, -.6, (1, .55, .25), 16, .1); cyl(.95, .4, -.5, .28, .8, (.1, .2, .3), "Z"); box(3.4, 4.3, 0, .55, -.6, -.1, (.2, .22, .1)); sign(3.35, 4.25, 1.2, 1.65, .0, wide(22), .5)
def bar():
    shell((.05, .02, .06), (.04, .03, .05)); box(.3, W - .3, 0, 1.05, 1.2, 1.7, (.04, .03, .05)); box(.3, W - .3, .98, 1.02, 1.16, 1.2, (1, .2, .7), glow=8); [shelf(.5, W - .5, 2.8, 3, [(.6, .3, .05), (.1, .5, .3), (.7, .7, .6), (.5, .1, .1), (.1, .3, .6)], 1.3, .5, .4) for _ in (0,)]; box(.4, W - .4, 1.15, 1.2, 2.95, 3, (.3, .4, 1), glow=10)
    person(1.4, .8, (.12, .12, .2), 1.5); person(2.1, .85, (.35, .1, .15), 1.45); person(3.6, 2.2, (.05, .05, .06)); lamp(1.5, 2.6, .8, (1, .25, .7), 35); lamp(4, 2.4, 1.5, (.35, .4, 1), 45); [box(x, x + .06, 0, 3.2, -.06, .02, (.02, .02, .02)) for x in (1.7, 3.5)]; sign(.7, W - .7, 3.24, 3.94, -.14, wide(37), 1.6); sign(3.7, 4.9, 1.3, 2.5, -.02, square(5), 1.5)
SHOPS = [ramen, konbini, shutter, izakaya, arcade, posters, flowers, laundry, books, lambda: shutter(True), back, bar]
for n in WHICH:
    random.seed(n + 5); reset(); SHOPS[n](); sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "METAL"; pr.get_devices(); [setattr(d, "use", True) for d in pr.devices]; sc.cycles.device = "GPU"
    except Exception as e: print("CPU", e)
    c = bpy.data.cameras.new("c"); c.type = "PERSP"; c.lens = 36 * 14 / W; o = bpy.data.objects.new("c", c); o.location = (W / 2, -14, H / 2); o.rotation_euler = (math.pi / 2, 0, 0); bpy.context.collection.objects.link(o); sc.camera = o
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.02, .04, .06, 1); lamp(1, 5, -6, (.3, .7, 1), 120, 2); lamp(4.5, 4.5, -5, (1, .3, .6), 60, 2)
    sc.render.resolution_x, sc.render.resolution_y = 640, 492; sc.view_settings.view_transform = "Standard"; sc.render.filepath = f"{OUT}/shop_{n:02d}.png"; bpy.ops.render.render(write_still=True); print("SHOP", n, flush=True)
