# Decides what stands on every block of the endless city. The same block always comes out the same,
# so you can walk away and come back. It only makes lists of numbers, so it is safe to run on another thread.
extends RefCounted

const PITCH = 80.0          # distance between road centres
const OFF = Vector2(-22.0, -31.0)  # puts the balcony tower on the corner of the big crossing
const HOME = Vector2i(0, 0)
const RAIL_Z = -19.45       # the street train runs here
const SHOP_W = 5.2
const SHOP_H = 4.0
# The light each shop throws on the street, in the order of art/shops.png
const SHOP_LIGHT = [Color(1, .5, .2), Color(.75, .9, 1), Color(1, .7, .4), Color(1, .4, .15), Color(.8, .25, 1), Color(1, .25, .1),
	Color(.8, 1, .75), Color(.6, .9, 1), Color(1, .65, .3), Color(.7, .9, 1), Color(1, .5, .2), Color(1, .25, .75)]
# The round towers and the giant face towers: which blocks they stand on
const ROUND = [Vector2i(-1, -2), Vector2i(3, -9), Vector2i(-7, 2), Vector2i(6, 5)]
const FACES = [Vector2i(1, -3), Vector2i(-4, -8), Vector2i(5, -3), Vector2i(-5, 4), Vector2i(3, 7)]
# The light each portrait throws, in the order of world.gd's FACES
const FACE_LIGHT = [Color(1, .4, .7), Color(.2, .6, 1), Color(1, .6, .3), Color(.3, .5, 1), Color(.2, 1, .8), Color(1, .3, .25), Color(.65, .35, 1), Color(1, .6, .2)]
var colors = []
var ruins = {}              # block: {which building: 0 to 1}. Always replaced as a whole, never changed in place

static func avenue(k): return posmod(k, 3) == 0
static func half(k): return 13.0 if posmod(k, 3) == 0 else 6.0
static func line(k, axis): return k * PITCH + OFF[axis]
static func block_at(p): return Vector2i(floori((p.x - OFF.x) / PITCH), floori((p.z - OFF.y) / PITCH))
static func rect(b):
	var a = Vector2(line(b.x, 0) + half(b.x), line(b.y, 1) + half(b.y))
	return Rect2(a, Vector2(line(b.x + 1, 0) - half(b.x + 1), line(b.y + 1, 1) - half(b.y + 1)) - a)

static func dice(b, salt):
	var r = RandomNumberGenerator.new()
	r.seed = hash([b.x, b.y, salt])
	return r

static func value(p):  # smooth noise, 0 to 1
	var i = Vector2i(p.floor())
	var f = p - Vector2(i)
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var g = func(x, y): return dice(i + Vector2i(x, y), 99).randf()
	return lerpf(lerpf(g.call(0, 0), g.call(1, 0), f.x), lerpf(g.call(0, 1), g.call(1, 1), f.x), f.y)

# Which mood a block has: 0 teal business, 1 red and gold old town, 2 violet nightlife
static func district(b): return int(value(Vector2(b) * 0.31 + Vector2(40, 7)) * 2.999)

# Keeps the view from the balcony open: low roofs in front, tall towers at the sides and far away
static func limit(x, z):
	var far = -z - 14.0
	if Vector2(x - 8.0, z).length() < 95.0 and far < 40.0:
		return 118.0
	if far < 0.0 or far > 260.0:
		return 400.0
	if x > 40.0 and x < 150.0 and far > 60.0 and far < 175.0:
		return 104.0  # keeps the giant face in sight
	var side = absf(x + 14.0) / far
	return 400.0 if side > 0.40 else lerpf(128.0 - far * 0.2, 215.0, smoothstep(0.14, 0.40, side))

# How much of a show piece a spot is, because the balcony looks at it: 0 to 1
static func shown(x, z):
	var far = -z - 14.0
	return 0.0 if far < 15.0 or far > 620.0 or absf(x + 14.0) > far * 1.0 + 25.0 else 1.0

