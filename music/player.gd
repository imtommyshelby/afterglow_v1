# Plays your own song files. It keeps the list of songs in order, and saves your playlists.
# The list is what the timetable shows: what you see is what will be played.
extends Node

signal began(track, key)     # a song starts
signal changed               # the list, or something about it, is different
signal trouble(text)

const Tags = preload("res://music/tags.gd")
const FILE = "user://playlists.json"
const LONGEST = 30 * 60      # FLAC and M4A are unpacked completely in memory: 10 MB a minute
enum {STOP_AT_END, ALL_AGAIN, ONE_AGAIN}
var native
var list = []                # {path, title, artist, album, seconds, order}
var at = -1                  # which one is on
var shuffled = false
var again = STOP_AT_END
var playlists = {}           # name: list of songs
var out = AudioStreamPlayer.new()
var cover
var ready_next = {}          # the next song, already opened: {path, stream, key, cover}
var loading = ""
var wish_play = ""           # start this one as soon as it is open
var reading = 0              # files that are still being looked at
var count = 0
var paused_at = 0.0
var misses = 0
var stop_after = false       # karaoke: do not run on into the next song

func _ready():
	add_child(out)
	out.finished.connect(ended)
	var data = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if data is Dictionary:
		if data.get("playlists") is Dictionary:
			for key in data.playlists:
				playlists[key] = clean(data.playlists[key])
		list = clean(data.get("list"))
		at = clampi(int(data.get("at", -1)), -1, list.size() - 1)
		again = clampi(int(data.get("again", 0)), 0, 2)
		shuffled = data.get("shuffled", false) == true
		count = list.size()

# Only what makes sense, in case the file was damaged
func clean(rows):
	var good = []
	for r in rows if rows is Array else []:
		if r is Dictionary and r.get("path") is String and r.get("title") is String:
			good.append({"path": r.path, "title": r.title, "artist": str(r.get("artist", "")), "album": str(r.get("album", "")), "seconds": float(r.get("seconds", 0.0)), "order": int(r.get("order", good.size()))})
	return good

func save():
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"playlists": playlists, "list": list, "at": at, "again": again, "shuffled": shuffled}))

# ---- Adding songs

# Files and whole folders. play = start the first new one when nothing is on
func add(paths, play = true):
	reading += 1
	changed.emit()
	WorkerThreadPool.add_task(func(): gather(Array(paths), play), false, "Reading songs")

func gather(paths, play):
	var files = []
	for p in paths:
		walk(p, files, 0)
	var part = []
	var first = true
	for p in files:
		part.append(Tags.read(p))
		if part.size() >= 40:
			arrive.call_deferred(part, play and first)
			part = []
			first = false
	arrive.call_deferred(part, play and first)
	gathered.call_deferred(files.size())

static func walk(path, files, deep):
	if deep > 12 or files.size() > 20000:
		return
	if DirAccess.dir_exists_absolute(path):
		var d = DirAccess.open(path)
		if d:
			var names = Array(d.get_files())
			names.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
			for n in names:
				walk(path.path_join(n), files, deep + 1)
			names = Array(d.get_directories())
			names.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
			for n in names:
				if not n.begins_with("."):
					walk(path.path_join(n), files, deep + 1)
	elif path.get_extension().to_lower() in Tags.KINDS and not path.get_file().begins_with("."):
		files.append(path)

func arrive(tracks, play):
	if tracks.is_empty():
		return
	var from = list.size()
	for t in tracks:
		t.order = count
		count += 1
	if shuffled:
		tracks.shuffle()
	list.append_array(tracks)
	if play and not active() and not loading:
		go(from)
	changed.emit()
	save()

func gathered(many):
	reading -= 1
	if many == 0:
		trouble.emit("No songs found there. Afterglow plays MP3, FLAC, M4A, OGG and WAV.")
	changed.emit()

# ---- Playing

func playing():
	return out.playing and not out.stream_paused

# A song is on, even if it is paused. (Godot says that a paused song is not playing)
func active():
	return out.playing or out.stream_paused

func track():
	return list[at] if at >= 0 and at < list.size() else null

func position():
	if out.stream_paused:
		return paused_at
	return out.get_playback_position() if out.playing else 0.0

func length():
	return out.stream.get_length() if out.stream else 0.0

func go(i):
	if i < 0 or i >= list.size():
		return
	at = i
	out.stop()
	out.stream_paused = false
	var path = list[at].path
	wish_play = path
	if ready_next.get("path") == path:
		start(ready_next)
	elif loading != path:
		open(path)
	changed.emit()

func toggle():
	if out.stream_paused:
		out.stream_paused = false
		if absf(out.get_playback_position() - paused_at) > 0.3:   # you moved the slider while it was paused
			out.seek(paused_at)
	elif out.playing:
		paused_at = out.get_playback_position()
		out.stream_paused = true
	elif list:
		go(maxi(at, 0))
	changed.emit()

func seek(seconds):
	seconds = clampf(seconds, 0.0, maxf(length() - 0.5, 0.0))
	if out.stream_paused:
		paused_at = seconds
	elif out.playing:
		out.seek(seconds)

func following():
	if list.is_empty():
		return -1
	if at + 1 < list.size():
		return at + 1
	return 0 if again == ALL_AGAIN else -1

func next():
	misses = 0
	var i = following()
	if i < 0 and list:
		i = 0
	go(i)

