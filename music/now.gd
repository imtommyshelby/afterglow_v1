# Which song is on right now? Either one of your own files, or what Spotify, Apple Music, a browser or another player is playing.
# main.gd and the control bar only look here, so they do not have to care where a song comes from.
extends Node

signal began(key, title, artist)      # a song starts. The same song again counts too
signal ended                          # nothing is on any more
var player
var sound
var key = ""
var title = ""
var artist = ""
var app = ""             # the program that plays it, empty for your own files
var cover
var own = false
var playing = false
var position = -1.0      # seconds, -1 = unknown
var length = -1.0
var trying = ""          # a song of another player that has only just started
var tried = 0.0

func _ready():
	player.began.connect(func(t, k):
		key = k
		own = true
		began.emit(k, t.title, t.artist))

static func key_of(title_, artist_):
	return (title_ + "|" + artist_).to_lower().md5_text()

# Does Afterglow hear other programs at all?
func hears_others():
	return sound.on.keys().any(func(s): return s == "computer:" or s.begins_with("app:"))

func _process(delta):
	var m = sound.media
	var other = m.get("title", "") != "" and hears_others()
	if player.playing() or (player.active() and not (other and m.playing)) or (player.track() and not other):
		var t = player.track()
		own = true
		title = t.title
		artist = t.artist
		app = ""
		cover = player.cover if player.active() else null
		playing = player.playing()
		position = player.position()
		length = player.length() if player.active() else t.seconds
		if not player.active() and key != "":
			key = ""
			ended.emit()
		trying = ""
	elif other:
		own = false
		title = m.title
		artist = m.artist
		app = nice(m.app)
		cover = sound.cover
		playing = m.playing
		position = m.position + (sound.clock if playing and m.position >= 0.0 else 0.0)
		length = m.duration
		# Give it a few seconds. Songs that are skipped do not count
		var k = key_of(title, artist)
		if k != trying:
			trying = k
			tried = 0.0
		if playing and sound.loud > 0.0005:   # it may be playing on another device
			tried += delta
		if tried > 4.0 and k != key:
			key = k
			began.emit(k, title, artist)
	else:
		title = ""
		artist = ""
		app = ""
		cover = null
		own = true
		playing = false
		position = -1.0
		length = -1.0
		trying = ""
		if key != "":
			key = ""
			ended.emit()

static func nice(id):
	for pair in [["spotify", "Spotify"], ["apple.music", "Apple Music"], ["safari", "Safari"], ["webkit", "Safari"], ["chrome", "Chrome"], ["firefox", "Firefox"], ["edge", "Edge"], ["tidal", "Tidal"], ["vlc", "VLC"], ["zune", "Media Player"], ["deezer", "Deezer"]]:
		if String(id).to_lower().contains(pair[0]):
			return pair[1]
	return String(id).get_slice(".", String(id).get_slice_count(".") - 1).capitalize()

func press(what):
	if not own:
		sound.press(what)
	elif player.list:
		match what:
			"toggle": player.toggle()
			"next": player.next()
			"previous": player.previous()

func seek(seconds):
	if own:
		player.seek(seconds)
	else:
		sound.press("seek %.2f" % seconds)
