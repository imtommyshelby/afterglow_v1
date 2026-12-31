# Graphics settings: how good the picture is, how sharp, how many frames a second.
# "Auto" picks what suits this computer. Lag protection lowers the 3D sharpness when the computer cannot keep up.
extends Node

const FILE = "user://settings.json"
const QUALITY = ["Eco", "Balanced", "High", "Ultra"]
# tall: lines in the finished picture. detail: lines the 3D world is drawn with, scaled up to the picture.
# mirror: lines in the wet floor reflection. lamps: street lamps with real shadows. rooms: metres you can look into windows.
const LEVELS = [
	{"tall": 1080, "detail": 720, "fps": 30, "mirror": 0, "mist": false, "lamps": 0, "corners": false, "bounce": false, "rooms": 25.0, "cars": 60, "rain": 0.5, "atlas": 1024, "smooth": Viewport.MSAA_DISABLED},
	{"tall": 1440, "detail": 936, "fps": 60, "mirror": 360, "mist": true, "lamps": 1, "corners": false, "bounce": false, "rooms": 60.0, "cars": 110, "rain": 1.0, "atlas": 2048, "smooth": Viewport.MSAA_2X},
	{"tall": 1800, "detail": 1440, "fps": 60, "mirror": 720, "mist": true, "lamps": 3, "corners": true, "bounce": false, "rooms": 90.0, "cars": 110, "rain": 1.0, "atlas": 4096, "smooth": Viewport.MSAA_2X},
	{"tall": 2160, "detail": 2160, "fps": 60, "mirror": 1080, "mist": true, "lamps": 4, "corners": true, "bounce": true, "rooms": 140.0, "cars": 110, "rain": 1.0, "atlas": 4096, "smooth": Viewport.MSAA_4X}]
const HEAVIER = [2.0, 2.0, 2.2]   # roughly how much more work the next level is
const SIZES = [["Resolution: automatic", 0], ["720p", 720], ["1080p (Full HD)", 1080], ["1440p", 1440], ["4K", 2160], ["All the pixels of this screen", 100000]]
const LIMITS = [["Frame limit: automatic", 0], ["30 a second", 30], ["60 a second", 60], ["120 a second", 120], ["No limit", -1]]
const SWITCHES = [["mirror", "Floor reflections"], ["mist", "Glowing mist"], ["lamps", "Lamp shadows"], ["corners", "Soft shadows in corners"], ["film", "Film grain"]]
const LEAST = 0.6                 # lag protection never goes below this share of the normal sharpness

var env
var city
var film
var ui
var on_battery = false
var sound                 # knows if a laptop runs on its battery
var chosen = {"quality": -1, "size": 0, "limit": 0, "protect": true, "switches": {}}   # quality -1 = Auto
var level = 1                     # the level in use
var learned = {}                  # what Auto found out about this computer
var ceiling = 3                   # Auto does not go above this
var squeeze = 1.0                 # lag protection: 1 = full sharpness
var heavy = false                 # even the least sharpness is too slow here
var roof = 1.0                    # sharpness that was too much a moment ago
var share = -1.0
var resized = Vector2i.ZERO
var count = 0
var began = 0
var bad = 0
var good = 0
var calm = 5.0                    # seconds before lag protection looks again
var forget = 0.0
var speed = 0.0
var work = 0.0
var work_sum = 0.0

