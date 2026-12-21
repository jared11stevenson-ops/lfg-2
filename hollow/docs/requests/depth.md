# depth (v1.0.2): wayside encounters and the forge — notes for the lead

## What is in
- `data/wayside.json` + `core/wayside.gd` (class `Wayside`) + `ui/wayside_ui.gd` (class `WaysideUi`): 20 wayside
  encounters (+2 follow-ups: the wagon again, the tithe come due), 16 road blessings, 10 road curses, 7 refuge visits.
  1 per road at tiers 1-2, 1-2 at 3-4, 2 at 5-6, 2-3 from 7. Never on the first two roads, never on the Dawn Road
  (DawnRoad is not a Dungeon, so the hook never runs there). State: `profile.wayside` {seen, pending, log, met}.
- `data/shards.json` + `core/forge.gd` (class `Forge`) + `ui/forge_ui.gd` (class `ForgeUi`): Osric's panel has three tabs:
  Craft (the old `main._forge_ui`, unchanged), Rework a line (one affix, choice of three, or keep the old line; paid
  offers are stored on the item), Sockets & shards (two sockets for two-handers and chests, one elsewhere; 12 shards).
  Both new tabs need the Forge at tier II. Shards are bag items (`kind: "shard"`), drop from bosses (35%+), elites (~6-10%),
  the rank and file (~0.5%), and from wayside choices; they follow the normal run-loot rules (lost on death unless secured).
- `tools/blender/gen_depth.py` -> `art/props/ws_*.glb` (13 props; imports gen_props.py helpers, does not run it).
- `tools/depth_test.gd` (DEPTH TEST OK), `tools/shot_depth.gd` (/tmp/depth/*.png).

## Hooks in shared files (all marked `v1.0.2 depth`)
- `world/dungeon.gd` `_populate()`: `Wayside.populate(self)` after `Quests.populate(self)`. It also starts the forge's
  road watch node ("ForgeWatch": shard drops via each enemy's `died` signal, and the Lot's Salt line).
- `main.gd` `open_station()`: `"forge": ForgeUi.open(self, body)`.
- `main.gd` `go_refuge()`: `Wayside.at_refuge(self)` after the siege block (a siege night keeps the visitor for the
  next return). This is a second small hook in main.gd beyond the plan's "station hook"; it is one line and shows a
  visitor card 2.4 s after arriving, only when nothing else (panel / dialogue) is up.
- `core/game.gd`: `Wayside.ensure(profile)` in `new_profile()` and `load_game()` (old saves: empty state).
- `core/items.gd`: `all_mods()` adds set shards; `tooltip()` lists sockets; `describe_other()` describes shards.

## For the lead to wire / consider
- Nothing required. Optional: a minimap marker for wayside spots (they are Interactables in group "interactables",
  kind "wayside"); the playtest bot ignores that kind (it only walks to chest/cage/note/shrine/quest kinds), so bot
  balance runs are unaffected by encounter rewards.
- `Shard` loot uses the generic gold "item" drop look (sack + short beam + label). A shard-specific mesh would be nicer.
- Shard drops and the salt line run only on roads (the watch is added by the dungeon hook), not in refuge sieges.
