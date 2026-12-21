# ASHWICK: Roads That Return
A 3D horror action-RPG roguelite for phones, made in Godot 4.7+ (Mobile renderer; built with 4.8). To open it on your phone, see docs/OPEN_ON_PHONE.md. Version 1.0.

A town nobody can leave; every road returns. Pick a road at the milepost, walk the procedural woods, fight, loot and
rescue survivors, beat the road's boss and get back to the refuge alive. Seven KJV-inspired callings share one passive
tree. The story runs nine chapters and ends on the Dawn Road; after the credits the Endless Count (cycles, curses,
the weekly Tallied Road, ascension ranks) goes on.

Open this folder in Godot 4.7 or newer and press Play (on a phone: docs/OPEN_ON_PHONE.md).

## Controls
- **Phone (Galaxy S25 landscape, 2340x1080):** floating stick (left), drag to look (right), attack + four skills on an
  arc, dodge, two flasks, contextual USE; bag / skills / tree / book / pause along the top. Tap the goal card for the
  Quest Log. Touch controls switch on by themselves on touch devices; `-- --touch` forces them on a desktop.
- **Desktop:** WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P tree ·
  J book · L quests · Esc menu.

## Loop
Refuge -> milepost (pick a road) -> procedural woods -> fight, loot, rescue survivors, beat the boss -> extract at a
stone -> refuge. Dying loses unsecured run loot. Survivors unlock the forge, infirmary, workshop, ritual circle, lab,
kitchen and scouting; they can walk a road with you as companions; every few roads the dark comes to the refuge for a
night siege. Ashwick proper (square, chapel, inn, mill, graveyard) holds townsfolk quests and a bounty board.
Content is JSON in `data/`; models are authored in Blender by script; music and sound are synthesised by script.

## Settings (title menu or pause menu)
- **Performance:** Battery (30 fps cap, render scale 0.7, Low detail), Balanced (60 fps, 0.85, Medium; the default),
  Quality (60 fps, 1.0, High). FPS counter toggle. Scenery detail changes the next time you enter an area.
- **Accessibility:** text size 100 / 115 / 130% (menus grow by the full amount, the in-run HUD by half, the touch
  cluster keeps its layout); colour-safe warnings (enemy danger zones turn blue and orange with stripes and a bright
  rim instead of red only); vibration on hits taken, critical hits and boss phase changes; reduced motion (no camera
  shake, softer flashes, no pulsing screen edges); attack button Hold (hold to keep attacking) or Tap (tap once to keep
  attacking, tap again to stop); subtitle backgrounds behind whispers and companion lines.
- **Sound:** master, music, effects and ambience volume.

Settings live in `user://settings.cfg` (volumes in `user://audio.cfg`), apart from the save; a pre-1.0 file keeps
its graphics level as the matching preset. Saves from every earlier version load (profile migration with safe defaults).

## Building the Android APK
1. Install Godot 4.8 with its export templates (Editor > Manage Export Templates), the Android SDK build tools and a
   JDK 17, and set their paths in Editor Settings > Export > Android.
2. Signing stays outside the repository: set the release keystore in Editor Settings (or the
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH` / `_USER` / `_PASSWORD` environment variables). Never put keystore fields
   in `export_presets.cfg`.
3. Import once: `godot --headless --path . --import`.
4. Export: `godot --headless --path . --export-release "Android" build/ashwick.apk`. The preset is arm64, landscape,
   immersive, Mobile renderer, package `com.ashwick.roads`; bump `version/code` and `version/name` for each release.
   Launcher icons (adaptive foreground / background / monochrome 432 px and the 192 px icon) are in `art/icons/`,
   painted by `python3 art/icons/gen_icons.py`. Vibration needs the Android VIBRATE permission in the preset.

## Art and audio pipeline
Every character, weapon and armour piece is authored in Blender by `tools/blender/gen_creatures.py` (one skinned mesh
per character, the stylised "Ashen" look) into `art/models/*.glb`; props and refuge buildings by
`tools/blender/gen_props.py` into `art/props/`. Both write GLB themselves:
`blender -b -P tools/blender/gen_creatures.py -- all`, `blender -b -P tools/blender/gen_props.py`, then
`godot --headless --path . --import`. Music, ambience and SFX are synthesised offline by `tools/audio/gen_audio.py`
into `art/audio/`. All art, sound and writing is original to this game.

## Tests and tools
Run from this folder (`godot` = Godot 4.8):
- `xvfb-run -a godot --path . -- --autotest`: smoke test of panels, bosses, extraction (prints SUMMARY OK ... DONE).
- Headless rules tests, each `godot --headless --path . -- --tool=res://tools/<name>.gd`: `story_logic_test`
  (STORY TEST OK), `kindred_test`, `quest_test`, `siege_test`, `endless_test`, `mastery_test`, `a11y_test`
  (settings and accessibility: every option saves, loads and takes effect, the panel fits at every text size).
- Playtest bot: `godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest.gd --touch --runs=4
  --classes=nazarite` (campaign), `--roads=<biome> --tier=N` (a geared character walks whole roads at a tier),
  `--endless_cycle=1 --endless_curses=<id>` (cycle runs). See docs/BALANCE.md.
- Screenshots: `xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 --
  --tool=res://tools/shot_<name>.gd` (for example `shot_polish.gd --shot=settings|settings130|telegraph|hud130|icon`).

## Versions
| Version | What it added |
|---|---|
| 0.1–0.4 | The loop, 7 callings, the passive tree, loot, 6 woods, 7 bosses; Blender art, phone HUD and touch controls, audio, the 8-chapter story, balance and performance passes |
| 0.5 Night Siege | Sieges at the refuge: palisade, salt lines and wards, survivors at their posts, siege upgrades, The Knocker; day and night in the refuge |
| 0.6 Relics and Masteries | Skills level with use and branch into mastery forms; 14 uniques with visible effects; class relic sets; Workshop appearance slots |
| 0.7 The Town Remembers | Ashwick proper: square, chapel, inn, mill, graveyard; townsfolk quests and errands, the Quest Log, a weekly bounty board, found lore |
| 0.8 Deeper Woods | The Orchard of Hands and the Drowned Mill, six anomalies, two bosses, tiers 5–6, new road modifiers |
| 0.9 Kindred | Survivors walk roads as companions with their own kits, bond ranks, banter and personal quests |
| 0.95 The Endless Count | Cycles with stacking curses, the weekly Tallied Road, ascension ranks, the collection book and feats; the "Ashen" stylised look for every character |
| 1.0 Roads That Return | The final chapter (the Dawn Road), the ending cinematic and credits, the campfire title screen; accessibility options, performance presets with an FPS counter, launcher icons, a balance sweep across classes and tiers, bug fixes |
