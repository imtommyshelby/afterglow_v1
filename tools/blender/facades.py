# Models four building facades out of real geometry, then renders each one into tiling textures:
# color, normal (surface direction) and orm (R = glass, G = roughness, B = metal).
# Run: Blender --background --factory-startup --python tools/blender/facades.py -- <output folder> [style]
import bpy, sys, random, os
import numpy as np

OUT = sys.argv[sys.argv.index("--") + 1]
ONLY = sys.argv[sys.argv.index("--") + 2:]
COLS, ROWS, CW, CH = 16, 16, 1.3, 3.2
W, H = COLS * CW, ROWS * CH
boxes = []

# x = across, z = up, out = how far it sticks out of the wall. Each box: centre, size, color, glass, rough, metal
def box(x0, x1, z0, z1, o0, o1, col, glass=0.0, rough=0.7, metal=0.0):
    boxes.append((x0, x1, z0, z1, o0, o1, col, glass, rough, metal))

def tint(c, amount=0.12):
    k = 1.0 + random.uniform(-amount, amount)
    return tuple(max(0.0, v * k) for v in c)

GLASS = (0.012, 0.016, 0.022)
def pane(x0, x1, z0, z1, o):
    box(x0, x1, z0, z1, o - 0.05, o, tint(GLASS, 0.3), 1.0, 0.08, 0.0)

def pipe(x, z0, z1, r, out, col):
    box(x - r, x + r, z0, z1, 0.0, out + r, col, 0, 0.45, 0.7)
    box(x - r * 0.55, x + r * 0.55, z0, z1, 0.0, out + r * 1.35, col, 0, 0.4, 0.7)
    for k in range(int((z1 - z0) / 1.6)):
        z = z0 + 0.8 + k * 1.6
        box(x - r * 1.5, x + r * 1.5, z - 0.05, z + 0.05, 0.0, out + r * 1.6, tint((0.05, 0.05, 0.055)), 0, 0.6, 0.6)

def ac(x, z, o=0.0):
    c = tint((0.20, 0.20, 0.19), 0.3)
    box(x, x + 0.85, z, z + 0.62, o, o + 0.38, c, 0, 0.6, 0.2)
    box(x + 0.08, x + 0.56, z + 0.07, z + 0.55, o + 0.38, o + 0.4, (0.02, 0.02, 0.02), 0, 0.8, 0)
    for k in range(5): box(x + 0.08, x + 0.56, z + 0.10 + k * 0.1, z + 0.12 + k * 0.1, o + 0.4, o + 0.42, c, 0, 0.6, 0.3)
    box(x + 0.62, x + 0.8, z + 0.1, z + 0.5, o + 0.38, o + 0.39, tint((0.12, 0.12, 0.12)), 0, 0.6, 0.2)
    box(x + 0.05, x + 0.8, z - 0.08, z - 0.03, 0, o + 0.36, (0.05, 0.05, 0.05), 0, 0.7, 0.6)

def grille(x0, x1, z0, z1, o, col, pitch=0.16):
    box(x0, x1, z0, z1, o - 0.12, o - 0.08, (0.008, 0.008, 0.01), 0, 0.9, 0)
    n = int((z1 - z0) / pitch)
    for k in range(n):
        z = z0 + (k + 0.3) * (z1 - z0) / n
        box(x0, x1, z, z + pitch * 0.42, o - 0.08, o, col, 0, 0.5, 0.7)

def office():
    frame, slab = (0.055, 0.06, 0.07), (0.075, 0.08, 0.09)
    for r in range(ROWS):
        z = r * CH
        plant = r % 8 == 7
        box(0, W, z, z + 0.16, 0, 0.30, tint(slab), 0, 0.5, 0.3)
        box(0, W, z + 0.16, z + 0.62, 0, 0.10, tint(frame), 0, 0.45, 0.5)
        for c in range(COLS):
            x = c * CW
            if plant:
                grille(x + 0.06, x + CW - 0.06, z + 0.7, z + CH - 0.2, 0.2, tint((0.07, 0.075, 0.08)))
                continue
            if random.random() < 0.05:
                box(x + 0.05, x + CW - 0.05, z + 0.62, z + CH - 0.25, 0, 0.12, tint((0.10, 0.11, 0.12), 0.4), 0, 0.4, 0.5)
            else:
                pane(x + 0.05, x + CW - 0.05, z + 0.62, z + CH - 0.25, 0.0)
                if random.random() < 0.3:
                    box(x + 0.05, x + CW - 0.05, z + 1.95, z + 2.0, 0, 0.06, frame, 0, 0.4, 0.6)
        box(0, W, z + CH - 0.25, z + CH, 0, 0.12, tint(frame), 0, 0.5, 0.4)
    for c in range(COLS):
        x = c * CW
        big = c % 4 == 0
        box(x - (0.22 if big else 0.05), x + (0.22 if big else 0.05), 0, H, 0, 0.42 if big else 0.17, tint(slab if big else frame), 0, 0.45, 0.5)

