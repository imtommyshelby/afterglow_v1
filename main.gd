extends Node3D

var memory = preload("res://memory.gd").new()
var party = preload("res://party.gd").new()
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
var song
var known = false
var queue = []
var analysers = []
var gains = [1.0, 1.0, 1.0]
var peaks = [0.5, 0.5, 0.5]
var auto = true
var source = 0
const Layout = preload("res://city/layout.gd")
var look = Layout.target()
var quality = 0
var resized = Vector2i.ZERO
var t = 0.0
var fast = 0.0
var slow = 0.0
var heard = 0.0
var kick = 0.0
var last_kick = 0.0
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
	city.residents.news.connect(you.say)
	build_ui()
	set_quality(0)
	resized = get_window().size
	get_window().files_dropped.connect(_on_drop)

func build_ui():
	add_child(ui)
	panel = PanelContainer.new()
	panel.position = Vector2(16, 16)
	ui.add_child(panel)
	box = VBoxContainer.new()
	panel.add_child(box)
	option(["Song files", "Mic or loopback input"], set_source)
	var devices = AudioServer.get_input_device_list()
	option(devices, func(i): AudioServer.input_device = devices[i])
	option(["Balanced", "Eco (saves power)", "Cinematic"], set_quality)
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
		s.value_changed.connect(func(v): gains[i] = v)
		box.add_child(s)
	var c = CheckButton.new()
	c.text = "Auto sensitivity"
	c.button_pressed = true
	c.toggled.connect(func(on): auto = on)
	box.add_child(c)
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

func option(items, action):
	var o = OptionButton.new()
	for item in items:
		o.add_item(item)
	o.item_selected.connect(action)
	box.add_child(o)
	return o

func button(text, action):
	var b = Button.new()
	b.text = text
	b.pressed.connect(action)
	box.add_child(b)

func set_source(i):
	source = i
	heard = 0.0
	fast = 0.0
	slow = 0.0
	if i == 1:
		player.stop()
		song = null
		mic.play()
	else:
		mic.stop()

func set_quality(i):
	quality = i
	# Picture height, 3D detail height, frame limit, floor mirror height.
	# A 5K screen has far too many pixels to fill 60 times a second, so we draw smaller and scale up.
	var q = [[1440.0, 1080.0, 60, 360.0], [1080.0, 720.0, 30, 0.0], [2160.0, 1440.0, 0, 720.0]][i]
	var window = get_window()
	var real = max(1.0, window.size.y)
	var tall = min(real, q[0])
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(roundi(tall * 16.0 / 9.0), int(tall))
	ui.scale = Vector2.ONE * max(1.0, tall / 900.0)
	window.scaling_3d_scale = clampf(q[1] / tall, 0.25, 1.0)
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR
	city.reflections(min(q[3], tall * 0.5) / real if q[3] > 0.0 else 0.0)
	Engine.max_fps = q[2]
	env.ssao_enabled = i == 2
	env.volumetric_fog_enabled = i != 1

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
	known = not song.drops.is_empty()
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

func breathe():
	fire = 4.0
	cool = 14.0

func level(a, low, high):
	var m = a.get_magnitude_for_frequency_range(low, high).length()
	return clampf((linear_to_db(m) + 60.0) / 55.0, 0.0, 1.0)

func _process(delta):
	if get_window().size != resized:
		resized = get_window().size
		set_quality(quality)
	t += delta
	var a = analysers[source]
	var v = [level(a, 20, 160), level(a, 300, 2000), level(a, 4000, 10000)]
	var bass = v[0]
	for i in 3:
		peaks[i] = max(v[i], peaks[i] - delta * 0.03)
		if auto:
			v[i] = v[i] / max(peaks[i], 0.4)
		v[i] = clampf(v[i] * gains[i], 0.0, 1.0)
	fast = lerpf(fast, bass, 1.0 - exp(-delta * 3.0))
	# Usual bass level: a plain average at first, so a steady intro is not mistaken for a drop
	heard += delta
	slow = lerpf(slow, bass, max(1.0 - exp(-delta * 0.2), delta / heard))
	# At most about 3 pulses a second
	if bass > fast * 1.08 and bass > 0.35 and t - last_kick > 0.34:
		kick = 1.0
		last_kick = t
	kick = move_toward(kick, 0.0, delta * 3.0)
	cool -= delta
	fire = max(fire - delta, 0.0)
	var drop = heard > 8.0 and cool <= 0.0 and fast > slow * 1.2 and fast > 0.45
	var hush = false
	if player.playing and song:
		var now = player.get_playback_position()
		var month = memory.month()
		song.seconds[month] = song.seconds.get(month, 0.0) + delta
		for d in song.drops:
			if d > now and d - now < 2.0:
				hush = true
			if known and now >= d and now - d < 0.5 and fire <= 0.0:
				breathe()
		if not known and drop:
			breathe()
			song.drops.append(now)
	elif source == 1 and drop:
		breathe()
	var guest = party.poll()
	if guest == "fire" and cool < 10.0:
		breathe()
	elif guest == "spark":
		city.burst()
	env.tonemap_exposure = lerpf(env.tonemap_exposure, 0.4 if hush else 1.0, 1.0 - exp(-delta * 2.0))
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
	city.react(t, delta, v[0], v[2], kick, fire > 0.0, you.position if you.free else Layout.EYE, cam.position, -cam.global_basis.z)

func _exit_tree():
	mic.stop()
	memory.save()
