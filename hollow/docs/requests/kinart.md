# kinart (v0.9 Kindred): what exists, and requests for the lead / kinlogic

Tests after my changes: autotest `SUMMARY OK  DONE`, `STORY TEST OK`, `KINDRED TEST OK`.
Screenshots: `--tool=res://tools/shot_kindred.gd [--w=road,back,r5,home,props,fx,fx2,fx3,wood] [--q=0|1|2] [--sid=<survivor>]`
-> `/tmp/kindred_*.png`.

## Models (tools/blender/gen_creatures.py, group `kindred`)
- `npc_<sid>_road` (8): the refuge survivor in road gear. Osric: forge maul, iron-rimmed round shield on the left arm,
  pauldrons, gorget, pack and bedroll with tongs. Ilse: doctor's bag, bandage roll, vial bandolier, rain cape, armband.
  Hob: hatchet, plank bundle and saw on a pack frame, tool apron, rope coil. Evander: blackthorn staff hung with keys and
  finger bones, a lit censer, salt pouches, chained book. Pryce: the great tuning fork, goggles, brass apparatus backpack
  with aerial, empty specimen jar, notebook. Ambrose: ladle, a pie, pot and pans on his back, herbs. Wren: recurve bow,
  quiver, bracer, knife. Marta: big frame pack with bedroll, pot and a lit lantern, ledger, walking staff.
  8-11.5k tris each (one merged mesh per character, same budget as the hero).
- `npc_<sid>_road5` (8): rank 5 on the road: road gear + a woven bond sash + a keepsake (Osric: the antler blade over his
  pack and the nail-studded apron from his cosmetic line; Ilse: the brass lamp at her hip; Hob: carved bird + leather cap;
  Evander: bone rosary + salt circlet; Pryce: his first catch glowing in a jar + spectacles; Ambrose: clean bib apron with
  a copper spoon; Wren: brother's trail markers, a feather, a green pennant on the bow; Marta: key ring + spectacles).
- `npc_<sid>_home5` (8): the same keepsakes and sash on the refuge look. **core/models.gd** swaps it in automatically:
  `resolve_id` returns `npc_<sid>_home5` for a survivor def when `Kindred.rank(sid) >= 5` (and the glb exists). Refuge,
  town portraits and dialogue rigs all go through that, so nothing else needs wiring.
- `Models.resolve_id`: an explicit `npc_<sid>_road` / `_road5` id whose glb is missing falls back to `_road`, then `npc_<sid>`.

## Fx (core/fx.gd, "v0.9 Kindred" section): every name in companions.json `contract.fx`, with those signatures
kin_bandage, kin_salts, kin_triage, kin_pie, kin_broth, kin_barricade, kin_spike_trap, kin_lookout, kin_snare, kin_hex,
kin_salt_circle, kin_whisper, kin_tuning_ring, kin_field_notes, kin_jar, kin_volley, kin_mark, kin_shield_wall, kin_temper,
kin_hammer_crack, kin_revive_beam, kin_downed, kin_rank_up.
- Nodes returned with a `dur` (triage, broth, hex, salt_circle, mark, shield_wall) fade and free themselves at `dur`; your
  `_free_later` (weakref) is safe with that. kin_revive_beam / kin_downed live until you free them (as the contract says).
- Phone cost: glyphs are procedural 128 px textures made once and cached; particles scale with Props.quality (Low/Med/High);
  at most one budgeted `fx_light` per effect. No effect plays a sound (you play the ability sfx).
- kin_hex / kin_mark glyphs are parented to the target and drawn without depth test so they read over crowds.

## Props (tools/blender/gen_props.py -> art/props/)
- Kit: `kin_barricade` (4.4 m x 1.4 m, faces +Z, origin ground centre), `kin_spike_trap` (1.2 m), `kin_lookout` (3 m, two
  emissive lamps at ~2.3 m), `kin_jar` (0.35 m). Extra: `kin_pie` (used by Fx.kin_pie), `kin_snare` (noose + stake, r 0.5).
- Rank-5 keepsakes for the refuge (the companions.json `cosmetic` lines), **not placed yet**:
  `kin_cos_physician` (brass window lamp, 0.45 m), `kin_cos_carpenter` (carved OPEN board, 1.4 m, hangs from z 0 and reads
  OPEN from both sides), `kin_cos_occultist` (ring of 9 black candles r 1.6 m), `kin_cos_researcher` (orrery, one planet too
  many, 0.7 m), `kin_cos_cook` (place setting with a warm bowl), `kin_cos_scout` (green pennant on a 1.6 m pole),
  `kin_cos_quartermaster` (open ledger). Osric's apron is on his `home5` model.

## Sounds (tools/audio/kin_defs.py; ids registered in core/sfx.gd SFX_FILES)
- Every ability id in `contract.sfx.abilities` (29, with 2 variants for the frequent attack sounds).
- Voices for all 8: `kin_<sid>_bark` (3: a thinking hum, a "huh", a tired exhale), `kin_<sid>_grunt` (3 effort grunts),
  `kin_<sid>_hurt` (2). Each survivor has their own pitch/timbre (Osric low and rough, Wren high and breathy, Evander
  whispery ...). Regenerate: `python3 tools/audio/gen_audio.py 'kin_*'`.

## Please wire (not my files)
1. **Refuge (lead):** place the keepsake props when `Kindred.rank(sid) >= 5`, e.g. `Props.add(building_node, "kin_cos_<sid>", ...)`:
   lamp in the infirmary window, OPEN board over the workshop door, candle ring round the ritual circle, orrery on the lab
   bench, place setting on the kitchen/long table, pennant on the watchtower top, ledger on the lodge counter.
   Night: the candle flames and lamp use the shared "emit"/"glow" materials, so `Props.night_glow` already brightens them.
2. Barks/grunts/hurt are already played by kinlogic (companion.gd / kindred.gd); nothing to do.
3. **kinlogic (optional):** `kin_jar` is called with `from = me + (0,1,0)`; the jar appears there (held up at chest height).
   If you'd rather it sit on the ground in front of him, pass `me + forward * 0.8`.
