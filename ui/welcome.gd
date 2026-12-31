# The first start, in three steps: what to listen to, does it hear something, and how to move.
extends Control

const Look = preload("res://ui/look.gd")
var hud
var game
var step = 0
var panel
var box
var words
var good = 0.0
var settings
var where = ""

func _ready():
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_step(0)

func show_step(n):
	step = n
	words = null
	settings = null
	good = 0.0
	if panel:
		panel.queue_free()
	var g = Look.glass(true, 30)
	panel = g[0]
	box = g[1]
	add_child(panel)
	var dots = HBoxContainer.new()
	dots.add_theme_constant_override("separation", 8)
	box.add_child(dots)
	for i in 3:
		var d = Panel.new()
		d.custom_minimum_size = Vector2(56, 6)
		d.add_theme_stylebox_override("panel", Look.flat(Look.TEAL if i <= n else Color(1, 1, 1, 0.18), 3))
		dots.add_child(d)
	dots.add_child(Look.label("  Step %d of 3" % (n + 1), 15, Look.SOFT))
	call(["listen", "check", "move"][n])
	focus_first.call_deferred()

func focus_first():
	for b in box.find_children("*", "Button", true, false):
		if b.focus_mode == FOCUS_ALL:
			b.grab_focus()
			return

func title(text, more):
	box.add_child(Look.label(text, 30, Look.PAPER, true))
	box.add_child(Look.wrapped(more, 620, 18, Look.SOFT))

func choice(icon, text, more, action):
	var b = Button.new()
	b.custom_minimum_size = Vector2(620, 82)
	b.pressed.connect(action)
	var i = Look.Icon.new()
	i.kind = icon
	i.size = Vector2(40, 40)
	i.position = Vector2(20, 21)
	b.add_child(i)
	var l = Look.label(text, 21, Look.PAPER, true)
	l.position = Vector2(82, 12)
	b.add_child(l)
	l = Look.label(more, 15, Look.SOFT)
	l.position = Vector2(82, 43)
	b.add_child(l)
	box.add_child(b)

func listen():
	title("Welcome to Afterglow", "A city at night that moves with your music. What should it hear?")
	if game.sound.native:
		choice("computer", "Whatever plays on this computer", "Spotify, Apple Music, YouTube Music, any app. No account needed.", func():
			game.sound.switch("computer:", true, "Everything on this computer")
			show_step(1))
	choice("train", "My own song files", "MP3, FLAC, M4A, OGG and WAV from this computer.", func():
		hud.ask_files("songs", func(files):
			game.player.add(files)
			show_step(1)))
	choice("folder", "A whole folder of music", "Everything inside is added to your timetable.", func():
		hud.ask_files("folder", func(files):
			game.player.add(files)
			show_step(1)))
	box.add_child(Look.button("Later, just show me the city", func(): show_step(2)))
	box.add_child(Look.wrapped("Afterglow only measures the sound. It is never saved and never leaves this computer.", 620, 14, Look.SOFT))

func check():
	title("Is the city listening?", "Play a song now. The lamps should dance." + (" If your computer asks whether Afterglow may listen, choose Allow." if game.sound.on else ""))
	var meter = preload("res://ui/meter.gd").new()
	meter.ear = game.ear
	meter.custom_minimum_size.x = 620
	box.add_child(meter)
	words = Look.wrapped("", 620, 18, Look.AMBER)
	box.add_child(words)
	settings = Look.button("Open the settings", func(): game.sound.open_settings(where), "check")
	settings.hide()
	box.add_child(settings)
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	box.add_child(r)
	r.add_child(Look.button("Next", func(): show_step(2), "play"))
	r.add_child(Look.button("Fix sound", func():
		var a = game.sound.fix(game.player.playing())
		words.text = a[0]
		where = a[1]
		settings.visible = where != ""
		good = -4.0, "fix"))
	r.add_child(Look.button("Back", func(): show_step(0), "previous"))

func move():
	title("Walk around, or just watch", "You are on a balcony, high above the city. Watch from here, or go down and explore.")
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 8)
	box.add_child(g)
	for k in [["Click, or W A S D", "Walk. The mouse looks around"], ["E", "Use the lift, a flying car, a shop, or talk"], ["C", "Back to the calm balcony view"], ["Move the mouse", "The control bar appears at the bottom. Esc frees the mouse"], ["M", "Use the bar with the keyboard"], ["G", "The dragon breathes fire"]]:
		g.add_child(Look.label(k[0], 18, Look.AMBER, true))
		g.add_child(Look.label(k[1], 18))
	box.add_child(Look.wrapped("Lights pulse with the music, three times a second at most.", 620, 14, Look.SOFT))
	box.add_child(Look.button("Start", func():
		game.memory.settings.welcomed = true
		game.memory.keep_settings()
		hud.welcomed(), "check"))

func _process(delta):
	size = hud.size
	panel.size = panel.get_combined_minimum_size()
	panel.scale = Vector2.ONE * minf(1.0, minf((size.x - 30.0) / panel.size.x, (size.y - 30.0) / panel.size.y))
	panel.position = (size - panel.size * panel.scale) / 2.0
	if step == 1 and words:
		good += delta if game.ear.awake > 0.5 else 0.0
		if good > 0.6:
			words.text = "It hears your music. Everything works."
			words.add_theme_color_override("font_color", Look.GREEN)
			settings.hide()
		elif words.text == "":
			words.text = "Quiet so far…"
