# Afterglow

A music visualizer made in Godot: a cyberpunk Japanese city at night that reacts to your songs.
Walk its wet streets, ride a flying car, meet the people your songs bring, and watch the dragon breathe fire when the beat drops.
Version 1 is in progress.

![The dragon breathes fire over the city as the beat drops](docs/drop.jpg)

| The balcony | The crossing |
| --- | --- |
| ![The balcony view, with searchlights in a big part of the song](docs/balcony.jpg) | ![Walking at the crossing in the rain](docs/crossing.jpg) |

![Residents dance while the street train arrives](docs/train.jpg)

## Install

Ready-made downloads for Windows, macOS and Linux will be on the [Releases page](../../releases) with the first release.
There is one file for each system. No other programs are needed.

| System | File | First start |
| --- | --- | --- |
| Windows 10 or 11 | `Afterglow-Windows-Setup.exe` | Windows may say "Windows protected your PC", because the file is not signed. Click "More info", then "Run anyway". |
| macOS 13 or newer | `Afterglow-Mac.dmg` | Drag Afterglow into Applications and open it. macOS will refuse the first time, because the app is not signed. Open System Settings, Privacy & Security, scroll down and click "Open Anyway". |
| Linux | `Afterglow-Linux.AppImage` | Right-click the file, Properties, allow it to run as a program, then double-click it. |

### Run it from the source

1. Install Godot 4.8 from godotengine.org.
2. Open Godot, choose Import, and pick `project.godot`.
3. Press the Play button.

On a Mac this includes everything. On Windows and Linux, build the small sound extension first (`native/build_windows.bat` or `native/build_linux.sh`).
Without it Afterglow still plays MP3, OGG and WAV files and hears microphones, but not other programs.

## First steps

Afterglow asks three things on the first start: what it should listen to, whether it hears something, and how you want to move.

- **Spotify, Apple Music, YouTube Music, SoundCloud or any other player:** choose "This computer" and play music as always. No sign-in and no virtual cable.
  Your computer may ask once if Afterglow may record system audio. It needs macOS 14.4 or newer on a Mac.
- **Your own files:** drag songs or a whole folder onto the window (MP3, FLAC, M4A, OGG, WAV), or press T.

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
| Esc | Free the mouse, close a menu |
| P, N, B | Play or pause, next song, song before |
| I, T, K | Open Sound, My music, Karaoke |
| M | Use the control bar with the keyboard: arrows, Enter, Esc |
| H, F | Hide everything, full screen |

In a flying car: W and S to go, mouse to steer, Space up, Shift down.

## The control bar

Move the mouse and a glass bar appears at the bottom, tinted by the cover of the song. It fades away when you leave it alone.

- **Sound:** choose what the city listens to: the whole computer, single programs, microphones or line-in, several at once. A live meter shows what arrives.
  "Fix sound" finds out what is wrong and tells you what to do. Afterglow carries on by itself when you plug in headphones or change speakers.
- **My music:** your songs as a train timetable. Drag to change the order, shuffle, repeat, and save playlists.
- **Karaoke:** see below.
- **Picture:** quality and speed. **More:** postcards, party mode, all keys.

Title, cover, position and the play buttons also work for other players. If a player does not tell its song, the city moves anyway.

## Karaoke

1. Put on headphones, so that the microphone hears only you.
2. Press K, choose an instrumental, and a lyrics file with times (`.lrc`). A lyrics file with the same name next to the song is found by itself.
3. Press "Start singing".

Your voice is a spirit fox: high notes lift it, low notes let it sink. Hold a note and the cherry tree on the balcony blooms.
At the end the crowd on the lantern boat cheers. The microphone is off until you start, and off again afterwards.

## Privacy

Sound is measured in the moment and thrown away. It is never saved and never leaves your computer. There are no accounts, and nothing is collected.
What Afterglow remembers (songs, residents, playlists, settings) lies in its own folder on your computer.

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

Open "Picture" in the control bar. The normal setting is automatic: Afterglow looks at your computer and picks a quality that fits.

| Quality | Made for | Picture |
| --- | --- | --- |
| Eco | Older or small laptops, saving power | up to 1080p, 30 frames a second |
| Balanced | Most computers, such as an Apple M3 | up to 1440p, 60 frames a second |
| High | Strong graphics cards | up to 1800p, more shadows |
| Ultra | The strongest graphics cards | up to 4K, every effect |

- You can also choose the resolution (720p to 4K), the frame limit, and switch single effects off.
- Lag protection makes the 3D picture a little softer for a moment when your computer cannot keep up.
- The menu tells you when a quality is too heavy. Your choices are remembered.
- With the automatic frame limit, a laptop on battery draws 30 frames a second, and a minimized window almost none.

## Good to know

- Afterglow learns where a song's drops are on first play. Next time the city goes dark for a moment just before them.
- Drop a PNG, JPG or WEBP picture to show it on the giant screens.
- The city never ends: new blocks appear as you travel, and the same place always looks the same.
- Each song brings one resident, who arrives by train, lift or hologram. No two look the same, and each has a building with their name on it.
- Play a song 5, 15 and 40 times and its resident gets a drone, wings of light, and a halo.
- Leave a song alone for two weeks and its resident starts to fade. After 45 days they leave, and by 90 days their building is a ruin. Play the song to bring them back.
- "Save a postcard" saves `afterglow-postcard.png` in your Pictures folder and replaces the previous one.
- Party mode lets phones on your Wi-Fi trigger effects. It opens port 8910 until you close the app, so use it only on networks you trust.

## License

Afterglow is open source. Copyright (C) 2026 Sagnik Sarkar.
You may use, change and share it under the GNU General Public License, version 3 (see `LICENSE`).
If you share your own version, it must be open source under the same license.
The plugins in `addons/` have their own MIT and BSD licenses. Credits for artwork are in `CREDITS.md`.