def homes():
    wall = (0.16, 0.155, 0.15)
    for r in range(ROWS):
        z = r * CH
        c = 0
        while c < COLS:
            x = c * CW
            wide = 2 if c < COLS - 1 and random.random() < 0.45 else 1
            w = wide * CW
            col = tint(wall, 0.18)
            top, sill = z + CH - 0.62, z + (0.25 if wide == 2 else 1.0)
            box(x, x + 0.16, z, z + CH, -0.3, 0, col, 0, 0.85)
            box(x + w - 0.16, x + w, z, z + CH, -0.3, 0, col, 0, 0.85)
            box(x, x + w, top, z + CH, -0.3, 0, col, 0, 0.85)
            box(x, x + w, z, sill, -0.3, 0, col, 0, 0.85)
            pane(x + 0.16, x + w - 0.16, sill, top, -0.22)
            for k in range(1, wide * 2):
                mx = x + 0.16 + (w - 0.32) * k / (wide * 2)
                box(mx - 0.025, mx + 0.025, sill, top, -0.22, -0.16, (0.11, 0.11, 0.11), 0, 0.5, 0.6)
            if wide == 2:
                box(x + 0.02, x + w - 0.02, z, z + 0.18, 0, 1.0, tint(wall), 0, 0.8)
                kind = random.random()
                if kind < 0.5:
                    box(x + 0.04, x + w - 0.04, z + 0.18, z + 1.15, 0.93, 0.98, tint((0.12, 0.12, 0.12), 0.4), 0, 0.6, 0.1)
                else:
                    for k in range(18):
                        bx = x + 0.06 + k * (w - 0.12) / 17
                        box(bx - 0.015, bx + 0.015, z + 0.18, z + 1.15, 0.94, 0.97, (0.05, 0.05, 0.055), 0, 0.5, 0.7)
                box(x + 0.02, x + w - 0.02, z + 1.12, z + 1.2, 0.9, 1.0, (0.06, 0.06, 0.065), 0, 0.4, 0.7)
                if random.random() < 0.6: ac(x + random.uniform(0.2, w - 1.1), z + 0.2, 0.25)
                if random.random() < 0.35:
                    for k in range(4):
                        cx = x + 0.3 + k * 0.5
                        box(cx, cx + 0.36, z + 1.35, z + 1.35 + random.uniform(0.5, 0.8), 0.6, 0.64, random.choice([(0.20, 0.05, 0.06), (0.06, 0.10, 0.20), (0.25, 0.24, 0.22), (0.05, 0.15, 0.14)]), 0, 0.95)
            else:
                box(x + 0.1, x + w - 0.1, sill - 0.08, sill, 0, 0.14, (0.12, 0.12, 0.12), 0, 0.7)
                if random.random() < 0.45: ac(x + 0.2, z + 0.22)
            c += wide
        box(0, W, z - 0.04, z + 0.04, 0, 0.07, tint(wall, 0.1), 0, 0.85)
    for c in (0, 5, 11):
        for k in range(random.randint(2, 4)):
            pipe(c * CW + 0.05 + k * 0.2, 0, H, random.choice([0.05, 0.07, 0.09]), 0.12, tint((0.10, 0.085, 0.075), 0.4))

