extends Node
# Takes a picture of the bar and of every menu. Args: folder made by songs.py
var out
var m
func snap(x):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/menu_" + x + ".png")
func wait(s): await get_tree().create_timer(s).timeout
func _ready():
	out = OS.get_cmdline_user_args()[0]
	await get_tree().process_frame
	m = get_tree().current_scene
	await wait(3)
	await snap("welcome1")
	m.hud.guide.show_step(1); await wait(.4); await snap("welcome2")
	m.hud.guide.show_step(2); await wait(.4); await snap("welcome3")
	m.hud.welcomed()
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	m._on_drop([out + "/music/Album", out + "/music/tagged.wav"])
	await wait(1.5)
	m.player.go(1)
	await wait(1.0)
	await snap("bar")
	for p in ["sound", "songs", "karaoke", "look", "more"]:
		m.hud.show_page(p); await wait(.6); await snap(p)
	print("fps ", Engine.get_frames_per_second())
	print("END")
	get_tree().quit()
