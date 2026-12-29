# Afterglow

A music visualizer made in Godot: a cyberpunk Japanese city at night that reacts to your songs.
Version 1 is in progress. The city is still an early, simple version.

## Run it

1. Install Godot 4.8 from godotengine.org.
2. Open Godot, choose Import, and pick `project.godot`.
3. Press the Play button, then drag an MP3, OGG or WAV onto the window.

## Controls

- Space: the big moment (the dragon breathes fire)
- H: hide or show the panel
- F: fullscreen

## Good to know

- Drop several songs to queue them. Afterglow learns where a song's drop is on first play and expects it next time.
- Drop a PNG, JPG or WEBP picture to show it on a billboard.
- To react to other apps' sound, choose "Mic or loopback input" and pick a loopback device in the panel (BlackHole on Mac, Stereo Mix on some Windows PCs, a monitor source on Linux).
- "Save monthly postcard" saves `afterglow-postcard.png` in your Pictures folder and replaces the previous one.
- Party mode lets phones on your Wi-Fi trigger effects. It opens port 8910 until you close the app, so use it only on networks you trust.

Credits for artwork are in `CREDITS.md`.
