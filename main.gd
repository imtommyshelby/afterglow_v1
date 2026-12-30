extends Node3D

var memory = preload("res://memory.gd").new()
var party = preload("res://party.gd").new()
var graphics = preload("res://graphics.gd").new()
var ear = preload("res://ear.gd").new()
var city = preload("res://city/city.gd").new()
var cam
var you
var env
var player
var mic
var ui = CanvasLayer.new()
var hint
var tip          # what the E key does here, and what people say
var box
var panel
var more         # the graphics settings, folded away
var doing        # what the graphics are doing now
var ticks = {}
var song
var known = false
var learned = 0.0  # seconds of this song that were heard on earlier plays
var queue = []
var analysers = []
var source = 0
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
	player = AudioStreamPlayer.new()
	player.finished.connect(next_song)
	add_child(player)
	AudioServer.add_bus()
	var m = AudioServer.bus_count - 1
	AudioServer.set_bus_name(m, "Mic")
	AudioServer.set_bus_volume_db(m, -80.0)
	for bus in [0, m]:
		AudioServer.add_bus_effect(bus, AudioEffectSpectrumAnalyzer.new())
		analysers.append(AudioServer.get_bus_effect_instance(bus, AudioServer.get_bus_effect_count(bus) - 1))
	mic = AudioStreamPlayer.new()
	mic.stream = AudioStreamMicrophone.new()
	mic.bus = "Mic"
	add_child(mic)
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
	build_ui()
	graphics.env = env
	graphics.city = city
	graphics.ui = ui
	add_child(graphics)
	graphics_menu()
	get_window().files_dropped.connect(_on_drop)

func build_ui():
	var lens = CanvasLayer.new()
	lens.layer = 0
	add_child(lens)
	var film = ColorRect.new()
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.material = ShaderMaterial.new()
	film.material.shader = load("res://shaders/lens.gdshader")
	lens.add_child(film)
	graphics.film = film
	add_child(ui)
	panel = PanelContainer.new()
	panel.position = Vector2(16, 16)
	ui.add_child(panel)
	box = VBoxContainer.new()
	panel.add_child(box)
	option(["Song files", "Mic or loopback input"], set_source)
	var devices = AudioServer.get_input_device_list()
	option(devices, func(i): AudioServer.input_device = devices[i])
	button("Graphics settings", func(): more.visible = not more.visible)
	more = VBoxContainer.new()
	more.hide()
	box.add_child(more)
	var names = ["Bass", "Mids", "Highs"]
	for i in 3:
		var l = Label.new()
		l.text = names[i]
		box.add_child(l)
		var s = HSlider.new()
		s.max_value = 2.0
		s.step = 0.05
		s.value = 1.0
		s.custom_minimum_size.x = 220
		s.value_changed.connect(func(v): ear.gains[i] = v)
		box.add_child(s)
	tick("Auto sensitivity", func(on): ear.auto = on, box).set_pressed_no_signal(true)
	button("Save monthly postcard", postcard)
	button("Start party mode", func(): hint.text = party.start())
	hint = Label.new()
	hint.text = "Drop songs here, or a picture for the screens. Click to walk, H hides this panel, F is full screen."
	hint.position = Vector2(320, 24)
	ui.add_child(hint)
	tip = Label.new()
	tip.position = Vector2(500, 760)
	tip.custom_minimum_size = Vector2(600, 90)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_constant_override("outline_size", 8)
	tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tip.add_theme_font_size_override("font_size", 20)
	var letters = SystemFont.new()
	letters.font_weight = 600
	letters.font_names = PackedStringArray(["Hiragino Sans", "Noto Sans CJK JP", "Yu Gothic"])
	tip.add_theme_font_override("font", letters)
	ui.add_child(tip)

# Every choice is saved at once and used again next time
func graphics_menu():
	var kinds = ["Quality: automatic"] + graphics.QUALITY
	option(kinds, func(i): graphics.choose("quality", i - 1), more).select(graphics.chosen.quality + 1)
	option(graphics.SIZES.map(func(x): return x[0]), func(i): graphics.choose("size", i), more).select(graphics.chosen.size)
	option(graphics.LIMITS.map(func(x): return x[0]), func(i): graphics.choose("limit", i), more).select(graphics.chosen.limit)
	for s in graphics.SWITCHES:
		ticks[s[0]] = tick(s[1], func(on): graphics.switch(s[0], on), more)
	tick("Lag protection", func(on): graphics.choose("protect", on), more).set_pressed_no_signal(graphics.chosen.protect)
	doing = Label.new()
	more.add_child(doing)

