# Reads title, artist, album, length and cover out of song files, without opening the whole song.
extends RefCounted

const KINDS = ["mp3", "flac", "m4a", "aac", "ogg", "opus", "wav", "aif", "aiff"]

static func read(path):
	var name_ = path.get_file().get_basename()
	var t = {"path": path, "title": "", "artist": "", "album": "", "seconds": 0.0}
	var f = FileAccess.open(path, FileAccess.READ)
	if f:
		match kind(f):
			"mp3": mp3(f, t, false)
			"flac": flac(f, t, false)
			"mp4": mp4(f, t, false)
			"ogg": ogg(f, t)
			"wav": wav(f, t)
	# No tags: many files are called "Artist - Title"
	if t.title.is_empty():
		var parts = name_.split(" - ", true, 1)
		t.title = parts[-1].strip_edges()
		if parts.size() > 1 and t.artist.is_empty():
			t.artist = parts[0].lstrip("0123456789. ").strip_edges()
		if t.title.is_empty():
			t.title = name_
	return t

static func cover(path):
	var t = {}
	var f = FileAccess.open(path, FileAccess.READ)
	if f:
		match kind(f):
			"mp3": mp3(f, t, true)
			"flac": flac(f, t, true)
			"mp4": mp4(f, t, true)
	return t.get("cover", PackedByteArray())

# Looks inside, because file names are sometimes wrong
static func kind(f):
	var head = f.get_buffer(12)
	f.seek(0)
	if head.size() < 12:
		return ""
	var four = code(head, 0, 4)
	if four == "fLaC":
		return "flac"
	if four == "OggS":
		return "ogg"
	if four == "RIFF":
		return "wav"
	if code(head, 4, 8) == "ftyp":
		return "mp4"
	if code(head, 0, 3) == "ID3" or (head[0] == 0xFF and head[1] & 0xE0 == 0xE0):
		return "mp3"
	return ""

# Four letters that say what comes next
static func code(d, from, to):
	var s = ""
	for i in range(from, mini(to, d.size())):
		s += char(d[i]) if d[i] > 31 else "?"
	return s

static func big(d, at, count):
	var n = 0
	for i in count:
		n = n * 256 + (d[at + i] if at + i < d.size() else 0)
	return n

static func letters(d, code):
	if code == 1 or code == 2:
		# Two bytes for each letter
		var swap = code == 2
		if d.size() > 1 and d[0] == 0xFE and d[1] == 0xFF:
			swap = true
			d = d.slice(2)
		elif d.size() > 1 and d[0] == 0xFF and d[1] == 0xFE:
			swap = false
			d = d.slice(2)
		if d.size() % 2:
			d.resize(d.size() - 1)
		if swap:
			for i in range(0, d.size(), 2):
				var x = d[i]
				d[i] = d[i + 1]
				d[i + 1] = x
		return d.get_string_from_utf16().strip_edges()
	if code == 0:
		var s = ""
		for b in d:
			if b == 0:
				break
			s += char(b)
		return s.strip_edges()
	return plain(d)

static func plain(d):
	var end = d.find(0)
	return (d.slice(0, end) if end >= 0 else d).get_string_from_utf8().strip_edges()

# ---- MP3

static func seven(d, at):
	return (d[at] << 21) | (d[at + 1] << 14) | (d[at + 2] << 7) | d[at + 3]

