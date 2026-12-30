# The residents: every song you play brings one person to the city. They arrive by train, lift or hologram, get better things
# when you play their song often, and fade when you stop. After a while they leave, and their building falls apart.
# Play the song again and they come back. What makes each of them unique is saved with the song.
extends "res://city/part.gd"

signal news(text)        # something the player should read
const Plan = preload("res://city/plan.gd")
const Layout = preload("res://city/layout.gd")
# Change these to make people more or less patient
const PRESENTS = [5, 15, 40]     # plays needed for: a little drone, wings of light, a halo and golden lines
const FADE_AFTER = 14            # days without their song
const LEAVE_AFTER = 45
const RUIN_AFTER = 30
const RUINED_BY = 90
const ROOM = 20                  # how many can wait in front of the tower
const FIRST_ROW = 72
const GUEST_SPOT = Vector3(7.7, Layout.DECK_Y, -15.75)
const HER = ["HANA", "YUMI", "SAKI", "RIN", "MIKA", "NANA", "CHIE", "MAYU", "KANA", "ERI", "MIHO", "HINA", "FUMI", "SUZU", "MEI", "KOHARU", "MIYU", "AOI", "RURI", "SHIORI", "KAEDE", "EMI", "AKI", "SAYA", "NORI", "TAMAKI", "YUKO", "WAKANA", "HONOKA", "CHINATSU"]
const HIS = ["REN", "HARU", "KENJI", "NAOKI", "TOMO", "DAIKI", "SHUN", "HIRO", "KOJI", "RYO", "TARO", "SHIN", "YUTO", "MASA", "KEITA", "TETSU", "JIRO", "ISAO", "TOWA", "RIKU", "SHO", "GEN", "OSAMU", "KAZU", "NOBU", "WATARU", "TAKUMI", "SOTA", "MINORU", "YAMATO"]
const GIFTS = ["", "a little drone", "wings of light", "a halo and golden lines"]
var people               # city/people.gd makes the bodies
var tram
var balcony
var list = []            # everybody who is here now
var plates = []          # name plates: [place of the door, what it says, label]
var gear_look
var beams = []

func build():
	gear_look = shade("person", {"wardrobe": people.wardrobe})
	people.looks.append(gear_look)

# ---- Who is who

# Gives every new song a person and a building. Nobody gets a face and hair, or a body and coat, that is already taken
func invent(songs):
	var used = {}
	for s in songs.values():
		if s.has("resident"):
			for mark in marks(s.resident):
				used[mark] = true
	var free = null
	for key in songs:
		var song = songs[key]
		if song.has("resident"):
			continue
		var dice = RandomNumberGenerator.new()
		dice.seed = String(key).hash()
		var r
		for attempt in 400:
			var hers = dice.randf() < 0.5
			var kind = people.WOMEN if hers else people.MEN
			r = people.outfit(dice)
			r.head = kind[dice.randi() % 4]
			r.body = kind[dice.randi() % 4]
			r.size = snappedf(dice.randf_range(0.95, 1.05), 0.01)
			r.name = (HER if hers else HIS)[dice.randi() % HIS.size()]
			if attempt > 40:  # the short names are running out: add an initial
				r.name += " %s." % "ABEFHIKMNORSTUWY"[dice.randi() % 16]
			if not marks(r).any(func(mark): return used.has(mark)):
				break
		if free == null:
			free = Plan.homes()
		for home in free:
			if not used.has("home" + str(home)):
				r.home = home
				break
		for mark in marks(r):
			used[mark] = true
		song.resident = r

static func marks(r):
	var all = ["name" + r.name, "face%d %d" % [r.head, r.hair], "coat%d %d" % [r.body, r.coat]]
	if r.has("home"):
		all.append("home" + str(r.home.map(func(v): return int(v))))
	return all

static func plays(song):
	var sum = 0
	for month in song.plays:
		sum += int(song.plays[month])
	return sum

static func level(song):
	var sum = plays(song)
	return PRESENTS.filter(func(p): return sum >= p).size()

# How ruined each building is, for city/plan.gd
func ruins(songs, today):
	var all = {}
	for song in songs.values():
		if song.has("resident") and song.resident.has("home"):
			var worn = snappedf(clampf(float(today - song.last - RUIN_AFTER) / (RUINED_BY - RUIN_AFTER), 0.0, 1.0), 0.05)
			if worn > 0.0:
				var home = song.resident.home
				var b = Vector2i(home[0], home[1])
				if not all.has(b):
					all[b] = {}
				all[b][int(home[2])] = worn
	return all

# ---- Coming and going

