extends RefCounted

const FILE = "user://memory.json"
var songs = {}

func _init():
	if FileAccess.file_exists(FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			songs = data

func song(key, title):
	if not songs.has(key):
		songs[key] = {"title": title, "plays": {}, "seconds": {}, "drops": []}
	return songs[key]

func month():
	return Time.get_date_string_from_system().substr(0, 7)

func save():
	var f = FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(songs))
