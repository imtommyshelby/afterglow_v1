extends RefCounted

const FILE = "user://memory.json"
const CHOICES = "user://choices.json"
var songs = {}
var settings = {}        # small things to remember, such as "the first steps were shown"

func _init():
	if FileAccess.file_exists(FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			songs = data
	# Older saves only know the month a song was last played in
	for s in songs.values():
		if not s.has("last"):
			var months = s.plays.keys()
			months.sort()
			s.last = min(int(Time.get_unix_time_from_datetime_string(months[-1] + "-28") / 86400.0), today()) if months else today()
		s.last = int(s.last)
	var data = JSON.parse_string(FileAccess.get_file_as_string(CHOICES)) if FileAccess.file_exists(CHOICES) else null
	settings = data if data is Dictionary else {}

func keep_settings():
	var f = FileAccess.open(CHOICES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

# The same song from a file and from Spotify is one song, with one resident
func song(key, title, artist = ""):
	if not songs.has(key):
		var same = songs.keys().filter(func(k): return artist and songs[k].title.to_lower() == title.to_lower() and songs[k].get("artist", "").to_lower() == artist.to_lower())
		if same:
			key = same[0]
		else:
			songs[key] = {"title": title, "artist": artist, "plays": {}, "seconds": {}, "drops": [], "last": today()}
	if artist and not songs[key].get("artist"):
		songs[key].artist = artist
	return songs[key]

func name_of(song_):
	return songs.keys().filter(func(k): return is_same(songs[k], song_))[0]

# Days since 1970, to see how long ago a song was played
func today():
	return int(Time.get_unix_time_from_system() / 86400.0)

func month():
	return Time.get_date_string_from_system().substr(0, 7)

func save():
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(songs))
