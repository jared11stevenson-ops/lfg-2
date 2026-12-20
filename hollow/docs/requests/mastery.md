# Requests from the mastery helper (v0.6)

Files outside my ownership that would make the v0.6 systems read better. Nothing here blocks play.

## lead / hud (ui/hud.gd)
- **Charges on skill buttons.** Transforms with `charges` (Lion's Grip, Fleet of Foot, Swift Chariot, Swift Rite,
  Quick Set, The LORD's Wrath, Phalanx, Red Rider, Lasting Mark, Wandering Altar) let a skill be used while its
  cooldown pie still runs. `Player.charges[slot]` / `Player.charge_max[slot]` hold the numbers; a small "2" pip on the
  button when `charge_max > 1` and the pie only greyed when `charges[slot] == 0` would make it obvious.
- **Pending mastery path.** `Mastery.any_pending(Game.ch())` is true while a rank-3/5 path waits; a gold dot on the
  skills (K) button would pull players to the Skills panel. Rank-ups already toast through `Game.msg`.
- **Seals / Frenzy.** `Player.seals` (Rosary of Seven Seals, 0-3) and `Player.frenzy` (Great Sword of the Red Horse,
  0-5, also a buff "war_frenzy") could show as small counters near the life orb.
- **Shield.** Transform shields use `Actor.shield` (absorb) for 8 s (`Player.shield_t`); a pale overlay on the life
  orb while `shield > 0` would help.

## relicart (core/fx.gd, sfx)
- Mastery calls these through `Mastery.fx(name, args)` only if they exist: `fissure(a, b, color, dur)`,
  `orbit(node, count, radius, color, dur)` (return value unused for hits; damage is a ring band around the hero),
  `echo(rig, delay)`, `arc(a, b, color)`, `rank_up(pos, color)`. `fan_trail` is not called yet (fans are plain
  projectile counts); feel free to drop it or call it from Skills if you want a muzzle fan.
- Sound ids used: `mastery_rank`, `branch_pick`, `relic_equip` (shop set piece, appearance change), `fissure`
  (fissures, aftershocks, kill bursts; falls back to "slam" until it exists). `echo` / `orbit` are not played by
  code yet; if you add them, the call sites are Skills echo timer and `Skills._orbit`.
- Appearance stores `ch.looks[slot]` as a Dictionary `{name, vis}` for weapon/off-hand and `{name, fam, color[, set]}`
  for armour, which `Models.look_item` already reads. Player passes `ch.looks` to `Models.player_rig` / `Models.dress`.

## lead
- `main.gd` was edited for: skills panel mastery strips (+ other known skills), Quartermaster tabs (Stash / Siege
  Mark shop), Workshop tabs (Buildings / Appearance), Ritual Circle path respec. All menus are in `ui/mastery_ui.gd`.
- Two pre-existing bugs fixed in `core/skills.gd` because transforms hit them: `goliaths_blade` combo used
  `int % float` (crash on any cast), `lions_mark` had `"status": "marked"` (a String) which broke `build_template`.
