# A live sound meter: three columns of little lamps for bass, mids and highs, and one for everything.
extends Control

const Look = preload("res://ui/look.gd")
const NAMES = ["Bass", "Mids", "Highs"]
var ear
var peaks = [0.0, 0.0, 0.0]

func _init():
	custom_minimum_size = Vector2(420, 96)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta):
	if is_visible_in_tree():
		for i in 3:
			peaks[i] = maxf(peaks[i] - delta * 0.5, level(i))
		queue_redraw()

func level(i):
	return clampf([ear.bass, ear.mids, ear.highs][i], 0.0, 1.0)

func _draw():
	var lamps = 28
	for i in 3:
		var y = i * 32.0
		draw_string(Look.font(), Vector2(0, y + 20), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.SOFT)
		var from = 58.0
		var wide = (size.x - from) / lamps
		for k in lamps:
			var share = (k + 0.5) / lamps
			var on = share < level(i)
			var color = Look.TEAL.lerp(Look.PINK, share)
			if not on and absf(share - peaks[i]) < 0.6 / lamps and peaks[i] > 0.03:
				on = true
				color = Look.PAPER
			draw_rect(Rect2(from + k * wide, y + 6, wide - 3, 18), color if on else Color(1, 1, 1, 0.08))
