extends Node
# Lyrics files and the karaoke rules, with a make-believe singer. Args: folder made by songs.py
const Karaoke = preload("res://music/karaoke.gd")
var wrong = 0
var m
var sung = [0.0, 0.0, 0.001]
func ok(what, good, more = ""):
	wrong += 0 if good else 1
	print("PASS  " if good else "FAIL  ", what, "  ", more if not good else "")
func wait(s): await get_tree().create_timer(s).timeout
func tone(n, loud = .08): sung = [440.0 * pow(2, (n - 69) / 12.0), .93, loud] if n else [0.0, 0.0, .001]
func file(name_, text, wide = false):
	var path = OS.get_cmdline_user_args()[0] + "/" + name_
	var f = FileAccess.open(path, FileAccess.WRITE)
	if wide:
		f.store_buffer(PackedByteArray([0xFF, 0xFE]) + text.to_utf16_buffer())
	else:
		f.store_string(text)
	f.close()
	return path
func _ready():
	var D = OS.get_cmdline_user_args()[0]
	var l = Karaoke.read_words(file("a.lrc", "[ti:x]\r\n[00:12.50]two\r\n[00:01.2][01:00.000]one\r\n[00:20:50]<00:20.50>word <00:21.00>by word\r\nno time\r\n"))
	ok("words in order, several times, word times", l == [[1.2, "one"], [12.5, "two"], [20.5, "word by word"], [60.0, "one"]], str(l))
	l = Karaoke.read_words(file("b.lrc", "[offset:+500]\n[00:10.00]雨の街\n[00:00.10]a", true))
	ok("shifted, UTF-16", l == [[0.0, "a"], [9.5, "雨の街"]], str(l))
	ok("rubbish gives nothing", Karaoke.read_words(D + "/loud.wav").is_empty() and Karaoke.read_words(D + "/nothing.lrc").is_empty())
	await get_tree().process_frame
	m = get_tree().current_scene
	m.memory.settings.welcomed = true
	if m.hud.guide: m.hud.welcomed()
	m.sound.pretend = func(): return sung
	AudioServer.set_bus_volume_db(0, -80)   # silent for you, but the city still hears it
	var k = m.karaoke
	ok("microphone off at first", m.sound.voice == 0 and not k.singing)
	file("music/tagged.lrc", "[00:00.10]beside the song\n[00:02.00]next\n")
	m._on_drop([D + "/loud.wav", D + "/music/tagged.wav"])
	await wait(1.5)
	m.you.free = true
	var from = Time.get_ticks_msec()
	k.start()
	for i in 3: await get_tree().process_frame
	print("stage built in %d ms" % (Time.get_ticks_msec() - from))
	await wait(.6)
	ok("singing on the balcony, song from the start", k.singing and not m.you.free and m.player.position() < 1.2 and m.player.playing(), str(m.player.position()))
	tone(50); await wait(.7); var low = k.height; var y0 = k.stage.place.y
	tone(66); await wait(.7); var high = k.height; var y1 = k.stage.place.y
	ok("low voice low, high voice high", low < .4 and high > .75 and y1 > y0 + .8, "%.2f %.2f, fox %.2f %.2f" % [low, high, y0, y1])
	k.long_notes = 0; k.held = 0.0; k.counted = false
	tone(62); await wait(.4); tone(0); await wait(.3)
	ok("a short note does not count", k.long_notes == 0)
	var bloom = k.stage.bloom
	tone(62); await wait(1.8)
	ok("one long note counts once, blossoms open", k.long_notes == 1 and k.stage.bloom > bloom + .05, "%d %.2f" % [k.long_notes, k.stage.bloom - bloom])
	tone(0); await wait(.4)
	ok("silence", k.note == 0.0)
	tone(62, .002); await wait(.4)
	ok("a whisper of noise is no singing", k.note == 0.0)
	tone(0)
	m.player.go(1); await wait(1.2)
	ok("another song ends it, the crowd cheers", not k.singing and k.cheering > 0 and k.clap.playing, "%s %.1f" % [k.singing, k.cheering])
	tone(60); k.start(); await wait(.7)
	ok("words found beside the song", k.lines.size() == 2 and m.hud.words.text == "beside the song", str(k.lines, m.hud.words.text))
	await wait(2.9)
	ok("the end of the song brings the applause", not k.singing and k.cheering > 0, "sung %.1f clock %.1f cheering %.1f key %s | %s, frames %d in %d s" % [k.sung, k.clock, k.cheering, k.song_key, m.now.key, Engine.get_process_frames(), Time.get_ticks_msec() / 1000])
	ok("words gone", m.hud.words.text == "")
	await wait(1.2)
	ok("no other song starts into the applause", not m.player.playing())
	k.cheering = .1; await wait(6.0)
	ok("the stage is gone afterwards", not k.stage.visible and not m.player.stop_after)
	k.start(); await wait(.3); k.stop(); await wait(.1)
	ok("stopped early: no applause", not k.singing and k.cheering <= 0)
	print("wrong: ", wrong, "\nEND")
	get_tree().quit()
