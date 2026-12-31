# Everything Afterglow listens to besides its own songs: the whole computer, single apps, microphones and line-in, several at once.
# The listening itself is done by our small extension (the native/ folder), because Godot cannot hear other programs.
# Sound is only measured. It is never saved and never leaves this computer.
extends Node

const FILE = "user://sound.json"
const WAITING = 0        # the same numbers as in native/core.h
const OPENING = 1
const RUNNING = 2
const NO_PERMISSION = 3
const FAILED = 4
var native               # null if the extension does not run on this computer
var on = {}              # what is switched on: "computer:" or "app:..." or "input:..." = {id, name, state, quiet, opened, levels}
var found = {"apps": [], "inputs": [], "output": {"name": "", "kind": "unknown"}}
var media = {}           # what another player is playing: title, artist, album, app, playing, position, duration, cover, by
var cover                # its picture
var voice = 0            # the karaoke microphone. It is not part of the music
var old_mic              # Godot's own microphone, only used when the extension is missing
var old_ear
var pretend = Callable()  # tests put a make-believe singer here, so no microphone is opened
var clock = 0.0
var loud = 0.0           # how loud everything is right now, for the meter

func _ready():
	if ClassDB.class_exists("NativeSound"):
		native = ClassDB.instantiate("NativeSound")
		native.ask("bands", ",".join(preload("res://ear.gd").BANDS.map(func(b): return "%d,%d" % b)))
		native.ask("media start", helper_folder())
	for row in saved():
		if row is Dictionary and row.get("source") is String and row.get("name") is String:
			switch(row.source, true, row.name, false)

# The song title helper runs as its own small program, so on a Mac it must lie next to Afterglow as real files
func helper_folder():
	if OS.get_name() != "macOS":
		return ""
	if OS.has_feature("template"):
		# macOS does not let other programs load files that came with a download, so the helper runs from a copy
		var from = OS.get_executable_path().get_base_dir().path_join("../Resources/media").simplify_path()
		var to = OS.get_user_data_dir().path_join("media")
		copy_folder(from, to)
		return to
	return ProjectSettings.globalize_path("res://addons/afterglow_sound/mac")

func copy_folder(from, to):
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		var data = FileAccess.get_file_as_bytes(from.path_join(f))
		if FileAccess.get_file_as_bytes(to.path_join(f)) != data:
			var copy = FileAccess.open(to.path_join(f), FileAccess.WRITE)
			if copy:
				copy.store_buffer(data)
	for d in DirAccess.get_directories_at(from):
		copy_folder(from.path_join(d), to.path_join(d))

func saved():
	var data = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	return data if data is Array else []

func save():
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(on.keys().map(func(s): return {"source": s, "name": on[s].name})))

# "computer:" is everything except Afterglow itself, "app:<which>" one program, "input:<which>" a microphone or line-in
func switch(source, yes, called = "", remember = true):
	if yes and not on.has(source):
		var row = {"id": 0, "name": called, "state": OPENING, "quiet": -1.0, "opened": 0, "levels": [0.0, 0.0, 0.0, 0.0]}
		if native:
			if source.begins_with("input:"):
				native.ask("ask permission", "microphone")
			row.id = int(native.ask("open", source))
		elif source.begins_with("input:"):
			use_old_mic(true)
		on[source] = row
	elif not yes and on.has(source):
		if native:
			native.ask("close", str(on[source].id))
		elif source.begins_with("input:"):
			use_old_mic(false)
		on.erase(source)
	if remember:
		save()

func use_old_mic(yes):
	if old_mic == null:
		AudioServer.add_bus()
		var bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Mic")
		AudioServer.set_bus_volume_db(bus, -80.0)
		AudioServer.add_bus_effect(bus, AudioEffectSpectrumAnalyzer.new())
		old_ear = AudioServer.get_bus_effect_instance(bus, 0)
		old_mic = AudioStreamPlayer.new()
		old_mic.stream = AudioStreamMicrophone.new()
		old_mic.bus = "Mic"
		add_child(old_mic)
	if yes:
		old_mic.play()
	else:
		old_mic.stop()