def works():
    metal = (0.085, 0.085, 0.095)
    for r in range(0, ROWS, 2):
        for c in range(0, COLS, 4):
            x, z = c * CW, r * CH
            col = tint(metal, 0.35)
            depth = random.choice([0.0, 0.0, 0.25, 0.5])
            kind = random.random()
            box(x + 0.04, x + 4 * CW - 0.04, z + 0.04, z + 2 * CH - 0.04, -0.3, depth, col, 0, 0.5, 0.6)
            if kind < 0.4:
                for k in range(26):
                    rx = x + 0.1 + k * (4 * CW - 0.2) / 26
                    box(rx, rx + 0.1, z + 0.12, z + 2 * CH - 0.12, depth, depth + 0.07, col, 0, 0.45, 0.7)
            elif kind < 0.6:
                grille(x + 0.4, x + 4 * CW - 0.4, z + 0.5, z + 2 * CH - 0.6, depth + 0.2, tint((0.06, 0.06, 0.065)), 0.22)
            else:
                for k in range(4):
                    box(x + 0.15 + k * 1.28, x + 1.3 + k * 1.28, z + 0.2, z + 3.0, depth, depth + 0.05, tint(col, 0.3), 0, 0.5, 0.5)
                    if random.random() < 0.7:
                        box(x + k * CW + 0.12, x + k * CW + CW - 0.12, z + CH + 0.9, z + CH + 2.45, depth, depth + 0.12, (0.05, 0.05, 0.055), 0, 0.4, 0.7)
                        pane(x + k * CW + 0.22, x + k * CW + CW - 0.22, z + CH + 1.0, z + CH + 2.35, depth + 0.14)
            for k in range(random.randint(0, 3)):
                bx, bz = x + random.uniform(0.2, 4.2), z + random.uniform(0.3, 5.0)
                box(bx, bx + random.uniform(0.3, 0.8), bz, bz + random.uniform(0.3, 1.0), depth, depth + 0.35, tint((0.13, 0.12, 0.10), 0.4), 0, 0.5, 0.5)
    for c in (2, 8, 13):
        for k in range(random.randint(3, 6)):
            pipe(c * CW + k * 0.26, 0, H, random.choice([0.06, 0.09, 0.12]), 0.55, tint((0.12, 0.09, 0.075), 0.5))
    for r in (3, 9, 14):
        for k in range(3):
            z = r * CH + k * 0.3
            box(0, W, z, z + 0.18, 0, 0.75, tint((0.09, 0.08, 0.08), 0.4), 0, 0.4, 0.7)
    x = 10.4 * CW
    for s in (0, 0.5): box(x + s, x + s + 0.05, 0, H, 0.6, 0.66, (0.1, 0.1, 0.1), 0, 0.5, 0.7)
    for k in range(int(H / 0.32)): box(x, x + 0.55, k * 0.32, k * 0.32 + 0.04, 0.61, 0.65, (0.1, 0.1, 0.1), 0, 0.5, 0.7)

def louvre():
    dark = (0.04, 0.044, 0.055)
    for r in range(ROWS):
        z = r * CH
        open_floor = r % 5 == 2
        pane(0, W, z + 0.9, z + (2.6 if open_floor else 1.6), 0.0)
        for c in range(COLS):
            box(c * CW - 0.04, c * CW + 0.04, z, z + CH, 0, 0.12, dark, 0, 0.4, 0.7)
        box(0, W, z, z + 0.9, -0.1, 0.12, tint(dark, 0.3), 0, 0.45, 0.6)
        if not open_floor:
            for k in range(6):
                s = z + 1.65 + k * 0.26
                box(0, W, s, s + 0.10, 0, 0.42, tint(dark, 0.25), 0, 0.35, 0.8)
        box(0, W, z - 0.07, z + 0.07, 0, 0.62, tint((0.06, 0.065, 0.075)), 0, 0.35, 0.8)
        for c in range(0, COLS, 4):
            if random.random() < 0.3:
                box(c * CW + 0.1, (c + 3) * CW, z + 0.1, z + CH - 0.1, 0.1, 0.55, tint((0.07, 0.07, 0.085), 0.4), 0, 0.3, 0.6)
    for c in (0, 8):
        box(c * CW - 0.5, c * CW + 0.5, 0, H, 0, 0.95, tint((0.05, 0.053, 0.065)), 0, 0.35, 0.7)
        box(c * CW - 0.12, c * CW + 0.12, 0, H, 0.95, 1.05, tint((0.09, 0.09, 0.1)), 0, 0.3, 0.8)