# Call this at the start, and whenever a song begins ("fresh" is its key). high = you are on the balcony
func settle(songs, today, fresh = "", high = true):
	invent(songs)
	var keys = songs.keys().filter(func(k): return today - songs[k].last < LEAVE_AFTER)
	keys.sort_custom(func(a, b): return songs[a].last > songs[b].last if songs[a].last != songs[b].last else plays(songs[a]) > plays(songs[b]))
	if fresh:
		keys.erase(fresh)
		keys.push_front(fresh)
	keys = keys.slice(0, ROOM)
	for r in list.duplicate():
		if not r.key in keys:
			r.leaving = true
	# Skipping quickly through songs: do not wait for the slow goodbyes
	var going = list.filter(func(r): return r.leaving)
	for r in going.slice(0, max(0, going.size() - 4)):
		r.node.queue_free()
		list.erase(r)
	for key in keys:
		var song = songs[key]
		var r = find(key)
		var arriving = r == null
		if arriving:
			r = welcome(key, song.resident)
		var gifts = level(song)
		var fade = clampf(float(today - song.last - FADE_AFTER) / (LEAVE_AFTER - FADE_AFTER), 0.0, 1.0)
		var was_faded = r.fade > 0.2 and fade == 0.0
		var better = gifts > r.gifts
		r.fade = fade
		if better:
			r.gifts = gifts
			dress_up(r)
		var sum = plays(song)
		r.tag.text = "%s\n♪ %s" % [r.name, song.title]
		r.tag.modulate = [TEAL, TEAL, VIOLET, AMBER][gifts].lightened(0.35)
		r.tag.modulate.a = 1.0 - fade * 0.6
		r.line = "%s: \"%s\" brought me here. You have played it %d time%s." % [r.name, song.title, sum, "" if sum == 1 else "s"]
		if gifts > 0:
			r.line += " It gave me %s." % GIFTS[gifts]
		if fade > 0.0:
			r.line = "%s: It has been %d days since I heard \"%s\". I feel thin. Play it for me?" % [r.name, today - song.last, song.title]
		elif song.resident.has("home"):
			r.line += " I live %s." % direction(song.resident.home)
		if arriving and key == fresh:
			arrive(r, song, sum > 1, high)
		elif key == fresh:
			if better:
				news.emit("%s has earned %s." % [r.name, GIFTS[gifts]])
			elif was_faded:
				news.emit("%s hears their song and stops fading." % r.name)
		elif r.guest:
			go_down(r)
	hang_plates(songs, today)

func find(key):
	for r in list:
		if r.key == key and not r.leaving:
			return r
	return null

func welcome(key, look):
	var row = range(FIRST_ROW, 128).filter(func(n): return not list.any(func(r): return r.row == n))[0]
	var place = range(ROOM + 8).filter(func(n): return not list.any(func(r): return r.place == n))[0]
	var r = {"key": key, "name": look.name, "row": row, "place": place, "look": look, "seen": 1.0, "pace": 0.4, "fade": 0.0, "gifts": 0, "leaving": false, "guest": false,
		"path": [], "step": 0.0, "node": Node3D.new(), "body": people.single(row, int(look.head), int(look.body)), "gear": [], "line": "", "here": true,
		"spot": Vector3(-6.0 + place * 2.1, 0.12, -15.0 - (place % 2) * 1.2), "facing": PI + sin(place * 2.4) * 0.7}
	r.body.scale = Vector3.ONE * look.size
	people.dress(row, look)
	r.node.add_child(r.body)
	add_child(r.node)
	r.node.position = r.spot
	r.node.rotation.y = r.facing
	r.tag = words("", Vector3(0, 2.14 * look.size, 0), TEAL, 0.13, r.node)
	r.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.tag.outline_size = 12
	r.tag.outline_modulate = Color(0, 0, 0, 0.6)
	r.tag.visibility_range_end = 22.0
	list.append(r)
	return r

func arrive(r, song, again, high):
	var how = randi() % 3
	var hello = "%s is back" if again else "%s is new in town"
	hello = hello % r.name
	r.guest = high
	if how == 2:
		r.seen = 0.0
		r.node.position = GUEST_SPOT if high else r.spot
		r.node.rotation.y = PI if high else r.facing
		beam(r.node.position)
		news.emit("%s, by hologram.  ♪ %s" % [hello, song.title])
	elif how == 1 or high:
		# Up on the balcony, train passengers take the lift for the last part
		r.seen = 0.0
		r.pace = 1.6
		r.node.position = Vector3(11.0, Layout.DECK_Y, -12.75) if high else Vector3(1.5, 0.12, -13.5)
		r.node.rotation.y = PI
		r.path = [Vector3(10.6, Layout.DECK_Y, -14.2), GUEST_SPOT] if high else [Vector3(1.5, 0.12, -15.4), r.spot]
		balcony.open(0 if high else 1)
		news.emit("%s, by %s.  ♪ %s" % [hello, "lift" if how == 1 else "train", song.title])
	else:
		r.here = false
		tram.expect(func():
			r.here = true
			r.node.position = Vector3(tram.STOP.x + randf_range(-4.1, -3.7), 0.12, -17.9)
			r.path = [r.node.position + Vector3(0, 0, 1.6), r.spot])
		news.emit("%s, on the next train.  ♪ %s" % [hello, song.title])

