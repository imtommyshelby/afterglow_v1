extends Node
# Milliseconds a frame, uncapped, in different situations. They take turns, because the Mac gets slower when it is warm.
# Args: folder made by songs.py, then the situations to compare (see situation() below)
var m   # situations: none bar sound songs look more karaoke sing crossing crossing_bar crossing_wave
var sums = {}
func _ready():
	await get_tree().process_frame
	m = get_tree().current_scene
	m.graphics.chosen.protect = false
	m.graphics.chosen.limit = 4
	m.graphics.chosen.quality = 1
	m.graphics.level = 1
	m.graphics.apply()
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	get_window().mode = Window.MODE_FULLSCREEN
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	m.sound.pretend = func(): return [330.0, 0.9, 0.08]   # no microphone is opened
	m._on_drop([OS.get_cmdline_user_args()[0] + "/loud.wav"])
	await get_tree().create_timer(6).timeout
	m.graphics.set_process(false)
	Engine.max_fps = 0
	var all = Array(OS.get_cmdline_user_args()).slice(1)
	for round_ in 3:
		for s in all:
			situation(s)
			await get_tree().create_timer(1.2).timeout
			var from = Time.get_ticks_usec()
			for i in 120: await get_tree().process_frame
			sums[s] = sums.get(s, []) + [(Time.get_ticks_usec() - from) / 120000.0]
	for s in all: print("%-10s %5.2f ms   %s" % [s, sums[s].reduce(func(a, b): return a + b) / 3.0, sums[s].map(func(x): return snappedf(x, 0.01))])
	print("music: awake %.2f, energy %.2f" % [m.ear.awake, m.ear.energy])
	print(m.graphics.words().replace("\n", ", "))
	print("END")
	get_tree().quit()
func situation(s):
	m.hud.show_page("")
	m.hud.idle = 99.0
	m.hud.shown = 0.0
	if s.begins_with("crossing"):
		m.you.start_walking()
		m.you.jump(Vector3(-6, 0.2, -15), 0.4)
		if s == "crossing_bar": m.hud.idle = -99.0
		if s == "crossing_wave": m.breathe()
	else:
		m.you.free = false
	if s == "bar": m.hud.idle = -99.0
	elif s in ["sound", "songs", "look", "more", "karaoke"]: m.hud.show_page(s); m.hud.idle = -99.0
	elif s == "sing" and not m.karaoke.singing: m.karaoke.start(true)
	if s != "sing" and m.karaoke.singing: m.karaoke.stop()
