extends RefCounted

const FILE = "user://memory.json"
var songs = {}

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

func song(key, title):
	if not songs.has(key):
		songs[key] = {"title": title, "plays": {}, "seconds": {}, "drops": [], "last": today()}
	return songs[key]

# Days since 1970, to see how long ago a song was played
func today():
	return int(Time.get_unix_time_from_system() / 86400.0)

func month():
	return Time.get_date_string_from_system().substr(0, 7)

func save():
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(songs))
