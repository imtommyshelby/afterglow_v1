extends Node
# Residents: looks, buildings, arrivals, presents, fading, ruins, coming back. It makes its own save file. Args: folder made by songs.py
var wrong = 0
var today
var key
func check(what, ok, extra = ""):
	wrong += 0 if ok else 1
	print("PASS  " if ok else "FAIL  ", what, "  ", extra)
func wait(s): await get_tree().create_timer(s).timeout
func one(title, age, plays): return {"title": title, "plays": {"2026-10": plays}, "seconds": {}, "drops": [], "last": today - age}
func _init():
	today = int(Time.get_unix_time_from_system() / 86400.0)
	var songs = {}
	for i in 60: songs["k%d" % i] = one("Song %d" % i, i, 1 + i % 50)
	songs["old"] = {"title": "Old save", "plays": {"2026-08": 3}, "seconds": {}, "drops": []}
	var f = FileAccess.open("user://memory.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(songs))
	f.close()
func worn(m, k):
	var h = m.memory.songs[k].resident.home
	return m.city.world.plan.ruins.get(Vector2i(h[0], h[1]), {}).get(int(h[2]), 0.0)
func _ready():
	await get_tree().process_frame
	var m = get_tree().current_scene
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	m.sound.native.ask("media stop", "")
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	var songs = m.memory.songs
	var R = m.city.residents
	await wait(0.4)
	var seen = {}
	var twins = 0
	for s in songs.values():
		for mark in R.marks(s.resident):
			if seen.has(mark): twins += 1
			seen[mark] = true
	check("61 songs, nobody shares a name, face and hair, body and coat, or building", twins == 0, twins)
	check("everybody has a building", songs.values().all(func(s): return s.resident.has("home")))
	check("20 newest wait outside", R.list.size() == 20)
	check("save without a date gets one", songs.old.last < today - 100 and songs.old.last > today - 140, today - songs.old.last)
	check("faded after 19 days", absf(R.find("k19").fade - 5.0 / 31.0) < 0.01, R.find("k19").fade)
	check("ruin grows with time", worn(m, "k20") == 0.0 and worn(m, "k59") > 0.4 and worn(m, "old") == 1.0, [worn(m, "k59"), worn(m, "old")])
	set_meta("was", JSON.stringify(songs.k3.resident))
	DirAccess.copy_absolute(OS.get_cmdline_user_args()[0] + "/music/tagged.wav", "user://t.wav")
	key = FileAccess.get_md5("user://t.wav")
	m._on_drop([ProjectSettings.globalize_path("user://t.wav")])
	await wait(1.5)
	check("a new song brings somebody", R.find(key) != null and m.you.note.contains("new in town"), m.you.note)
	check("still 20 at most", R.list.filter(func(r): return not r.leaving).size() == 20)
	check("the resident is in the save file", FileAccess.get_file_as_string("user://memory.json").contains(songs[key].resident.name))
	songs[key].plays["2026-11"] = 4 - 1
	await wait(6.0)
	check("the guest walks to the railing", R.find(key).guest and R.find(key).path.size() < 2)
	m._on_drop([ProjectSettings.globalize_path("user://t.wav")])
	await wait(1.5)
	check("5 plays earn a drone", R.find(key).gifts == 1 and m.you.note.contains("earned"), m.you.note)
	set_meta("block", m.city.world.streets[Vector2i(songs.old.resident.home[0], songs.old.resident.home[1])] if m.city.world.streets.has(Vector2i(songs.old.resident.home[0], songs.old.resident.home[1])) else null)
	songs.old.last = today
	songs.old.plays["2026-12"] = 1
	m.city.song_started("old", today, true)
	check("a returning resident says so", m.you.note.contains("is back"), m.you.note)
	check("their building is repaired", worn(m, "old") == 0.0)
	songs.k5.last = today - 80
	m.city.song_started("old", today, true)
	check("somebody forgotten starts to leave", R.list.any(func(r): return r.key == "k5" and r.leaving))
	await wait(5.0)
	check("and is gone a moment later", not R.list.any(func(r): return r.key == "k5"))
	check("the rebuilt block has replaced the old one", m.city.world.waiting.is_empty() and m.city.world.again.is_empty())
	check("same person every time", JSON.stringify(songs.k3.resident) == get_meta("was"))
	m.you.start_walking()
	m.you.jump(Vector3(0, 0.2, -16), 0.0)
	seed(3)
	for i in 9:
		songs["t%d" % i] = one("Train %d" % i, 0, 1)
		m.city.song_started("t%d" % i, today, false)
	await wait(0.2)
	check("all three ways to arrive happen", R.list.any(func(r): return not r.here) and R.list.any(func(r): return not r.path.is_empty()) and R.list.any(func(r): return r.seen < 1.0 and r.path.is_empty()))
	await wait(0.02)
	Engine.time_scale = 4.0
	await wait(60)   # four times as fast: 15 seconds
	Engine.time_scale = 1.0
	var lost = R.list.filter(func(r): return not r.here or r.node.position.distance_to(r.spot) > 0.1)
	check("everybody reached their place", lost.is_empty(), lost.map(func(r): return [r.name, r.here, r.path]))
	print("wrong: ", wrong, "\nEND")
	get_tree().quit()