static func buildings(b):
	var list = []
	var r = dice(b, 1)
	var q = rect(b).grow(-3.4)
	if b == HOME:
		# The balcony tower fills the corner, two smaller buildings stand behind it
		list.append({"x": 10.0, "z": 1.4, "w": 30.0, "d": 28.6, "low": 24.0, "high": 149.0, "in": 1.0, "style": 0, "shape": 0, "seed": 5, "home": true, "faces": [[0, -1, 1], [-1, 0, 1], [1, 0, 0], [0, 1, 0]]})
		q = Rect2(q.position.x, 21.0, q.size.x, q.end.y - 21.0)
	elif b in ROUND:
		list.append({"x": q.get_center().x, "z": q.get_center().y, "w": 34.0, "d": 34.0, "low": 14.0, "high": 14.0, "in": 1.0, "style": 0, "shape": 1, "seed": 8, "round": 178.0, "faces": [[0, -1, 1], [-1, 0, 1], [1, 0, 1], [0, 1, 1]]})
		return list
	elif b in FACES:
		list.append({"x": q.get_center().x, "z": q.get_center().y, "w": 44.0, "d": 44.0, "low": 18.0, "high": 190.0, "in": 0.86, "style": 3, "shape": 0, "seed": 9, "face": true, "faces": [[0, -1, 1], [-1, 0, 1], [1, 0, 1], [0, 1, 1]]})
		return list
	var tall = pow(value(Vector2(b) * 0.37), 1.5)
	if shown(q.get_center().x, q.get_center().y) > 0.0:
		tall = maxf(tall, 0.62 if q.get_center().y > -300.0 else 1.05)
	var flip = r.randf() < 0.5 and b != HOME
	var long = q.size.y if flip else q.size.x
	var deep = q.size.x if flip else q.size.y
	var rows = 2 if deep > 30.0 else 1
	var alley = 4.4
	for row in rows:
		var d = (deep - alley * (rows - 1)) / rows
		var c = (row * (d + alley)) + d / 2.0
		var at = 0.0
		while at < long - 6.0:
			var w = r.randf_range(11.0, 21.0)
			if long - at - w < 9.0:
				w = long - at
			var low = r.randf_range(9.0, 26.0)
			var high = low
			if r.randf() < (0.72 if tall < 0.6 else 0.9):
				high = low + lerpf(14.0, 150.0, tall) * r.randf_range(0.35, 1.5)
			var x = q.position.x + (c if flip else at + w / 2.0)
			var z = q.position.y + (at + w / 2.0 if flip else c)
			high = min(high, limit(x, z))
			low = min(low, high)
			# Which walls people can see: [direction x, direction z, 1 = street, 0 = alley]
			var out = -1 if row == 0 else 1
			var faces = [[out, 0, 1], [-out, 0, 0]] if flip else [[0, out, 1], [0, -out, 0]]
			if rows == 1:
				faces[1][2] = 1
			if at < 0.1: faces.append([0, -1, 1] if flip else [-1, 0, 1])
			if at + w > long - 0.1: faces.append([0, 1, 1] if flip else [1, 0, 1])
			var gap = r.randf_range(0.0, 0.5)
			list.append({"x": x, "z": z, "w": d if flip else w - gap, "d": w - gap if flip else d, "low": low, "high": high, "in": r.randf_range(0.62, 0.9),
				"style": [0, 0, 3, 3, 1, 2][r.randi() % 6] if high > 60.0 else [1, 1, 2, 2, 0, 3][r.randi() % 6], "shape": r.randi() % 4, "seed": r.randi(), "faces": faces})
			at += w
	return list

# The buildings of a block as they stand today: forgotten ones have lost their top
static func standing(b, ruins):
	var list = buildings(b)
	var worn = ruins.get(b, {})
	for i in worn:
		if i < list.size():
			var h = list[i]
			h.worn = worn[i]
			h.high -= (h.high - h.low) * 0.35 * smoothstep(0.35, 1.0, h.worn)
	return list

# Buildings that can belong to a resident, nearest the balcony tower first
static func homes():
	var list = []
	for b in [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, -1), Vector2i(0, -2), Vector2i(-2, 0), Vector2i(2, -1), Vector2i(2, 0)]:
		var all = buildings(b)
		for i in all.size():
			if not all[i].has("home") and all[i].faces.any(func(f): return f[2] == 1):
				list.append([b.x, b.y, i])
	return list