def build():
    v, f, att = [], [], []
    for (x0, x1, z0, z1, o0, o1, col, g, ro, me) in boxes:
        b = len(v)
        for x in (x0, x1):
            for o in (o0, o1):
                for z in (z0, z1):
                    v.append((x, -o, z))
        # corners: 0 x0o0z0, 1 x0o0z1, 2 x0o1z0, 3 x0o1z1, 4 x1o0z0, 5 x1o0z1, 6 x1o1z0, 7 x1o1z1
        for q in ((2, 6, 7, 3), (0, 2, 3, 1), (6, 4, 5, 7), (3, 7, 5, 1), (0, 4, 6, 2)):
            f.append([b + i for i in q]); att.append((col, (g, ro, me)))
    m = bpy.data.meshes.new("facade"); m.from_pydata(v, [], f)
    for name, idx in (("alb", 0), ("orm", 1)):
        a = m.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
        data = np.array([list(t[idx]) + [1.0] for t in att for _ in range(4)], dtype=np.float32)
        a.data.foreach_set("color", data.ravel())
    m.validate()
    return m

def material(kind):
    mt = bpy.data.materials.new(kind); mt.use_nodes = True
    n, l = mt.node_tree.nodes, mt.node_tree.links; n.clear()
    out, em = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeEmission")
    l.new(em.outputs[0], out.inputs[0])
    if kind == "normal":
        bev = n.new("ShaderNodeBevel"); bev.samples = 4; bev.inputs["Radius"].default_value = 0.025
        sep, comb = n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeCombineXYZ")
        l.new(bev.outputs[0], sep.inputs[0])
        for src, dst, sign in (("X", "X", 0.5), ("Z", "Y", 0.5), ("Y", "Z", -0.5)):
            ma = n.new("ShaderNodeMath"); ma.operation = "MULTIPLY_ADD"
            ma.inputs[1].default_value = sign; ma.inputs[2].default_value = 0.5
            l.new(sep.outputs[src], ma.inputs[0]); l.new(ma.outputs[0], comb.inputs[dst])
        l.new(comb.outputs[0], em.inputs[0])
    else:
        at = n.new("ShaderNodeAttribute"); at.attribute_name = "alb" if kind == "color" else "orm"
        if kind == "color":
            ao = n.new("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = 0.9
            l.new(at.outputs["Color"], ao.inputs["Color"])
            mix = n.new("ShaderNodeVectorMath"); mix.operation = "MULTIPLY"
            l.new(ao.outputs["Color"], mix.inputs[0]); l.new(ao.outputs["AO"], mix.inputs[1])
            l.new(mix.outputs[0], em.inputs[0])
        else:
            l.new(at.outputs["Color"], em.inputs[0])
    return mt

STYLES = {"office": office, "homes": homes, "works": works, "louvre": louvre}
for i, (name, make) in enumerate(STYLES.items()):
    if ONLY and name not in ONLY: continue
    random.seed(40 + i); boxes.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make()
    box(0, W, 0, H, -0.5, -0.4, (0.01, 0.01, 0.013), 0, 0.9)  # nothing shows through the gaps
    mesh = build()
    # Copies all around, so shadows and overhangs carry across the edges and the tile repeats cleanly
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            o = bpy.data.objects.new("tile", mesh); o.location = (dx * W, 0, dz * H); bpy.context.collection.objects.link(o)
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.use_denoising = False
    s.cycles.max_bounces = 0; s.cycles.pixel_filter_type = "BOX"
    try:
        p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "METAL"; p.get_devices()
        for d in p.devices: d.use = True
        s.cycles.device = "GPU"
    except Exception as e: print("CPU render", e)
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = H
    co = bpy.data.objects.new("c", cam); co.location = (W / 2, -20, H / 2); co.rotation_euler = (1.5707963, 0, 0)
    bpy.context.collection.objects.link(co); s.camera = co
    s.render.resolution_x, s.render.resolution_y = 1024, round(1024 * H / W)
    s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGB"; s.render.image_settings.compression = 15
    for kind in ("color", "normal", "orm"):
        mesh.materials.clear(); mesh.materials.append(material(kind))
        s.view_settings.view_transform = "Standard" if kind == "color" else "Raw"
        s.cycles.samples = {"color": 16, "normal": 4, "orm": 4}[kind]
        s.render.filepath = os.path.join(OUT, f"{name}_{kind}.png"); bpy.ops.render.render(write_still=True)
    print("FACADE", name, len(boxes), "parts")
