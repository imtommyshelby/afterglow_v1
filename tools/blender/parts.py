# Models the building parts used all over the city and saves them as one file, city/models/parts.glb.
# Vertex color = surface color. Vertex alpha: 1 = plain, 0.7 = polished paint or glass, 0 = glows.
# Run: Blender --background --factory-startup --python tools/blender/parts.py -- city/models/parts.glb
import bpy, bmesh, sys, math, random
from mathutils import Matrix, Vector
random.seed(12)
STEEL, DARK, PALE, RUST = (.10, .105, .115), (.028, .03, .036), (.22, .22, .215), (.13, .085, .06)
RED, CYAN, WHITE, AMBER = (1, .05, .03), (.2, .85, 1), (.85, .95, 1), (1, .55, .2)

class Part:
    def __init__(s, name): s.name, s.bm = name, bmesh.new(); s.col = s.bm.loops.layers.float_color.new("Col")
    def paint(s, faces, c, glow, vary=.15):
        k = 1 if glow else 1 + random.uniform(-vary, vary)
        for f in faces:
            for l in f.loops: l[s.col] = (c[0] * k, c[1] * k, c[2] * k, 0.0 if glow else 1.0)
    def box(s, c, size, col=STEEL, glow=False, bevel=0.0, rot=None):
        m = Matrix.Translation(c) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((*size, 1))
        v = bmesh.ops.create_cube(s.bm, size=1, matrix=m)["verts"]
        if bevel:
            e = list({e for x in v for e in x.link_edges})
            r = bmesh.ops.bevel(s.bm, geom=e, offset=bevel, segments=1, affect="EDGES")
            v = r["verts"]; faces = {f for x in v for f in x.link_faces}
        else: faces = {f for x in v for f in x.link_faces}
        s.paint(faces, col, glow)
    def tube(s, a, b, r, col=STEEL, glow=False, seg=8, r2=None):
        a, b = Vector(a), Vector(b); d = b - a
        m = Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        v = bmesh.ops.create_cone(s.bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=d.length, matrix=m)["verts"]
        faces = {f for x in v for f in x.link_faces}; s.paint(faces, col, glow)
        for f in faces:
            if len(f.verts) == 4 and seg > 6: f.smooth = True
    def prism(s, pts, z0, z1, col):
        lo = [s.bm.verts.new((x, y, z0)) for x, y in pts]; hi = [s.bm.verts.new((x, y, z1)) for x, y in pts]; n = len(pts)
        fs = [s.bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i])) for i in range(n)] + [s.bm.faces.new(hi), s.bm.faces.new(lo[::-1])]
        s.paint(fs, col, False, 0)
    def done(s):
        me = bpy.data.meshes.new(s.name); s.bm.normal_update(); s.bm.to_mesh(me); s.bm.free()
        me.color_attributes.active_color = me.color_attributes["Col"]
        o = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(o); me.materials.append(MAT)

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = bpy.data.materials.new("part"); MAT.use_nodes = True
nt = MAT.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
nt.links.new(vc.outputs[0], next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])

# Tower outlines, 1 x 1 x 1 so the game can stretch them. Blender's Z is up.
def outline(name, pts): p = Part(name); p.prism(pts, 0, 1, (1, 1, 1)); p.done()
def notch(a, d): return [(-.5+a,-.5),(.5-a,-.5),(.5-a,-.5+d),(.5,-.5+d),(.5,.5-d),(.5-a,.5-d),(.5-a,.5),(-.5+a,.5),(-.5+a,.5-d),(-.5,.5-d),(-.5,-.5+d),(-.5+a,-.5+d)]
outline("shaft_notch", notch(.13, .10))
outline("shaft_chamfer", [(-.5+.16,-.5),(.5-.16,-.5),(.5,-.5+.16),(.5,.5-.16),(.5-.16,.5),(-.5+.16,.5),(-.5,.5-.16),(-.5,-.5+.16)])
g, d = .10, .14   # deep slot down the middle of the front and back
outline("shaft_slot", [(-.5,-.5),(-g,-.5),(-g,-.5+d),(g,-.5+d),(g,-.5),(.5,-.5),(.5,.5),(g,.5),(g,.5-d),(-g,.5-d),(-g,.5),(-.5,.5)])
outline("shaft_step", [(-.5,-.5),(.18,-.5),(.18,-.36),(.36,-.36),(.36,-.2),(.5,-.2),(.5,.5),(-.5,.5)])

