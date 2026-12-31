# How menus look: colors, letters, glass, icons and big buttons. Everything is drawn here, no picture files.
extends RefCounted

const PAPER = Color(0.95, 0.97, 1.0)
const SOFT = Color(0.72, 0.79, 0.90)
const AMBER = Color(1.0, 0.72, 0.28)
const TEAL = Color(0.40, 0.92, 1.0)
const PINK = Color(1.0, 0.45, 0.68)
const GREEN = Color(0.45, 1.0, 0.62)
const PLAIN = Color(0.12, 0.17, 0.30)     # the glass, when there is no cover
static var letters
static var bold
static var made
static var tint = PLAIN
static var glasses = []

static func font(heavy = false):
	if letters == null:
		var names = PackedStringArray(["Hiragino Sans", "Noto Sans CJK JP", "Noto Sans JP", "Yu Gothic UI", "Yu Gothic", "Segoe UI", "Noto Sans", "sans-serif"])
		letters = SystemFont.new()
		letters.font_names = names
		letters.font_weight = 500
		bold = SystemFont.new()
		bold.font_names = names
		bold.font_weight = 700
	return bold if heavy else letters

static func flat(color, round_ = 10, line = Color.TRANSPARENT, wide = 0, room = Vector2(12, 8)):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(round_)
	s.border_color = line
	s.set_border_width_all(wide)
	s.content_margin_left = room.x
	s.content_margin_right = room.x
	s.content_margin_top = room.y
	s.content_margin_bottom = room.y
	return s

static func theme():
	if made:
		return made
	made = Theme.new()
	made.default_font = font()
	made.default_font_size = 17
	var ring = flat(Color.TRANSPARENT, 10, TEAL, 2)
	ring.draw_center = false
	for kind in ["Button", "OptionButton", "CheckButton", "LineEdit"]:
		made.set_stylebox("normal", kind, flat(Color(1, 1, 1, 0.07)))
		made.set_stylebox("hover", kind, flat(Color(1, 1, 1, 0.15)))
		made.set_stylebox("pressed", kind, flat(Color(1, 1, 1, 0.22)))
		made.set_stylebox("hover_pressed", kind, flat(Color(1, 1, 1, 0.22)))
		made.set_stylebox("disabled", kind, flat(Color(1, 1, 1, 0.03)))
		made.set_stylebox("focus", kind, ring)
		made.set_color("font_color", kind, PAPER)
		made.set_color("font_hover_color", kind, Color.WHITE)
		made.set_color("font_pressed_color", kind, Color.WHITE)
		made.set_color("font_focus_color", kind, Color.WHITE)
	made.set_color("font_color", "Label", PAPER)
	made.set_stylebox("panel", "PopupMenu", flat(Color(0.06, 0.08, 0.13, 0.98), 10, Color(1, 1, 1, 0.15), 1))
	made.set_stylebox("hover", "PopupMenu", flat(Color(1, 1, 1, 0.16), 6))
	made.set_constant("v_separation", "PopupMenu", 10)
	made.set_stylebox("panel", "TooltipPanel", flat(Color(0.05, 0.07, 0.11, 0.96), 8))
	made.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		var bar = flat(Color(1, 1, 1, 0.16) if part == "slider" else TEAL.darkened(0.1), 3)
		bar.content_margin_top = 3
		bar.content_margin_bottom = 3
		made.set_stylebox(part, "HSlider", bar)
	var grab = flat(Color(1, 1, 1, 0.25), 3)
	grab.content_margin_left = 4
	grab.content_margin_right = 4
	for part in ["grabber", "grabber_highlight", "grabber_pressed"]:
		made.set_stylebox(part, "VScrollBar", grab)
	made.set_stylebox("scroll", "VScrollBar", flat(Color(1, 1, 1, 0.05), 3, Color.TRANSPARENT, 0, Vector2(4, 0)))
	return made

# A panel of frosted glass. Things are put into the box that it returns: [panel, box]
static func glass(vertical = true, room = 18):
	var p = PanelContainer.new()
	p.theme = theme()
	var back = StyleBoxEmpty.new()
	for side in 4:
		back.set_content_margin(side, room)
	p.add_theme_stylebox_override("panel", back)
	var pane = ColorRect.new()
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.material = ShaderMaterial.new()
	pane.material.shader = load("res://shaders/glass.gdshader")
	pane.material.set_shader_parameter("tint", tint)
	pane.set_as_top_level(false)
	pane.show_behind_parent = true
	p.add_child(pane, false, Node.INTERNAL_MODE_FRONT)
	# The glass covers the whole panel, not only the part inside its margins
	p.resized.connect(func():
		pane.material.set_shader_parameter("size", p.size))
	p.sort_children.connect(func(): p.fit_child_in_rect(pane, Rect2(Vector2.ZERO, p.size)))
	glasses.append(pane.material)
	var box = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", 10 if vertical else 6)
	p.add_child(box)
	return [p, box]

