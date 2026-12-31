extends Node3D

var memory = preload("res://memory.gd").new()
var party = preload("res://party.gd").new()
var graphics = preload("res://graphics.gd").new()
var ear = preload("res://ear.gd").new()
var city = preload("res://city/city.gd").new()
var sound = preload("res://music/sound.gd").new()       # what the computer and microphones play
var player = preload("res://music/player.gd").new()     # your own song files
var now = preload("res://music/now.gd").new()           # which of the two is on
var karaoke = preload("res://music/karaoke.gd").new()
var hud = preload("res://ui/hud.gd").new()              # the control bar and its menus
var cam
var you
var env
var ui = CanvasLayer.new()
var own_ear      # hears the songs that Afterglow plays itself
var song
var known = false
var learned = 0.0  # seconds of this song that were heard on earlier plays
const Layout = preload("res://city/layout.gd")
var look = Layout.target()
var t = 0.0
var hush = 0.0   # 1 just before a drop we know
var fire = 0.0
var cool = 0.0

func _ready():
	env = preload("res://city/mood.gd").night()
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.position = Layout.EYE
	cam.fov = Layout.FOV
	cam.far = 6000.0
	cam.set_cull_mask_value(20, false)   # shadow casters, see city/part.gd
	add_child(cam)
	AudioServer.add_bus_effect(0, AudioEffectSpectrumAnalyzer.new())
	own_ear = AudioServer.get_bus_effect_instance(0, AudioServer.get_bus_effect_count(0) - 1)
	add_child(sound)
	player.native = sound.native
	add_child(player)
	now.player = player
	now.sound = sound
	add_child(now)
	now.began.connect(song_began)
	now.ended.connect(song_ended)
	city.songs = memory.songs
	city.today = memory.today()
	add_child(city)
	you = preload("res://explorer.gd").new()
	you.world = city.world
	you.people = city.people
	add_child(you)
	you.residents = city.residents
	city.own_shadows = you.shadows
	city.residents.news.connect(you.say)
	karaoke.game = self
	add_child(karaoke)
	graphics.film = film_grain()
	add_child(ui)
	graphics.env = env
	graphics.city = city
	graphics.ui = ui
	graphics.sound = sound
	add_child(graphics)
	hud.game = self
	ui.add_child(hud)
	you.hud = hud
	player.trouble.connect(hud.tell)
	get_window().files_dropped.connect(_on_drop)
	if not memory.settings.get("welcomed"):
		hud.welcome()

func film_grain():
	var lens = CanvasLayer.new()
	lens.layer = 0
	add_child(lens)
	var film = ColorRect.new()
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.material = ShaderMaterial.new()
	film.material.shader = load("res://shaders/lens.gdshader")
	lens.add_child(film)
	return film

# Songs, whole folders, pictures for the big screens, or lyrics for karaoke
func _on_drop(files):
	var songs = []
	for file in files:
		var kind = file.get_extension().to_lower()
		if kind in ["png", "jpg", "jpeg", "webp"]:
			var image = Image.load_from_file(file)
			if image:
				city.poster(image)
			hud.tell("%s is on the giant screens now." % file.get_file() if image else "Couldn't use that picture.")
		elif kind == "lrc":
			hud.tell(karaoke.load_words(file))
		else:
			songs.append(file)
	if songs:
		var busy = player.active()
		player.add(songs)
		if busy:
			hud.tell("Added to your timetable. Press T to see it.")

func play_pressed():
	if now.own and player.list.is_empty():
		hud.show_page("songs")
	else:
		now.press("toggle")

# A song starts, from a file or in another program
func song_began(key, title, artist):
	song = memory.song(key, title, artist)
	song.last = memory.today()
	# What was heard before is known. If you stopped halfway last time, it goes on learning from there
	learned = song.get("heard", 1e6 if song.drops else 0.0)
	known = learned > 20.0 or not song.drops.is_empty()
	ear.restart(song.get("loudest", -80.0))
	var month = memory.month()
	song.plays[month] = song.plays.get(month, 0) + 1
	city.song_started(memory.name_of(song), memory.today(), not you.free or you.position.y > 60.0)
	city.tram.show_song(title)
	memory.save()
	cool = 0.0
	hud.tell("%s%s%s" % [title, "  ·  " + artist if artist else "", "   (remembered)" if known else "   (learning its drops)"])

func song_ended():
	song = null
	memory.save()

