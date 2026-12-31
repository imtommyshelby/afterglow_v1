# The My music menu: the timetable of your songs, and your playlists.
extends "res://ui/page.gd"

var board
var time
var buttons = {}
var lists
var name_box
var name_row
var menu

func make():
	var head = heading("到着案内  Arrivals")
	time = Look.label("", 23, Look.AMBER, true)
	head.add_child(time)
	board = preload("res://ui/board.gd").new()
	board.player = game.player
	board.custom_minimum_size = Vector2(980, 400)
	box.add_child(board)
	var r = row()
	r.add_child(Look.button("Add songs", func(): hud.ask_files("songs", game.player.add), "plus"))
	r.add_child(Look.button("Add a folder", func(): hud.ask_files("folder", game.player.add), "folder"))
	buttons.shuffle = Look.button("Shuffle", func(): game.player.shuffle(not game.player.shuffled), "shuffle")
	r.add_child(buttons.shuffle)
	buttons.repeat = Look.button("", func(): game.player.repeat(), "repeat")
	buttons.repeat.custom_minimum_size.x = 168
	r.add_child(buttons.repeat)
	menu = MenuButton.new()
	menu.text = "      Playlists"
	menu.flat = false
	menu.focus_mode = Control.FOCUS_ALL
	menu.custom_minimum_size.y = 42
	for kind in ["normal", "hover", "pressed", "focus"]:
		menu.add_theme_stylebox_override(kind, Look.theme().get_stylebox(kind, "Button"))
	var icon = Look.Icon.new()
	icon.kind = "save"
	icon.position = Vector2(10, 9)
	icon.size = Vector2(24, 24)
	menu.add_child(icon)
	menu.about_to_popup.connect(fill)
	menu.get_popup().id_pressed.connect(choose)
	r.add_child(menu)
	r.add_child(Look.button("Clear", func(): game.player.clear(), "bin"))
	r = row()
	for b in [["Play", "play", func(): game.player.go(board.chosen)], ["Earlier", "up", func(): board.shift(-1)], ["Later", "down", func(): board.shift(1)], ["Take out", "minus", func(): game.player.remove(board.chosen)]]:
		buttons[b[0]] = Look.button(b[0], b[2], b[1])
		r.add_child(buttons[b[0]])
	var l = Look.short("Drag rows to move them. Keys: arrows, Enter, Alt + arrows, Delete", 14, Look.SOFT)
	r.add_child(l)
	name_row = row()
	name_row.hide()
	name_box = LineEdit.new()
	name_box.placeholder_text = "Name of the playlist"
	name_box.max_length = 40
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.text_submitted.connect(func(_t): keep())
	name_row.add_child(name_box)
	name_row.add_child(Look.button("Save", keep, "check"))
	name_row.add_child(Look.button("Cancel", func(): name_row.hide(), "close"))

func first_focus():
	board.grab_focus()

func opened():
	name_row.hide()
	board.choose(maxi(game.player.at, 0))

func keep():
	var n = name_box.text.strip_edges()
	if n:
		game.player.keep(n)
		hud.tell("Saved the playlist \"%s\"." % n)
	name_row.hide()

func fill():
	var p = menu.get_popup()
	p.clear()
	p.add_item("Save this list as a playlist…", 0)
	p.set_item_disabled(0, game.player.list.is_empty())
	var names = game.player.playlists.keys()
	names.sort()
	menu.set_meta("names", names)
	if names:
		p.add_separator("Play")
		for i in names.size():
			p.add_item("%s  (%d songs)" % [names[i], game.player.playlists[names[i]].size()], 100 + i)
		p.add_separator("Delete")
		for i in names.size():
			p.add_item("Delete %s" % names[i], 10000 + i)

func choose(id):
	if id == 0:
		name_row.show()
		name_box.text = ""
		name_box.grab_focus()
	elif id >= 10000:
		game.player.forget(menu.get_meta("names")[id - 10000])
	elif id >= 100:
		game.player.use(menu.get_meta("names")[id - 100])

func refresh(_delta):
	time.text = Time.get_time_string_from_system().left(5)
	buttons.shuffle.modulate = Look.TEAL if game.player.shuffled else Color.WHITE
	buttons.repeat.text = "      " + ["Repeat: off", "Repeat: all", "Repeat: this one"][game.player.again]
	buttons.repeat.modulate = Look.TEAL if game.player.again else Color.WHITE
	buttons.repeat.get_child(0).kind = "repeat one" if game.player.again == 2 else "repeat"
	for b in ["Play", "Earlier", "Later", "Take out"]:
		buttons[b].disabled = game.player.list.is_empty()
