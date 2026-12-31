extends Node
# Does anything pile up? Stands at the crossing and prints frame time, objects and memory every 4 seconds.
# Args: folder made by songs.py, then "stay" or "jump" (arrive again and again)
func _ready():
	await get_tree().process_frame
	var m = get_tree().current_scene
	m.graphics.chosen.protect = false
	m.graphics.chosen.quality = 1
	m.graphics.level = 1
	m.graphics.apply()
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	get_window().mode = Window.MODE_FULLSCREEN
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	m._on_drop([OS.get_cmdline_user_args()[0] + "/loud.wav"])
	await get_tree().create_timer(4).timeout
	m.graphics.set_process(false)
	Engine.max_fps = 0
	m.you.start_walking()
	m.you.jump(Vector3(-6, 0.2, -15), 0.4)
	for i in 8:
		if OS.get_cmdline_user_args()[1] == "jump":
			m.you.free = false
			await get_tree().create_timer(1.0).timeout
			m.you.start_walking()
			m.you.jump(Vector3(-6, 0.2, -15), 0.4)
		await get_tree().create_timer(1.5).timeout
		var from = Time.get_ticks_usec()
		var gpu = 0.0
		for k in 120:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid()) / 120.0
		print("%5.2f ms (graphics chip %5.2f, script %4.2f)  nodes %d  objects drawn %d  calls %d  orphans %d  memory %d MB  energy %.2f" % [(Time.get_ticks_usec() - from) / 120000.0, gpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, m.ear.energy])
	print("END")
	get_tree().quit()