func postcard():
	var month = memory.month()
	var rows = []
	var total = 0.0
	for s in memory.songs.values():
		total += s.seconds.get(month, 0.0)
		if s.plays.has(month):
			rows.append(s)
	rows.sort_custom(func(a, b): return a.plays[month] > b.plays[month])
	var text = "My Afterglow, %s\n%d minutes of music\n" % [month, int(total / 60.0)]
	for s in rows.slice(0, 5):
		text += "%s  x%d\n" % [s.title, int(s.plays[month])]
	hud.posing = true
	hud.tell(text, 5.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("afterglow-postcard.png")
	var error = get_viewport().get_texture().get_image().save_png(file)
	hud.posing = false
	hud.tell("Saved to " + file if error == OK else "Couldn't save the postcard.")

func _unhandled_input(event):
	if not (event is InputEventKey and event.pressed):
		return
	if event.keycode == KEY_G:
		breathe()
	elif event.keycode == KEY_F:
		full_screen()

func full_screen():
	var full = get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN

# Something big: the dragon breathes fire, and a wave of light runs through the city
func breathe():
	fire = 4.0
	cool = 14.0
	city.drop(you.position if you.free else Layout.EYE)
	cam.fov += 4.0
	ear.energy = maxf(ear.energy, 0.8 * ear.awake)   # color and light come back at once

func _process(delta):
	t += delta
	ear.hear(sound.levels(own_ear if player.active() or karaoke.cheering > 0.0 else null), delta)
	cool -= delta
	fire = max(fire - delta, 0.0)
	var soon = false
	var at = now.position if song and now.playing else -1.0
	if at >= 0.0:
		var month = memory.month()
		song.seconds[month] = song.seconds.get(month, 0.0) + delta
		for d in song.drops:
			if d > at and d - at < 2.0:
				soon = true
			if d < learned and at >= d and at - d < 0.5 and fire <= 0.0:
				breathe()
		if ear.drop and at > learned:
			breathe()
			song.drops.append(at - ear.drop_age)
		# After a jump forward, the part in between is still unknown
		var heard = song.get("heard", learned)
		if at > heard and at - heard < 3.0:
			song.heard = at
		elif not song.has("heard"):
			song.heard = learned
		song.loudest = max(song.get("loudest", -80.0), ear.top_loud)
	elif ear.drop:
		breathe()
	hush = move_toward(hush, 1.0 if soon else 0.0, delta * (0.8 if soon else 6.0))
	var guest = party.poll()
	if guest == "fire" and cool < 10.0:
		breathe()
	elif guest == "spark":
		city.burst()
	# Calm parts are darker, greyer and hazier, big parts bright and colorful
	var big = ear.energy
	var on = ear.awake
	env.tonemap_exposure = lerpf(env.tonemap_exposure, lerpf(1.0, 0.72 + big * 0.40, on) * lerpf(1.0, 0.42, hush), 1.0 - exp(-delta * 2.5))
	env.adjustment_saturation = lerpf(1.08, 0.66 + big * 0.60, on)
	env.glow_intensity = lerpf(0.8, 0.55 + big * 0.45, on)
	# Godot redraws the sky's reflection whenever the haze changes (1.6 ms), so only change it when you could see it
	var haze = lerpf(1.0, 0.55 + big * 0.55, on)
	if absf(haze - env.fog_light_energy) > 0.02:
		env.fog_light_energy = haze
	var want = Layout.EYE + Vector3(sin(t * 0.13) * 0.5, sin(t * 0.21) * 0.2, sin(t * 0.09) * 0.5)
	var aim = Layout.target()
	if fire > 0.0:
		aim = Layout.target().lerp(city.focus(), 0.35)
	if you.free:
		var view = you.view()
		cam.position = cam.position.lerp(view[0], 1.0 - exp(-delta * 14.0)) if cam.position.distance_to(view[0]) < 25.0 else view[0]
		look = view[1]
		cam.fov = lerpf(cam.fov, 64.0, 1.0 - exp(-delta * 3.0))
	else:
		cam.position = cam.position.lerp(want, 1.0 - exp(-delta)) if cam.position.distance_to(want) < 25.0 else want
		look = look.lerp(aim, 1.0 - exp(-delta * 2.0))
		cam.fov = lerpf(cam.fov, Layout.FOV, 1.0 - exp(-delta * 3.0))
	cam.look_at(look)
	karaoke.react(t, delta)
	you.note_time = max(you.note_time - delta, 0.0)
	var offer: Variant = you.offer() if you.free else null
	hud.tip.text = (you.note + "\n" if you.note_time > 0.0 else "") + (("E: " if offer[1] else "") + offer[0] if offer else "")
	city.react(t, delta, ear, hush, fire > 0.0, you.position if you.free else Layout.EYE, cam.position, -cam.global_basis.z)

func _exit_tree():
	memory.save()
