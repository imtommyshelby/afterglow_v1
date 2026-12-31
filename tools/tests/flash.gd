extends Node
# Counts brightness swings of 10% while loud music plays, in 12 parts of the picture. More than 3 in one second is not allowed.
# Args: folder made by songs.py, then "balcony", "street", "sing", or "strobe" (a false alarm on purpose: this one must FAIL)
var light = []
var times = []
var m
var t = 0.0
var most = 0.0   # how big the music got
func _process(d):
	if m == null: return
	t += d
	most = maxf(most, m.ear.energy * m.ear.awake)
	if OS.get_cmdline_user_args()[1] == "strobe": m.env.tonemap_exposure = 1.0 + 0.4 * signf(sin(t * TAU * 5.0))
	var i = get_viewport().get_texture().get_image()
	# True averages: halve the picture until it is small. (Picking single points would count every raindrop)
	i.convert(Image.FORMAT_RGBH)
	while i.get_width() > 60: i.shrink_x2()
	var s = []
	var w = i.get_width() / 4
	var h = i.get_height() / 3
	for y in 3:
		for x in 4:
			var sum = 0.0
			for a in h:
				for b in w: sum += i.get_pixel(x * w + b, y * h + a).get_luminance()
			s.append(sum / (w * h))
	light.append(s)
	times.append(t)
func wait(s): await get_tree().create_timer(s).timeout
func _ready():
	process_priority = 100
	var where = OS.get_cmdline_user_args()[1]
	await get_tree().process_frame
	var g = get_tree().current_scene
	g.memory.settings.welcomed = true
	if g.hud.guide: g.hud.welcomed()
	g.hud.away = true
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	g.sound.pretend = func(): return [330.0 * (1.0 + 0.25 * signf(sin(t * 2.0))), 0.9, 0.08]
	g._on_drop([OS.get_cmdline_user_args()[0] + "/loud.wav"])
	if where == "street":
		g.you.start_walking()
		g.you.jump(Vector3(-6, 0.2, -15), 0.4)
	await wait(3.0)
	if where == "sing":
		g.karaoke.start()
		await wait(6.5)
	m = g
	await wait(5.0)
	m.breathe()
	await wait(7.0)
	if where == "sing": m.karaoke.stop(true)
	await wait(8.0)
	m = null
	var worst = 0
	var story = ""
	for k in 12:
		var turns = []
		var low = light[0][k]
		var high = low
		var up = true
		for j in light.size():
			var v = light[j][k]
			if up:
				high = max(high, v)
				if v < high * 0.9 - 0.004: up = false; low = v
			else:
				low = min(low, v)
				if v > low * 1.1 + 0.004: up = true; high = v; turns.append(times[j])
		for a in turns.size():
			var some = turns.filter(func(x): return x >= turns[a] and x < turns[a] + 1.0)
			if some.size() > worst:
				worst = some.size()
				story = "part %d, at %s s; " % [k, some.map(func(x): return snappedf(x, 0.01))]
				for j in light.size():
					if times[j] > some[0] - 0.3 and times[j] < some[-1] + 0.1: story += "%.3f " % light[j][k]
	print("PASS  " if worst <= 3 else "FAIL  ", "flashing, ", where, ": at most ", worst, " swings in any second (", light.size(), " pictures, music up to ", snappedf(most, 0.01), ") ", story if worst > 3 else "")
	print("END")
	get_tree().quit()
