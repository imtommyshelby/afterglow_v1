# Afterglow

An open source music visualizer made in Godot. You drop in a song and a world reacts to it.

**Version 1 is one world only:** a realistic cyberpunk Japanese city at night, with original
signs and original characters.

## Rules

- The owner is a complete beginner. Explain in plain words, and give exact clicks or commands.
- Work on one phase at a time. **Stop and ask before starting the next phase.**
- Assets (models, textures, sounds, fonts, pictures) must be **CC0 or CC BY only**, or made by us.
  Not allowed: CC BY-SA, CC BY-NC, CC BY-ND, "free for personal use", ripped game assets,
  or anything with an unclear license.
- Record every outside asset in `CREDITS.md` in the same commit that adds it: name, author, link,
  license, and what we changed.
- Signs, brands and characters are original. No real companies, logos, or existing anime or game
  characters. Japanese text must be real, correct Japanese.
- Keep flashing to about 3 pulses a second or fewer (photosensitive safety).
- Never commit songs, passwords or personal files. The repo is public on GitHub: write `~` instead of the home folder's path,
  and keep the no-reply email that is set for this folder in git.

## Plan

Status: setup and cleanup are done. In Look, the owner asked (December 2026) for an open world that matches
`references/` (subfolders: scenes and buildings, characters, dragon). A first version of all of it is built: endless city,
signs, dragon, eight characters, walking and flying. The owner approved it. Then the resident features were added: unique
residents, arrivals, presents, fading and ruins. Then the owner asked for more realistic graphics and for graphics settings:
built. Then for bolder characters, running and better movement: built and approved. Phase 4 was then made bigger by the owner (31 December 2026): music
and controls, see below. It is built and tested on the Mac. Windows, Linux and the downloads are written but have never been
built: that needs a push to GitHub, and the owner's OK. Ask before starting phase 5.

### 1. Setup
- Write this plan.
- Connect Godot and Blender, so models made in Blender open in Godot.
- Set up git, so every change can be undone.
- Run the project and report errors, without fixing them yet.

Done when: the project runs, the Blender link is tested, and the errors are listed for the owner.

### 2. Cleanup
- Fix the errors found in setup:
  - The "drop" fires at the wrong time. A test song with its drop at 10 seconds fired at 8.1,
    missed the real one, and saved the wrong time for next play (`_process` in `main.gd`).
  - Dropping a `.gdshader` file is advertised in the app and README but was never connected.
    It says "That file didn't open". The `overlay` code and `shaders/vignette.gdshader` are unused.
- Test what setup did not: microphone input, party mode, saving a postcard.
- Cut down to one world: remove Darbar Nights and Painted World, and their menu entries.
- Split the large city script into smaller files, one job each.
- Remove unused code, and make the README match what the app really does.
- Find out where the existing art came from. Replace anything we can't license.
- Add `CREDITS.md`.

Done when: the app runs with no errors and contains only the night city.

### 3. Look
Work in this order, and stop to show the owner after each: **1 camera and layout, 2 buildings,
3 lighting and fog, 4 signs, 5 dragon, 6 characters.** For each: run it, take a screenshot, compare
with `references/`, fix the differences, show the owner, wait.

- `references/` holds private pictures. It is not in git and must never be published. Match their
  composition, depth, light, palette and detail, but never copy their brands, logos or characters
  (they show real franchises).
- Scene: rainy cyberpunk Tokyo from a high balcony with railing and light strips, one figure looking out.
  Layered towers, one round stacked tower, walkways, pipes, AC units, cables, varied window interiors,
  neon signs, giant anime billboards, flying cars, steam, puddles.
- Dragon: mechanical, indigo scales, glowing circuits, red eyes, horns, whiskers, claws. Fire on drops.
- Tech: modular building pieces from Blender, MultiMesh with LOD, PBR textures, planar reflections on wet
  floors only, bloom, volumetric fog, color grading.
- Characters: adult anime characters made with VRoid Studio and godot-vrm. Each new remembered song brings
  one resident, who arrives by train, lift or hologram with a name tag. No two look alike. Often-played songs
  upgrade their resident; neglected ones fade and leave, and their building slowly becomes a ruin.
