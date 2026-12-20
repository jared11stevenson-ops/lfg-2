# townlogic (v0.7): requests / wiring notes for the lead

Everything below is about files townlogic does not own. Rules, writing and UI are complete and tested
without them (tools/quest_test.gd drives the same main.gd entry points), but these lines connect the town scene.

## Must wire (one line in world/refuge.gd)
1. **world/refuge.gd `on_interact`**: route the new kinds to main.
   ```gdscript
   "board": m.open_board()          # was m.open_codex(); the board panel has a Codex button
   # "town_gate" is already routed by townart (main.on_town_interact).
   ```
   Also nice: the board's prompt in world/interactable.gd ("Read the Codex Board") -> "Read the Notice Board".
2. ~~world/town.gd `on_interact`~~ — already done by townart (calls `main.on_town_interact(it)`; verified in play:
   the playtest bot walks the town and talks to all 8 townsfolk through it).

## Should wire
3. ~~Refuge.town_gate_point()~~ — done by townart. **Refuge.town_gate_point() -> Vector3** (world/refuge.gd): main.go_refuge(false, true) puts the player there when
   coming back from town (guarded with has_method; without it the player appears at the refuge spawn).
4. **Interactable prompts** for the town kinds (world/interactable.gd has no case for them, so they read "Interact"):
   townsfolk -> "Speak with <name>" (name from data/townsfolk.json), landmark -> "Look at <title>" (title in
   data/quests.json `landmarks.<id>.title`), town_gate -> "Walk into Ashwick" / "Back to the refuge".
5. **Dialogue portraits for townsfolk** (ui/dialogue.gd `_rig_for` / `_set_portrait`): Story.speaker() now returns
   `{"townsfolk": id, name, role, color}` for the 8 townsfolk. Today they get the hooded silhouette fallback (eerie, fine),
   but a live portrait would be better:
   ```gdscript
   # _set_portrait: var want3d = sp.has("survivor") or sp.has("player") or sp.has("townsfolk")
   # _rig_for:
   elif sp.has("townsfolk"):
       r = townart's spawn helper for npc_town_<id>  (e.g. Models.build({"id": "npc_town_" + sp.townsfolk, ...}))
   ```
6. **Touch Quest Log button** (ui/touch.gd MENU_ACTIONS): action "quests" exists (key L, added in Game._setup_input).
   On touch the Quest Log opens today from: tapping the HUD goal card, the pause menu ("Quest Log"), and the board.
   A sixth top-right icon ("quests", Icons has no scroll glyph yet; "codex" works) would make it one tap.

## Already wired by townlogic (FYI)
- core/game.gd: `profile.quests` default + `Quests.ensure()` migration in new_profile/load_game; input "quests" (L).
- world/dungeon.gd (quest hooks only): `Quests.populate(self)` at the end of `_populate`, `Quests.on_kill(e)` in
  `on_enemy_killed`, `"quest_item", "quest_mark"` in `on_interact`, `Quests.on_run_finish(ok, Game.run)` in `_finish`.
- main.gd: go_town / leave_town / in_town / on_town_interact / talk_townsfolk / read_landmark / open_quests / open_board,
  siege quest hooks on `Siege.begin`, refuge time of day after a road (morning after a short road, dusk after a long
  one, through `Refuge.atmos.set_tod(0.26, dawn)` so no night dressing appears), "Quest Log" in the pause menu,
  goal-card tap -> Quest Log.
- core/story.gd: townsfolk speakers, `refuge_bound()`, quest-ready notes, ! / ? markers over townsfolk in town
  (Label3D on the townsfolk Interactable, height from townsfolk.json `height`).
- ui/hud.gd: the goal card shows the tracked quest in town always, and on a road when the story step waits at the
  refuge (talk / upgrades / home_ended) or the story is complete. Story steps keep priority.
- Lore pages (36) are injected into Data.codex at load (biome "Ashwick", kind "lore"; quest letters kind "quest_note"
  so `_pick_note` never drops them at random). The codex count therefore grows from 42 to 78.

## Notes for townart (already in data/townsfolk.json)
ids: innkeeper, bellringer, widow, treecounter, miller, apprentice, schoolmistress, traveller; each has name, role,
landmark (where they stand), height (scale), build, palette {cloth, shirt, accent, skin, hair}, look, prop, idle.
Sounds townlogic plays: "paper", "holy", "levelup", "bell", "click", optional "coin". No new sound ids needed from townlogic.
