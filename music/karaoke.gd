# Karaoke: finds the note you sing, shows the words, and tells the stage (city/stage.gd) what to do.
# The microphone is only open between start() and stop(). Your voice is measured and thrown away at once.
extends Node

const Stage = preload("res://city/stage.gd")
var game
var stage
var singing = false
var lines = []           # the words: [seconds, text]
var words_for = ""       # the song they belong to
var microphone = "input:"   # which one, as in music/sound.gd
var cheering = 0.0
var clap
var note = 0.0           # the note you sing, 60 = middle C. 0 = silent
var height = 0.35        # the same as a height, 0 low to 1 high, for your own voice
var held = 0.0           # seconds on the same note
var steady = 0.0
var recent = []
var low = 50.0
var high = 70.0
var hush = 0.002         # how loud the room is when nobody sings
var long_notes = 0
var counted = false
var sung = 0.0           # seconds of singing
var song_key = ""
var warned = false
var clock = 0.0

# ---- The words, from an .lrc file

static func read_words(path):
	var data = FileAccess.get_file_as_bytes(path)
	var text = ""
	if data.size() > 1 and data[0] == 0xFF and data[1] == 0xFE:
		text = data.slice(2).get_string_from_utf16()
	elif data.size() > 2 and data[0] == 0xEF and data[1] == 0xBB:
		text = data.slice(3).get_string_from_utf8()
	else:
		text = data.get_string_from_utf8()
	var found = []
	var shift = 0.0
	var time = RegEx.create_from_string("\\[(\\d+):(\\d+(?:[.:]\\d+)?)\\]")
	var inside = RegEx.create_from_string("<\\d+:\\d+(?:[.:]\\d+)?>")   # some files also mark every single word
	var move = RegEx.create_from_string("\\[offset:\\s*([+-]?\\d+)\\]")
	for row in text.split("\n"):
		var m = move.search(row.to_lower())
		if m:
			shift = float(m.get_string(1)) / 1000.0
			continue
		var times = time.search_all(row)
		if times.is_empty():
			continue
		var words = inside.sub(row.substr(times[-1].get_end()), "", true).strip_edges()
		for x in times:
			found.append([float(x.get_string(1)) * 60.0 + float(x.get_string(2).replace(":", ".")), words])
	for f in found:
		f[0] = maxf(0.0, f[0] - shift)   # plus = the words come earlier
	found.sort_custom(func(a, b): return a[0] < b[0])
	return found

func load_words(path):
	var got = read_words(path)
	if got.is_empty():
		return "There are no lines with times in %s." % path.get_file()
	lines = got
	words_for = game.now.title
	return "Lyrics ready: %d lines. Press K to sing." % got.size()

# Looks for "song.lrc" next to "song.mp3"
func find_words():
	if words_for == game.now.title and lines:
		return
	lines = []
	var t = game.player.track()
	if game.now.own and t:
		for file in [t.path.get_basename() + ".lrc", t.path.get_basename() + ".LRC", t.path.get_base_dir().path_join(t.title + ".lrc")]:
			if FileAccess.file_exists(file):
				lines = read_words(file)
				words_for = t.title
				return

# ---- Start and stop

func start(quiet = false):
	if singing:
		return
	if not game.sound.open_voice(microphone) and not quiet:
		game.hud.tell("Karaoke needs Afterglow's sound extension, which does not run on this computer.")
		return
	if stage == null:
		stage = Stage.new()
		stage.game = game
		add_child(stage)
		stage.build()
		clap = AudioStreamPlayer.new()
		clap.stream = load("res://art/sounds/cheer.wav")
		add_child(clap)
	find_words()
	singing = true
	warned = false
	cheering = 0.0
	long_notes = 0
	sung = 0.0
	held = 0.0
	recent = []
	clock = 0.0
	song_key = game.now.key
	game.you.free = false    # the balcony is your stage
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	stage.enter()
	if game.now.own and game.player.track():
		game.player.stop_after = true
		# Building the stage takes a moment. The song waits for it, so you do not miss the first line
		var was = game.player.active()
		if game.player.playing():
			game.player.toggle()
		for i in 3:
			await get_tree().process_frame
		if not singing:
			return
		if was:
			game.player.seek(0.0)
			game.player.toggle()
		else:
			game.player.go(game.player.at)