- Limits: 60 fps on the owner's iMac (M3, 8 GB memory, 5K screen) in Balanced, an Eco mode, at most 3 flashes
  a second, and the music features keep working.
- Pick the mood, colors and one main camera view with the owner before building.
- Replace the simple boxes with realistic buildings, streets, shops, wires and clutter.
- Real materials: wet asphalt, concrete, glass, metal, neon, puddle reflections, rain and fog.
- Design original signs, using a bundled font so they look the same on every computer.
- Set a speed target, and check it on the owner's Mac (Apple M3).

Done when: a still picture looks good without any music, and it runs smoothly.

### 4. Music and controls
- The city follows the music: bass, mids and highs each move something clear, calm parts feel calm and drops feel big, song memory.
- Audio by our own native extension, no virtual cables: WASAPI (Windows), Core Audio taps (macOS), PipeWire and PulseAudio (Linux).
  Several inputs at once: the computer, one app, microphone, line-in, files. Recovers by itself when headphones or speakers change.
- No streaming sign-ins: any player works through the computer's sound. Title, cover, position and play/pause/skip from SMTC, MPRIS and
  mediaremote-adapter, with AppleScript as the fallback for Spotify and Music. If that is missing, the city still moves.
- "My music": folder or drag and drop (MP3, FLAC, M4A, OGG, WAV). The queue is a train timetable: reorder, shuffle, repeat, saved playlists.
- Karaoke: microphone, instrumental and .lrc lyrics, headphones reminder. The voice is a glowing spirit fox that follows the pitch, long
  notes make cherry blossoms bloom, the crowd cheers at the end. Microphone off by default, sound never leaves the computer.
- Control panel: small frosted glass bar, tinted by the cover, fades when idle. Big labelled icons, plain words, keyboard friendly.
  First start in 3 steps, live meter, "Fix sound" button.

Done when: someone can tell the song's energy with the sound off, and a beginner can use it without help.

### 5. Living world
The owner's wishes (31 December 2026):
- Each song is a resident with a home, each artist grows a district.
- Residents have routines: ramen stall, rooftop, train station.
- The dragon hatches small and matures with total listening hours.
- Neglected places dim, then vines and cherry trees reclaim them. Playing the song again starts a homecoming festival.
- Anniversaries bring a resident back with "you first played this on...".
- Day, night and seasons follow the real clock.
- Age by listening hours, not by days away (today fading still counts days: change it). Pin places to protect them. Export or reset the
  world. Store everything locally.
- A "time travel" test button that shows months of growth at once.

Done when: the city is interesting to watch for ten minutes.

### 6. Social
- Party mode: friends on the same Wi-Fi join from a phone. Review its safety first.
- Shareable postcards and screenshots.
- No accounts and no data collection.

Done when: a friend can join from a phone, and a postcard can be saved and shared.

### 7. Release
- License: done. The owner chose GPL 3 (December 2026), see `LICENSE`.
- Check every asset against `CREDITS.md`.
- One download each for Windows, macOS and Linux (AppImage), built by GitHub Actions (`.github/workflows/build.yml`). No terminal and no
  extra installs for users. The Mac and Windows files are not signed: that costs money (Apple: a yearly fee), so ask the owner.
- Write a simple README with pictures.
- Before publishing, check that git history holds no private information. Commits include the
  author's name and email address.

Done when: a stranger can download it, run it and play a song without help.

## Decisions still open (ask the owner)

- Terrain3D is installed but no longer used, because the endless city has no hills. Remove it?
- Characters are sculpted by our own script. Swap them for VRoid Studio models later?

## Working on this project

- Godot 4.8 (.NET build): `~/Downloads/Godot_mono.app/Contents/MacOS/Godot`
- Blender 5.3: `/Applications/Blender.app/Contents/MacOS/Blender`
- Godot's editor setting for the Blender path is set, so `.blend` files in the project import directly.
  Godot prints "Unexpected status during RPC connection" and then imports the slower way. That is
  harmless: the test model came through correctly.
- The code is GDScript. There is no C#.
- `main.tscn` starts `main.gd`, which handles sound, camera, menu and songs.
- Plugins in `addons/`: Terrain3D 1.1.0 and Smart Planar Reflector 1.1, both tested on Godot 4.8 on macOS.
  Terrain3D's phone and web files were left out.
