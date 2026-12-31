# Your songs as a station timetable: every song is a train, with the time when it will arrive.
# Click a row to choose it, double-click to play it, drag it to another place. Arrow keys, Enter, Alt + arrows and Delete work too.
extends Control

const Look = preload("res://ui/look.gd")
const ROW = 40.0
const KINDS = [["特急", Color(1.0, 0.36, 0.32)], ["急行", Color(1.0, 0.72, 0.28)], ["快速", Color(0.45, 0.85, 1.0)], ["各停", Color(0.55, 1.0, 0.62)]]   # short songs are express trains
var player
var chosen = 0
var top = 0.0            # how far the list is scrolled
var held = -1            # the row that is being dragged
var from_y = 0.0
var mouse = Vector2(-1, -1)
var said = ""            # what was drawn, to redraw only when something changes
signal picked

func _ready():
	focus_mode = FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var dots = ColorRect.new()    # the little lamps of the board
	dots.mouse_filter = MOUSE_FILTER_IGNORE
	dots.set_anchors_preset(PRESET_FULL_RECT)
	dots.material = ShaderMaterial.new()
	dots.material.shader = load("res://shaders/lamps_board.gdshader")
	add_child(dots)
	player.changed.connect(func():
		chosen = clampi(chosen, 0, maxi(player.list.size() - 1, 0))
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

static func clock(seconds):
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func text(x, y, s, size_, color, wide = -1.0, heavy = false):
	draw_string(Look.font(heavy), Vector2(x, y + 27), s, HORIZONTAL_ALIGNMENT_LEFT, wide, size_, color, TextServer.JUSTIFICATION_NONE if wide < 0 else 3)

func most():
	return maxf(0.0, player.list.size() * ROW - (size.y - ROW))

func _draw():
	var w = size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.010, 0.012, 0.016, 0.94))
	var x = [18.0, 104.0, 176.0, w * 0.62, w - 150.0, w - 66.0]
	# When does each one arrive?
	var now = Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60
	var from = maxi(player.at, 0)
	var ahead = maxf(0.0, player.length() - player.position()) if player.active() else 0.0
	var first = int(top / ROW)
	var last = mini(player.list.size(), int((top + size.y) / ROW) + 1)
	for i in range(from + 1 if player.active() else from, first):
		ahead += player.list[i].seconds
	for i in range(first, last):
		var t = player.list[i]
		var y = ROW + i * ROW - top
		var on = i == player.at and player.active()
		if i == chosen:
			draw_rect(Rect2(4, y + 2, w - 8, ROW - 4), Color(0.4, 0.7, 1.0, 0.20 if has_focus() else 0.10))
		if on:
			draw_rect(Rect2(4, y + 2, 5, ROW - 4), Look.AMBER)
		var gone = i < player.at
		var bright = 0.38 if gone else 1.0
		var amber = Color(Look.AMBER, bright)
		var kind = KINDS[0 if t.seconds < 180.0 else 1 if t.seconds < 240.0 else 2 if t.seconds < 360.0 else 3]
		if on:
			text(x[0], y, "到着", 20, Look.GREEN, -1, true)
		elif gone:
			text(x[0], y, "済", 20, amber)
		else:
			text(x[0], y, Time.get_time_string_from_unix_time(int(now + ahead)).left(5), 21, amber)
		text(x[1], y, kind[0], 18, Color(kind[1], bright), -1, true)
		text(x[2], y, t.title, 20, Color(1.0, 0.92, 0.75, bright) if not on else Look.GREEN, x[3] - x[2] - 14, on)
		text(x[3], y, t.artist, 17, Color(0.75, 0.85, 1.0, bright * 0.9), x[4] - x[3] - 14)
		if t.seconds > 0.0:
			text(x[4], y, clock(t.seconds), 18, amber)
		text(x[5], y, "%d" % (i % 4 + 1), 18, Color(Look.TEAL, bright))
		if not gone and not on:
			ahead += t.seconds
	if held >= 0:
		var y = clampf(roundf((mouse.y - ROW + top) / ROW), 0, player.list.size()) * ROW + ROW - top
		draw_rect(Rect2(6, y - 2, w - 12, 4), Look.TEAL)
	# The top row stays
	draw_rect(Rect2(0, 0, w, ROW), Color(0.03, 0.045, 0.07))
	draw_rect(Rect2(0, ROW - 2, w, 2), Color(Look.AMBER, 0.6))
	for k in 6:
		text(x[k], -2, ["時刻 Time", "種別", "曲名 Song", "歌手 Artist", "長さ", "番線"][k], 15, Look.SOFT)
	if player.list.is_empty():
		text(w * 0.5 - 215, size.y * 0.42, "本日の列車はありません" if player.reading == 0 else "読み込み中…", 24, Look.AMBER, -1, true)
		text(w * 0.5 - 215, size.y * 0.42 + 38, "No trains yet. Drag songs or a folder onto the window." if player.reading == 0 else "Reading your songs…", 18, Look.PAPER)
	elif most() > 0.0:
		var share = (size.y - ROW) / (player.list.size() * ROW)
		draw_rect(Rect2(w - 6, ROW + top * share, 4, (size.y - ROW) * share), Color(1, 1, 1, 0.3))
	if has_focus():
		draw_rect(Rect2(1, 1, w - 2, size.y - 2), Color(Look.TEAL, 0.8), false, 2.0)

