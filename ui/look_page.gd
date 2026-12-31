# The Picture menu: quality and speed. Every choice is saved at once and used again next time.
extends "res://ui/page.gd"

var ticks = {}
var doing

func make():
	heading("Picture")
	var g = game.graphics
	option(["Quality: automatic"] + g.QUALITY, func(i): g.choose("quality", i - 1), box, g.chosen.quality + 1)
	option(g.SIZES.map(func(x): return x[0]), func(i): g.choose("size", i), box, g.chosen.size)
	option(g.LIMITS.map(func(x): return x[0]), func(i): g.choose("limit", i), box, g.chosen.limit)
	for s in g.SWITCHES:
		ticks[s[0]] = tick(s[1], func(on): g.switch(s[0], on), box)
	tick("Lag protection", func(on): g.choose("protect", on), box, g.chosen.protect)
	doing = Look.wrapped("", 320, 14, Look.SOFT)
	box.add_child(doing)

func refresh(_delta):
	doing.text = game.graphics.words()
	for key in ticks:
		ticks[key].set_pressed_no_signal(game.graphics.is_on(key))