def railing(p, x0, x1, y0, y1, z, h=1.1):
    for (a, b) in (((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))):
        for k in (.5, 1): p.tube((*a, z+h*k), (*b, z+h*k), .035, STEEL, seg=5)
        n = max(1, int(math.dist(a, b) / 1.6))
        for i in range(n): p.tube((a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n, z), (a[0]+(b[0]-a[0])*i/n, a[1]+(b[1]-a[1])*i/n, z+h), .03, STEEL, seg=4)

def chiller(p, x, y, z, w=2.6, l=3.6, h=2.0):
    p.box((x, y, z+h/2+.25), (w, l, h), PALE, bevel=.05)
    for k in range(9): p.box((x, y-l/2-.03, z+.6+k*h/11), (w*.86, .05, .07), DARK)
    for k in range(9): p.box((x-w/2-.03, y, z+.6+k*h/11), (.05, l*.86, .07), DARK)
    for k in (-1, 1):
        p.tube((x, y+k*l*.24, z+h+.2), (x, y+k*l*.24, z+h+.55), .78, STEEL, seg=16); p.tube((x, y+k*l*.24, z+h+.5), (x, y+k*l*.24, z+h+.57), .66, DARK, seg=16)
    for sx in (-1, 1): p.box((x+sx*w*.4, y, z+.12), (.15, l, .25), DARK)

def duct(p, pts, w=.7):
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b); d = b - a; p.box((a+b)/2, (abs(d.x)+w, abs(d.y)+w, abs(d.z)+w), (.17,.175,.18), bevel=.03)
        n = int(d.length / 1.5)
        for i in range(1, n): c = a + d * i / n; p.box(c, tuple(w*1.12 if abs(d[j]) < .01 else .08 for j in range(3)), STEEL)

# Three rooftops, each 12 x 12 metres
p = Part("roof_a"); p.box((0,0,.3),(12,12,.6),(.07,.07,.075))
for s in (-1,1): p.box((s*5.85,0,1.0),(.3,12,1.1),(.11,.11,.115)); p.box((0,s*5.85,1.0),(12,.3,1.1),(.11,.11,.115))
for x, y in ((-3.6,-3),(-.6,-3),(2.4,-3)): chiller(p, x, y, .6)
p.box((3.2,3,2.4),(3.6,3.4,3.6),(.13,.13,.13),bevel=.06); p.box((3.2,1.26,1.8),(1,.06,2.1),DARK); p.box((3.2,1.2,3.1),(.7,.1,.14),AMBER,True)
duct(p, [(-3.6,-1,1.4),(-3.6,3.6,1.4),(1,3.6,1.4),(1,3.6,4)]); duct(p, [(-.6,-1,1.2),(-.6,1.6,1.2),(-5,1.6,1.2)],.5)
for k in range(5): p.tube((-5.2+k*.28,-5,.9),(-5.2+k*.28,5,.9),.08,RUST)
p.tube((4.6,4.2,4),(4.6,4.2,9.5),.06,STEEL); p.box((4.6,4.2,9.6),(.16,.16,.2),RED,True); railing(p,1.5,4.9,1.4,4.6,4.2); p.done()

p = Part("roof_b"); p.box((0,0,.3),(12,12,.6),(.07,.07,.075))
for s in (-1,1): p.box((s*5.85,0,.9),(.3,12,.8),(.1,.1,.105)); p.box((0,s*5.85,.9),(12,.3,.8),(.1,.1,.105))
for x, y in ((-3,2.4),(-3,-2)):
    for a, b in ((-1,-1),(1,-1),(1,1),(-1,1)): p.tube((x+a*1.1,y+b*1.1,.6),(x+a*1.1,y+b*1.1,2.6),.09,STEEL)
    p.tube((x,y,2.6),(x,y,5.6),1.75,(.15,.14,.13),seg=20); p.tube((x,y,5.6),(x,y,6.3),1.8,(.12,.115,.11),seg=20,r2=.2)
    for z in (3.2,4.1,5.0): p.tube((x,y,z),(x,y,z+.1),1.8,STEEL,seg=20)