# How loud bass, mids, highs and everything are, for ear.gd. "own" listens to the songs that Afterglow plays itself
func levels(own):
	var sum = [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var b = preload("res://ear.gd").BANDS[i]
		sum[i] = own.get_magnitude_for_frequency_range(b[0], b[1]).length_squared() if own else 0.0
	for source in on:
		var row = on[source]
		if native:
			var q = JSON.parse_string(native.ask("hear", str(row.id)))
			if not q is Array:
				continue
			row.levels = q.slice(0, 4)
			row.state = int(q[4])
			row.quiet = q[5]
			row.opened = int(q[6])
			# On Linux "the computer" includes Afterglow itself
			if own and source == "computer:" and OS.get_name() == "Linux":
				continue
		elif old_ear:
			for i in 4:
				var b = preload("res://ear.gd").BANDS[i]
				row.levels[i] = old_ear.get_magnitude_for_frequency_range(b[0], b[1]).length()
			row.state = RUNNING
		for i in 4:
			sum[i] += row.levels[i] * row.levels[i]
	for i in 4:
		sum[i] = sqrt(sum[i])
	loud = sum[3]
	return sum

# Which apps and inputs are there? Ask only while a menu shows them
func look():
	if native:
		var q = JSON.parse_string(native.ask("inputs", ""))
		if q is Dictionary and q.has("output"):
			found = q
	else:
		found.inputs = Array(AudioServer.get_input_device_list()).map(func(n): return {"id": n, "name": n, "normal": n == "Default"})
	return found

func state_words(source):
	var row = on[source]
	if not native:
		return "Listening" if source.begins_with("input:") else "Not possible on this computer"
	match row.state:
		RUNNING:
			return "Hears sound" if row.quiet >= 0.0 and row.quiet < 1500.0 else "Listening. It is quiet right now"
		WAITING:
			return "Waiting for %s to open" % row.name
		NO_PERMISSION:
			return "Not allowed yet"
		FAILED:
			return "Trying again: " + native.ask("error", str(row.id))
	return "Starting. If your computer asks for permission, allow it"

# ---- What other players are playing

func on_battery():
	return native != null and native.ask("battery", "") == "1"

func press(key):
	if native:
		native.ask("press", key)

func _process(delta):
	clock += delta
	if native == null or clock < 0.4:
		return
	clock = 0.0
	var q = JSON.parse_string(native.ask("media", "")) if native.ask("media", "") else null
	var before = media.get("cover", -1)
	media = q if q is Dictionary else {}
	if media.get("cover", -1) != before:
		cover = picture(native.bytes("cover", "")) if media else null

static func picture(data):
	if data.size() < 16:
		return null
	var image = Image.new()
	var error = FAILED
	if data[0] == 0xFF and data[1] == 0xD8:
		error = image.load_jpg_from_buffer(data)
	elif data[0] == 0x89 and data[1] == 0x50:
		error = image.load_png_from_buffer(data)
	elif data[0] == 0x52 and data[8] == 0x57:
		error = image.load_webp_from_buffer(data)
	elif data[0] == 0x42 and data[1] == 0x4D:
		error = image.load_bmp_from_buffer(data)
	if error != OK or image.is_empty():
		return null
	image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# ---- Karaoke: the microphone, only while you sing

func open_voice(source = "input:"):
	close_voice()
	if pretend.is_valid():
		return true
	if native:
		native.ask("ask permission", "microphone")
		voice = int(native.ask("open", source))
	return voice > 0

func close_voice():
	if voice and native:
		native.ask("close", str(voice))
	voice = 0

# [hertz, how clear the note is, how loud]
func pitch():
	if pretend.is_valid():
		return pretend.call()
	var q = JSON.parse_string(native.ask("pitch", str(voice))) if voice else null
	return q if q is Array else [0.0, 0.0, 0.0]

func voice_state():
	var q = JSON.parse_string(native.ask("hear", str(voice))) if voice else null
	return int(q[4]) if q is Array else -1

# ---- The "Fix sound" button: finds out what is wrong, repairs what it can, and says the rest in plain words

func fix(own_playing):
	look()
	if native == null:
		return ["Your computer cannot share its sound with Afterglow. Use \"My music\" to play song files, or switch on a microphone.", ""]
	if on.is_empty() and not own_playing:
		switch("computer:", true, "Everything on this computer")
		return ["Nothing was switched on, so I switched on the sound of this computer. Now play a song anywhere.", ""]
	var denied = on.keys().filter(func(s): return on[s].state == NO_PERMISSION)
	if denied:
		return ["Your computer does not allow Afterglow to use the microphone yet. Allow it in the settings, then come back.", "microphone"]
	if on.values().any(func(r): return r.quiet >= 0.0 and r.quiet < 1500.0):
		return ["Afterglow hears sound. All is well.", ""]
	# Open everything again. That helps when a device went away without telling
	for source in on.keys():
		native.ask("lose", str(on[source].id))
	var playing = found.apps.filter(func(a): return a.playing)
	var single = on.keys().filter(func(s): return s.begins_with("app:"))
	if playing and on.has("computer:"):
		if OS.get_name() == "macOS":
			return ["%s is playing, but no sound arrives. Most likely macOS does not allow it yet. In the settings, switch Afterglow on under \"System Audio Recording Only\", then come back." % playing[0].name, "sound"]
		return ["%s is playing, but no sound arrives. I opened the input again. Check that its volume is not zero." % playing[0].name, ""]
	if single and not on.has("computer:"):
		var waiting = on[single[0]].name
		return ["Afterglow only listens to %s, and it is silent. Play something there, or switch on \"This computer\"." % waiting, ""]
	if media.get("playing"):
		return ["%s says it is playing, but not on this computer. Maybe it plays on your phone or in another room. Choose this computer there." % preload("res://music/now.gd").nice(media.app), ""]
	return ["Nothing is playing right now. Start a song in any app. I opened the inputs again, to be sure.", ""]

func open_settings(which):
	match OS.get_name():
		"macOS":
			OS.shell_open("x-apple.systempreferences:com.apple.preference.security?" + ("Privacy_Microphone" if which == "microphone" else "Privacy_ScreenCapture"))
		"Windows":
			OS.shell_open("ms-settings:privacy-microphone")

func _exit_tree():
	if native:
		close_voice()
		native.ask("media stop", "")
