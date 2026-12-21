# Requests from the paths helper (v1.0.3)

Paths are in: `data/paths.json` (14 Paths), `core/paths.gd` (state, the effective-skill overlay, every pt_ behaviour,
the capstones), `ui/paths_ui.gd` (choice card, Skills-panel card, sheet line, the level-12 watcher),
`tools/paths_test.gd`, `tools/shot_paths.gd`. Hooks in shared files are one line each, marked `# v1.0.3 paths`.

## Works with no wiring
- `core/skills.gd`: `Mastery.eff` -> `Paths.eff` (4 places; Paths.eff = Mastery.eff + the Path overlay), `pre_cast` /
  `override` / `post_cast` around the kind match in `execute()`, `hit_mult` + `force_crit` in `deliver()`,
  `after_hit` at the top of `_after_hit()`, `branded` + `after_banish` in the banish branch.
- `actors/player.gd`: `Paths.eff` in try_cast / _slot_cd / _refresh_charges, `apply_stats` in recalc (capstone),
  `tick` (after fury decay), `incoming` (top of _modify_incoming), `on_block`, `on_kill`, `on_dodge`, `on_heal`.
- `core/game.gd`: `Paths.ensure` in load_game (old saves: `path = ""`; level 12+ -> the card opens), `"path": ""` in
  new_character.
- `main.gd`: `PathsUi.attach(self)` before `show_title()` (not in --tool / --autotest runs), the Path card at the top of
  the Skills panel, a Path note under each reworked skill, the Path line on the inventory stats card, pt_ flags kept
  out of the "Active:" list.
- `ui/hud.gd`: wayside spots get a lantern marker on the minimap once their cell is explored, dimmed (but kept)
  after they are dealt with.
- `tools/playtest.gd`: `_pick_path()` (alternates the two Paths by run, or `--path=0|1`), `_use_skills` reads
  `Paths.eff` so the bot throws the Hurled Jawbone and tethers with Three Measures at the right range.

## Please consider (files I don't own)
1. **Wording clash.** The v0.6 mastery forks are also called "paths" in the UI: `MasteryUi` ("Choose rank III path",
   "Walk this path", "Two paths open...") and `Mastery._on_rank_up` ("a path opens (Skills)"). Now that Paths are a
   calling-level choice, renaming the mastery ones to **"forms"** ("Choose rank III form", "Take this form",
   "a form opens (Skills)") would stop players mixing them up. Text only.
2. **Level-up banner at 12.** `ui/hud.gd _on_level` says "A point awaits on the Tree" at every level; at
   `Paths.unlock_level()` it could say "A Path opens" (the card itself opens on its own at the next calm moment,
   or at the refuge).
3. **README / ROADMAP**: add a v1.0.3 line ("Paths: at level 12 each calling chooses one of two Paths that rework two
   skills; a capstone at 24; change at the refuge for silver"), and `paths_test` to the test list.
4. **Bot:** the bot never steps back into its own Binding Circle or Watch-Fire on purpose, so Binder's "From the
   Centre" and Sentinel's Watch-Fire bonus are under-used in the sweep (Round 7 numbers are a floor for them).