static func mp3(f, t, want_cover):
	var head = f.get_buffer(10)
	var start = 0
	if code(head, 0, 3) == "ID3":
		var version = head[3]
		var size = seven(head, 6)
		start = 10 + size
		var d = f.get_buffer(mini(size, 24 << 20))
		if head[5] & 0x80 and version < 4:
			d = without_padding(d)
		var i = 0
		if head[5] & 0x40 and version > 2 and d.size() > 4:
			i = big(d, 0, 4) + 4 if version == 3 else seven(d, 0)
		var short = version == 2
		while i + (6 if short else 10) < d.size() and d[i] != 0:
			var id = code(d, i, i + (3 if short else 4))
			var long = big(d, i + 3, 3) if short else (seven(d, i + 4) if version == 4 else big(d, i + 4, 4))
			i += 6 if short else 10
			if long <= 0 or i + long > d.size():
				break
			var what = {"TIT2": "title", "TT2": "title", "TPE1": "artist", "TP1": "artist", "TALB": "album", "TAL": "album"}.get(id, "")
			if what and not want_cover:
				t[what] = letters(d.slice(i + 1, i + long), d[i])
			elif want_cover and (id == "APIC" or id == "PIC") and not t.has("cover"):
				var code = d[i]
				var p = i + 4 if short else d.find(0, i + 1) + 1
				p += 1   # what the picture shows
				if code == 1 or code == 2:
					while p + 1 < i + long and (d[p] or d[p + 1]):
						p += 2
					p += 2
				else:
					p = d.find(0, p) + 1
				t.cover = d.slice(p, i + long)
			i += long
	if want_cover:
		return
	# The length: written in the first frame, or worked out from the size
	f.seek(start)
	var d = f.get_buffer(4096)
	for i in d.size() - 200:
		if d[i] == 0xFF and d[i + 1] & 0xE0 == 0xE0 and (d[i + 1] >> 1) & 3 == 1 and d[i + 2] >> 4 not in [0, 15] and (d[i + 2] >> 2) & 3 != 3:
			var one = (d[i + 1] >> 3) & 3 == 3
			var rate = [44100, 48000, 32000][(d[i + 2] >> 2) & 3] / (1 if one else (2 if (d[i + 1] >> 3) & 3 == 2 else 4))
			var speed = ([0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320] if one else [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160])[d[i + 2] >> 4]
			var mono = d[i + 3] >> 6 == 3
			var x = i + 4 + ((17 if mono else 32) if one else (9 if mono else 17))
			if code(d, x, x + 4) in ["Xing", "Info"] and d[x + 7] & 1:
				t.seconds = float(big(d, x + 8, 4)) * (1152 if one else 576) / rate
			else:
				t.seconds = (f.get_length() - start - i) * 8.0 / (speed * 1000.0)
			return

static func without_padding(d):
	var out = PackedByteArray()
	var from = 0
	while true:
		var i = d.find(0xFF, from)
		if i < 0 or i + 1 >= d.size():
			break
		out.append_array(d.slice(from, i + 1))
		from = i + 2 if d[i + 1] == 0 else i + 1
	out.append_array(d.slice(from))
	return out

# ---- FLAC and OGG share the way they write titles

static func comments(d, at, t):
	if at + 4 > d.size():
		return
	at += 4 + d.decode_u32(at)
	if at + 4 > d.size():
		return
	var count = d.decode_u32(at)
	at += 4
	for i in mini(count, 500):
		if at + 4 > d.size():
			return
		var size = d.decode_u32(at)
		at += 4
		if size > 4096:   # a picture or a long text
			at += size
			continue
		var pair = plain(d.slice(at, at + size)).split("=", true, 1)
		at += size
		if pair.size() == 2:
			var key = pair[0].to_lower()
			if key in ["title", "artist", "album"]:
				t[key] = pair[1].strip_edges() if t[key].is_empty() else t[key] + ", " + pair[1].strip_edges()

static func flac(f, t, want_cover):
	f.seek(4)
	while f.get_position() + 4 < f.get_length():
		var h = f.get_buffer(4)
		var size = big(h, 1, 3)
		var next = f.get_position() + size
		match h[0] & 0x7F:
			0:
				var d = f.get_buffer(size)
				var rate = big(d, 10, 3) >> 4
				var samples = (d[13] & 15) * 4294967296 + big(d, 14, 4)
				t.seconds = float(samples) / maxi(rate, 1)
			4:
				if not want_cover:
					comments(f.get_buffer(size), 0, t)
			6:
				if want_cover and not t.has("cover"):
					var d = f.get_buffer(size)
					var p = 8 + big(d, 4, 4)
					p += 4 + big(d, p, 4) + 16
					t.cover = d.slice(p + 4, p + 4 + big(d, p, 4))
		f.seek(next)
		if h[0] & 0x80:
			return

