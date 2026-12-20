# townart (v0.7): requests / wiring notes for the lead

Everything townart owns is wired and tested (tools/town_test.gd prints TOWN TEST OK; autotest SUMMARY OK; STORY TEST OK;
SIEGE TEST OK). The lines below are for files townart does not own.

## Contract as built (world/town.gd, class Town)
- `build()`, `player`, `npc_point(id)`, `landmark_point(id)` for fountain/clock/chapel/inn/mill/graveyard/school/gate,
  `spawn_npc(id) -> Rig` (all 8 are spawned by build(); calling it again returns the existing one), `exit_point()`.
- Interactables: "townsfolk" {"id"}, "landmark" {"id"}, one "town_gate" {} under the arch. Prompts are set by Town
  ("Speak with <name>", "Look into the Dry Fountain", "Take the Town Road back to the Refuge" ...).
  `Town.on_interact` turns the townsfolk toward the player, then calls `main.on_town_interact(it)`.
- Extra kind handled inside Town: "door" (16 shuttered houses): plays `door_knock_none` and shows a line; nobody answers.
- `static Town.npc_def(id) -> Dictionary` is the model def for a townsfolk (`{"id": "npc_town_<id>", ...}`).
- Graveyard names are re-seeded from `profile.quests.town_visits` (they change between visits).
- Chapel candles: lit = `profile.story.ch + 1` (1..12).
- Sounds: sfx "town_bell" (St. Aldric's toll every 55-95 s), "mill_creak" (3 variants, near the wheel),
  "door_knock_none" (2), "clock_tick" (the stuck clock tries once); music "mus_town", ambience "amb_town".
  core/sfx.gd plays them for `Game.world is Town` (room "town", stone footsteps).

## Refuge (world/refuge.gd, done)
- The east siege gate (GATE_ANGLES[0]) opens by day (`palisade_gate_open` mesh, collision off) and is barred whenever
  `set_time_of_day(t > 0.02)`. Beyond it, in the gate corridor: an iron arch lettered ASHWICK, a signpost, and the
  "town_gate" Interactable (prompt hidden while the gate is barred). A worn path runs from the fire to the gate.
- `Refuge.town_gate_point()` (just inside the gate) for `go_refuge(false, true)`.
- `on_interact`: "town_gate" -> `main.on_town_interact(it)`; "board" -> `main.open_board()` when it exists (townlogic's
  request), and the board's prompt now reads "Read the Notice Board".

## Please wire (not my files)
1. **ui/dialogue.gd `_rig_for`** (townlogic request 5): live portraits for townsfolk:
   ```gdscript
   elif sp.has("townsfolk"):
       r = Models.build(Town.npc_def(str(sp.townsfolk)))
   ```
   (child height: the boy's def has scale 0.68; for a portrait you may want `def.scale = 1.0`.)
2. **world/interactable.gd** (optional): the "board" case still says "Read the Codex Board" in `_build`; refuge overrides it.

## Notes
- Phone cost (S25 target, 2340x1080): entry view 196 draw calls / 354k primitives (incl. shadow passes) on Medium,
  183 / 196k on Low. The refuge is 584 / 373k for comparison. Far houses fade at 75 m; trees beyond 18 m outside the
  town are cards; on Low every other street lamp has no light.
- Art: `blender -b -P tools/blender/gen_props.py -- notex only=town_fountain,town_clock,...` (all town props are in the
  "v0.7 Ashwick town district" section), townsfolk `blender -b -P tools/blender/gen_creatures.py -- townsfolk`,
  audio `python3 tools/audio/gen_audio.py town_bell mill_creak door_knock_none clock_tick amb_town mus_town`.
- Screenshots: `--tool=res://tools/shot_town.gd [--w=entry,square,clock,chapel,inn,mill,graveyard,school,folk,folk2,gate] [--q=0|1|2]`.
