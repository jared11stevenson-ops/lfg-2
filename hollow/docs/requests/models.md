# models helper: requests / notes for the lead

No call-site changes are required: `Models.build(def)` finds the authored mesh itself.
- creatures/bosses: matched by `def.hash()` against `Data.creatures[*].model` / `Data.bosses[*].model` (Enemy/Boss pass a deep copy, same hash).
- survivors (refuge.gd, interactable.gd): matched by skin `#c8a888` + cloth == survivor colour -> `npc_<sid>`.
- shrine statue (dungeon.gd): stone + skin `#8a8a86` -> `shrine_statue`.
- player: `player_rig()` passes `id = "class_<class>"`.
- weapons / off-hands: `weapon()` / `offhand()` load `wp_<vis>` / `oh_<vis>` when present (enemies too).
- armour: `dress()` loads `eq_<slot>_<fam>` overlays tinted by item colour (class head gear hides while a helm is worn).

Optional (nice to have, not required):
1. If a call site ever builds a model def that is edited at runtime (e.g. elite recolour written into `def.model`), pass `"id": "<creature id>"` in the def so the lookup still hits.
2. The player's lantern OmniLight sits just above the head, so the top of the head/hood is the brightest thing on screen. Moving it to the off-hand side (~0.5 m left, 1.3 m up) would light the face/torso instead.
3. `Models.use_authored = false` flips everything back to primitives (handy for A/B or low-end fallback).
4. Regenerate art: `blender -b -P tools/blender/gen_creatures.py -- all` (~15 s), then `godot --headless --path . --import`.