# The middle of a building's street wall, and which way it looks
static func doorstep(home):
	var h = buildings(Vector2i(home[0], home[1]))[home[2]]
	for f in h.faces:
		if f[2] == 1:
			var n = Vector3(f[0], 0, f[1])
			return [Vector3(h.x, 0, h.z) + n * ((h.d if f[0] == 0 else h.w) * 0.5), n]

# Signs on a forgotten building go out one after another
static func dim(numbers, from, worn, salt):
	for i in range(from, numbers.size(), 20):
		var luck = fposmod(sin(i * 12.9 + salt) * 437.5, 1.0)
		numbers[i + 17] *= 0.03 if luck < worn * 1.1 else 1.0 - worn * 0.5

# Numbers for one drawn copy, in the layout MultiMesh wants: position and size, then color, then custom data
static func push(to, turn, size, at, color, custom):
	var c = cos(turn)
	var s = sin(turn)
	to.append_array(PackedFloat32Array([c * size.x, 0, s * size.z, at.x, 0, size.y, 0, at.y, -s * size.x, 0, c * size.z, at.z,
		color.r, color.g, color.b, color.a, custom.r, custom.g, custom.b, custom.a]))

func put_sign(out, turn, size, at, i, power, n):
	push(out.sign, turn, size, at, Color(1, 1, 1), Color(i, power, 0, 0))
	out.lamps.append([at + n * size.x * 0.8, colors[i], maxf(size.x, size.y) * 2.6, maxf(size.x, size.y) * 3.4])

# Everything big enough to see from far away: tower blocks, giant signs and screens
func skyline(b, worn_list = {}):
	var out = {"shaft0": PackedFloat32Array(), "shaft1": PackedFloat32Array(), "shaft2": PackedFloat32Array(), "shaft3": PackedFloat32Array(),
		"sign": PackedFloat32Array(), "screen": PackedFloat32Array(), "lamps": []}
	var mood = district(b)
	for h in standing(b, worn_list):
		var mark = [out.sign.size(), out.screen.size(), out.lamps.size()]
		decorate(b, h, out)
		if h.has("worn"):
			dim(out.sign, mark[0], h.worn, h.seed % 100)
			dim(out.screen, mark[1], h.worn, h.seed % 100)
			for l in out.lamps.slice(mark[2]):
				l[2] *= 1.0 - h.worn
	return out

