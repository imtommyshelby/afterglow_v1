# Credits

Every picture, model, sound, font and texture in Afterglow is listed here.
Outside assets must be CC0 or CC BY.

## Made for Afterglow

| File | What it is | Origin |
| --- | --- | --- |
| `art/facades/*_color, *_normal, *_orm` | Building walls | Modelled and rendered in Blender by our script `tools/blender/facades.py` |
| `art/facades/lights_*.png` | Rooms behind the windows | Painted by our script `tools/lights.py` |
| `city/models/parts.glb` | Roofs, pipes, air conditioners, bridges, cars, round tower, awnings, poles, lamps, raised road, street train, stop, ruins, drone | Modelled in Blender by our script `tools/blender/parts.py` |
| `art/surfaces/*` | Close-up asphalt, concrete and worn metal | Painted by our script `tools/surfaces.py` |
| `art/signs/*` | 112 neon signs with invented names | Painted by our script `tools/signs.py` |
| `art/screens/*` | Eight original adult characters on the giant screens | Painted by our script `tools/portraits.py` |
| `art/shops.png` | Shopfronts | Modelled and rendered in Blender by our script `tools/blender/shops.py` |
| `art/people/*` | The same eight characters in 3D | Sculpted by our scripts `tools/people.py` and `tools/blender/pack.py` |
| `art/dragon/*` | The dragon and its circuits | Sculpted and painted by our scripts `tools/dragon.py` and `tools/blender/pack.py` |
| `art/fox.glb` | The spirit fox of karaoke | Sculpted by our scripts `tools/fox.py` and `tools/blender/pack.py` |
| `art/sounds/cheer.wav` | The cheering crowd | Calculated from nothing by our script `tools/cheer.py`, no recording |
| `art/icon.png` | The app icon | Painted by our script `tools/icon.py` |

The lettering in the painted signs was drawn with [Noto Sans CJK](https://github.com/notofonts/noto-cjk) by Google and Adobe
(SIL Open Font License 1.1). The font itself is not included; its license allows pictures made with it to be used freely.

## Outside assets

No outside art yet. For each one, add: name, author, link, license, and what we changed.

## Not included

The round tower's name, name tags and captions use a font already installed on your computer. No font is bundled yet.

## Plugins (code, not art)

| Plugin | Authors | License | Changes |
| --- | --- | --- | --- |
| [Terrain3D 1.1.0](https://github.com/TokisanGames/Terrain3D) | Cory Petkovsek, Roope Palmroos and contributors | MIT | Phone and web files left out |
| [Smart Planar Reflector 1.1](https://github.com/KipJM/smart_planar_reflector) | Kip | MIT | Demo folder left out |
| [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter), commit 9e9dcbe | Jonas van den Berg and contributors | BSD 3-Clause | Unchanged. Built for Intel and Apple chips by `native/build_mac.sh`. It tells Afterglow the song title on a Mac |
| `native/gdextension_interface.h` from [Godot 4.8](https://github.com/godotengine/godot) | Godot Engine contributors | MIT | Unchanged |

The sound extension itself (`native/`, `addons/afterglow_sound/`) is our own code.
