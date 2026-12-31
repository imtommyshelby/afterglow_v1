# The More menu: postcards, friends, full screen, the keys, and the first-start guide again.
extends "res://ui/page.gd"

const KEYS = [["W A S D, mouse", "Walk and look around"], ["Shift, Space", "Run, jump"], ["R", "Keep running"], ["E", "Use what is in front of you"], ["Tab", "Change character"], ["C", "Balcony view, and back"],
	["G", "The dragon breathes fire"], ["P  N  B", "Play or pause, next song, song before"], ["I  T  K", "Sound, My music, Karaoke"], ["M", "Use the bar with the keyboard: arrows, Enter, Esc"], ["H, F", "Hide everything, full screen"], ["Esc", "Free the mouse, close a menu"]]
var keys

func make():
	heading("More")
	box.add_child(Look.button("Save a postcard of this month", func(): game.postcard(), "camera"))
	box.add_child(Look.button("Party mode: friends on your Wi-Fi", func(): hud.tell(game.party.start(), 20.0), "friends"))
	box.add_child(Look.button("Full screen, and back", func(): game.full_screen(), "screen"))
	box.add_child(Look.button("Show the first steps again", func(): hud.welcome(), "check"))
	box.add_child(Look.button("All keys", func(): keys.visible = not keys.visible, "keys"))
	keys = GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 18)
	for k in KEYS:
		keys.add_child(Look.label(k[0], 15, Look.AMBER))
		keys.add_child(Look.label(k[1], 15))
	keys.hide()
	box.add_child(keys)