func go_down(r):
	r.guest = false
	r.path = []
	r.node.position = r.spot
	r.node.rotation.y = r.facing

# A column of light where a hologram appears
func beam(at):
	var m = mat(Color(TEAL, 0.16), 1.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var light = Node3D.new()
	add_child(light)
	light.position = at
	cyl(Vector3(0, 1.3, 0), 0.62, 0.50, 2.6, m, light)
	cyl(Vector3(0, 0.02, 0), 0.75, 0.75, 0.03, mat(TEAL, 2.0), light)
	var fade = create_tween()
	fade.tween_interval(2.0)
	fade.tween_property(m, "albedo_color:a", 0.0, 1.2)
	fade.parallel().tween_property(light, "scale", Vector3(0.05, 1, 0.05), 1.2)
	fade.tween_callback(light.queue_free)

# ---- Presents

func dress_up(r):
	for g in r.gear:
		g.queue_free()
	r.gear = []
	people.dress(r.row, r.look, r.gifts >= 3)
	r.drone = null
	if r.gifts >= 1:
		r.drone = add_mesh(model("drone"), Vector3(0.55, 1.75, 0), part_look(), r.node)
		r.gear.append(r.drone)
	if r.gifts >= 2:
		var tall = people.TALL[int(r.look.body)]
		var glow = Color("ffc83a") if r.gifts >= 3 else Color(people.TRIM[int(r.look.trim)])
		var wings = people.many(light_gear(glow.srgb_to_linear(), tall / people.BASE, r.gifts >= 3), 1, gear_look)
		wings.multimesh.set_instance_transform(0, Transform3D())
		wings.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 4, 4))
		r.body.add_child(wings)
		r.gear.append(wings)
		r.wings = wings

# Wings, and a halo, drawn as lines of light. They are bent together with the body
func light_gear(color, k, halo):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line = func(points, wide, bright):
		for i in points.size() - 1:
			var way = (points[i + 1] - points[i]).normalized()
			var side = way.cross(Vector3(0, 0, 1)).normalized() * wide
			if side.length() < wide * 0.5:
				side = Vector3(0, wide, 0)
			var q = [points[i] - side, points[i] + side, points[i + 1] + side, points[i + 1] - side]
			for c in [0, 1, 2, 0, 2, 3, 2, 1, 0, 3, 2, 0]:
				st.set_color(Color(color.r * bright, color.g * bright, color.b * bright, 0.0))
				st.set_normal(Vector3(0, 0, -1))
				st.set_uv(Vector2(-1, -1))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex((q[c] + Vector3(0, 0.07, 0)) * k)
	for side in [-1.0, 1.0]:
		for f in 5:
			var a = lerpf(1.15, -0.75, f / 4.0)
			var long = [0.62, 0.74, 0.66, 0.52, 0.36][f]
			var out = Vector3(side * cos(a), sin(a), -0.28).normalized()
			var up = Vector3(-side * sin(a), cos(a), 0.0)
			var root = Vector3(side * 0.07, 1.27 - f * 0.025, -0.15)
			var tip = root + out * long
			line.call([root, root + out * long * 0.35 + up * 0.055, root + out * long * 0.75 + up * 0.05, tip, root + out * long * 0.7 - up * 0.035, root + out * long * 0.3 - up * 0.03, root], 0.0055, 0.85)
			line.call([root + out * long * 0.12, root + out * long * 0.8], 0.003, 0.4)
	if halo:
		for ring in [[0.17, 0.010], [0.21, 0.003]]:
			var points = []
			for i in 33:
				points.append(Vector3(cos(i * TAU / 32.0) * ring[0], 1.93 + sin(i * TAU / 32.0) * ring[0] * 0.22, sin(i * TAU / 32.0) * ring[0] - 0.02))
			line.call(points, ring[1], 1.0)
	return st.commit()

# ---- Homes

static func direction(home):
	var to = Plan.doorstep(home)[0] - Vector3(7.0, 0, -15.0)
	var way = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][posmod(roundi(atan2(to.x, -to.z) / (PI / 4.0)), 8)]
	return "%d metres %s of here" % [roundi(to.length() / 10.0) * 10, way]