static func ogg(f, t):
	var d = f.get_buffer(1 << 16)
	# Put the pieces of the first pages together
	var body = PackedByteArray()
	var i = 0
	while i + 27 < d.size() and code(d, i, i + 4) == "OggS":
		var n = d[i + 26]
		var size = 0
		for k in n:
			size += d[i + 27 + k]
		body.append_array(d.slice(i + 27 + n, i + 27 + n + size))
		i += 27 + n + size
	var opus = code(body, 0, 8) == "OpusHead"
	var rate = 48000 if opus else (body.decode_u32(12) if body.size() > 16 else 44100)
	var mark = ("OpusTags" if opus else "\u0003vorbis").to_ascii_buffer()
	for k in range(20, mini(body.size() - 16, 400)):
		if body.slice(k, k + mark.size()) == mark:
			comments(body, k + mark.size(), t)
			break
	# The last page knows how long the song is
	f.seek(maxi(0, f.get_length() - 65536))
	d = f.get_buffer(65536)
	for k in range(d.size() - 27, -1, -1):
		if d[k] == 0x4F and d[k + 1] == 0x67 and d[k + 2] == 0x67 and d[k + 3] == 0x53:
			t.seconds = float(d.decode_s64(k + 6)) / maxi(rate, 1)
			break

static func wav(f, t):
	f.seek(12)
	var speed = 0
	while f.get_position() + 8 < f.get_length():
		var id = code(f.get_buffer(4), 0, 4)
		var size = f.get_32()
		var next = f.get_position() + size + size % 2
		if id == "fmt ":
			speed = f.get_buffer(16).decode_u32(8)
		elif id == "data" and speed:
			t.seconds = float(mini(size, f.get_length() - f.get_position())) / speed
		elif id == "LIST" and size < 65536:
			var d = f.get_buffer(size)
			var i = 4
			while i + 8 < d.size():
				var long = d.decode_u32(i + 4)
				var what = {"INAM": "title", "IART": "artist", "IPRD": "album"}.get(code(d, i, i + 4), "")
				if what:
					t[what] = plain(d.slice(i + 8, i + 8 + long))
				i += 8 + long + long % 2
		f.seek(next)

# ---- M4A: boxes inside boxes

static func mp4(f, t, want_cover, from = 0, to = -1, path = ""):
	if to < 0:
		to = f.get_length()
	var at = from
	while at + 8 <= to:
		f.seek(at)
		var h = f.get_buffer(8)
		var size = big(h, 0, 4)
		# The names of title and artist start with a copyright sign, which is not a plain letter
		var id = "" if h[4] != 0xA9 else "(c)"
		id += code(h, 5 if h[4] == 0xA9 else 4, 8)
		var inside = at + 8
		if size == 1:
			size = big(f.get_buffer(8), 0, 8)
			inside += 8
		elif size == 0:
			size = to - at
		if size < 8:
			return
		if id in ["moov", "udta", "ilst"]:
			mp4(f, t, want_cover, inside, at + size, path + "/" + id)
		elif id == "meta":
			mp4(f, t, want_cover, inside + 4, at + size, path + "/meta")
		elif id == "mvhd":
			var d = f.get_buffer(32)
			t.seconds = float(big(d, 24, 8)) / maxi(big(d, 20, 4), 1) if d[0] == 1 else float(big(d, 16, 4)) / maxi(big(d, 12, 4), 1)
		elif path.ends_with("ilst") and size < (24 << 20):
			var what = {"(c)nam": "title", "(c)ART": "artist", "(c)alb": "album"}.get(id, "")
			if what and not want_cover:
				t[what] = plain(f.get_buffer(size - 8).slice(16))
			elif id == "covr" and want_cover:
				var d = f.get_buffer(size - 8)
				t.cover = d.slice(16, big(d, 0, 4))
		at += size
