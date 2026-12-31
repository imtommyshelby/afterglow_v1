extends Node
# The bar and menus with the keyboard only, fading, "Fix sound", and songs of other players. Nothing real is touched: the extension is played by a stand-in.
# Args: folder, then "menus" or "players"
class Fake:
	var media_ = {}
	var hear_ = [0.0, 0.0, 0.0, 0.0, 2, -1, 1]
	var inputs_ = {"apps": [], "inputs": [], "output": {"name": "Test", "kind": "headphones"}}
	var pressed = []
	var battery = "0"
	func bytes(_a, _b): return PackedByteArray()
	func ask(what, value):
		match what:
			"open": return "1"
			"hear": return JSON.stringify(hear_)
			"inputs": return JSON.stringify(inputs_)
			"media": return JSON.stringify(media_) if media_ else ""
			"battery": return battery
			"press": pressed.append(value)
		return ""
var wrong = 0
var m
func ok(what, good, more = ""):
	wrong += 0 if good else 1
	print("PASS  " if good else "FAIL  ", what, "  ", more if not good else "")
func wait(s): await get_tree().create_timer(s).timeout
func key(code):
	for down in [true, false]:
		var e = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame
func at(): return get_viewport().gui_get_focus_owner()
func word(): return at().get_meta("word").text if at() and at().has_meta("word") else str(at())
var born = Time.get_ticks_msec()
func _exit_tree(): print("seconds: ", (Time.get_ticks_msec() - born) / 1000, ", frames: ", Engine.get_process_frames())
func _ready():
	await get_tree().process_frame
	m = get_tree().current_scene
	var hud = m.hud
	ok("guide on the first start", hud.guide != null)
	hud.welcomed()
	m.memory.settings.welcomed = true
	m.sound.native.ask("media stop", "")
	var f = Fake.new()
	m.sound.native = f
	m.sound.on = {}
	m.sound.media = {}
	await wait(.2)
	if OS.get_cmdline_user_args()[1] == "menus":
		await menus(hud)
	else:
		await players(hud, f)
	print("wrong: ", wrong, "\nEND")
	get_tree().quit()
func menus(hud):
	await key(KEY_M)
	ok("M opens the bar on Play", word() == "Play" and hud.bar.visible, word())
	await key(KEY_RIGHT); await key(KEY_RIGHT)
	ok("arrows walk along the bar", word() == "Sound", word())
	await key(KEY_ENTER)
	ok("Enter opens a menu and goes into it", hud.open_page == "sound" and at() != null and hud.pages.sound.panel.is_ancestor_of(at()), str(at()))
	await key(KEY_SPACE)
	ok("Space switches the computer on", m.sound.on.has("computer:"), str(m.sound.on.keys()))
	await key(KEY_ESCAPE)
	ok("Esc closes it and goes back to its button", hud.open_page == "" and word() == "Sound", word())
	await key(KEY_ESCAPE)
	ok("Esc again gives the keys back to the city", at() == null and not hud.busy())
	for k in [[KEY_I, "sound"], [KEY_T, "songs"], [KEY_K, "karaoke"]]:
		await key(k[0]); var was = hud.open_page; var inside = at() != null
		await key(KEY_ESCAPE); await key(KEY_ESCAPE)
		ok("key for " + k[1], was == k[1] and inside and hud.open_page == "" and at() == null, was)
	for p in ["look", "more"]:
		hud.by_key = true; hud.show_page(p)
		var start = at(); var seen = {}
		for i in 40:
			if at() == null or seen.has(at()): break
			seen[at()] = true
			await key(KEY_TAB)
		ok("Tab reaches everything in " + p, start != null and seen.size() >= 4, str(seen.size()))
		hud.close(); await key(KEY_ESCAPE)
	await key(KEY_M); await key(KEY_W)
	ok("walking keys leave the bar", at() == null)
	hud.idle = 0.0; await wait(.5); var before = hud.shown
	hud.idle = 3.9; await wait(1.2)
	ok("the bar fades when nothing happens", before == 1.0 and not hud.bar.visible, "%.2f %.2f" % [before, hud.shown])
	await key(KEY_M); await key(KEY_H)
	await wait(.9); ok("H hides everything", not hud.bar.visible)
	hud.away = false; await key(KEY_ESCAPE)
func players(hud, f):
	# Fix sound
	var s = m.sound
	s.on = {}
	ok("fix: nothing on", s.fix(false)[0].contains("switched on the sound") and s.on.has("computer:"))
	f.hear_ = [.3, .3, .2, .4, 2, 5, 1]; await wait(.1)
	ok("fix: all well", s.fix(false)[0].contains("All is well"))
	f.hear_ = [0, 0, 0, 0, 2, -1, 1]; await wait(.1)
	ok("fix: silence", s.fix(false)[0].contains("Nothing is playing"))
	f.inputs_.apps = [{"id": "x", "name": "Some Player", "playing": true}]
	ok("fix: macOS does not allow it", s.fix(false)[1] == "sound" or OS.get_name() != "macOS")
	f.inputs_.apps = []
	s.switch("input:", true, "Mic", false); f.hear_ = [0, 0, 0, 0, 3, -1, 1]; await wait(.1)
	ok("fix: microphone not allowed", s.fix(false)[1] == "microphone")
	s.switch("input:", false, "", false)
	# Another player's songs
	f.hear_ = [0, 0, 0, 0, 2, -1, 1]
	f.media_ = {"title": "Rain Song", "artist": "Nobody", "album": "", "app": "com.spotify.client", "by": "t", "playing": true, "position": 30.0, "duration": 200.0, "cover": 0}
	await wait(5.0)
	ok("a silent song does not count", m.song == null and m.now.title == "Rain Song")
	f.hear_ = [.3, .3, .2, .4, 2, 5, 1]
	await wait(5.0)
	ok("a song in another player becomes a resident", m.song != null and m.song.title == "Rain Song" and m.song.plays[m.memory.month()] == 1, str(m.song))
	ok("the bar shows it", hud.parts.title.text == "Rain Song" or not hud.bar.visible)
	var first = m.song
	m.play_pressed(); m.now.press("next"); m.now.seek(12.0)
	ok("the buttons reach the other player", f.pressed == ["toggle", "next", "seek 12.00"], str(f.pressed))
	f.media_.title = "Another"; f.media_.position = 0.0; await wait(1.5)
	f.media_.title = "Third"; await wait(5.5)
	ok("a skipped song does not count", not m.memory.songs.values().any(func(x): return x.title == "Another") and m.song.title == "Third")
	ok("the same song from a file is the same resident", is_same(m.memory.song("abc", "Rain Song", "Nobody"), first))
	f.media_ = {}; await wait(.8)
	ok("player closed", m.song == null and m.now.title == "")
	# Battery
	var usual = Engine.max_fps
	f.battery = "1"; await wait(1.3)
	ok("30 pictures a second on battery", Engine.max_fps == 30 and usual != 30, "%d %d" % [usual, Engine.max_fps])
	f.battery = "0"; await wait(1.3)
	ok("back to normal when plugged in", Engine.max_fps == usual)