func hang_plates(songs, today):
	for p in plates:
		p[2].queue_free()
	plates = []
	for song in songs.values():
		if not song.resident.has("home"):
			continue
		var step = Plan.doorstep(song.resident.home)
		var days = today - song.last
		var gone = days >= LEAVE_AFTER
		var board = Node3D.new()
		add_child(board)
		board.position = step[0] + step[1] * 0.72 + Vector3(0, 7.7, 0)
		board.rotation.y = atan2(step[1].x, step[1].z)
		var color = Color(0.32, 0.36, 0.42) if gone else AMBER
		var text = "%s\n♪ %s" % [song.resident.name, song.title.left(22)]
		var label = words(text, Vector3(0, 0, 0.09), color, 0.5, board)
		var wide = maxf(3.4, 0.31 * (song.title.left(22).length() + 3))
		box(Vector3.ZERO, Vector3(wide, 1.6, 0.14), mat(Color(0.012, 0.013, 0.018), 0.0, 0.3, 0.4), board)
		for k in 2:
			box(Vector3(0, [-0.8, 0.8][k], 0.05), Vector3(wide, 0.05, 0.08), mat(color * 0.5) if gone else neon(color), board)
		for piece in board.get_children():
			piece.visibility_range_end = 90.0
		plates.append([step[0] + step[1] * 1.3, "%s lived here. They left after %d quiet days. Play \"%s\" to call them back." % [song.resident.name, LEAVE_AFTER, song.title] if gone
			else "%s lives here, thanks to \"%s\"." % [song.resident.name, song.title], board])

func plate_near(p):
	for plate in plates:
		if Vector2(plate[0].x - p.x, plate[0].z - p.z).length() < 1.9:
			return plate[1]
	return ""

# ---- Every frame

func react(t, delta, you, ground):
	var town = you.distance_to(Vector3(12, 0, -15)) < 130.0
	for r in list.duplicate():
		r.seen = move_toward(r.seen, 0.0 if r.leaving else 1.0, delta * r.pace)
		if r.leaving and r.seen <= 0.0:
			r.node.queue_free()
			list.erase(r)
			continue
		if r.guest and you.y < 60.0:
			go_down(r)
		r.node.visible = r.here and (r.guest or town)
		if not r.node.visible:
			continue
		var go = 0.0
		var face = r.facing if not r.guest else PI + 0.25
		var near = you.distance_to(r.node.position)
		if not r.path.is_empty():
			var to = r.path[0] - r.node.position
			# Those with a long way to go run, and slow down before they arrive
			var left = to.length()
			for i in r.path.size() - 1:
				left += r.path[i].distance_to(r.path[i + 1])
			r.now = lerpf(r.get("now", 0.0), 3.4 if left > 5.0 else 1.5, 1.0 - exp(-delta * 4.0))
			var far = min(r.now * delta, to.length())
			r.node.position += to.normalized() * far
			r.step = fposmod(r.step + far * people.stride(r.now, people.TALL[int(r.look.body)]), TAU)
			go = r.now / people.FAST
			face = atan2(to.x, to.z)
			if to.length() < 0.06:
				r.path.pop_front()
		else:
			r.now = 0.0
		if r.path.is_empty() and near < 3.0:
			face = atan2(you.x - r.node.position.x, you.z - r.node.position.z)
		r.go = lerpf(r.get("go", 0.0), go, 1.0 - exp(-delta * 7.0))
		r.node.rotation.y = lerp_angle(r.node.rotation.y, face, 1.0 - exp(-delta * 5.0))
		var dance = clampf(people.energy * 1.6 - 0.25, 0.0, 1.0) * (1.0 - r.fade) if r.path.is_empty() else 0.0
		people.presence(r.row, r.seen, r.fade)
		ground.spot(r.node.position, Vector2(1.15, 1.0), 0.0, 0.85 * r.seen * (1.0 - r.fade * 0.6))
		people.pose(r.body, r.row, r.step, r.go, dance)
		if near < 14.0:
			people.swing(r.row, Vector3(sin(r.node.rotation.y), 0, cos(r.node.rotation.y)) * r.go * people.FAST, r.node.rotation.y, r.step + (people.groove * PI if dance > 0.1 else 0.0), delta)
		people.detail(r.body, near < 6.0 or r.guest)
		if r.gifts >= 1:
			r.drone.position = Vector3(cos(t * 0.6 + r.row) * 0.62, 1.72 + sin(t * 1.7 + r.row) * 0.07, sin(t * 0.6 + r.row) * 0.45)
			r.drone.rotation.y = -t * 0.6 - r.row + PI / 2.0
			r.drone.visible = r.seen > 0.9
		if r.gifts >= 2:
			r.wings.multimesh.set_instance_custom_data(0, Color(r.step, r.go, dance, r.row + 0.3))
