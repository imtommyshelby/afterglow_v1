# One menu above the control bar. The others are built from this.
extends Node

const Look = preload("res://ui/look.gd")
var hud
var game
var panel
var box

func make():
	pass

func opened():
	pass

func refresh(_delta):
	pass

func first_focus():
	var c = box.find_next_valid_focus()
	for n in box.find_children("*", "Control", true, false):
		if n.focus_mode == Control.FOCUS_ALL and n.is_visible_in_tree():
			c = n
			break
	if c:
		c.grab_focus()

func heading(text, more = ""):
	var row = HBoxContainer.new()
	box.add_child(row)
	var l = Look.label(text, 23, Look.PAPER, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if more:
		box.add_child(Look.wrapped(more, 420, 15, Look.SOFT))
	return row

func row(parent = null):
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	(parent if parent else box).add_child(r)
	return r

func tick(text, action, parent, on = false):
	var c = CheckButton.new()
	c.text = text
	c.custom_minimum_size.y = 40
	c.set_pressed_no_signal(on)
	c.toggled.connect(action)
	parent.add_child(c)
	return c

func option(items, action, parent, chosen = 0):
	var o = OptionButton.new()
	for item in items:
		o.add_item(item)
	o.custom_minimum_size.y = 40
	if items:
		o.select(chosen)
	o.item_selected.connect(action)
	parent.add_child(o)
	return o