static func paint(color):
	tint = color
	for g in glasses:
		g.set_shader_parameter("tint", color)

# The main color of a picture, strong enough to see and never too bright
static func color_of(texture):
	if texture == null:
		return PLAIN
	var i = texture.get_image()
	i.clear_mipmaps()
	i.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum = Vector3.ZERO
	var all = 0.0001
	for y in 16:
		for x in 16:
			var c = i.get_pixel(x, y)
			var weight = 0.05 + c.s * c.v
			sum += Vector3(c.r, c.g, c.b) * weight
			all += weight
	sum /= all
	var c = Color(sum.x, sum.y, sum.z)
	return Color.from_hsv(c.h, clampf(c.s * 1.25, 0.0, 0.85), clampf(c.v, 0.30, 0.62))

static func label(text, size = 17, color = PAPER, heavy = false):
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if heavy:
		l.add_theme_font_override("font", font(true))
	return l

# A label that is cut off with dots instead of making the menu wider
static func short(text, size = 17, color = PAPER, heavy = false):
	var l = label(text, size, color, heavy)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func wrapped(text, wide, size = 17, color = PAPER):
	var l = label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = wide
	return l

static func button(text, action, icon = ""):
	var b = Button.new()
	b.text = ("      " if icon else "") + text
	b.pressed.connect(action)
	b.custom_minimum_size.y = 42
	if icon:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var i = Icon.new()
		i.kind = icon
		i.position = Vector2(10, 9)
		i.size = Vector2(24, 24)
		b.add_child(i)
	return b

# A big icon with a word below it
static func big(icon, word, action, wide = 84):
	var b = Button.new()
	b.custom_minimum_size = Vector2(wide, 78)
	b.pressed.connect(action)
	b.tooltip_text = word
	b.add_theme_stylebox_override("normal", flat(Color.TRANSPARENT, 14))
	b.add_theme_stylebox_override("hover", flat(Color(1, 1, 1, 0.13), 14))
	b.add_theme_stylebox_override("pressed", flat(Color(1, 1, 1, 0.24), 14))
	b.add_theme_stylebox_override("focus", flat(Color(1, 1, 1, 0.10), 14, TEAL, 2))
	var i = Icon.new()
	i.kind = icon
	i.size = Vector2(38, 38)
	i.position = Vector2((wide - 38) / 2.0, 9)
	b.add_child(i)
	var l = label(word, 14, PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 50)
	l.size = Vector2(wide, 22)
	b.add_child(l)
	b.set_meta("icon", i)
	b.set_meta("word", l)
	return b