func decorate(b, h, out):
	var r = RandomNumberGenerator.new()
	r.seed = h.seed + 1
	var foot = Vector3(h.x, 0, h.z)
	var bright = r.randf_range(0.3, 1.1)
	var id = Color(r.randf(), r.randf(), bright, 1.0)
	var worn = h.get("worn", 0.0)
	var kind = Color(h.style / 8.0, worn, 0)
	var body = Vector3(h.w, h.low, h.d)
	push(out["shaft%d" % (0 if h.low < h.high else h.shape)], 0.0, body, foot, kind, id)
	var top = Vector3(h.w * h.in, h.high, h.d * h.in)
	if h.high > h.low + 1.0:
		id.a = 0.8 if h.high > 60.0 else 1.0
		push(out["shaft%d" % h.shape], 0.0, Vector3(top.x, h.high - h.low, top.z), foot + Vector3(0, h.low, 0), kind, id)
		push(out.shaft0, 0.0, Vector3(h.w * 1.02, 1.1, h.d * 1.02), foot + Vector3(0, h.low - 0.5, 0), Color(2 / 8.0, 0, 0), Color(id.r, id.g, 0, 1))
		if h.high > 45.0:
			for i in 1 + r.randi() % 3:
				push(out["shaft%d" % h.shape], 0.0, Vector3(top.x * 1.03, 3.4, top.z * 1.03), foot + Vector3(0, lerpf(h.low, h.high, r.randf_range(0.2, 0.95)), 0), Color(2 / 8.0, 0, 0), Color(id.g, id.r, 0.1, 1))
			if not h.has("home"): push(out.shaft0, 0.0, Vector3(top.x * 0.55, r.randf_range(3, 9), top.z * 0.55), foot + Vector3(r.randf_range(-2, 2), h.high, 0), Color(2 / 8.0, 0, 0), Color(id.g, id.r, 0.1, 1))
	if h.has("round"):
		return
	var show = shown(h.x, h.z)
	# Thin lines of light up the corners of some towers
	if h.high > 70.0 and not h.has("home") and r.randf() < 0.45 + show * 0.2:
		var tint = [Color(0.15, 0.8, 1), Color(1, 0.62, 0.15), Color(1, 0.15, 0.5), Color(0.4, 0.3, 1), Color(0.75, 0.95, 1)][r.randi() % 5]
		var pick = r.randi() % 4
		for k in [pick, (pick + 1) % 4]:
			var corner = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)][k] * 0.5
			push(out.sign, 0.0, Vector3(0.24, (h.high - h.low) * 0.96, 0.24), foot + Vector3(corner.x * top.x, (h.high + h.low) / 2.0, corner.y * top.z), tint, Color(0, r.randf_range(0.5, 1.0), 1, 0))
	if h.high > 60.0 and r.randf() < 0.4:
		var tint = [Color(0.2, 0.85, 1), Color(1, 0.2, 0.55), Color(1, 0.7, 0.3)][r.randi() % 3]
		for k in 2 + r.randi() % 4:
			push(out.sign, 0.0, Vector3(top.x + 0.4, 0.16, top.z + 0.4), foot + Vector3(0, h.high - 1.0 - k * 4.2, 0), tint, Color(0, 0.6, 1, 0))
	for f in h.faces:
		var stage = show if f[1] == 1 and f[0] == 0 else show * 0.5 if f[0] != 0 and f[0] * h.x < 0 else 0.0
		if f[2] == 0 and not h.has("home") and stage < 0.9:
			continue
		var n = Vector3(f[0], 0, f[1])
		var turn = atan2(n.x, n.z)
		var side = Vector3(n.z, 0, -n.x)
		var wide = (h.w if f[0] == 0 else h.d)
		var deep = (h.d if f[0] == 0 else h.w)
		var room = h.high - h.low
		if h.has("face"):
			var size = Vector2(wide * h.in, wide * h.in * 1.42)
			push(out.screen, turn, Vector3(size.x, size.y, 1), foot + n * (deep * h.in * 0.5 + 0.35) + Vector3(0, 104 + size.y / 2.0, 0), Color(1, 0, 0), Color([0, 6, 1][posmod(b.x + b.y, 3)], 1.0, 0, 0))
			out.lamps.append([foot + n * (deep * 0.5 + 24.0) + Vector3(0, 100, 0), Color(0.75, 0.2, 1.0), 70.0, 90.0])
			continue
		if stage > 0.4 and room > 30.0:
			# Show piece: a portrait, a tall sign on the edge, a name across the top, small signs around them
			var out_to = foot + n * (deep * h.in * 0.5 + 0.6)
			var w = wide * h.in
			var pic = clampf(w * r.randf_range(0.5, 0.68), 7.0, 24.0)
			var edge = -1.0 if r.randf() < 0.5 else 1.0
			var y = h.high - 2.5
			if r.randf() < 0.75:
				var i = 32 + r.randi() % 48
				var s = w * r.randf_range(0.6, 0.9)
				y -= s * 0.25
				put_sign(out, turn, Vector3(s, s * 0.5, 0.5), out_to + Vector3(0, y, 0), i, 1.1, n)
				y -= s * 0.25 + 2.0
			var i = r.randi() % 32
			var s = clampf(w * 0.2, 2.0, 5.0)
			if s * 4.0 < y - h.low:
				put_sign(out, turn, Vector3(s, s * 4.0, 0.6), out_to + side * edge * (w * 0.5 - s * 0.55) + Vector3(0, y - s * 2.0, 0), i, 1.2, n)
			if pic * 1.333 < y - h.low and r.randf() < 0.7:
				var who = r.randi() % 8
				var p = out_to - side * edge * (w * 0.5 - pic * 0.5 - 0.6) + Vector3(0, y - pic * 0.667 - r.randf_range(0.0, 6.0), 0)
				push(out.screen, turn, Vector3(pic, pic * 1.333, 1), p, Color(0, 0, 0), Color(who, 1.1, 0, 0))
				out.lamps.append([p + n * pic * 0.7, FACE_LIGHT[who], pic * 4.0, pic * 3.4])
				y -= pic * 1.333 + 7.0
			else:
				y -= s * 4.0 + 3.0
			for k in 5:
				var small = clampf(w * r.randf_range(0.16, 0.34), 2.0, 7.0)
				var square = r.randf() < 0.4
				if y - small < h.low:
					break
				put_sign(out, turn, Vector3(small, small if square else small * 0.5, 0.4), out_to + side * r.randf_range(-0.3, 0.3) * w + Vector3(0, y - small * 0.5, 0), (80 + r.randi() % 32) if square else (32 + r.randi() % 48), 1.2, n)
				y -= small + r.randf_range(1.0, 9.0)
			continue
		var roll = r.randf()
		if room > 26.0 and roll < 0.42 + stage * 0.1 and wide * h.in > 9.0:
			# A giant portrait on the tower
			var w = min(wide * h.in * 0.9, r.randf_range(10.0, 19.0) * (1.0 + stage * 0.4))
			var tall = w * 1.333
			if tall < room - 4.0:
				var y = h.low + tall / 2.0 + 2.0 + r.randf() * min(room - tall - 4.0, 34.0 + stage * 60.0)
				var i = r.randi() % 8
				push(out.screen, turn, Vector3(w, tall, 1), foot + n * (deep * h.in * 0.5 + 0.5) + Vector3(0, y, 0), Color(0, 0, 0), Color(i, 1.0, 0, 0))
				out.lamps.append([foot + n * (deep * h.in * 0.5 + w * 0.7) + Vector3(0, y, 0), FACE_LIGHT[i], w * 4.0, w * 3.4])
		elif room > 16.0 and roll < 0.85 + stage * 0.15:
			# A tall sign running down one edge of the tower
			var i = r.randi() % 32
			var w = r.randf_range(2.4, 4.6) * (1.0 + stage * 0.7)
			var y = h.low + w * 2.0 + 1.0 + r.randf() * max(0.0, room - w * 4.0 - 3.0)
			if w * 4.0 < room:
				var at = foot + n * (deep * h.in * 0.5 + 0.6) + side * (wide * h.in * 0.5 - w * 0.6) * (1 if r.randf() < 0.5 else -1) + Vector3(0, y, 0)
				push(out.sign, turn, Vector3(w, w * 4.0, 0.6), at, Color(1, 1, 1), Color(i, r.randf_range(0.9, 1.4), 0, 0))
				out.lamps.append([at + n * w * 2.2, colors[i], w * 9.0, w * 11.0])
		if r.randf() < 0.5 and wide > 9.0:
			# A wide sign standing on the lower roof
			var i = 32 + r.randi() % 48
			var w = min(wide * 0.85, r.randf_range(7.0, 14.0))
			var at = foot + n * (deep * 0.5 - 0.6) + Vector3(0, h.low + w * 0.25 + 0.8, 0)
			push(out.sign, turn, Vector3(w, w * 0.5, 0.5), at, Color(1, 1, 1), Color(i, 1.2, 0, 0))
			out.lamps.append([at + n * w * 0.8, colors[i], w * 3.0, w * 4.5])

