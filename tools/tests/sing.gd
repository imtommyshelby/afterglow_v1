extends Node
# A pretend singer. Takes pictures and checks what karaoke does. Args: folder made by songs.py, "pictures" or "checks"
var m
var out
var t0 = 0.0
var tune = [[0.8, 0], [0.5, 57], [0.5, 60], [2.2, 64], [0.6, 0], [0.5, 62], [0.5, 65], [0.4, 67], [2.6, 69], [0.7, 0], [0.5, 67], [0.5, 64], [2.4, 60]]
var clock = 0.0
func voice():
	var t = fposmod(clock, 12.7)
	for n in tune:
		if t < n[0]:
			return [440.0 * pow(2.0, (n[1] + sin(clock * 34.0) * 0.25 - 69.0) / 12.0), 0.93, 0.08] if n[1] else [0.0, 0.1, 0.0008]
		t -= n[0]
	return [0.0, 0.0, 0.0008]
func _process(d): clock += d
func snap(x):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/sing_" + x + ".png")
func wait(s): await get_tree().create_timer(s).timeout
func _ready():
	out = OS.get_cmdline_user_args()[0]
	await get_tree().process_frame
	m = get_tree().current_scene
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	m.sound.pretend = voice
	FileAccess.open(out + "/loud.lrc", FileAccess.WRITE).store_string("[ti:Test]\n[offset:0]\n[00:02.00]雨の街に 灯りがともる\n[00:06.50][00:20.00]Lights are waking in the rain\n[00:11.00]Sing with me tonight\n[00:14.00]\n[00:18.00]さあ、もう一度\n")
	m._on_drop([out + "/loud.wav"])
	await wait(2.5)
	m.hud.show_page("karaoke"); await wait(.5); await snap("page")
	m.hud.close()
	clock = 0.0
	m.karaoke.start()
	for s in [5.5, 9.3, 14.0]:
		while clock < s: await get_tree().process_frame
		await snap(str(s))
		print("%.1f s  note %.1f  height %.2f  held %.1f  long %d  bloom %.2f  fps %d" % [clock, m.karaoke.note, m.karaoke.height, m.karaoke.held, m.karaoke.long_notes, m.karaoke.stage.bloom, Engine.get_frames_per_second()])
	m.karaoke.stage.bloom = 0.9
	m.karaoke.stop(true)
	await wait(3.0); await snap("cheer")
	print("END")
	get_tree().quit()