func row_at(y):
	return int((y - ROW + top) / ROW) if y > ROW else -1

func see(i):
	top = clampf(top, (i + 1) * ROW - (size.y - ROW), i * ROW)
	top = clampf(top, 0.0, most())
	queue_redraw()

func choose(i):
	chosen = clampi(i, 0, maxi(player.list.size() - 1, 0))
	see(chosen)
	picked.emit()

func shift(by):
	var to = clampi(chosen + by, 0, player.list.size() - 1)
	player.move(chosen, to)
	choose(to)

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			grab_focus()
			var i = row_at(event.position.y)
			if i >= 0 and i < player.list.size():
				choose(i)
				if event.double_click:
					player.go(i)
				else:
					from_y = event.position.y
					set_meta("down", true)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			set_meta("down", false)
			if held >= 0:
				var to = clampi(roundi((mouse.y - ROW + top) / ROW), 0, player.list.size())
				var i = held
				held = -1
				player.move(i, to - 1 if to > i else to)
				choose(to - 1 if to > i else to)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			scroll((-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1) * 60.0 * maxf(event.factor, 0.2))
		accept_event()
	elif event is InputEventPanGesture:
		scroll(event.delta.y * 30.0)
		accept_event()
	elif event is InputEventMouseMotion:
		mouse = event.position
		if get_meta("down", false) and held < 0 and absf(mouse.y - from_y) > 8.0:
			held = chosen
		if held >= 0:
			queue_redraw()
	elif event is InputEventKey and event.pressed:
		var used = true
		match event.keycode:
			KEY_UP:
				if event.alt_pressed or event.shift_pressed:
					shift(-1)
				elif chosen == 0:
					used = false      # leaves the board
				else:
					choose(chosen - 1)
			KEY_DOWN:
				if event.alt_pressed or event.shift_pressed:
					shift(1)
				elif chosen >= player.list.size() - 1:
					used = false
				else:
					choose(chosen + 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				player.go(chosen)
			KEY_DELETE, KEY_BACKSPACE:
				player.remove(chosen)
			KEY_HOME: choose(0)
			KEY_END: choose(player.list.size() - 1)
			KEY_PAGEUP: choose(chosen - 8)
			KEY_PAGEDOWN: choose(chosen + 8)
			_: used = false
		if used:
			accept_event()

func scroll(by):
	top = clampf(top + by, 0.0, most())
	queue_redraw()

func _process(delta):
	if not is_visible_in_tree():
		return
	if held >= 0:   # near the edge the list moves by itself
		if mouse.y < ROW * 1.6:
			scroll(-delta * 400.0)
		elif mouse.y > size.y - ROW * 0.6:
			scroll(delta * 400.0)
	top = minf(top, most())
	# The clock and the arrival times change once a second at most
	var s = "%d %d %d" % [int(Time.get_unix_time_from_system()), player.at, player.list.size()]
	if s != said:
		said = s
		queue_redraw()