# Everything you only notice up close: shops, small signs, awnings, pipes, poles, and what is solid
func street(b, worn_list = {}):
	var out = {"shop": PackedFloat32Array(), "sign": PackedFloat32Array(), "lamps": [], "solid": [], "shops": [], "posts": [], "shade": PackedFloat32Array(), "parts": {}}
	var mood = district(b)
	var put = func(piece, turn, at, size = Vector3.ONE):
		if not out.parts.has(piece):
			out.parts[piece] = PackedFloat32Array()
		push(out.parts[piece], turn, size, at, Color(1, 1, 1), Color(0, 0, 0))
	var menu = [[1, 1, 7, 2, 10, 6, 8, 9, 11], [0, 3, 0, 3, 5, 5, 8, 2, 10, 9, 0, 3], [4, 11, 11, 5, 4, 0, 9, 1, 2, 3]][mood]
	for h in standing(b, worn_list):
		var worn = h.get("worn", 0.0)
		var first = [out.sign.size(), out.lamps.size()]
		var r = RandomNumberGenerator.new()
		r.seed = h.seed + 2
		var foot = Vector3(h.x, 0, h.z)
		out.solid.append([foot + Vector3(0, h.low / 2.0, 0), Vector3(h.w, h.low, h.d)])
		if h.high > h.low + 1.0:
			out.solid.append([foot + Vector3(0, (h.high + h.low) / 2.0, 0), Vector3(h.w * h.in, h.high - h.low, h.d * h.in)])
		if not h.has("home"):
			var roof = ["roof_a", "roof_b", "roof_c"][r.randi() % 3]
			if worn > 0.4:
				roof = "ruin_top"
			put.call(roof, 0.0, Vector3(h.x, h.high, h.z), Vector3(h.w * h.in / 12.0, clampf(h.w / 12.0, 0.8, 1.6), h.d * h.in / 12.0) if h.high > h.low + 1.0 else Vector3(h.w / 12.0, 1.0, h.d / 12.0))
		for f in h.faces:
			var n = Vector3(f[0], 0, f[1])
			var turn = atan2(n.x, n.z)
			var side = Vector3(n.z, 0, -n.x)
			var wide = (h.w if f[0] == 0 else h.d)
			var wall = foot + n * ((h.d if f[0] == 0 else h.w) * 0.5)
			var main = f[2] == 1
			var bays = int((wide - 0.4) / SHOP_W)
			var fit = (wide - 0.4) / (bays * SHOP_W) if bays else 1.0
			var glow = Color(0, 0, 0)
			for i in bays:
				var kind = menu[r.randi() % menu.size()] if main or r.randf() < 0.45 else [10, 2, 10, 9][r.randi() % 4]
				if fposmod(h.seed * 0.137 + i * 0.381, 1.0) < worn * 1.2:
					kind = 2  # closed for good
				var at = wall + side * ((i + 0.5) / bays - 0.5) * (wide - 0.4)
				if main and worn > 0.5 and i % 2 == 0:
					put.call("rubble", turn, at + n * 0.2 + Vector3(0, 0.12, 0))
				push(out.shop, turn, Vector3(SHOP_W * fit, SHOP_H, 1), at + n * 0.08 + Vector3(0, SHOP_H / 2.0 + 0.12, 0), Color(1, 1, 1), Color(kind, r.randf_range(0.8, 1.15), r.randf(), 0))
				glow += SHOP_LIGHT[kind] * (0.35 if kind in [2, 10] else 1.0)
				out.shops.append([at + n * 0.8, kind])
				if r.randf() < 0.75 and worn < 0.4:
					put.call("awning", turn, at + Vector3(0, SHOP_H + 0.2, 0), Vector3(fit, 1, 1))
				if main and r.randf() < 0.55:
					var s = 32 + r.randi() % 48
					push(out.sign, turn, Vector3(4.2 * fit, 2.1, 0.25), at + n * 0.45 + Vector3(0, 5.6, 0), Color(1, 1, 1), Color(s, r.randf_range(0.8, 1.2), 0, 0))
				# Signs that stick out over the pavement, stacked up the wall
				var stack = (1 + r.randi() % 3) if r.randf() < (0.62 if main else 0.8) else 0
				var y = r.randf_range(4.6, 6.2) if main else r.randf_range(3.2, 4.2)
				var w = r.randf_range(0.9, 1.35) if main else r.randf_range(0.6, 0.85)
				var edge = at + side * (r.randf_range(-0.5, 0.5) * SHOP_W)
				for k in stack:
					var square = r.randf() < 0.25
					var s = 80 + r.randi() % 32 if square else r.randi() % 32
					var tall = w if square else w * 4.0
					if y + tall > h.low - 0.5:
						break
					push(out.sign, turn + PI / 2.0, Vector3(w, tall, 0.22), edge + n * (w * 0.5 + 0.35) + Vector3(0, y + tall / 2.0, 0), Color(1, 1, 1), Color(s, r.randf_range(0.8, 1.35), 0, 0))
					glow += colors[s] * 0.8
					y += tall + 0.25
			if bays:
				var most = max(glow.r, max(glow.g, glow.b), 0.01)
				out.lamps.append([wall + n * 2.6 + Vector3(0, 4.4, 0), glow / most, 2.2 * (bays + 1), 15.0 + wide * 0.5])
			# Pipes, machines and walkways on the wall above
			for i in int(wide / 7.0) + 1:
				var x = side * r.randf_range(-0.45, 0.45) * wide
				var piece = (["aircon", "aircon", "pipes", "vent", "catwalk"] if not main else ["aircon", "pipes", "aircon"])[r.randi() % (5 if not main else 3)]
				var tall = {"aircon": 7.6, "pipes": 12.0, "vent": 3.8, "catwalk": 2.6}[piece]
				if piece == "catwalk":
					x = Vector3.ZERO
				if h.low > 7.0 + tall and (piece != "catwalk" or wide > 12.5):
					put.call(piece, turn, wall + x + Vector3(0, r.randf_range(6.5, h.low - tall), 0))
				if h.high - h.low > 20.0 and r.randf() < 0.7 and piece != "catwalk":
					put.call(piece, turn, foot + n * ((h.d if f[0] == 0 else h.w) * 0.5 * h.in) + x * h.in * 0.9 + Vector3(0, r.randf_range(h.low, h.high - tall), 0))
		if worn > 0.0:
			dim(out.sign, first[0], worn, h.seed % 100)
			for l in out.lamps.slice(first[1]):
				l[2] *= 1.0 - worn * 0.85
	# Poles and street lamps along the pavement
	var q = rect(b)
	var r = dice(b, 3)
	for e in [[q.position, Vector2(1, 0), q.size.x, 0.0], [q.end, Vector2(-1, 0), q.size.x, PI], [Vector2(q.position.x, q.end.y), Vector2(0, -1), q.size.y, PI / 2.0], [Vector2(q.end.x, q.position.y), Vector2(0, 1), q.size.y, -PI / 2.0]]:
		var inward = Vector2(-e[1].y, e[1].x)
		for i in int(e[2] / 18.0):
			var p = e[0] + e[1] * (9.0 + i * 18.0) + inward * 0.7
			put.call("pole" if (i + b.x) % 2 else "lamppost", e[3], Vector3(p.x, 0.12, p.y))
			if (i + b.x) % 2 == 0:
				out.lamps.append([Vector3(p.x, 6.2, p.y), Color(0.65, 0.9, 1.0), 3.0, 17.0])
				out.posts.append(Vector3(p.x, 6.62, p.y) + Basis(Vector3.UP, e[3]) * Vector3(0, 0, 1.4))
			push(out.shade, 0.0, Vector3(1.5, 1, 1.5), Vector3(p.x, 0.135, p.y), Color(1, 1, 1), Color(0.85, 0, 0))
			if r.randf() < 0.35:
				var v = p + e[1] * 4.0 + inward * 0.2
				put.call("bollards", e[3], Vector3(v.x, 0.12, v.y))
	# The street train's rails, along the pavement in front of the balcony tower
	if b.y == 0:
		for i in 2:
			put.call("rails", 0.0, Vector3(line(b.x, 0) + 20.0 + i * 40.0, 0.0, RAIL_Z))
	# The raised road over every sixth cross street
	if posmod(b.y, 6) == 3 and avenue(b.y):
		for i in 2:
			put.call("highway", 0.0, Vector3(line(b.x, 0) + 20.0 + i * 40.0, 0, line(b.y, 1)))
	# Covered bridges between the buildings on both sides of a narrow street
	if not avenue(b.x + 1) and r.randf() < 0.3:
		put.call("bridge", 0.0, Vector3(line(b.x + 1, 0), r.randf_range(9.0, 16.0), q.get_center().y + r.randf_range(-15, 15)), Vector3(1.95, 1, 1))
	return out