func _ready():
	RenderingServer.viewport_set_measure_render_time(get_window().get_viewport_rid(), true)
	if FileAccess.file_exists(FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			read(data)
	if learned.get("card") != RenderingServer.get_video_adapter_name():
		learned = {"card": RenderingServer.get_video_adapter_name(), "level": guess(), "ceiling": 3}
	ceiling = clampi(int(learned.ceiling), 0, 3)
	level = clampi(int(learned.level), 0, ceiling) if chosen.quality < 0 else chosen.quality
	apply()

# Takes only what makes sense, in case the file was damaged
func read(data):
	var number = func(key, low, high, usual): return clampi(int(data[key]), low, high) if data.get(key) is float else usual
	chosen.quality = number.call("quality", -1, 3, -1)
	chosen.size = number.call("size", 0, SIZES.size() - 1, 0)
	chosen.limit = number.call("limit", 0, LIMITS.size() - 1, 0)
	chosen.protect = data.protect if data.get("protect") is bool else true
	if data.get("switches") is Dictionary:
		for s in SWITCHES:
			if data.switches.get(s[0]) is bool:
				chosen.switches[s[0]] = data.switches[s[0]]
	var l = data.get("learned")
	if l is Dictionary and l.get("card") is String and l.get("level") is float and l.get("ceiling") is float:
		learned = l

func save():
	var data = chosen.duplicate(true)
	data.learned = learned
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

# A first guess from the graphics chip and memory. Lag protection corrects it later.
func guess():
	var name_ = RenderingServer.get_video_adapter_name().to_lower()
	var gigabytes = OS.get_memory_info().physical / 1.0e9
	if "apple" in name_:
		return 2 if "pro" in name_ or "max" in name_ or "ultra" in name_ else 1
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU and gigabytes > 7.0:
		return 2
	return 0

func choose(key, value):
	if key == "quality":
		chosen.switches.clear()
		if value < 0:
			# Asked for Auto: forget old findings and try again
			learned.level = guess()
			learned.ceiling = 3
			ceiling = 3
		level = learned.level if value < 0 else value
	chosen[key] = value
	fresh()
	apply()
	save()

func switch(key, on):
	chosen.switches[key] = on
	apply()
	save()

func is_on(key):
	return chosen.switches.get(key, true if key == "film" else (LEVELS[level][key] if LEVELS[level][key] is bool else LEVELS[level][key] > 0))

func limit():
	var l = LIMITS[chosen.limit][1]
	if l == 0:   # automatic: on battery, half as many pictures use about half the power
		return mini(LEVELS[level].fps, 30) if on_battery else LEVELS[level].fps
	return max(l, 0)

# Once a second: save power on battery, and draw almost nothing while nobody can see it
func save_power():
	on_battery = sound != null and sound.on_battery()
	var hidden = get_window().mode == Window.MODE_MINIMIZED
	var want = 5 if hidden else limit()
	if Engine.max_fps != want:
		Engine.max_fps = want
		calm = 3.0

func fresh():
	heavy = false
	squeeze = 1.0
	roof = 1.0
	bad = 0
	good = 0
	calm = 3.0

func picture():   # [lines in the picture, share of them that the 3D world is drawn with]
	var q = LEVELS[level]
	var real = max(1.0, get_window().size.y)
	if chosen.size:
		return [minf(real, SIZES[chosen.size][1]), float(q.detail) / q.tall]
	var tall = minf(real, q.tall)
	return [tall, clampf(q.detail / tall, 0.25, 1.0)]

func apply():
	var q = LEVELS[level]
	var window = get_window()
	resized = window.size
	var tall = picture()[0]
	# A 5K screen has far too many pixels to fill 60 times a second, so we draw smaller and scale up
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(roundi(tall * 16.0 / 9.0), int(tall))
	ui.scale = Vector2.ONE * tall / 900.0
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR
	window.msaa_3d = q.smooth
	window.positional_shadow_atlas_size = q.atlas
	sharpen()
	save_power()
	var lines = 0.0
	if is_on("mirror"):
		lines = minf(maxf(q.mirror, 300.0), tall * 0.5)
	if share != lines / resized.y:
		share = lines / resized.y
		city.reflections(share)
	env.volumetric_fog_enabled = is_on("mist")
	env.ssao_enabled = is_on("corners")
	env.ssil_enabled = q.bounce and is_on("corners")
	city.lamps.most = max(q.lamps, 1) if is_on("lamps") else 0
	city.world.walls.set_shader_parameter("rooms_deep", q.rooms)
	city.traffic.most = q.cars
	city.weather.share = q.rain
	film.visible = is_on("film")

func sharpen():
	get_window().scaling_3d_scale = clampf(picture()[1] * squeeze, 0.25, 1.0)

func words():
	var size = get_window().get_visible_rect().size
	return "%s%s, %d x %d, 3D at %d%%\n%d frames a second%s" % ["Auto: " if chosen.quality < 0 else "", QUALITY[level], size.x, size.y, roundi(get_window().scaling_3d_scale * 100.0), roundi(speed), "\nToo heavy for this computer.\nTry %s." % QUALITY[level - 1] if heavy else ""]

func _process(delta):
	if get_window().size != resized:
		apply()
	var now = Time.get_ticks_usec()
	count += 1
	work_sum += RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid())
	if now - began < 1000000:
		return
	var average = (now - began) / 1000.0 / count
	speed = 1000.0 / average
	work = work_sum / count
	count = 0
	work_sum = 0.0
	began = now
	calm -= 1.0
	save_power()
	# A hidden window is slowed down by the system: that says nothing about this computer
	if chosen.protect and calm <= 0.0 and average < 500.0 and get_window().has_focus():
		judge(average, work, limit())

# Once a second: average = milliseconds per frame, busy = milliseconds the graphics chip worked (0 = unknown)
func judge(average, busy, most):
	var target = 1000.0 / (min(most, 60.0) if most > 0 else 60.0)
	forget -= 1.0
	if forget <= 0.0:
		roof = 1.0
	if average > target * 1.10 and (busy < 0.1 or busy > target * 0.65):
		good = 0
		bad += 1
		if bad >= 2 and squeeze > LEAST + 0.001:
			roof = squeeze - 0.04
			forget = 90.0
			squeeze = max(squeeze - 0.1, LEAST)
			sharpen()
			bad = 0
			calm = 1.0
		elif bad >= 4 and chosen.quality >= 0 and level > 0:
			heavy = true
		elif bad >= 4 and chosen.quality < 0 and level > 0:
			change(level - 1)
			ceiling = level
	elif average < target * 1.04:
		bad = 0
		good += 1
		if squeeze < roof - 0.001 and good >= (4 if busy > 0.1 and busy < target * 0.7 else 15):
			squeeze = min(squeeze + 0.05, roof)
			sharpen()
			good = 0
		elif squeeze > 0.999 and chosen.quality < 0 and level < ceiling and good >= 15 and busy > 0.1 and busy * HEAVIER[level] < 1000.0 / LEVELS[level + 1].fps * 0.8:
			change(level + 1)

func change(to):
	level = to
	fresh()
	learned.level = level
	learned.ceiling = min(ceiling, max(level, learned.ceiling)) if to >= ceiling else level
	apply()
	save()
