# The Karaoke menu: pick a song and its words, get the headphones reminder, and start singing.
extends "res://ui/page.gd"

var song
var words
var warning
var inputs
var go
var stop
var ids = []
var level

func make():
	heading("Karaoke", "Your voice becomes a spirit fox. High notes lift it, long notes make the cherry tree bloom, and the crowd cheers at the end.")
	song = Look.short("", 18, Look.PAPER, true)
	box.add_child(song)
	words = Look.wrapped("", 440, 15, Look.SOFT)
	box.add_child(words)
	var r = row()
	r.add_child(Look.button("Choose an instrumental", func(): hud.ask_files("songs", func(files):
		game.player.add(files, false)
		pick(files[0])), "note"))
	r.add_child(Look.button("Choose lyrics (.lrc)", func(): hud.ask_files("words", func(files):
		hud.tell(game.karaoke.load_words(files[0]))), "folder"))
	inputs = option([], func(i): game.karaoke.microphone = "input:" + ids[i], box)
	warning = HBoxContainer.new()
	warning.add_theme_constant_override("separation", 14)
	box.add_child(warning)
	var icon = Look.Icon.new()
	icon.kind = "headphones"
	icon.color = Look.AMBER
	icon.custom_minimum_size = Vector2(44, 44)
	icon.size = Vector2(44, 44)
	warning.add_child(icon)
	level = Look.wrapped("", 380, 16, Look.AMBER)
	warning.add_child(level)
	go = Look.button("Start singing", func():
		hud.close()
		game.karaoke.start(), "mic")
	box.add_child(go)
	stop = Look.button("Stop singing. The microphone goes off", func():
		hud.close()
		game.karaoke.stop(game.karaoke.sung > 5.0), "close")
	box.add_child(stop)
	box.add_child(Look.wrapped("The microphone is off until you start. Your voice is only measured. It is never saved and never leaves this computer.", 440, 14, Look.SOFT))

# The new song may still be read, so wait until it is in the list
func pick(path):
	for i in 40:
		for k in game.player.list.size():
			if game.player.list[k].path == path:
				game.player.go(k)
				return
		await game.get_tree().create_timer(0.1).timeout

func opened():
	var f = game.sound.look()
	ids = [""] + f.inputs.map(func(a): return a.id)
	inputs.clear()
	inputs.add_item("Microphone: the usual one")
	for a in f.inputs:
		inputs.add_item("Microphone: " + a.name)
	inputs.select(maxi(ids.find(game.karaoke.microphone.substr(6)), 0))
	var kind = f.output.kind
	if kind in ["headphones", "bluetooth"]:
		level.text = "%s: good. Only you hear the music, so the fox hears only you." % f.output.name
		level.add_theme_color_override("font_color", Look.GREEN)
	else:
		level.text = "Put on headphones first. From speakers, the microphone hears the music too, and the fox follows the song instead of you."
		level.add_theme_color_override("font_color", Look.AMBER)

func first_focus():
	(stop if game.karaoke.singing else go).grab_focus()

func refresh(_delta):
	var k = game.karaoke
	if not k.singing:
		k.find_words()
	song.text = game.now.title if game.now.title else "No song yet. Choose one, or just sing"
	words.text = "Lyrics: %d lines" % k.lines.size() if k.lines else "No lyrics. Put a file with the same name and the ending .lrc next to the song, or choose one."
	go.visible = not k.singing
	stop.visible = k.singing