- The open world: `city/plan.gd` decides what stands on each 80 m block (only numbers, same result every time, safe on
  another thread). `city/world.gd` builds blocks near you and removes far ones. `shown()` and `limit()` in the plan shape
  what the balcony sees. Scale is 1 unit = 1 metre.
- `explorer.gd` is you: walking, the E key, lift, flying car, changing character. `city/people.gd` is the crowd and
  all bodies: a head and a body model, plus one row of colors in the `wardrobe` picture (`shaders/wardrobe.gdshaderinc`). People have no skeleton: `shaders/people.gdshaderinc` bends them.
  It places each foot on the ground first and then works out the knee and hip, so feet do not slide. `step_length()` there and `stride()` in
  `people.gd` must use the same numbers. `swing()` in `people.gd` holds the springs for hair and coats (wardrobe columns 8 and 9).
- `city/residents.gd` gives every song a person: look, name and building are saved in the song's `resident` entry, the day it was
  last played in `last`. The numbers for presents, fading, leaving and ruins are at the top of the file. `city/tram.gd` is the train.
- Ruins: `plan.ruins` says how worn each building is. Replace it only through `world.rebuild()`, because other threads read it.
- `city/dragon.gd` flies the dragon. Its body is one straight mesh bent in `shaders/dragon.gdshader`.
- Characters and dragon are rebuilt with `tools/people.py` or `tools/dragon.py` (makes .npz files; `cast` writes `cast.json`), then
  `tools/blender/pack.py` (makes the .glb; use `--light` for people). `tools/portraits.py` holds the cast's colors and billboards,
  `LOOK` in `tools/people.py` their height, clothes, gear and eyes. Characters are dressed adults: bold and stylish, never sexual.
- Speed: the screen caps at 60, so a frame rate of 60 hides the real cost. To measure it, raise
  `scaling_3d_scale` until it drops below 60. Balanced draws 1440 lines with 936 lines of 3D.
  Switch lag protection off first (`graphics.chosen.protect = false`), or it changes the sharpness while you measure.
- Building pieces are made by scripts, so they can be changed and made again:
  `tools/blender/facades.py` (wall textures), `tools/blender/parts.py` (roofs, pipes, bridges, cars),
  `tools/lights.py` (lit rooms). `tools/` is hidden from Godot.
- `city/mood.gd` holds fog, bloom and color. `city/light_map.gd` adds up the nearest 200 neon lamps
  into a 3D map around you, again each time you have moved a little, that the walls and the mist read. Real lamps cost far too much: 15 ms a frame.
  Because of that, neon lamps cannot move or change with the music. Use `lamp()` for the few that must.
- Godot ignores a fog volume's glow when its density is zero, and rounds faint glow down in coarse steps.
  `shaders/mist.gdshader` works around both.
- `graphics.gd` holds the graphics settings: the numbers of Eco, Balanced, High and Ultra are in `LEVELS`. Auto guesses a level from
  the graphics chip and memory. Lag protection (`judge`) lowers the 3D sharpness, and in Auto the level, when frames come too late.
  Choices are saved in `user://settings.json`.
- Surfaces up close: `tools/surfaces.py` paints asphalt, concrete and metal (red and green = lean, blue = roughness, alpha = light or dark).
  Windows near you show real rooms, worked out in `inside()` in `shaders/facade.gdshader`. This costs almost nothing.
- `city/shade.gd` draws the soft dark spots under people, cars and poles. `city/lamps.gd` gives the street lamps nearest to you real light
  and shadows. Only things on layer 20 (`SHADOWS`) cast shadows, and the main camera must not draw that layer.
- Vertex alpha in `parts.glb`: 1 = plain, about 0.7 = polished paint or glass, 0 = glows.
- To take a test picture, use the game's own camera. If a script moves the camera, the wet floor shows the wrong reflection.
- Measured in Balanced on the full screen: balcony 12.0 ms, dragon fire 12.3, crossing 15.6, street with 20 residents 14.9, Eco about 9.5.
  The Mac gets up to 2 ms slower as it warms up, so compare versions by taking turns.
  The limit is 16.7. High takes 23 to 32 ms and Ultra 54 to 74 on the M3: they are for stronger computers.
  Expensive things: the first real lamp 1.5 ms, ink outlines on far people 2 ms (removed), corner shadows (SSAO) 2.8 ms.
  Far people use a light mesh and are not in the mirror; drawing them in full cost 8 ms.
