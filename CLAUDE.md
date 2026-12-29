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
- Never commit songs, passwords or personal files.

## Plan

Status: setup and cleanup are done. Look is in progress: steps 1 to 3 of 6 (camera and layout, buildings,
lighting and fog) are built. Steps 2 and 3 are waiting for the owner's OK. Next is step 4, signs.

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
  floors only, bloom, volumetric fog, color grading, Terrain3D for ground and hills.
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

### 4. Music
- Make bass, mids and highs each move something clear, such as signs, windows, rain or steam.
- Improve beat and drop detection, and test it with several styles of music.
- Keep song memory: a song's drop is learned once and expected next time.
- Make quiet parts feel calm and drops feel big, inside the flashing limit.

Done when: someone can tell the song's energy with the sound off.

### 5. Living world
- Original characters with idle and walking animation.
- Crowds, traffic, trains, shopkeepers, animals, changing weather.
- Small events that make the city feel different each time.
- Songs you play often leave a mark on the city.

Done when: the city is interesting to watch for ten minutes.

### 6. Social
- Party mode: friends on the same Wi-Fi join from a phone. Review its safety first.
- Shareable postcards and screenshots.
- No accounts and no data collection.

Done when: a friend can join from a phone, and a postcard can be saved and shared.

### 7. Release
- Choose the code license with the owner, and add a `LICENSE` file.
- Check every asset against `CREDITS.md`.
- Build and test Mac, Windows and Linux versions.
- Write a simple README with pictures.
- Before publishing, check that git history holds no private information. Commits include the
  author's name and email address.

Done when: a stranger can download it, run it and play a song without help.

## Decisions still open (ask the owner)

- Does the dragon stay in the realistic city, perhaps as a hologram?
- Which open source license should the code use?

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
- `city/layout.gd` is the composition: each main building is placed by where it appears in the picture
  and how far away it is. Scale is 1 unit = 1 metre.
- Speed: the screen caps at 60, so a frame rate of 60 hides the real cost. To measure it, raise
  `scaling_3d_scale` until it drops below 60. Balanced draws 1440 lines with 1080 lines of 3D.
- Building pieces are made by scripts, so they can be changed and made again:
  `tools/blender/facades.py` (wall textures), `tools/blender/parts.py` (roofs, pipes, bridges, cars),
  `tools/lights.py` (lit rooms). `tools/` is hidden from Godot.
- `city/mood.gd` holds fog, bloom and color. `city/light_map.gd` adds up every `glow()` lamp once at startup
  into a 3D map that the walls and the mist read. Real lamps cost far too much: 15 ms a frame.
  Because of that, `glow()` lamps cannot move or change with the music. Use `lamp()` for the few that must.
- Godot ignores a fog volume's glow when its density is zero, and rounds faint glow down in coarse steps.
  `shaders/mist.gdshader` works around both.
- Measured in Balanced at 5K: 14.5 ms a frame with a dragon fire moment. The limit is 16.7.
- `city/city.gd` builds the city and passes the music to each part: `buildings`, `billboards`,
  `traffic`, `signs`, `balcony` (floor, figure, residents), `dragon`, `weather`, `ground`.
- `city/part.gd` holds the tools they all share (colors, materials, shapes, lights, text).
- Not tested yet: a real microphone, and party mode from a real phone.
- `memory.gd` remembers songs. `party.gd` is party mode.
