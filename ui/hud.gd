# Everything flat on the screen: the glass control bar, its menus, messages, song words and the first-start guide.
# The bar fades away when you do nothing, and costs nothing while it is gone.
extends Control

const Look = preload("res://ui/look.gd")
const Board = preload("res://ui/board.gd")
const REST = 4.0         # seconds without the mouse until the bar fades
var game                 # main.gd
var bar
var parts = {}           # the pieces of the bar that change
var pages = {}           # the menus: sound, songs, karaoke, look, more
var open_page = ""
var idle = 0.0
var shown = 1.0
var away = false       # the H key hides everything
var posing = false       # a postcard is being taken: only the message stays
var by_key = false       # the keyboard is used in the bar
var tip                  # what the E key does, and what people say
var note                 # a short message
var note_time = 0.0
var words                # karaoke: the line to sing
var words_next
var words_sung           # the same line in color, as far as it has been sung
var words_done = 0.0
var guide
var last_cover = 0
var blank                # drawn as a neon record by the shader, when there is no cover
var tint_now = Look.PLAIN
var tint_want = Look.PLAIN
var file_window
var look_clock = 0.0
signal closed

func _ready():
	theme = Look.theme()
	mouse_filter = MOUSE_FILTER_IGNORE
	make_bar()
	pages.sound = preload("res://ui/sound_page.gd").new()
	pages.songs = preload("res://ui/songs_page.gd").new()
	pages.karaoke = preload("res://ui/karaoke_page.gd").new()
	pages.look = preload("res://ui/look_page.gd").new()
	pages.more = preload("res://ui/more_page.gd").new()
	for key in pages:
		var page = pages[key]
		page.hud = self
		page.game = game
		var g = Look.glass()
		page.panel = g[0]
		page.box = g[1]
		add_child(g[0])
		g[0].add_child(page)
		page.make()
		g[0].hide()
	tip = caption(20)
	note = caption(18)
	words = caption(44, true)
	words.add_theme_constant_override("outline_size", 12)
	words_sung = caption(44, true)
	words_sung.add_theme_color_override("font_color", Look.TEAL)
	words_sung.add_theme_constant_override("outline_size", 12)
	words_sung.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	words_next = caption(24)
	words_next.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))

func caption(size_, heavy = false):
	var l = Look.label("", size_, Look.PAPER, heavy)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	return l

# ---- The bar

func make_bar():
	var g = Look.glass(false, 12)
	bar = g[0]
	add_child(bar)
	var row = g[1]
	var picture = TextureRect.new()
	var white = Image.create(4, 4, false, Image.FORMAT_RGB8)
	blank = ImageTexture.create_from_image(white)
	picture.texture = blank
	picture.custom_minimum_size = Vector2(78, 78)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.material = ShaderMaterial.new()
	picture.material.shader = load("res://shaders/cover.gdshader")
	row.add_child(picture)
	var middle = VBoxContainer.new()
	middle.custom_minimum_size.x = 250
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 2)
	row.add_child(middle)
	parts.title = Look.short("", 19, Look.PAPER, true)
	parts.artist = Look.short("", 15, Look.SOFT)
	middle.add_child(parts.title)
	middle.add_child(parts.artist)
	var line = HBoxContainer.new()
	middle.add_child(line)
	parts.now = Look.label("", 13, Look.SOFT)
	parts.now.custom_minimum_size.x = 34
	parts.slide = HSlider.new()
	parts.slide.size_flags_horizontal = SIZE_EXPAND_FILL
	parts.slide.size_flags_vertical = SIZE_SHRINK_CENTER
	parts.slide.max_value = 1.0
	parts.slide.step = 0.001
	parts.slide.focus_mode = FOCUS_NONE
	parts.slide.tooltip_text = "Where the song is"
	parts.slide.drag_ended.connect(func(moved):
		if moved and game.now.length > 0.0:
			game.now.seek(parts.slide.value * game.now.length))
	parts.end = Look.label("", 13, Look.SOFT)
	parts.end.custom_minimum_size.x = 34
	line.add_child(parts.now)
	line.add_child(parts.slide)
	line.add_child(parts.end)
	parts.picture = picture
	parts.line = line
	row.add_child(space())
	parts.previous = add_big(row, "previous", "Back", func(): game.now.press("previous"), 66, "Back to the song before  (B)")
	parts.play = add_big(row, "play", "Play", func(): game.play_pressed(), 74, "Play or pause  (P)")
	parts.next = add_big(row, "next", "Next", func(): game.now.press("next"), 66, "The next song  (N)")
	row.add_child(space())
	parts.sound = add_big(row, "sound", "Sound", func(): turn("sound"), 84, "What the city listens to  (I)")
	parts.songs = add_big(row, "train", "My music", func(): turn("songs"), 84, "Your song files and playlists  (T)")
	parts.karaoke = add_big(row, "mic", "Karaoke", func(): turn("karaoke"), 84, "Sing with the spirit fox  (K)")
	parts.look = add_big(row, "look", "Picture", func(): turn("look"), 84, "Quality and speed")
	parts.more = add_big(row, "more", "More", func(): turn("more"), 84, "Postcards, friends, keys")

