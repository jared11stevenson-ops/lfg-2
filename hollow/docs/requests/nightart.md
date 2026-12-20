# nightart (v0.5 Night Siege world, art, audio) — notes and requests

## Refuge API (world/refuge.gd) — as in docs/plans/v0.5.md, plus extras
- `set_time_of_day(t)`: 0 = the refuge's usual evening, 0.4 = dusk peak, 1 = siege night. Falling from > 0.6 switches to the
  dawn palette automatically (`set_dawn(on)` forces it). Drives sky/fog/ambient/moon (Atmos.set_tod), mist colour,
  torch and building glow (`light_mul`), lodge windows, glass/lantern emission (Props.night_glow), gate torches (lit > 0.15),
  night-only dressing (> 0.02: road barricade, ward marks, gate markers, post stands), survivors walk to posts (> 0.55, back < 0.25).
- `gate_points()`: 2 gates (east, west) below wall tier 2, 3 (+north) from tier 2. Points are 29 m out, in a lane cut through the
  treeline; the invisible ring wall has a corridor behind each gate (closed again at 31.5 m), so spawns walk in to the gate.
- `palisade_segments()`: 34 `Refuge.Segment` StaticBody3D nodes (collision layer 1) at wall tier >= 1, [] at tier 0. Includes the
  gates (`is_gate`) and the road barricade (`is_road`, only standing at night). `set_damage(frac)`: frac = damage 0..1
  (matches SiegeTarget._sync); meshes swap whole -> clawed (>= 0.34) -> smashed (1.0, collision off, gap opens). `hp_frac` = 1 - frac.
- `hearth_point()`: the campfire, (0, 0, 3).
- `ward_spots()`: 16 fixed spots (3 per gate approach, 2 at the road, 2 by the fire, 2 on the flanks).
- `place_ward(kind, idx)`: "salt" (sparkling salt arc), "caltrops", "brazier" (fire-basket with flame; its light comes from
  Fx.fx_light, so it is skipped over the phone light cap). Returns the node (group "wards"). `clear_wards()` frees them all.
- `post_points()`: survivor id -> post (stands at r 17.6 toward each workplace; scout at the tower foot; quartermaster by the hearth).
- Extras: `show_ward_spots(on)` (pulsing rings on empty spots; also on automatically while `Siege.current.in_prep()`),
  `ward_at(idx)`, `man_posts(on)`, `ring_bell()` (bell post swings; call it with the "siege_bell" sound), `bell_point()`,
  `night_music` ("siege"/"knocker" to force a bed).

## Sound ids (core/sfx.gd, made by tools/audio/siege_defs.py)
- SFX: "siege_bell" (3 tolls, ~13 s tail), "knock" (3 variants, use play_at at the palisade), "wave_horn" (2), "dawn_bell".
- Music: "mus_siege", "mus_knocker"; ambience "amb_night_refuge". Sfx picks them by itself from `Siege.current`: silence at
  dusk (the bell alone), mus_siege in prep/wave/lull, mus_knocker while `boss` is alive, refuge music again at dawn.
  `Sfx.set_night_music("siege"|"knocker"|"")` forces one.

## Requests for the siege helper
- Please call `refuge.ring_bell()` next to the "siege_bell" sound at dusk (visual swing).
- The prep camera (0, 33, 24 above the hearth) frames everything; ward spots glow there automatically during prep.
- The Knocker model block is now scale 2.9 with a stovepipe hat, mourning veil and long jointed fingers (art/models/knocker.glb);
  its hit radius 0.9 may want a look at that size.
- Wall tier 0 has no palisade at all: gates still have spawn points and markers, but `palisade_segments()` is empty.