func tick(text, action, parent):
	var c = CheckButton.new()
	c.text = text
	c.toggled.connect(action)
	parent.add_child(c)
	return c

func option(items, action, parent = box):
	var o = OptionButton.new()
	for item in items:
		o.add_item(item)
	o.item_selected.connect(action)
	parent.add_child(o)
	return o

func button(text, action):
	var b = Button.new()
	b.text = text
	b.pressed.connect(action)
	box.add_child(b)

func set_source(i):
	source = i
	ear.restart()
	if i == 1:
		player.stop()
		song = null
		mic.play()
	else:
		mic.stop()

func _on_drop(files):
	if files[0].get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
		for file in files:
			var image = Image.load_from_file(file)
			if image:
				city.poster(image)
			hint.text = "Added " + file.get_file() if image else "Couldn't use that picture."
		return
	queue = Array(files)
	next_song()

func next_song():
	if queue.is_empty():
		memory.save()
		return
	var path = queue.pop_front()
	var stream = null
	match path.get_extension().to_lower():
		"mp3":
			stream = AudioStreamMP3.new()
			stream.data = FileAccess.get_file_as_bytes(path)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		"wav":
			stream = AudioStreamWAV.load_from_file(path)
	if stream == null:
		hint.text = "That file didn't open. Try an MP3, OGG or WAV."
		return
	set_source(0)
	player.stream = stream
	player.play()
	var key = FileAccess.get_md5(path)
	song = memory.song(key, path.get_file().get_basename())
	song.last = memory.today()
	# What was heard before is known. If you stopped halfway last time, it goes on learning from there
	learned = song.get("heard", 1e6 if song.drops else 0.0)
	known = learned > 20.0 or not song.drops.is_empty()
	ear.restart(song.get("loudest", -80.0))
	var month = memory.month()
	song.plays[month] = song.plays.get(month, 0) + 1
	city.song_started(key, memory.today(), not you.free or you.position.y > 60.0)
	memory.save()
	cool = 0.0
	hint.text = song.title + ("  (remembered)" if known else "  (learning)")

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
	panel.hide()
	hint.text = text
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("afterglow-postcard.png")
	var error = get_viewport().get_texture().get_image().save_png(file)
	panel.show()
	hint.text = "Saved to " + file if error == OK else "Couldn't save the postcard."

func _unhandled_input(event):
	if not (event is InputEventKey and event.pressed):
		return
	if event.keycode == KEY_G:
		breathe()
	elif event.keycode == KEY_H:
		panel.visible = not panel.visible
	elif event.keycode == KEY_F:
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
	ear.listen(analysers[source], delta)
	cool -= delta
	fire = max(fire - delta, 0.0)
	var soon = false
	if player.playing and song:
		var now = player.get_playback_position()
		var month = memory.month()
		song.seconds[month] = song.seconds.get(month, 0.0) + delta
		for d in song.drops:
			if d > now and d - now < 2.0:
				soon = true
			if d < learned and now >= d and now - d < 0.5 and fire <= 0.0:
				breathe()
		if ear.drop and now > learned:
			breathe()
			song.drops.append(now - ear.drop_age)
		song.heard = max(song.get("heard", learned), now)
		song.loudest = max(song.get("loudest", -80.0), ear.top_loud)
	elif source == 1 and ear.drop:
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
	you.note_time = max(you.note_time - delta, 0.0)
	var offer: Variant = you.offer() if you.free else null
	tip.text = (you.note + "\n" if you.note_time > 0.0 else "") + (("E: " if offer[1] else "") + offer[0] if offer else "")
	hint.visible = panel.visible
	if more.is_visible_in_tree():
		doing.text = graphics.words()
		for key in ticks:
			ticks[key].set_pressed_no_signal(graphics.is_on(key))
	city.react(t, delta, ear, hush, fire > 0.0, you.position if you.free else Layout.EYE, cam.position, -cam.global_basis.z)

func _exit_tree():
	mic.stop()
	memory.save()
