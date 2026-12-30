# Ashwick: Roads That Return

A dark 3D horde action RPG for Android. Godot 4.5.1, GDScript, Mobile renderer, arm64, landscape.

## Install
Copy `ashwick.apk` to the phone, open it, and allow installs from that source. No internet needed. The only permission is vibration, which you can turn off in Settings.

## Play
Prepare in town, take the gate, choose a forest. Clear the horde, loot for up to 3 minutes (or ring the shrine bell early), beat the lord of the forest, go home. Each run is one day in town.

- **Left thumb:** move. **Right thumb:** Attack (tap to combo, hold for heavy), Dodge, three skills, Ultimate, lock-on.
- **Omens:** as the horde falls you choose one of three powers. They last for that run.
- Tap one to four times, then hold, for four different heavy attacks. Dodge at the last instant for a perfect dodge.
- Orange marks on the map are optional trouble with good rewards.
- Violet marks are hollow trees. Climb in for a horde and a mini boss, or sometimes something stranger. The loot timer keeps running inside, and you can walk out by the way you came.
- **Gear:** tap a slot to see only what fits it, tap an item to compare, then Wear. **Skills:** each skill can take one of two forms that change how it works, and higher ranks open as you level. **Carry another** at the arms teacher changes which three skills and Ultimate you take out.
- Hold **interact** for 2 seconds to free a survivor.
- In town, walk up to a door or a person and tap the button. Forging is at the smithy, rations in the kitchen, the day's duties, survivors and building plans on the board in the square. The map button (top right) goes straight to any of them.
- The three founders teach skills: arms, body and calling. A green sign over one means there is something to learn.
- Your portrait opens gear, the Codex and settings. Pausing a run shows what your skills do.
- Settings: graphics, automatic frame rate, frame rate counter, vibration, sound, button size, left-handed mode.
- Desktop testing keys: WASD, J attack, K dodge, 1 to 3 skills, U ultimate, L lock-on, Esc pause.

- **People:** some who come to the gate have stories. Sit with them, answer them, and bury them if it comes to that. The dead stay dead.
- **Nights:** when the lamps go out, take one. Reach the people outside and lead them to any door that still has a light. Your lamp stops the thing that walks, while the oil lasts.
- **Scenes:** tap for the next picture, or Skip. Voices are in Settings.
- **The day:** you have three hours. Spend them on duties (gold signs in town) or by lending a hand at a building.
- **Sieges:** drums give two nights' notice. Build on the field before the wall in Defenses and give people posts. If the wall falls there is one last stand in the square. **Lose the square and everything is erased except the Lore Codex.**

If you die you lose half of that run's resources and any survivors you found. Gear and XP stay.

**Leaders.** As the town grows you can appoint a Steward, a Sheriff, a Foreman, a Physician and a Keeper of Spirits, from the town board or the building they work in. You choose who; they choose how, and their flaw decides it. Praise, warn or dismiss them. When two of them argue in the street, walk up and back one.

**Company.** On the road screen, choose a survivor and a beast to walk with you. If either goes down, stand beside them. Green paws on the map are dens: wear the beast down, then hold Attack beside it. The paw button rides an elk, bear or lion. Your house and kennel are in town.

**Named places.** Each walk passes five places with names. When the forest is cleared they show as pale diamonds on the map. Hold your hand on what you find there.

**Promises.** Survivors with a speech mark over them want to ask you something. Promise, and the place is marked in gold in that forest once the horde is cleared. You have six days. Each promise ends in a choice between two permanent gifts. Break one and they change.

**The long road.** Beat a lord in all three forests, then build a wagon from the road screen. Cross forest after forest without going home. Your loot rides on the wagon: stand by it to mend it with wood. After each lord, turn back or push on.

**Ray tracing** is in Settings, on Medium and High. If the phone cannot keep up it turns itself off until you restart or change a setting.

## Build
Needs Godot 4.5.1 with its export templates, an Android SDK (build-tools 35) and Java 17 or newer, set in Editor Settings > Export > Android.
```
godot --headless --import
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/ashwick-release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=ashwick
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
godot --headless --export-release Android build/ashwick.apk
```
Updates must be signed with the **same keystore**, or phones will refuse to install over the old version. It is deliberately not in this repository.

## Remaking the art
`tools/make_textures.py` and `tools/make_scans.py` download from Poly Haven (cached in `tools/.cache`) and need `numpy scipy pillow`. Scans also need `npm i @gltf-transform/cli`, with `GT` set to its path. `make_models.py` and `make_props.py` also need `scikit-image fast-simplification`.

The heroes, creatures, buildings, trees, weapons and landmarks come from `tools/cast/`. They need `bpy` (Blender as a Python module), `scipy` and `pillow`, plus the source packs below. `make.py <name>` bakes a character, `ship.py <name>` copies it into the game, `vat.py <name>` writes the horde version, and `world.py`, `ground.py`, `arms.py` and `marks.py` make the rest. The words are in `tools/lore_text.py`.

Bodies: [MakeHuman / MPFB](https://static.makehumancommunity.org/), CC0. Animations, village, nature and props source pieces: [Quaternius](https://quaternius.com), CC0.

Textures and scanned props: [Poly Haven](https://polyhaven.com), CC0.

Skill buttons and menu marks: [Game-icons.net](https://game-icons.net) by Lorc, Delapouite and contributors, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), recolored by `tools/make_glyphs.js` (needs `@iconify-json/game-icons`).

Menu frames come from `tools/make_ui.py`. Item, building and portrait pictures are photographs of the game's own models: run `tests/icons.tscn` with a display after changing one.

`AshwickSerif-Bold.otf` is EB Garamond Bold with its figures removed (SIL Open Font License, renamed as the license asks).

## Layout
| Folder | Holds |
|---|---|
| `core/` | Screens, save, data loading, models, sound |
| `combat/` | Hero, skills, crowd, elites and bosses, effects |
| `world/` | Forest generator and the run |
| `town/` | Town simulation and the walkable hub |
| `ui/`, `shaders/`, `assets/` | Look and sound |
| `data/`, `content_updates/` | All content, as JSON |
| `tests/`, `tools/` | Checks and asset generators (not in the APK) |

See also `GAME_BIBLE.md` (everything in one place, spoilers), `DECISIONS.md`, `CONTENT_GUIDE.md` and `LORE_BIBLE.md` (spoilers).