- `city/city.gd` starts every part and passes on your position and the music: `world`, `traffic`, `balcony` (deck, lift,
  mirror), `dragon`, `people`, `tram`, `residents`, `weather`.
- `city/part.gd` holds the tools they all share (colors, materials, shapes, lights, text).
- Not tested yet: a real microphone, changing real headphones, party mode from a real phone, Windows and Linux.
- `memory.gd` remembers songs. `party.gd` is party mode.
- `ear.gd` listens to the music and is the only place that does: `bass`, `mids`, `highs`, `kick` (pulse on a beat), `beat`, `energy` (0 calm, 1 big),
  `awake` (0 = no music), `clock` (counts beats), `drop`. It keeps pulses .35 s apart for the flashing limit. Do not add faster ones.
- `city/city.gd` sends this to all shaders as the global values `music`, `pulse` and `music_at` (see `shaders/music.gdshaderinc`).
  When `awake` is 0 everything must look as it does without music.
- Who moves what: bass = signs, kerb lights, balcony strips, puddle rings. Mids = windows, as an equalizer. Highs = glitter in the rain and on the
  big screens. Energy = brightness, color, mist, rain, steam, speed of cars, dragon and people, dancing, searchlights (`city/beams.gd`).
  A drop = dragon fire, fireworks, and a wave of light that runs through the city.
- A song's entry also keeps `heard` (how many seconds of it are known; drops after that are still learned) and `loudest`.
- Do not change `env.fog_light_energy` every frame: Godot then redraws the sky's reflection, 1.6 ms. `main.gd` changes it in small steps.
- Measure speed with a song playing, uncapped with `--disable-vsync`: balcony 12.3 ms, fire 12.7, crossing 15.1 and 16.4 while a drop's wave passes.
- **Sound from outside:** `native/` is a small C++ extension without other libraries. `core.cpp` is shared (loudness, pitch, reopening lost inputs),
  `mac.mm`, `windows.cpp` and `linux.cpp` do the listening. It has one class, `NativeSound`, with `ask(what, value)` and `bytes(what, value)`.
  Build it with `native/build_mac.sh`. Only the Mac files are in git (`addons/afterglow_sound/mac`), GitHub builds the others.
- `music/sound.gd` uses it (which inputs are on, titles of other players, "Fix sound"). `music/player.gd` plays own files, `music/tags.gd` reads their
  titles and covers. `music/now.gd` says which song is on, wherever it comes from: everything else asks there. `music/karaoke.gd` has the rules of
  karaoke, `city/stage.gd` its stage.
- `ui/hud.gd` is the bar with its menus (`ui/*_page.gd`), `ui/look.gd` has the colors and glass, `ui/board.gd` the timetable.
- Godot says a paused song is not `playing`. Use `player.active()` to ask if a song is on.
- macOS gives the permission to listen to one exact program. For tests with real sound, `tools/mac_app.sh` makes `build/Afterglow.app`:
  open that one, and do not make it again without need, or macOS asks the owner again.
- **Tests:** `tools/tests/check.sh` loads every script (1 second). `python3 tools/tests/songs.py <folder>/music` makes test songs, and
  `AFTERGLOW_TMP=<folder>` tells the tests where they are. `tools/tests/run.sh <test>`
  runs one in a copy of the project with its own save folder, so the owner's city stays untouched: `player`, `voice`, `keys menus`, `keys players`,
  `residents`, `friends`, `flash balcony|street|sing`, `speed <situations>`, `longer`, `menus` and `sing` (pictures), `live` (needs `APP=1`).
  Use `FLAGS="--windowed --resolution 640x360"`: without a window the game runs at 5 frames a second, which spoils timing.
  Mute with `AudioServer.set_bus_volume_db`, never with the player's volume, or the city does not hear the song.
  Never pause, skip or record the owner's own music in a test.
- Measured with music (Balanced, full screen): balcony 13.1 ms, karaoke 14.0, crossing 15.1, the glass bar adds 0.9 to 1.4 while it is shown.
