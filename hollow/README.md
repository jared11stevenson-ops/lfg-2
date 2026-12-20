# ASHWICK: Roads That Return
Godot 4.7 (GL Compatibility) 3D horror action RPG roguelite. Open this folder in Godot and press Play.

Controls: WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P passive tree · J codex · Esc menu.

Loop: refuge → milepost (pick a road) → procedural woods → fight, loot, rescue survivors, beat the boss → extract at a stone → refuge.
Dying loses unsecured run loot. Rescued survivors unlock forge, infirmary, workshop, ritual circle, lab, kitchen, scouting.
Content is JSON in `data/`; art and audio are generated in code.

Tests: `godot --headless --path . -- --autotest` (panel/boss/extraction smoke test).

## Mobile
Touch controls (floating stick, drag-to-look, skill/dodge/flask/use buttons, bag/skill/tree/pause) switch on automatically on touch devices; `-- --touch` forces them on desktop.
Android: install Android build tools + Godot 4.7 export templates, then Project > Export > Android (preset included, arm64, landscape, GL Compatibility).
Art pipeline: every character, weapon and armour piece is authored in Blender by `tools/blender/gen_creatures.py` (one mesh per rig pivot, vertex-colour baked AO/grime) into `art/models/*.glb`; props and refuge buildings by `tools/blender/gen_props.py` into `art/props/`. Both write GLB themselves (the system Blender's glTF add-on needs numpy): `blender -b -P tools/blender/gen_creatures.py -- all`, `blender -b -P tools/blender/gen_props.py`, then `godot --headless --path . --import`. Music, ambience and SFX are synthesised offline by `tools/audio/gen_audio.py` into `art/audio/`.
Renderer: Mobile (Vulkan), 2340x1080 base. Settings (pause or title menu): graphics Low/Medium/High and volume sliders.
Story: 8 chapters in `data/story.json`, goal card on the HUD, dialogue with live portraits, first-road tips.
Playtest bot: `godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest.gd --touch --runs=4 --classes=nazarite` (see docs/BALANCE.md).