func add_big(row, icon, word, action, wide, more):
	var b = Look.big(icon, word, func():
		action.call()
		# After a mouse click the walking keys must work again
		if not by_key and open_page == "":
			get_viewport().gui_release_focus(), wide)
	b.tooltip_text = more
	row.add_child(b)
	return b

func space():
	var c = Control.new()
	c.custom_minimum_size.x = 8
	return c

func turn(page):
	if open_page == page:
		close()
	else:
		show_page(page)

func show_page(page):
	for key in pages:
		pages[key].panel.visible = key == page
	open_page = page
	idle = 0.0
	away = false
	if page:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pages[page].opened()
		place()
		if by_key:
			pages[page].first_focus()

func close():
	var was = open_page
	show_page("")
	if by_key and was and parts.has(was):
		parts[was].grab_focus()
	else:
		get_viewport().gui_release_focus()
	closed.emit()

# The keys walk through the bar and not through the city
func busy():
	return open_page != "" or guide != null or get_viewport().gui_get_focus_owner() != null

func use_keyboard():
	by_key = true
	away = false
	idle = 0.0
	shown = maxf(shown, 0.02)
	bar.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	parts.play.grab_focus()

func _input(event):
	if event is InputEventMouseMotion and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.relative.length() > 0.5 or event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		idle = 0.0
		if event is InputEventMouseButton:
			by_key = false
	if not (event is InputEventKey and event.pressed):
		return
	var at = get_viewport().gui_get_focus_owner()
	if at:
		idle = 0.0
	if event.keycode == KEY_ESCAPE and (open_page or at) and guide == null:
		if open_page:
			close()
		else:
			by_key = false
			at.release_focus()
		get_viewport().set_input_as_handled()
	elif at and not at is LineEdit and open_page == "" and guide == null and event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
		by_key = false
		at.release_focus()

func _unhandled_key_input(event):
	if not event.pressed or event.echo or event.is_command_or_control_pressed() or guide:
		return
	match event.keycode:
		KEY_M:
			use_keyboard()
		KEY_P, KEY_MEDIAPLAY:
			game.play_pressed()
		KEY_N, KEY_MEDIANEXT:
			game.now.press("next")
		KEY_B, KEY_MEDIAPREVIOUS:
			game.now.press("previous")
		KEY_I:
			page_by_key("sound")
		KEY_T:
			page_by_key("songs")
		KEY_K:
			page_by_key("karaoke")
		KEY_H:
			away = not away
			if away and open_page:
				close()
		_:
			return
	get_viewport().set_input_as_handled()

func page_by_key(page):
	by_key = true
	turn(page)

# ---- Messages

func tell(text, seconds = 7.0):
	note.text = text
	note_time = seconds

# ---- Every frame

func place():
	# This layer is drawn bigger or smaller with the size of the picture, see graphics.gd
	var room = get_viewport_rect().size / game.ui.scale
	if size != room:
		size = room
	var wide = bar.get_combined_minimum_size()
	bar.size = wide
	bar.pivot_offset = wide / 2.0
	bar.scale = Vector2.ONE * minf(1.0, (room.x - 20.0) / wide.x)
	bar.position = Vector2((room.x - wide.x) / 2.0, room.y - wide.y / 2.0 * (1.0 + bar.scale.x) - 18.0)
	if open_page:
		var p = pages[open_page].panel
		p.size = p.get_combined_minimum_size()
		p.scale = Vector2.ONE * minf(1.0, (room.y - wide.y - 46.0) / p.size.y)
		var middle = bar.position.x + bar.size.x / 2.0
		if parts.has(open_page):
			middle = parts[open_page].global_position.x + parts[open_page].size.x / 2.0
		p.position = Vector2(clampf(middle - p.size.x * p.scale.x / 2.0, 10.0, maxf(10.0, room.x - p.size.x * p.scale.x - 10.0)), room.y - wide.y - 30.0 - p.size.y * p.scale.y)
	for l in [[tip, 700.0, 190.0], [note, 900.0, 0.0], [words, room.x * 0.86, 0.0], [words_sung, room.x * 0.86, 0.0], [words_next, room.x * 0.8, 0.0]]:
		l[0].size = Vector2(minf(l[1], room.x - 20.0), 0)
		l[0].position.x = (room.x - l[0].size.x) / 2.0
	tip.position.y = room.y - 175.0 - tip.size.y
	note.position.y = 26.0
	words.position.y = room.y * 0.66 - words.size.y
	words_sung.position.y = words.position.y
	words_next.position.y = room.y * 0.66 + 12.0

