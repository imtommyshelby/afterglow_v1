extends Node
# Start with APP=1. The game listens to the computer while something else plays. Prints what it hears
var m
func _ready():
	await get_tree().process_frame
	m = get_tree().current_scene
	print("extension: ", m.sound.native != null)
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	m.sound.switch("computer:", true, "Everything on this computer")
	m.hud.show_page("sound")
	for i in 16:
		await get_tree().create_timer(1).timeout
		var e = m.ear
		print("%2d s  %s  bass %.2f mids %.2f highs %.2f awake %.2f energy %.2f tempo %.2f | song: %s own %s playing %s at %.0f | %s" % [i, m.sound.state_words("computer:"), e.bass, e.mids, e.highs, e.awake, e.energy, e.tempo, m.now.title.length() > 0, m.now.own, m.now.playing, m.now.position, m.sound.fix(false)[0].left(60) if i in [1, 12, 15] else ""])
		if i == 12:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/live.png")
	print("END")
	get_tree().quit()
