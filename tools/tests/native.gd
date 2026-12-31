extends SceneTree
# Checks the sound extension on the computer it runs on. GitHub runs this on Windows, Linux and macOS after building it.
# godot --headless --path . -s tools/tests/native.gd -- [hears] [title] [a song file to unpack ...]
#   hears: something must be playing, and Afterglow must hear it.  title: a player must be telling its song (tools/tests/fake_player.py)
var wrong = 0
func ok(what, good, more = ""):
	wrong += 0 if good else 1
	print("PASS  " if good else "FAIL  ", what, "  ", more)
func _init():
	var want = Array(OS.get_cmdline_user_args())
	ok("the extension is there", ClassDB.class_exists("NativeSound"))
	if wrong:
		quit(1)
		return
	var n = ClassDB.instantiate("NativeSound")
	ok("it answers", n.ask("version", "") == "1")
	n.ask("bands", "20,250,250,4000,4000,16000,20,16000")
	var found = JSON.parse_string(n.ask("inputs", ""))
	ok("lists apps and inputs", found is Dictionary and found.has("apps") and found.has("inputs") and found.has("output"), str(found))
	ok("battery", n.ask("battery", "") in ["0", "1"], n.ask("battery", ""))
	var id = n.ask("open", "computer:")
	var loudest = 0.0
	var state = -1
	for i in 60:
		await create_timer(0.1).timeout
		var q = JSON.parse_string(n.ask("hear", id))
		loudest = maxf(loudest, q[3])
		state = int(q[4])
		if loudest > 0.005: break
	if "hears" in want:
		ok("hears what this computer plays", loudest > 0.005, "loudness %.4f, state %d, %s" % [loudest, state, n.ask("error", id)])
	else:
		ok("opening the computer's sound does not crash", true, "state %d, %s" % [state, n.ask("error", id)])
	n.ask("media start", "")
	for i in 30:
		await create_timer(0.1).timeout
		if n.ask("media", ""): break
	var m = JSON.parse_string(n.ask("media", "")) if n.ask("media", "") else {}
	if "title" in want:
		ok("title and artist of another player", m.get("title") == "雨の歌" and m.get("artist") == "Nobody", str(m))
		ok("position and length", absf(m.get("duration", 0.0) - 200.0) < 0.1 and m.get("position", -1.0) >= 30.0, "%s of %s" % [m.get("position"), m.get("duration")])
		n.ask("press", "next")
		for i in 30:
			await create_timer(0.1).timeout
			m = JSON.parse_string(n.ask("media", ""))
			if m and m.title != "雨の歌": break
		ok("the Next button reaches the player", m.get("title") == "Second Song", str(m))
	for file in want:
		if file.contains("."):
			var data = n.bytes("decode", file)
			var rate = data.decode_u32(0) if data.size() > 4 else 0
			ok("unpacks " + file.get_file(), rate > 8000 and data.size() > rate, "%d Hz, %.2f s" % [rate, (data.size() - 4) / 4.0 / maxi(rate, 1)])
	n.ask("close", id)
	n.ask("media stop", "")
	print("wrong: ", wrong)
	quit(1 if wrong else 0)