# Icons are drawn with a few lines on a field of 24 by 24
class Icon extends Control:
	var kind = "":
		set(v):
			if v != kind:
				kind = v
				queue_redraw()
	var color = PAPER:
		set(v):
			if v != color:
				color = v
				queue_redraw()
	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func line(points, wide = 2.0):
		var k = size.x / 24.0
		var p = PackedVector2Array()
		for i in range(0, points.size(), 2):
			p.append(Vector2(points[i], points[i + 1]) * k)
		draw_polyline(p, color, wide * k, true)
		for q in [p[0], p[-1]]:
			draw_circle(q, wide * k * 0.5, color, true, -1.0, true)
	func shape(points):
		var k = size.x / 24.0
		var p = PackedVector2Array()
		for i in range(0, points.size(), 2):
			p.append(Vector2(points[i], points[i + 1]) * k)
		draw_colored_polygon(p, color)
		p.append(p[0])
		draw_polyline(p, color, 1.4 * k, true)
	func ring(x, y, r, from = 0.0, to = TAU, wide = 2.0):
		var k = size.x / 24.0
		draw_arc(Vector2(x, y) * k, r * k, from, to, 28, color, wide * k, true)
	func dot(x, y, r):
		var k = size.x / 24.0
		draw_circle(Vector2(x, y) * k, r * k, color, true, -1.0, true)
	func _draw():
		match kind:
			"play":
				shape([8, 5, 19, 12, 8, 19])
			"pause":
				shape([6.5, 5.5, 9.5, 5.5, 9.5, 18.5, 6.5, 18.5])
				shape([14.5, 5.5, 17.5, 5.5, 17.5, 18.5, 14.5, 18.5])
			"next":
				shape([5.5, 6, 14.5, 12, 5.5, 18])
				line([18, 6, 18, 18], 2.6)
			"previous":
				shape([18.5, 6, 9.5, 12, 18.5, 18])
				line([6, 6, 6, 18], 2.6)
			"sound":   # sound waves
				for q in [[4, 3], [8, 6], [12, 8.5], [16, 5], [20, 2.5]]:
					line([q[0], 12 - q[1], q[0], 12 + q[1]], 2.4)
			"train":
				line([7, 3.5, 17, 3.5, 19, 6, 19, 16, 17, 18, 7, 18, 5, 16, 5, 6, 7, 3.5])
				line([5.5, 11.5, 18.5, 11.5])
				line([12, 4, 12, 11])
				dot(8.5, 14.8, 1.3)
				dot(15.5, 14.8, 1.3)
				line([8, 19, 6, 22])
				line([16, 19, 18, 22])
			"mic":
				line([12, 6, 12, 11], 7.0)
				ring(12, 11, 6.6, 0.0, PI)
				line([12, 17.6, 12, 21.5])
				line([8.5, 21.5, 15.5, 21.5])
			"look":   # sliders
				for q in [[6.5, 16], [12, 8], [17.5, 13]]:
					line([4, q[0], 20, q[0]])
					dot(q[1], q[0], 2.7)
			"more":
				for x in [5.5, 12, 18.5]:
					dot(x, 12, 2.1)
			"plus":
				line([12, 5, 12, 19], 2.4)
				line([5, 12, 19, 12], 2.4)
			"minus":
				line([5, 12, 19, 12], 2.4)
			"folder":
				line([3.5, 18.5, 3.5, 6, 9, 6, 11, 8.5, 20.5, 8.5, 20.5, 18.5, 3.5, 18.5])
			"note":
				line([9, 17, 9, 5, 18.5, 3.5, 18.5, 15.5])
				dot(6.8, 17.3, 2.8)
				dot(16.3, 15.8, 2.8)
			"close":
				line([6, 6, 18, 18], 2.4)
				line([18, 6, 6, 18], 2.4)
			"up":
				line([6, 15, 12, 8.5, 18, 15], 2.4)
			"down":
				line([6, 9, 12, 15.5, 18, 9], 2.4)
			"shuffle":
				line([3, 7, 7, 7, 16, 17, 20.5, 17])
				line([3, 17, 7, 17, 9.8, 13.8])
				line([13.2, 10.2, 16, 7, 20.5, 7])
				line([18, 4.2, 20.8, 7, 18, 9.8])
				line([18, 14.2, 20.8, 17, 18, 19.8])
			"repeat", "repeat one":
				line([4, 11, 4, 9, 6, 7, 20, 7])
				line([17.2, 4.2, 20, 7, 17.2, 9.8])
				line([20, 13, 20, 15, 18, 17, 4, 17])
				line([6.8, 14.2, 4, 17, 6.8, 19.8])
				if kind == "repeat one":
					line([10.8, 10.6, 12.4, 9.6, 12.4, 14.4], 1.7)
			"bin":
				line([5, 7, 19, 7])
				line([9.5, 7, 9.5, 4.5, 14.5, 4.5, 14.5, 7])
				line([6.5, 7, 7.5, 20, 16.5, 20, 17.5, 7])
			"save":
				line([6, 4, 18, 4, 18, 20, 12, 15.5, 6, 20, 6, 4])
			"headphones":
				ring(12, 13, 8, PI, TAU)
				line([5, 14, 5, 18.5], 4.2)
				line([19, 14, 19, 18.5], 4.2)
			"fix":   # a spanner
				line([5, 19, 13, 11], 3.4)
				ring(15.6, 8.4, 4.2, -0.3, 4.9, 2.6)
			"camera":
				line([3.5, 7.5, 8, 7.5, 9.5, 5, 14.5, 5, 16, 7.5, 20.5, 7.5, 20.5, 19, 3.5, 19, 3.5, 7.5])
				ring(12, 13, 3.6)
			"friends":
				ring(8.5, 8, 3)
				ring(16.5, 9, 2.4)
				ring(8.5, 20, 6, PI, TAU)
				ring(16.8, 19, 4.4, PI + 0.9, TAU)
			"screen":
				line([4, 9, 4, 4, 9, 4])
				line([15, 4, 20, 4, 20, 9])
				line([20, 15, 20, 20, 15, 20])
				line([9, 20, 4, 20, 4, 15])
			"keys":
				line([3, 7, 21, 7, 21, 17.5, 3, 17.5, 3, 7])
				line([7.5, 14.4, 16.5, 14.4])
				for x in [6.5, 10.2, 13.8, 17.5]:
					dot(x, 10.6, 0.95)
			"computer":
				line([3.5, 5, 20.5, 5, 20.5, 16, 3.5, 16, 3.5, 5])
				line([8, 20, 16, 20])
				line([12, 16, 12, 20])
			"app":
				line([4, 5, 20, 5, 20, 19, 4, 19, 4, 5])
				line([4, 9, 20, 9])
				dot(6.8, 7, 0.8)
			"check":
				line([5, 12.5, 10, 17.5, 19.5, 6.5], 2.6)
			"grip":
				for y in [7.5, 12, 16.5]:
					line([7, y, 17, y], 1.8)
