extends Node
# Tags, queue, shuffle, repeat, playlists, broken files. Args: folder made by songs.py
const Player = preload("res://music/player.gd")
const Tags = preload("res://music/tags.gd")
const Sound = preload("res://music/sound.gd")
var wrong = 0
func ok(what, good, more = ""):
	wrong += 0 if good else 1
	print("PASS  " if good else "FAIL  ", what, "  ", more if not good else "")
func wait(s): await get_tree().create_timer(s).timeout
func fresh(native):
	var p = Player.new()
	p.native = native
	p.out.volume_db = -40
	get_tree().root.add_child(p)
	return p
func names(p): return p.list.map(func(t): return t.title)
func _ready():
	await get_tree().process_frame
	get_tree().current_scene.queue_free()
	await wait(.3)
	var D = OS.get_cmdline_user_args()[0] + "/music/"
	var want = {"tagged.wav": ["雨の歌", "Test Wav", 3.0, 0], "Album/02 flac.flac": ["Neon Flac", "Ünï", 3.0, 1], "Album/10 em.m4a": ["Quiet Em Four Ay", "Apple Test", 3.0, 1],
		"Album/1 first.mp3": ["夜の電車", "Em Pee Three", 4.18, 1], "Album/Disc 2/Some Band - No Tags.mp3": ["No Tags", "Some Band", 4.18, 0]}
	for f in want:
		var t = Tags.read(D + f)
		var pic = Sound.picture(Tags.cover(D + f))
		ok("tags " + f, t.title == want[f][0] and t.artist == want[f][1] and absf(t.seconds - want[f][2]) < .15 and (pic != null) == (want[f][3] == 1), str(t))
	var native = ClassDB.instantiate("NativeSound")
	var p = fresh(native)
	var said = []
	var songs = []
	p.trouble.connect(func(x): said.append(x))
	p.began.connect(func(t, k): songs.append([t.title, k.length()]))
	p.add([D + "Album", D + "tagged.wav"])
	await wait(1.2)
	ok("folder read in order", names(p) == ["夜の電車", "Neon Flac", "Quiet Em Four Ay", "broken", "No Tags", "雨の歌"], str(names(p)))
	ok("first song started", p.playing() and songs == [["夜の電車", 32]], str(songs))
	ok("cover shown", p.cover != null)
	p.next(); await wait(.5)
	ok("FLAC plays", p.track().title == "Neon Flac" and p.playing() and absf(p.length() - 3.0) < .1, str(p.length()))
	p.next(); await wait(.5)
	ok("M4A plays", p.track().title == "Quiet Em Four Ay" and p.playing(), str(said))
	p.next(); await wait(.8)
	ok("broken file skipped, next one plays", p.track().title == "No Tags" and p.playing() and said.size() == 1, str([said, p.at]))
	p.toggle(); await wait(.2)
	ok("pause", not p.playing() and p.track() != null)
	var place = p.position(); var count = songs.size()
	await wait(.4)
	ok("a paused song keeps its place", place > .1 and p.position() == place, "%.2f %.2f" % [place, p.position()])
	p.toggle(); await wait(.2)
	ok("it goes on from there, and is not a new song", p.playing() and p.position() > place and p.position() < place + .6 and songs.size() == count, "%.2f %.2f" % [place, p.position()])
	p.toggle(); p.seek(1.5); await wait(.1)
	ok("the slider works while paused", p.position() == 1.5)
	p.toggle(); await wait(.2)
	ok("and the song goes on there", p.playing() and p.position() > 1.4 and p.position() < 2.1, str(p.position()))
	ok("play again", p.playing())
	p.go(5); await wait(.4); p.seek(2.6); await wait(1.0)
	ok("stops at the end of the list", not p.playing(), str(p.at))
	p.repeat(); p.go(5); await wait(.4); p.seek(2.6); await wait(1.0)
	ok("repeat all starts over", p.playing() and p.at == 0, str(p.at))
	p.repeat(); p.go(5); await wait(.4); p.seek(2.6); await wait(1.0)
	ok("repeat one", p.playing() and p.at == 5, str(p.at))
	p.repeat()
	p.go(0); await wait(.3)
	p.move(0, 3)
	ok("moving the song that plays", p.at == 3 and p.track().title == "夜の電車" and p.playing())
	p.move(5, 0)
	ok("moving another one", p.at == 4 and names(p)[0] == "雨の歌", str(names(p)))
	var before = names(p)
	p.shuffle(true)
	ok("shuffle keeps the song that plays first", p.at == 0 and p.track().title == "夜の電車" and p.list.size() == 6)
	p.shuffle(false)
	ok("shuffle off restores the order", names(p) == before and p.track().title == "夜の電車", str(names(p)))
	p.keep("Rainy night")
	p.remove(0)
	ok("remove", p.list.size() == 5 and p.track().title == "夜の電車" and p.playing())
	var q = fresh(native)
	ok("everything is there after a restart", names(q) == names(p) and q.playlists.has("Rainy night") and not q.playing(), str(names(q)))
	q.use("Rainy night"); await wait(.6)
	ok("a playlist plays", q.list.size() == 6 and q.playing() and q.track().title == "雨の歌")
	q.forget("Rainy night")
	q.clear()
	ok("clear", q.list.is_empty() and not q.playing())
	q.add([D + "Album/notes.txt"]); await wait(.3)
	q.native = null
	q.ready_next = {}
	q.add([D + "Album/02 flac.flac"]); await wait(.5)
	ok("without the extension it says why", not q.playing())
	FileAccess.open("user://playlists.json", FileAccess.WRITE).store_string('{"list": [5, {"path": 3}, null], "playlists": 7, "at": 99}')
	var r = fresh(native)
	ok("a damaged list does no harm", r.list.is_empty())
	print("wrong: ", wrong)
	print("END")
	get_tree().quit()