func stop(applause = false):
	if not singing:
		return
	singing = false
	game.sound.close_voice()
	game.hud.words.text = ""
	game.hud.words_next.text = ""
	note = 0.0
	if applause:
		cheering = 7.0
		clap.play()
		game.hud.tell("素敵！  The crowd loved it!" + ("  %d long note%s made the cherry tree bloom." % [long_notes, "" if long_notes == 1 else "s"] if long_notes else ""), 9.0)
	else:
		finish()

func finish():
	stage.leave()
	game.player.stop_after = false

# ---- Every frame

func react(t, delta):
	if singing:
		clock += delta
		hear(game.sound.pitch(), delta)
		show_words(game.now.position + 0.15)
		var state = game.sound.voice_state()
		if state == game.sound.NO_PERMISSION and not warned:
			warned = true
			game.hud.tell("The microphone is not allowed yet. Open Sound and press \"Fix sound\".", 12.0)
		# The song is over, or somebody chose another one
		if song_key == "":
			song_key = game.now.key
		elif game.now.key != song_key or (game.now.length > 0.0 and game.now.position > game.now.length - 0.4):
			stop(sung > 2.0 or clock > 20.0)
	if cheering > 0.0:
		cheering -= delta
		if cheering <= 0.0 and not singing:
			finish()
	if stage:
		stage.react(t, delta, self)

func hear(q, delta):
	var clear = q[1] > 0.6 and q[2] > maxf(hush * 2.5, 0.004) and q[0] > 60.0
	# How loud is the room itself? It gets quieter at once and louder slowly, and a clear note is never taken for noise
	if q[2] < hush or q[1] < 0.6:
		hush = lerpf(hush, q[2], 1.0 - exp(-delta * (6.0 if q[2] < hush else 0.10)))
	recent.append(69.0 + 12.0 * log(q[0] / 440.0) / log(2.0) if clear else 0.0)
	if recent.size() > 5:
		recent.pop_front()
	var some = recent.filter(func(x): return x > 0.0)
	var now = 0.0
	if some.size() >= 3:
		some.sort()
		now = some[int(some.size() / 2.0)]   # the middle one: a single wrong guess does not count
	if now > 0.0:
		sung += delta
		steady = now if note == 0.0 else lerpf(steady, now, 1.0 - exp(-delta * 4.0))
		held = held + delta if note > 0.0 and absf(now - steady) < 1.4 else 0.0
		low = minf(lerpf(low, now, 1.0 - exp(-delta * 0.02)), now - 1.0)
		high = maxf(lerpf(high, now, 1.0 - exp(-delta * 0.02)), now + 1.0)
		high = maxf(high, low + 12.0)
		height = lerpf(height, clampf((now - low) / (high - low), 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	else:
		held = 0.0
		height = lerpf(height, 0.30, 1.0 - exp(-delta * 0.8))
	note = now
	if held < 0.3:
		counted = false
	elif held > 0.9 and not counted:
		counted = true
		long_notes += 1

func show_words(at):
	var now = -1
	for i in lines.size():
		if lines[i][0] <= at:
			now = i
	var hud = game.hud
	hud.words.text = lines[now][1] if now >= 0 else ""
	var following = lines[now + 1] if now + 1 < lines.size() else null
	hud.words_next.text = following[1] if following else ""
	if now < 0 or hud.words.text == "":
		# Nothing to sing yet: dots count down the last seconds
		var left = following[0] - at if following else 0.0
		hud.words.text = "●  ".repeat(clampi(ceili(left), 0, 4)).strip_edges() if left < 4.0 and following else ("♪" if following else "")
		hud.words_done = 0.0
	else:
		var end = following[0] if following else lines[now][0] + 4.0
		hud.words_done = clampf((at - lines[now][0]) / clampf((end - lines[now][0]) * 0.92, 0.5, 7.0), 0.0, 1.0)

func _exit_tree():
	game.sound.close_voice()
