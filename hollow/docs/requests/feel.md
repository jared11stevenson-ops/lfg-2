# feel (v1.0.2): models, faces, look and balance — notes for the lead

Nothing needs wiring: every change is inside feel's files (tools/blender/gen_creatures.py, art/models/*,
shaders/character_outline.gdshader, data/skills.json, data/bosses.json, tools/shot_style.gd, docs/BALANCE.md).
No model def in data/*.json changed, so `Models.build()`'s hash lookup still finds every authored mesh, and saves are
untouched. Regenerate with `blender -b -P tools/blender/gen_creatures.py -- all townsfolk kindred woods8` (~40 s), then
`godot --headless --path . --import`.

## What changed (models)
- **Faces** (every authored humanoid with painted eyes: callings, survivors, townsfolk, kindred looks):
  sculpted brows (a crisp wedge, skin-zone ink so the outline stays fine; the callings tilt them resolute, townsfolk
  softer: style key `brow_tilt`), a bigger dark iris with one glint, a muted sclera sliver and an upper lid with a lash
  line; a sculpted mouth line and a small lower lip (vertex paint was too coarse to read a mouth); a softer eye socket
  (no crease down the cheek at 3/4). Beards are a fan of blunt locks that hug the jaw (no icicle drips) under a
  moustache that frames the mouth. Human skin is pulled 22% toward a slightly cool grey (muted, never orange).
  Creature glowing eyes sit a little prouder of the softer socket.
- **Outline** `shaders/character_outline.gdshader`: the ink hull is pushed back in view space (skin 12 mm, rest
  4 mm), so it only shows at real silhouettes and no longer dots through cheek/nose folds. Same uniforms plus
  `push` / `skin_push`. Uses POSITION (fine in 4.7).
- **Layered clothing** (all clothed humanoids): a real belt band with an iron buckle (brass for the Judge, rope for
  rope belts) and a leather hip pouch with a flap (humans only; side per style), a trim band at skirt/coat hems
  (`hem_col`). Callings: Nazarite lion-hide baldric over the left shoulder knotted at the hip; Watchman bandolier with
  three bolt cases; class-coloured hems (Judge oxblood, Exorcist violet...).
- **Creatures:** starved creatures (shambler, runner, wendigo) get a sculpted rib cage (split at the breastbone) and
  a knobbed spine. Crypt **thrall** is grey (#7a7478 base, then the creature darkening) with lank dark hair, so the
  head is no longer a pale egg and the red eyes are the brightest point. **Wendigo** hide, limbs, skull and antlers
  pushed down to bone-grey.
- **Bosses:** Pale Count and Vampire Noble get a tall flared collar and a blood-gem clasp; Mother of Stone and the
  Keeper of the Tally a two-tier ragged shoulder mantle with a hem trim; the Millwife's dress and veil are drowned
  grey instead of white.
- **White garments:** cloth-zone vertex colours brighter than 0.5 are compressed (`tame_whites`, not for eq_/wp_/oh_
  tint bases); the physician's coat and the cook's apron get muted fabric colours. The miller, road aprons and the
  physician no longer glare.
- **Plate armour** (`eq_*_plate`): base steel darker (0.7) and less glossy, pauldrons of three lames with a rolled
  edge and a rivet, a gorget ring, a three-lame riveted fauld; greaves cover the calf (the dark shin patches were the
  body's boot showing through).

## Cost
Total authored triangles 700k -> 767k (+9.6%). Callings 7.4k -> 9.0k average (8.2-9.5k), survivors 7.7k -> 8.8k,
townsfolk 6.4k -> 7.5k, creatures 4.79k -> 5.0k average (max 7.3k, picker, unchanged), bosses <= 8.95k (maw, unchanged).
Still one skinned draw per character; LODs and the 70 m visibility range are untouched.

## Optional (not required)
1. ui/dialogue.gd portrait: faces now have brows/lids/mouth that read at portrait scale; no change needed.
2. If anything wants a gentler or sterner face for one NPC, pass `brow_tilt` (0.0 calm .. 0.2 stern) in its style.

## For tech (seen while checking models in game, not feel's file)
- **The follow camera sits ~0.6 m behind the hero in the road shot** (`tools/shot_style.gd --shot=road`): the hero
  fills the screen and reads as a white blob (lantern at point-blank). In actors/player.gd (working copy, v1.0.2
  camera) `_cam_probe` has no `exclude`, and the player body is on layer 1, which is in `CAM_MASK`; the probe sphere
  starts inside the hero's own capsule at the pivot (hero + 1.6 m), so `cast_motion` reports a hit at 0 and the arm
  clamps to `CAM_MIN`. Suggest `_cam_probe.exclude = [get_rid()]` after creating it (and any companion/enemy bodies on
  layer 1 would also pull the arm in: consider walls-only layer 1 + CAM_LAYER bodies, or exclude CharacterBody3D hits).
  The same shot with the HEAD player.gd and the new models is normal (/tmp/style/road_head2.png).
