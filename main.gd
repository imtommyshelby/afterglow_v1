extends Node3D

const WORLDS = ["neon_shrine", "darbar_nights", "painted"]
var world_index = 0
var pick
var memory = preload("res://memory.gd").new()
var party = preload("res://party.gd").new()
var world
var cam
var env
var player
var mic
var hint
var box
var panel
var overlay
var song
var known = false
var queue = []
var analysers = []
var gains = [1.0, 1.0, 1.0]
var peaks = [0.5, 0.5, 0.5]
var auto = true
var source = 0
var look = Vector3(0, 4, -20)
var t = 0.0
var fast = 0.0
var slow = 0.0
var kick = 0.0
var last_kick = 0.0
var fire = 0.0
var cool = 0.0

func _ready():
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.035, 0.075)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.22, 0.4)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_bloom = 0.2
	env.glow_intensity = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.ssr_enabled = true
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.01
	env.fog_light_color = Color(0.04, 0.13, 0.22)
	env.fog_density = 0.007
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.position = Vector3(0, 3, 14)
	cam.fov = 62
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
	load_world(0)
	build_ui()
	set_quality(0)
	if FileAccess.file_exists("user://painted/backdrop.png"):
		load_world(2)
	get_window().files_dropped.connect(_on_drop)

func build_ui():
	var ui = CanvasLayer.new()
	add_child(ui)
	overlay = ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(overlay)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.hide()
	panel = PanelContainer.new()
	panel.position = Vector2(16, 16)
	ui.add_child(panel)
	box = VBoxContainer.new()
	panel.add_child(box)
	pick = option(["Neon Shrine", "Darbar Nights", "Painted World (your art)"], load_world)
	pick.select(world_index)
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
	hint.text = "Drop songs or a .gdshader file here. H hides the panel, F fullscreen."
	hint.position = Vector2(320, 24)
	ui.add_child(hint)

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

func load_world(i):
	if world:
		world.queue_free()
	world = load("res://worlds/%s.gd" % WORLDS[i]).new()
	add_child(world)
	env.fog_enabled = i == 0
	world_index = i
	if pick:
		pick.select(i)
	var painted = i == 2
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if painted else Environment.TONE_MAPPER_ACES
	env.volumetric_fog_density = 0.0 if painted else 0.01
	env.glow_bloom = 0.02 if painted else 0.2
	env.adjustment_contrast = 1.0 if painted else 1.12
	world.residents(memory.songs)

func set_source(i):
	source = i
	if i == 1:
		player.stop()
		song = null
		mic.play()
	else:
		mic.stop()

func set_quality(i):
	var q = [[0.8, 60], [0.6, 30], [1.0, 0]][i]
	get_viewport().scaling_3d_scale = q[0]
	Engine.max_fps = q[1]
	env.ssr_enabled = i != 1
	env.ssao_enabled = i != 1
	env.volumetric_fog_enabled = i != 1

func _on_drop(files):
	if files[0].get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
		for file in files:
			var stem = file.get_file().get_basename().to_lower()
			var painted = stem.begins_with("backdrop") or stem.begins_with("front") or stem.begins_with("dragon") or stem.begins_with("character")
			if painted and world_index != 2:
				load_world(2)
			var image = Image.load_from_file(file)
			hint.text = "Added " + stem if image and world.poster(image, file) else "Couldn't use that picture here."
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
	song = memory.song(FileAccess.get_md5(path), path.get_file().get_basename())
	known = not song.drops.is_empty()
	var month = memory.month()
	song.plays[month] = song.plays.get(month, 0) + 1
	memory.save()
	world.residents(memory.songs)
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
	if event.keycode == KEY_SPACE:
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
	slow = lerpf(slow, bass, 1.0 - exp(-delta * 0.2))
	# At most about 3 pulses a second
	if bass > fast * 1.08 and bass > 0.35 and t - last_kick > 0.34:
		kick = 1.0
		last_kick = t
	kick = move_toward(kick, 0.0, delta * 3.0)
	cool -= delta
	fire = max(fire - delta, 0.0)
	var drop = cool <= 0.0 and fast > slow * 1.2 and fast > 0.45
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
		if not known and drop and now > 8.0:
			breathe()
			song.drops.append(now)
	elif source == 1 and drop:
		breathe()
	var guest = party.poll()
	if guest == "fire" and cool < 10.0:
		breathe()
	elif guest == "spark":
		world.burst()
	env.tonemap_exposure = lerpf(env.tonemap_exposure, 0.4 if hush else 1.0, 1.0 - exp(-delta * 2.0))
	var want = world.eye + Vector3(sin(t * 0.13) * 3.5, sin(t * 0.21), sin(t * 0.09) * 3.0)
	var aim = world.target
	if fire > 0.0:
		want = world.eye + Vector3(-4.5, -2.5, -4.0)
		aim = world.focus()
	cam.position = cam.position.lerp(want, 1.0 - exp(-delta))
	look = look.lerp(aim, 1.0 - exp(-delta * 2.0))
	cam.look_at(look)
	world.react(t, v[0], v[1], v[2], kick, fire > 0.0)
	if overlay.visible:
		overlay.material.set_shader_parameter("bass", v[0])
		overlay.material.set_shader_parameter("mid", v[1])
		overlay.material.set_shader_parameter("high", v[2])

func _exit_tree():
	memory.save()
