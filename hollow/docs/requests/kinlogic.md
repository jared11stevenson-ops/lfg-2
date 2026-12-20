# kinlogic requests (v0.9 Kindred)

Files I don't own that would round off companions. Everything below is optional polish; the feature works without it.

## Lead / siege owner — core/siege.gd
- A survivor left downed on a road comes home **shaken for one road** (`Kindred.is_shaken(sid)`, stored in
  `profile.kindred.bonds[sid].shaken`). Their station is closed (main.gd checks it), but siege posts still read only
  `Siege.is_shaken(sid)`. Suggest: in the post/station checks (`is_shaken("cook")`, `("blacksmith")`, `("occultist")`,
  `("scout")`, `("physician")`, `("carpenter")` around lines 329–746) use `is_shaken(x) or Kindred.is_shaken(x)` so a
  road-shaken survivor doesn't man a post that night either. One-line change in `Siege.is_shaken`:
  `return (... == sid) or Kindred.is_shaken(sid)` — but note `siege_test.gd` asserts on `profile.siege.shaken`, which
  is untouched by this.
- Companions never fight in sieges (v0.9 plan); `Kindred.away()` is always "" between roads, so nothing else is needed.

## ui/quest_log.gd
- Personal quests use the survivor id as `npc` (`Quests.folk_name` already returns the survivor's name). The log's
  colour (`_col`) and role line read `Quests.folk()[npc]`, which is empty for survivors, so they show gold with no role.
  Suggest: `var src = Quests.folk().get(npc, Data.survivors.get(npc, {}))` for colour/role.

## world/refuge.gd (rank 5 cosmetic at home)
- At bond rank 5 each survivor gets a cosmetic at home (`companions.json → companions.<sid>.cosmetic`, e.g. Osric's
  nail-studded apron, Wren's pennant on the watchtower). kinart builds `npc_<sid>_road5` variants; the refuge NPC
  builder (`refuge.gd` ~line 312, `Models.build({...cloth: s.color...})`) could pass `"id": "npc_<sid>_road5"` when
  `Kindred.rank(sid) >= 5` and `Models.model_scene("npc_<sid>_road5") != null`.

## ui/touch.gd, core/mastery.gd
- Bag size is now `Game.bag_cap()` (36, +6..10 while Marta walks with you). `touch.gd:142` (bag badge) and
  `mastery.gd:267` ("Bag is full.") still read `Game.BAG_SIZE`; harmless at home, slightly early on a Marta road.

## kinart
- Contract is in `data/companions.json → contract` (fx signatures, sound ids, prop names, models). All calls are
  guarded (`Kindred.fx(name, args)` scans `fx.gd`'s method list; `Kindred.sfx(id)` checks `Sfx.streams`), so anything
  missing falls back to generic Fx/Sfx. Fx that return a Node3D (`kin_triage`, `kin_broth`, `kin_salt_circle`,
  `kin_hex`, `kin_mark`, `kin_shield_wall`, `kin_revive_beam`, `kin_downed`) are freed by the companion when the effect
  ends; please parent hex/mark/shield/downed to the node passed in so they follow it.
- Props are placed with `Props.add(parent, "<name>", Vector3.ZERO, 0, 1.0, false)` under a node at the spot (barricade:
  a StaticBody3D rotated to face the pack, origin at ground centre, 4.4 m wide along local X).