# Early in a song: the one before. Later: this song from the start
func previous():
	misses = 0
	if position() > 4.0 or at <= 0:
		if active():
			seek(0.0)
		else:
			go(maxi(at, 0))
	else:
		go(at - 1)

func ended():
	misses = 0
	if stop_after:
		out.stop()
		changed.emit()
		return
	if again == ONE_AGAIN:
		go(at)
		return
	var i = following()
	if i >= 0:
		go(i)
	else:
		out.stop()
		changed.emit()

func stop():
	out.stop()
	out.stream_paused = false
	wish_play = ""
	changed.emit()

# Opening a song takes a moment, so it happens beside the game
func open(path):
	loading = path
	WorkerThreadPool.add_task(func(): load_song(path), true, "Opening a song")

func load_song(path):
	var got = {"path": path, "stream": null, "key": "", "cover": null, "why": ""}
	if not FileAccess.file_exists(path):
		got.why = "is not there any more"
	else:
		match path.get_extension().to_lower():
			"mp3":
				var data = FileAccess.get_file_as_bytes(path)
				# Godot complains loudly about files that are not really MP3, so look first
				if data.size() > 4 and (Tags.code(data, 0, 3) == "ID3" or (data[0] == 0xFF and data[1] & 0xE0 == 0xE0)):
					got.stream = AudioStreamMP3.load_from_buffer(data)
			"ogg":
				var data = FileAccess.get_file_as_bytes(path)
				if Tags.code(data, 28, 35).contains("vorbis") or Tags.code(data, 29, 35) == "vorbis":
					got.stream = AudioStreamOggVorbis.load_from_buffer(data)
			"wav":
				var data = FileAccess.get_file_as_bytes(path)
				if data.size() > 44 and Tags.code(data, 0, 4) == "RIFF":
					got.stream = AudioStreamWAV.load_from_buffer(data)
		if got.stream == null or got.stream.get_length() <= 0.0:
			got.stream = null
			var t = Tags.read(path)
			if t.seconds > LONGEST:
				got.why = "is longer than 30 minutes. For long recordings, use MP3, OGG or WAV"
			elif native == null:
				got.why = "needs Afterglow's sound extension, which does not run on this computer"
			else:
				var d = native.bytes("decode", path)
				if d.size() > 8:
					var s = AudioStreamWAV.new()
					s.format = AudioStreamWAV.FORMAT_16_BITS
					s.stereo = true
					s.mix_rate = d.decode_u32(0)
					s.data = d.slice(4)
					got.stream = s
				else:
					got.why = "didn't open. It may be damaged or copy-protected"
	if got.stream:
		got.key = FileAccess.get_md5(path)
		got.cover = Tags.cover(path)
	opened.call_deferred(got)

func opened(got):
	if loading == got.path:
		loading = ""
	if got.cover != null:
		got.cover = preload("res://music/sound.gd").picture(got.cover)
	if got.path == wish_play:
		if got.stream:
			start(got)
		else:
			wish_play = ""
			trouble.emit("%s %s." % [got.path.get_file(), got.why])
			# Go on with the next song, but not for ever
			misses += 1
			if misses < mini(list.size(), 20) and following() >= 0:
				go(following())
			else:
				changed.emit()
	elif got.stream:
		ready_next = got

func start(got):
	wish_play = ""
	misses = 0
	ready_next = {}
	cover = got.cover
	out.stream = got.stream
	out.play()
	if track() and track().path == got.path:
		track().seconds = got.stream.get_length()
		began.emit(track(), got.key)
	changed.emit()
	save()

func _process(_delta):
	# Open the next song early, so there is no gap
	if out.playing and not loading and again != ONE_AGAIN and length() - position() < 12.0:
		var i = following()
		if i >= 0 and ready_next.get("path") != list[i].path:
			open(list[i].path)

# ---- Changing the list

func move(from, to):
	to = clampi(to, 0, list.size() - 1)
	if from == to or from < 0 or from >= list.size():
		return
	var on = track()
	var t = list.pop_at(from)
	list.insert(to, t)
	at = place(on)
	keep_order()
	changed.emit()
	save()

# The same song can be in the list twice, so compare the row itself
func place(row):
	for i in list.size():
		if row and is_same(list[i], row):
			return i
	return -1

# After moving songs by hand, this is the new normal order
func keep_order():
	if not shuffled:
		for i in list.size():
			list[i].order = i
		count = list.size()

func remove(i):
	if i < 0 or i >= list.size():
		return
	list.remove_at(i)
	if i < at:
		at -= 1
	elif i == at:
		out.stop()
		at = mini(at, list.size()) - 1
	changed.emit()
	save()

func clear():
	out.stop()
	wish_play = ""
	list = []
	at = -1
	count = 0
	changed.emit()
	save()

# Mixes the songs that are still to come. Pressed again, they go back in order
func shuffle(yes):
	shuffled = yes
	var on = track()
	if yes:
		var rest = list.filter(func(t): return not is_same(t, on))
		rest.shuffle()
		list = ([on] if on else []) + rest
	else:
		list.sort_custom(func(a, b): return a.order < b.order)
	at = place(on)
	changed.emit()
	save()

func repeat():
	again = (again + 1) % 3
	changed.emit()
	save()

# ---- Playlists

func keep(name_):
	playlists[name_] = list.duplicate(true)
	save()
	changed.emit()

func forget(name_):
	playlists.erase(name_)
	save()
	changed.emit()

func use(name_):
	clear()
	list = playlists[name_].duplicate(true)
	count = list.size()
	if shuffled:
		list.shuffle()
	go(0)
	save()