for k in range(3): chiller(p, 3.4, -3.8+k*3.9, .6, 2.2, 3.0, 1.5)
for x, y, r in ((.6,4.2,.9),(1.2,-4.6,.7)):
    p.tube((x,y,.6),(x,y,2.4),.07); p.tube((x,y,2.4),(x-.5,y-.6,2.9),r,PALE,seg=16,r2=r*.3)
for x, h in ((-5,11),(-4.6,8),(5,13)): p.tube((x,5,.6),(x,5,h),.05,STEEL,seg=5); p.box((x,5,h),(.14,.14,.18),RED,True)
p.done()

p = Part("roof_c"); p.box((0,0,1.6),(12,12,3.2),(.085,.09,.1),bevel=.12)
for k in range(14): p.box((-5.2+k*.8,-6.05,1.7),(.18,.18,2.5),STEEL)
for k in range(14): p.box((-6.05,-5.2+k*.8,1.7),(.18,.18,2.5),STEEL)
p.box((0,.4,5),(8,7.4,3.6),(.07,.075,.085),bevel=.1); p.box((0,.4,6.95),(8.5,7.9,.3),STEEL)
for x in (-2.4,0,2.4): p.tube((x,.4,7.1),(x,.4,7.9),1.05,PALE,seg=18); p.tube((x,.4,7.8),(x,.4,7.92),.9,DARK,seg=18)
railing(p,-5.8,5.8,-5.8,5.8,3.2)
for a in (0,1,2,3): p.tube((3+(a%2)*1.2,2+(a//2)*1.2,7),(3.5+(a%2)*.25,2.5+(a//2)*.25,20),.06,STEEL,seg=4)
for k in range(9):
    z, w = 7.5+k*1.35, .62-.048*k; c = 3.62
    for q in (((-1,-1),(1,1)),((1,-1),(-1,1))): p.tube((c+q[0][0]*w,2.62+q[0][1]*w,z),(c+q[1][0]*w,2.62+q[1][1]*w,z+1.2),.035,STEEL,seg=4)
p.box((3.62,2.62,20.2),(.25,.25,.3),RED,True); p.box((3.62,2.62,13.8),(.2,.2,.22),RED,True); p.done()

# Wall parts. The wall is behind them (Y = 0), they stick out towards -Y.
p = Part("pipes")
for x, r in ((-.9,.16),(-.45,.10),(-.1,.10),(.35,.20),(.85,.07),(1.05,.07)):
    c = random.choice((RUST, STEEL, (.09,.07,.09))); p.tube((x,-.35,0),(x,-.35,12),r,c,seg=10)
    for z in (1.5,4.5,7.5,10.5): p.tube((x,-.35,z),(x,-.35,z+.18),r*1.35,DARK,seg=10)
for z in (1.6,4.6,7.6,10.6): p.box((.05,-.2,z),(2.5,.35,.12),STEEL)
p.box((-.3,-.45,6.2),(.7,.5,1.0),PALE,bevel=.04); p.tube((.35,-.35,3.2),(1.6,-.35,3.2),.14,RUST); p.done()

p = Part("aircon")
for r in range(4):
    for c in range(2):
        if random.random() < .15: continue
        x, z = -.6+c*1.2+random.uniform(-.1,.1), r*1.9+random.uniform(-.15,.15)
        p.box((x,-.35,z+.35),(.95,.5,.7),PALE,bevel=.03); p.tube((x-.15,-.6,z+.35),(x-.15,-.63,z+.35),.27,DARK,seg=14); p.box((x,-.3,z-.04),(1.0,.6,.05),DARK)
        p.tube((x+.4,-.25,z),(x+.4,-.12,z-1.2),.03,(.15,.15,.15),seg=5)
p.done()

p = Part("catwalk"); p.box((0,-.75,0),(12,1.5,.14),STEEL)
for k in range(9): p.box((-6+k*1.5,-.7,-.35),(.09,1.4,.09),DARK); p.tube((-6+k*1.5,-.05,-1.3),(-6+k*1.5,-1.4,-.1),.04,DARK,seg=4)
for h in (.55,1.1): p.tube((-6,-1.45,h),(6,-1.45,h),.03,STEEL,seg=5)
for k in range(11): p.tube((-6+k*1.2,-1.45,0),(-6+k*1.2,-1.45,1.1),.025,STEEL,seg=4)
for k in range(3): p.box((-4+k*4,-.2,2.3),(.9,.12,.1),WHITE,True)
p.done()

p = Part("vent"); p.box((0,-.5,1.8),(3.8,1.0,3.6),(.10,.10,.11),bevel=.06); p.tube((0,-.98,1.8),(0,-1.2,1.8),1.55,STEEL,seg=24); p.tube((0,-1.1,1.8),(0,-1.23,1.8),1.35,DARK,seg=24)
for a in range(6): q=a*math.pi/3; p.box((math.cos(q)*.68,-1.24,1.8+math.sin(q)*.68),(1.25,.04,.34),STEEL,rot=Matrix.Rotation(-q,3,"Y"))
for k in range(5): p.tube((-1.5+k*.75,-1.3,.3),(-1.5+k*.75,-1.3,3.3),.025,STEEL,seg=4)
p.done()

p = Part("fins")   # a crown of thin fins, 12 wide
for k in range(25): p.box((-6+k*.5,-.35,1.6),(.12,.7,3.2),STEEL)
p.box((0,-.35,3.3),(12.4,.9,.2),DARK); p.box((0,-.35,-.05),(12.4,.9,.2),DARK); p.box((0,-.72,3.3),(12.4,.05,.07),CYAN,True); p.done()

# Enclosed walkway, 10 metres long
p = Part("bridge"); p.box((0,0,0),(10,4,.5),DARK); p.box((0,0,3.7),(10,4.3,.35),STEEL)
for s in (-1,1):
    for k in range(6): p.box((-5+k*2,s*1.95,1.9),(.18,.18,3.4),STEEL)
    for k in range(5): p.tube((-5+k*2,s*2.02,.3 if k%2 else 3.5),(-3+k*2,s*2.02,3.5 if k%2 else .3),.06,STEEL,seg=5)
    p.box((0,s*1.9,.85),(10,.08,1.1),(.09,.09,.1)); p.box((0,s*2.1,-.1),(10,.06,.08),CYAN,True)
    for k in range(4): p.tube((-5,s*(.4+k*.35),-.42),(5,s*(.4+k*.35),-.42),.09,RUST,seg=6)
for k in range(5): p.box((-4+k*2,0,3.48),(1.1,.3,.06),AMBER if k%2 else WHITE,True)
p.done()

# Flying car, nose towards +X
p = Part("car"); p.box((0,0,.45),(4.7,2.0,.55),(.03,.035,.05),bevel=.18); p.box((-.25,0,.92),(2.3,1.6,.6),(.012,.015,.02),bevel=.25)
for s in (-1,1):
    p.box((-1.3,s*1.05,.35),(1.6,.35,.45),STEEL,bevel=.1); p.box((1.4,s*1.0,.32),(1.1,.3,.38),STEEL,bevel=.1); p.box((2.33,s*.68,.5),(.08,.42,.1),WHITE,True); p.box((-2.34,s*.55,.56),(.08,.75,.13),RED,True)
    p.box((0,s*.9,.12),(2.6,.07,.05),CYAN,True)
p.done()

# The car you see up close: a smooth body bent from cross sections, glass on top, lamps, side pods. Alpha .7 = polished paint
def loft(p, rows, col, alpha=1.0, seg=26):   # rows: x, middle height, half width, half height, squareness
    rings = []
    for x, z, w, h, k in rows:
        ring = []
        for i in range(seg):
            a = math.tau * i / seg; c, q = math.cos(a), math.sin(a); ring.append(p.bm.verts.new((x, math.copysign(abs(c) ** k, c) * w, z + math.copysign(abs(q) ** k, q) * h)))
        rings.append(ring)
    fs = [p.bm.faces.new((rings[r][i], rings[r+1][i], rings[r+1][(i+1) % seg], rings[r][(i+1) % seg])) for r in range(len(rows)-1) for i in range(seg)] + [p.bm.faces.new(rings[0]), p.bm.faces.new(rings[-1][::-1])]
    p.paint(fs, col, False, 0); [setattr(f, "smooth", True) for f in fs[:-2]]
    for f in fs:
        for l in f.loops: l[p.col] = (*col, alpha)
p = Part("car_near"); PAINT, GLASS = (.055,.062,.085), (.006,.008,.011)
loft(p, [(-2.36,.60,.62,.10,.55),(-2.30,.60,.86,.20,.5),(-2.05,.58,.96,.27,.5),(-1.4,.56,1.0,.29,.5),(-.6,.53,.98,.27,.5),(.3,.52,.98,.26,.5),(1.2,.50,.97,.24,.5),(1.85,.46,.92,.19,.55),(2.25,.42,.78,.12,.6),(2.42,.40,.55,.06,.7)], PAINT, .7)
loft(p, [(-1.95,.80,.50,.03,.7),(-1.55,.86,.68,.17,.65),(-.9,.90,.74,.31,.6),(-.2,.92,.75,.35,.6),(.5,.88,.72,.28,.6),(1.1,.78,.64,.14,.65),(1.5,.70,.50,.03,.7)], GLASS, .7)
loft(p, [(-1.0,1.235,.42,.02,.6),(-.2,1.275,.46,.02,.6),(.25,1.24,.42,.02,.6)], PAINT, .7, 14)
for s in (-1,1):
    loft(p, [(-2.2,.42,.02,.02,1),(-2.0,.42,.17,.20,.7),(-1.3,.40,.21,.25,.6),(-.7,.40,.17,.20,.7),(-.55,.40,.02,.02,1)] , DARK, 1, 14); vs = p.bm.verts[:]; [setattr(v.co, "y", v.co.y + s*.98) for v in vs[-14*5:]]
    loft(p, [(.75,.38,.02,.02,1),(.95,.38,.15,.18,.7),(1.45,.37,.18,.21,.6),(1.9,.36,.13,.16,.7),(2.0,.36,.02,.02,1)] , DARK, 1, 14); vs = p.bm.verts[:]; [setattr(v.co, "y", v.co.y + s*.94) for v in vs[-14*5:]]
    p.box((2.30,s*.56,.475),(.10,.34,.035),(.8,.92,1),True,rot=Matrix.Rotation(-s*.28,3,"Z")); p.box((2.26,s*.60,.40),(.06,.22,.02),(.25,.32,.4),True,rot=Matrix.Rotation(-s*.28,3,"Z"))
    p.box((-2.345,s*.50,.655),(.03,.66,.03),(1,.03,.02),True); p.box((0,s*.93,.245),(2.5,.03,.02),(.05,.30,.40),True)
    p.box((.62,s*.86,.86),(.16,.16,.08),PAINT,bevel=.03); p.box((-.25,s*.992,.60),(.22,.012,.02),STEEL)
    for q in (-.62,.52): p.box((q,s*.975,.56),(.012,.03,.36),(.004,.004,.005))
p.box((2.36,0,.36),(.10,.7,.10),(.006,.006,.008)); p.box((-2.36,0,.45),(.06,.9,.10),(.006,.006,.008)); p.box((-2.375,0,.56),(.02,.36,.11),(.05,.05,.045),True)
for k in range(5): p.box((-2.37,-.36+k*.18,.42),(.05,.02,.10),STEEL)
p.done()

# The round stacked tower: 9 overhanging decks on a core, then a tall glass body
p = Part("round_top"); SEG = 56
def ring(z0, z1, r0, r1, col): p.tube((0,0,z0),(0,0,z1),r0,col,seg=SEG,r2=r1)
ring(0,82,8.6,8.6,(.03,.032,.04))
for i in range(9):
    z, r = 80.5-i*8.8, 11.6+(.5 if i%2 else 0)-(2.2 if i==0 else 0)
    ring(z-3.0,z-1.2,r-2.6,r-.2,(.05,.052,.06)); ring(z-1.2,z-.7,r,r,(.075,.07,.07)); ring(z-.7,z+.5,r-.9,r-.9,(.025,.026,.03)); ring(z+.5,z+.8,r-.4,r-.5,(.06,.06,.065))
    for k in range(72):
        a = k*math.tau/72; c, s = math.cos(a), math.sin(a)
        p.box((c*(r-.05),s*(r-.05),z-.05),(.09,.09,1.2),(.09,.08,.075),rot=Matrix.Rotation(a,3,"Z"))
        if k%2==0 and random.random()<.6: p.box((c*(r-.86),s*(r-.86),z-.1),(.08,.42,.22),(1,.5,.22),True,rot=Matrix.Rotation(a,3,"Z"))
        if k%3==0: p.box((c*(r-1.5),s*(r-1.5),z-2.2),(1.9,.16,1.3),(.045,.045,.05),rot=Matrix.Rotation(a,3,"Z"))
p.box((2,1,84),(3,3,4),(.06,.06,.07),bevel=.1); p.tube((0,0,82),(0,0,96),.18,STEEL); p.box((0,0,96.2),(.5,.5,.5),RED,True); p.done()

# Street pieces. The building or the kerb is behind them, the road is towards -Y.
p = Part("awning"); p.box((0,-.45,0),(5.1,.95,.12),(.05,.05,.055)); p.box((0,-.93,-.05),(5.1,.05,.32),(.09,.09,.1)); p.box((0,-.965,.06),(5.0,.02,.05),WHITE,True)
for x in (-1.6,0,1.6): p.tube((x,-.5,-.12),(x,-.5,-.06),.09,(1,.8,.5),True,seg=8)
p.box((0,-.3,.25),(5.1,.5,.38),(.06,.06,.065)); p.done()

p = Part("pole"); p.tube((0,0,0),(0,0,10.5),.17,(.13,.13,.125),seg=10,r2=.12)
for z, w in ((9.8,2.2),(9.1,1.6)):
    p.box((0,0,z),(w,.1,.1),STEEL)
    for k in (-1,-.5,.5,1): p.tube((k*w*.46,0,z+.05),(k*w*.46,0,z+.25),.05,PALE,seg=6)
p.tube((.42,-.1,7.2),(.42,-.1,8.3),.3,PALE,seg=14); p.tube((.42,-.1,8.3),(.42,-.1,8.42),.32,STEEL,seg=14); p.box((-.25,-.1,6.2),(.3,.35,.6),PALE); p.box((0,-.13,2.6),(.36,.04,.9),(.45,.36,.05)); p.tube((.12,.1,0),(.12,.1,8),.04,DARK,seg=5)
for k in range(12): p.tube((-.28,0,2.2+k*.5),(.28,0,2.2+k*.5),.018,STEEL,seg=4)
p.done()

p = Part("lamppost"); p.box((0,0,.25),(.32,.32,.5),DARK,bevel=.04); p.tube((0,0,.4),(0,0,6.6),.09,(.05,.055,.065),seg=8,r2=.06); p.tube((0,0,6.5),(0,-1.7,6.75),.05,(.05,.055,.065),seg=6); p.box((0,-1.4,6.72),(.26,1.0,.1),DARK,bevel=.03); p.box((0,-1.4,6.66),(.2,.85,.04),WHITE,True); p.box((0,-.1,3.4),(.05,.05,1.4),CYAN,True); p.done()

p = Part("bollards")
for k in range(5): p.tube((-2+k,0,0),(-2+k,0,.8),.06,(.09,.09,.1),seg=8); p.tube((-2+k,0,.62),(-2+k,0,.7),.065,AMBER,True,seg=8)
for z in (.45,.75): p.tube((-2,0,z),(2,0,z),.03,STEEL,seg=5)
p.done()

# Raised road, 40 metres long, 13 above the street
p = Part("highway"); p.box((0,0,13),(40,15,.9),(.07,.075,.085)); p.box((0,0,12.2),(40,9,.9),(.05,.055,.065),bevel=.2)
for s in (-1,1):
    p.box((0,s*7.4,14.0),(40,.25,1.3),(.10,.105,.115)); p.box((0,s*7.56,13.6),(40,.05,.12),CYAN,True); p.box((0,s*7.2,13.55),(40,.12,.06),CYAN,True)
    for k in range(9): p.box((-18+k*4.5,s*7.62,13.4),(.25,.3,1.9),STEEL)
    for k in range(3): p.tube((-20,s*(5+k*.5),12.3),(20,s*(5+k*.5),12.3),.13,RUST if k%2 else STEEL,seg=6)
for k in range(10): p.box((-18+k*4,0,13.47),(2.2,.22,.04),(1,.12,.6),True)
p.box((0,0,11.3),(2.2,12.5,1.0),(.085,.09,.1),bevel=.12); p.box((0,0,5.4),(1.7,2.8,11),(.09,.095,.105),bevel=.25); p.box((0,-1.43,2.2),(1.2,.04,.5),(1,.5,.1),True); p.box((0,1.43,2.2),(1.2,.04,.5),(1,.5,.1),True)
for x in (-14,-4,6,16): p.box((x,0,11.7),(1.4,.3,.08),WHITE,True)
p.done()

# Street train: two cars, 28 metres long, doors on the pavement side (+y is away from the camera, so -z in the game)
CREAM, INK = (.42, .40, .36), (.02, .022, .03)
p = Part("tram")
for c in (-7.1, 7.1):
    p.box((c,0,1.75),(13.6,2.4,2.5),(.05,.075,.16),bevel=.22); p.box((c,0,.62),(13.2,2.2,.7),INK); p.box((c,0,3.12),(12.6,1.9,.36),STEEL,bevel=.1); p.box((c,0,3.4),(4.2,1.4,.3),DARK,bevel=.05)
    for s in (-1,1):
        p.box((c,s*1.205,1.12),(13.0,.03,.10),(.34,.10,.02),True); p.box((c,s*1.205,.98),(13.0,.03,.05),(.03,.20,.26),True); p.box((c,s*1.2,2.05),(12.6,.05,1.02),INK)
        for k in range(8):
            x = c-5.6+k*1.6; p.box((x,s*1.225,2.05),(1.36,.03,.86),(.075,.050,.028),True); p.box((x,s*1.232,2.40),(1.36,.03,.07),(.42,.36,.26),True); p.box((x,s*1.232,1.72),(1.36,.03,.20),(.05,.012,.014),True); p.box((x+.1,s*1.234,2.08),(.035,.03,.8),(.16,.13,.09),True)
            for q in (-.45,-.15,.35): p.box((x+q,s*1.236,2.24),(.05,.02,.09),(.03,.028,.03))
            if (k*7+int(c)) % 3: p.box((x+random.uniform(-.35,.35),s*1.238,1.86),(.30,.02,.46),(.05,.04,.045)); 
        for k in (-3.2, 3.2):
            p.box((c+k,s*1.235,1.62),(1.5,.04,2.02),CREAM); p.box((c+k,s*1.26,1.95),(1.2,.02,1.1),(.17,.125,.075),True); p.box((c+k,s*1.27,1.62),(.03,.02,2.0),INK)
    for w in (-4.4,-3.2,3.2,4.4):
        for s in (-1,1): p.tube((c+w,s*.62,.36),(c+w,s*.78,.36),.36,DARK,seg=12)
p.box((0,0,1.75),(.7,2.0,2.3),DARK)
for e in (-1,1):
    p.box((e*13.92,0,2.15),(.06,1.95,1.05),INK); p.box((e*13.94,0,2.88),(.06,1.3,.26),(.40,.20,.04),True)
    for s in (-1,1): p.box((e*13.93,s*.8,1.05),(.06,.34,.18),WHITE if e < 0 else RED,True)
for x in (-9,9): p.tube((x-.9,0,3.5),(x,0,4.6),.04,STEEL,seg=5); p.tube((x,-.8,4.6),(x,.8,4.6),.05,STEEL,seg=5)
p.done()
# Rails, 40 metres
p = Part("rails"); p.box((0,0,.012),(40,2.3,.02),(.012,.013,.016))
for s in (-1,1): p.box((0,s*.70,.03),(40,.07,.05),(.16,.165,.18))
p.done()
# A stop: glass roof, bench, lit board
p = Part("stop"); p.box((0,0,2.75),(5.2,1.5,.10),(.06,.065,.075),bevel=.03); p.box((0,-.72,2.68),(5.2,.05,.05),CYAN,True)
for x in (-2.4,2.4): p.box((x,.55,1.38),(.10,.10,2.75),STEEL)
p.box((0,.62,1.5),(4.6,.04,1.7),(.05,.09,.11)); p.box((-.4,.25,.48),(3.0,.42,.07),(.16,.09,.05)); p.box((-1.5,.25,.24),(.08,.36,.46),STEEL); p.box((.7,.25,.24),(.08,.36,.46),STEEL)
p.box((1.85,.56,1.5),(.75,.06,1.3),(.10,.15,.19),True); p.done()
# What time does to a forgotten building: a broken top (12 x 12 like the roofs), and a heap at the door
GREY, GREEN = (.12,.118,.11), (.035,.085,.030)
p = Part("ruin_top"); p.box((0,0,.05),(11.6,11.6,.3),(.07,.068,.064))
for side in range(4):
    for k in range(9):
        a = -5.4+k*1.35; h = max(.4, random.uniform(.2,4.6)*(1.0 if k % 4 else 1.5)); q = {0:(a,-5.8),1:(a,5.8),2:(-5.8,a),3:(5.8,a)}[side]; s = (1.3,.35,h) if side < 2 else (.35,1.3,h)
        p.box((q[0],q[1],h/2),s,GREY,rot=Matrix.Rotation(random.uniform(-.05,.05),3,"X" if side < 2 else "Y"))
        for j in range(2): x = (q[0]+random.uniform(-.4,.4),q[1]+random.uniform(-.1,.1)); p.tube((*x,h-.1),(x[0]+random.uniform(-.3,.3),x[1]+random.uniform(-.3,.3),h+random.uniform(.5,1.5)),.03,RUST,seg=4)
for k in range(5): a = random.uniform(-4,4); p.box((a,random.uniform(-3,3),random.uniform(.6,1.6)),(random.uniform(4,8),.3,.4),RUST,rot=Matrix.Rotation(random.uniform(-.5,.5),3,"Y") @ Matrix.Rotation(random.uniform(0,3),3,"Z"))
def tuft(x, y, z, r):
    for j in range(9): a = random.uniform(0,6.3); p.tube((x,y,z),(x+math.cos(a)*r*random.uniform(.3,1),y+math.sin(a)*r*random.uniform(.3,1),z+r*random.uniform(.5,1.4)),.09*r+.02,(GREEN[0]*random.uniform(.6,1.6),GREEN[1]*random.uniform(.6,1.6),GREEN[2]),seg=4,r2=0)
for k in range(12): tuft(random.uniform(-5.5,5.5), random.choice((-5.7,5.7,random.uniform(-5,5))), random.uniform(.2,1.6), random.uniform(.6,1.5))
p.done()
p = Part("rubble")
for k in range(46):
    r = random.random()**.7; a = random.uniform(0,math.pi); s = random.uniform(.18,.75)*(1.25-r); p.box((math.cos(a)*r*2.6,-abs(math.sin(a))*r*1.5,max(.05,(.75-r*.8)*random.uniform(.2,1))),(s*random.uniform(.8,1.9),s,s*random.uniform(.3,.9)),(GREY[0]*random.uniform(.22,.6),)*3,rot=Matrix.Rotation(random.uniform(-.7,.7),3,"X") @ Matrix.Rotation(random.uniform(0,3),3,"Z"))
for k in range(5): tuft(random.uniform(-2.3,2.3),random.uniform(-1.3,0),random.uniform(0,.3),random.uniform(.25,.55))
for k in range(4): p.tube((random.uniform(-2,2),random.uniform(-1,0),.1),(random.uniform(-2,2),random.uniform(-1.2,0),random.uniform(.8,1.5)),.025,RUST,seg=4)
p.done()
# A resident's little companion, 30 cm wide
p = Part("drone"); p.box((0,0,0),(.17,.17,.14),(.32,.33,.36),bevel=.045); p.box((0,-.087,.005),(.11,.02,.055),CYAN,True)
for s in (-1,1): p.box((s*.13,.01,.02),(.10,.03,.02),DARK); p.tube((s*.19,.01,.0),(s*.19,.01,.045),.055,DARK,seg=10); p.tube((s*.19,.01,-.008),(s*.19,.01,.0),.045,CYAN,True,seg=10)
p.tube((.04,.03,.07),(.05,.05,.17),.006,STEEL,seg=4); p.box((.05,.05,.175),(.02,.02,.02),AMBER,True); p.done()

bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_vertex_color="NAME", export_vertex_color_name="Col", export_all_vertex_colors=False, export_yup=True, export_apply=False)
print("PARTS", [(o.name, len(o.data.polygons)) for o in bpy.data.objects])
