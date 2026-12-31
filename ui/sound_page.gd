# The Sound menu: what the city listens to. Several things can be on at once.
extends "res://ui/page.gd"

var rows = {}            # source: [switch, words]
var lists
var computer
var fix_words
var fix_button
var fix_where = ""
var clock = 0.0
var seen = ""
var fine

func make():
	heading("Sound", "Choose what the city listens to. You can switch on several. Sound is only measured. It is never saved and never leaves this computer.")
	computer = VBoxContainer.new()
	box.add_child(computer)
	add_source(computer, "computer:", "This computer", "Everything on this computer", "computer")
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 214)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	lists = VBoxContainer.new()
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lists)
	var meter = preload("res://ui/meter.gd").new()
	meter.ear = game.ear
	box.add_child(meter)
	var r = row()
	r.add_child(Look.button("Fix sound", fix, "fix"))
	r.add_child(Look.button("Fine tuning", func(): fine.visible = not fine.visible, "look"))
	fix_words = Look.wrapped("", 430, 16, Look.AMBER)
	fix_words.hide()
	box.add_child(fix_words)
	fix_button = Look.button("Open the settings", func(): game.sound.open_settings(fix_where), "check")
	fix_button.hide()
	box.add_child(fix_button)
	fine = VBoxContainer.new()
	fine.hide()
	box.add_child(fine)
	for i in 3:
		var line = row(fine)
		var l = Look.label(["Bass", "Mids", "Highs"][i], 15, Look.SOFT)
		l.custom_minimum_size.x = 56
		line.add_child(l)
		var s = HSlider.new()
		s.max_value = 2.0
		s.step = 0.05
		s.value = 1.0
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.custom_minimum_size.y = 26
		s.value_changed.connect(func(v): game.ear.gains[i] = v)
		line.add_child(s)
	tick("Adjust to quiet and loud songs by itself", func(on): game.ear.auto = on, fine, true)

func add_source(parent, source, text, called, icon):
	var line = VBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(line)
	var c = tick("       " + text, func(on):
		game.sound.switch(source, on, called)
		fix_words.hide()
		fix_button.hide(), line, game.sound.on.has(source))
	c.clip_text = true
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i = Look.Icon.new()
	i.kind = icon
	i.position = Vector2(9, 8)
	i.size = Vector2(24, 24)
	c.add_child(i)
	var l = Look.label("", 14, Look.SOFT)
	l.hide()
	line.add_child(l)
	rows[source] = [c, l]

func opened():
	clock = 9.0
	fix_words.hide()
	fix_button.hide()

func fill():
	var f = game.sound.look()
	var apps = f.apps.duplicate()
	apps.sort_custom(func(a, b): return a.name < b.name if a.playing == b.playing else a.playing)
	# Something switched on earlier stays in the list, even if it is not there now
	for source in game.sound.on:
		var id = source.get_slice(":", 1) if not source.begins_with("input:") else source.substr(6)
		if source.begins_with("app:") and not apps.any(func(a): return a.id == source.substr(4)):
			apps.append({"id": source.substr(4), "name": game.sound.on[source].name, "playing": false})
		if source.begins_with("input:") and not f.inputs.any(func(a): return a.id == id):
			f.inputs.append({"id": id, "name": game.sound.on[source].name, "normal": false})
	var s = str(apps.map(func(a): return a.id), f.inputs.map(func(a): return a.id))
	if s == seen:
		return
	seen = s
	for c in lists.get_children():
		lists.remove_child(c)
		c.queue_free()
	for source in rows.keys():
		if source != "computer:":
			rows.erase(source)
	if apps:
		lists.add_child(Look.label("Only one app", 15, Look.SOFT, true))
	for a in apps:
		add_source(lists, "app:" + a.id, a.name, a.name, "app")
	if f.inputs:
		lists.add_child(Look.label("Microphones and line-in", 15, Look.SOFT, true))
	for a in f.inputs:
		add_source(lists, "input:" + a.id, a.name, a.name, "mic")

func refresh(delta):
	clock += delta
	if clock > 2.0:
		clock = 0.0
		fill()
	for source in rows:
		var on = game.sound.on.has(source)
		rows[source][0].set_pressed_no_signal(on)
		rows[source][1].visible = on
		if on:
			rows[source][1].text = "            " + game.sound.state_words(source)
			rows[source][1].add_theme_color_override("font_color", Look.GREEN if game.sound.on[source].quiet >= 0.0 and game.sound.on[source].quiet < 1500.0 else Look.SOFT)

func fix():
	var answer = game.sound.fix(game.player.playing())
	fix_words.text = answer[0]
	fix_words.show()
	fix_where = answer[1]
	fix_button.visible = answer[1] != ""
