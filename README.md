# Afterglow

A music visualizer made in Godot: a cyberpunk Japanese city at night that reacts to your songs.
Walk its wet streets, ride a flying car, meet the people your songs bring, and watch the dragon breathe fire when the beat drops.
Version 1 is in progress.

![The dragon breathes fire over the city as the beat drops](docs/drop.jpg)

| The balcony | The crossing |
| --- | --- |
| ![The balcony view, with searchlights in a big part of the song](docs/balcony.jpg) | ![Walking at the crossing in the rain](docs/crossing.jpg) |

![Residents dance while the street train arrives](docs/train.jpg)

## Run it

1. Install Godot 4.8 from godotengine.org.
2. Open Godot, choose Import, and pick `project.godot`.
3. Press the Play button, then drag an MP3, OGG or WAV onto the window.

## Controls

You start on the balcony. Click the picture, or press W, to take control.

| Key | What it does |
| --- | --- |
| W A S D and mouse | Walk and look around |
| Shift, Space | Run, jump |
| R | Keep running, or go back to walking |
| E | Use what is in front of you: lift, shop, flying car, a resident |
| Tab | Change character |
| C | Back to the calm balcony view, and back again |
| G | The dragon breathes fire now |
| Mouse wheel | Move the camera closer or further away |
| Esc | Free the mouse |
| H, F | Hide the panel, fullscreen |

In a flying car: W and S to go, mouse to steer, Space up, Shift down.

## What the music does

| In the song | In the city |
| --- | --- |
| Bass and beat | Neon signs pump, lights run along the kerbs, puddles ripple |
| Voices and melody | Windows light up floor by floor, like an equalizer |
| Cymbals and other high sounds | The rain and the giant screens glitter |
| Calm parts | The city turns dark and grey, with thin rain and slow cars |
| Big parts | Bright colors, thick mist, fast traffic, searchlights, people dancing in time |
| The drop | The dragon breathes fire, and a wave of light runs through the city |

Pulses stay at three a second or fewer.

## Graphics settings

Open "Graphics settings" in the panel. The normal setting is automatic: Afterglow looks at your computer and picks a quality that fits.

| Quality | Made for | Picture |
| --- | --- | --- |
| Eco | Older or small laptops, saving power | up to 1080p, 30 frames a second |
| Balanced | Most computers, such as an Apple M3 | up to 1440p, 60 frames a second |
| High | Strong graphics cards | up to 1800p, more shadows |
| Ultra | The strongest graphics cards | up to 4K, every effect |

- You can also choose the resolution (720p to 4K), the frame limit, and switch single effects off.
- Lag protection makes the 3D picture a little softer for a moment when your computer cannot keep up.
- The panel tells you when a quality is too heavy. Your choices are remembered.

## Good to know

- Drop several songs to queue them. Afterglow learns where a song's drops are on first play. Next time the city goes dark for a moment just before them.
- Drop a PNG, JPG or WEBP picture to show it on the giant screens.
- The city never ends: new blocks appear as you travel, and the same place always looks the same.
- Each song brings one resident, who arrives by train, lift or hologram. No two look the same, and each has a building with their name on it.
- Play a song 5, 15 and 40 times and its resident gets a drone, wings of light, and a halo.
- Leave a song alone for two weeks and its resident starts to fade. After 45 days they leave, and by 90 days their building is a ruin. Play the song to bring them back.
- To react to other apps' sound, choose "Mic or loopback input" and pick a loopback device in the panel (BlackHole on Mac, Stereo Mix on some Windows PCs, a monitor source on Linux).
- "Save monthly postcard" saves `afterglow-postcard.png` in your Pictures folder and replaces the previous one.
- Party mode lets phones on your Wi-Fi trigger effects. It opens port 8910 until you close the app, so use it only on networks you trust.

## License

Afterglow is open source. Copyright (C) 2026 Sagnik Sarkar.
You may use, change and share it under the GNU General Public License, version 3 (see `LICENSE`).
If you share your own version, it must be open source under the same license.
The plugins in `addons/` have their own MIT licenses. Credits for artwork are in `CREDITS.md`.