func _process(delta):
	idle += delta
	var resting = idle > REST and open_page == "" and not (by_key and get_viewport().gui_get_focus_owner() and idle < 20.0) and guide == null and not bar.get_global_rect().has_point(get_global_mouse_position())
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and open_page == "":
		resting = true
	if away:
		resting = true
	if posing:
		bar.hide()
		tip.hide()
		return
	shown = move_toward(shown, 0.0 if resting else 1.0, delta * (1.6 if resting else 6.0))
	bar.modulate.a = shown
	bar.visible = shown > 0.01 and guide == null
	if not bar.visible and by_key and open_page == "" and get_viewport().gui_get_focus_owner():
		get_viewport().gui_release_focus()
	note_time -= delta
	note.modulate.a = clampf(note_time, 0.0, 1.0)
	note.visible = note_time > 0.0 and not away
	tip.visible = not away and tip.text != "" and open_page == "" and guide == null
	words.visible = words.text != "" and not away
	words_next.visible = words.visible
	words_sung.visible = words.visible
	words_sung.text = words.text
	words_sung.visible_ratio = words_done
	place()
	# The color of the cover flows slowly into the glass
	var n = game.now
	var id = n.cover.get_instance_id() if n.cover else 0
	if id != last_cover:
		last_cover = id
		tint_want = Look.color_of(n.cover)
		parts.picture.texture = n.cover if n.cover else blank
		parts.picture.material.set_shader_parameter("empty", n.cover == null)
	if (bar.visible or open_page or guide) and not tint_now.is_equal_approx(tint_want):
		tint_now = tint_now.lerp(tint_want, 1.0 - exp(-delta * 3.0))
		Look.paint(tint_now)
	if not bar.visible and open_page == "":
		return
	parts.title.text = n.title if n.title else ("Listening" if game.ear.awake > 0.1 else "Nothing is playing")
	parts.artist.text = (n.artist + ("  ·  " + n.app if n.app else "")) if n.title else ("Your city follows the sound of this computer" if n.hears_others() else "Open My music, or switch on Sound")
	parts.play.get_meta("icon").kind = "pause" if n.playing else "play"
	parts.play.get_meta("word").text = "Pause" if n.playing else "Play"
	parts.line.visible = n.length > 0.0 and n.position >= 0.0
	if parts.line.visible:
		parts.now.text = Board.clock(n.position)
		parts.end.text = Board.clock(n.length)
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			parts.slide.set_value_no_signal(n.position / n.length)
	for key in pages:
		parts[key].get_meta("icon").color = Look.TEAL if key == open_page else Look.PINK if key == "karaoke" and game.karaoke.singing else Look.PAPER
	if open_page:
		pages[open_page].refresh(delta)

# ---- Choosing files

func ask_files(kind, done):
	if file_window:
		file_window.queue_free()
	file_window = FileDialog.new()
	file_window.use_native_dialog = true
	file_window.access = FileDialog.ACCESS_FILESYSTEM
	file_window.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)
	match kind:
		"folder":
			file_window.file_mode = FileDialog.FILE_MODE_OPEN_DIR
			file_window.title = "Choose a folder with music"
			file_window.dir_selected.connect(func(d): done.call([d]))
		"songs":
			file_window.file_mode = FileDialog.FILE_MODE_OPEN_FILES
			file_window.title = "Choose songs"
			file_window.filters = PackedStringArray(["*.mp3,*.flac,*.m4a,*.aac,*.ogg,*.wav,*.aif,*.aiff;Songs"])
			file_window.files_selected.connect(func(f): done.call(Array(f)))
		"words":
			file_window.file_mode = FileDialog.FILE_MODE_OPEN_FILE
			file_window.title = "Choose the lyrics"
			file_window.filters = PackedStringArray(["*.lrc;Lyrics with times"])
			file_window.file_selected.connect(func(f): done.call([f]))
	add_child(file_window)
	file_window.popup_centered(Vector2i(900, 600))

func welcome():
	if guide == null:
		show_page("")
		guide = preload("res://ui/welcome.gd").new()
		guide.hud = self
		guide.game = game
		add_child(guide)

func welcomed():
	guide.queue_free()
	guide = null
	idle = 0.0
	get_viewport().gui_release_focus()
