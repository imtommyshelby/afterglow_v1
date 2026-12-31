extends Node
# Postcard, party mode, pictures and lyrics dropped on the window. Args: folder made by songs.py
var wrong = 0
func ok(what, good, more = ""):
	wrong += 0 if good else 1
	print("PASS  " if good else "FAIL  ", what, "  ", more if not good else "")
func wait(s): await get_tree().create_timer(s).timeout
func ask(path):
	var h = HTTPRequest.new()
	add_child(h)
	h.request("http://127.0.0.1:8910" + path)
	var r = await h.request_completed
	h.queue_free()
	return [r[1], r[3].get_string_from_utf8()]
func _ready():
	var D = OS.get_cmdline_user_args()[0]
	await get_tree().process_frame
	var m = get_tree().current_scene
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	AudioServer.set_bus_volume_db(0, -80)
	m._on_drop([D + "/music/tagged.wav"])
	await wait(1.5)
	DirAccess.remove_absolute(D + "/afterglow-postcard.png")
	await m.postcard()
	var card = Image.load_from_file(D + "/afterglow-postcard.png")
	ok("postcard saved", card != null and card.get_width() >= 640 and m.hud.note.text.begins_with("Saved to"), m.hud.note.text)
	await wait(.5)
	ok("the bar comes back after it", not m.hud.posing and m.hud.bar.visible)
	var text = m.party.start()
	ok("party mode gives an address", text.contains("8910"), text)
	var page = await ask("/")
	ok("a phone gets the page", page[0] == 200 and page[1].contains("<"), str(page))
	m.cool = 0.0; m.fire = 0.0
	await ask("/fire"); await wait(.3)
	ok("a phone can call the fire", m.fire > 0.0)
	var image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	image.fill(Color.RED)
	image.save_png(D + "/red.png")
	m._on_drop([D + "/red.png"])
	ok("a dropped picture is on the screens", m.hud.note.text.contains("giant screens"), m.hud.note.text)
	m._on_drop([D + "/music/tagged.lrc"])
	ok("dropped lyrics are read", m.hud.note.text.contains("Lyrics ready"), m.hud.note.text)
	print("wrong: ", wrong, "\nEND")
	get_tree().quit()
