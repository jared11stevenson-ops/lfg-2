# Requests from the audio helper

All sound is now offline-synthesised by `tools/audio/gen_audio.py` (numpy + ffmpeg) into
`art/audio/{sfx,music,amb}/` (~22 MB total). `core/sfx.gd` plays them; every old call still works.
Short, very frequent sounds (steps, swings, light hits, UI, coin, dodge) are `.wav` (imported as QOA:
no Vorbis decode on the phone, instant start); everything else is `.ogg`.
Commit `art/audio/**` **including the `.import` files** (run `godot --headless --path . --import` once).

## Works with no wiring
- Music director: title (no world) -> refuge -> per-biome woods bed (pines/crypt/flesh/site/barrow/parish)
  -> combat (two themes alternating per encounter; 2+ aware enemies within 24 m, or you got hurt)
  -> boss (Boss.active within 45 m, or the Tallyman `boss_like` within 30 m). Crossfades, woods beds resume where they left off, rising dread
  detunes the bed down to -5%. Death sting on player death, victory sting when a run ends alive.
- Adaptive stems (AudioStreamSynchronized, sample-locked): each woods bed has a `_dread` layer that fades
  in with `Game.run.dread` (silent at 0, full at 100), and the refuge has a `_hope` layer (high strings and
  music box) that grows with `Game.profile.survivors.size()` - the hub's music gets warmer as it fills up.
- Moments, detected by watching game state: survivor freed (`sting_rescue`, music ducks under it),
  note read (paper rustle), boss slain (boss theme drops out under `sting_boss_defeat`, then the woods return).
- In-world sounds go through a `World` bus (child of SFX) with a room reverb sized per area (tight in the
  refuge, cavernous in crypt/barrow/Site Nine); UI and pickup chimes stay dry on SFX.
- Ambience layers per biome (forest, cave, fleshworks heartbeat, Site Nine hum) and campfire+forest in the refuge.
- Footsteps from the player's velocity (dirt/stone/flesh by biome), creature idle/alert vocals by family,
  hit material by target tags (flesh/blunt/bone/armour/spirit) + element layer from `last_dmg_type`,
  frost/poison hit layers from target statuses, dread-rise stingers at 40/70/100 dread, extraction stone hum,
  low-life heartbeat + muffled music under 30% life, muffled music behind pause/panels (`Game.paused_ui`),
  UI open/close whoosh on `Game.paused_ui` changes, hover ticks on every Button (desktop only).

## Options hook (please add to the pause/settings menu)
```gdscript
Sfx.set_volume("Master" | "Music" | "SFX" | "Ambience", linear_0_to_1)   # persisted to user://audio.cfg
Sfx.get_volume(bus) -> float
Sfx.set_muted(bool)
```
Four HSliders (0..1, step 0.05) bound to these are enough; values survive restarts.

## Optional wiring for sharper sound (new ids; all play via `Sfx.play(id, vol_db, pitch)` or
`Sfx.play_id_at(id, pos, vol_db)` for positional)
- Frost / poison skills currently play "holy"/"void" on cast (core/skills.gd 375-381): use
  `Sfx.play("cast_frost")` / `Sfx.play("cast_poison")` when the skill's status is chill / poison.
- Projectile impacts: `Sfx.play_at("hit_fire" | "hit_holy" | "hit_frost" | "hit_void" | "hit_lightning" | "hit_poison", pos)`
  where a projectile/zone explodes (zone.gd `_burst` already passes its own `sound`; giving zones a `hit_*` id works).
- Item pickups by rarity: loot.gd 148 could call `Sfx.play("loot_" + item.rarity, -4)` (ids exist for
  normal/magic/rare/unique/set); today magic and rare share the magic chime because the call doesn't say which.
- Chest open already maps from "door". Coins/flasks/orbs/materials are told apart by the existing
  (vol, pitch) arguments in loot.gd/player.gd - if you change those numbers, call `Sfx.play("coin")`,
  `"flask_life"`, `"flask_spirit"`, `"pickup_orb"`, `"pickup_mat"`, `"pickup_item"`, `"loot_magic"`,
  `"loot_unique"` directly instead.
- Forge hammer (main.gd 843 `Sfx.play("slam", -8)`) maps to an anvil clang via the exact -8 dB argument.
- UI: `Sfx.ui("hover" | "open" | "close" | "click")` if you want explicit control.
- Enemy step/attack vocals are chosen from `def.family` + `tags`; a per-creature `"voice": "<id>"` key in
  creatures.json would be easy to honour later.

## Tools
- `python3 tools/audio/gen_audio.py [name globs]` regenerates (all: ~4 min on this box); `--list` shows ids.
- `python3 tools/audio/verify.py` checks peaks (< -1 dBFS), DC, loop seams; `--png out.png 'music/*'` spectrograms.
- In-engine checks (run with `-- --tool=res://tools/audio/<name>.gd`): `loop_test.gd` (every loop wraps),
  `audio_tour.gd` (title -> refuge -> woods -> combat -> low life -> death), `boss_tour.gd` (boss theme,
  boss-slain sting, victory), `layer_test.gd` (adaptive stem), `pos_test.gd` (3D attenuation/panning),
  `quit_test.gd`. Add `--write-movie /tmp/x.avi --fixed-fps 30` and run `python3 tools/audio/mixcheck.py /tmp/x.avi`
  to measure the real in-game mix.
