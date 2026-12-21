# style (v0.95 "Ashen" look): notes and requests for the lead

Everything below is wired inside style's files except the one-line grade calls (already added, see 1).

## What changed
- **Shader** `shaders/character.gdshader`: hand-painted, 3 soft light bands (core shadow / half-tone / lit), cool
  blue-green shadow fill, warm terminator, a cool painted fresnel rim, a sharp highlight band on metal only (no
  specular on skin/cloth). Palette: global desaturation (`sat` 0.84), extra on skin (`skin_sat` 0.62), whites settle
  to bone. Per-zone painted edge highlights (cavity UV.y) and cool cavity darkening. All per-pixel noise and the
  derivative bump were removed: one low-frequency "brush" value sample remains, skipped on Low. Cheaper than before.
  Every uniform name the game sets (tint, flash, rim_*, moon_rim*, cam_fill, lift, back_light, detail, ghost_glow,
  metal, wrap, gloss_mul, rough_base, debug_zone) is kept.
- **Outline** `character_outline.gdshader`: thin brown-black ink (0.011), skin zone gets a finer line (0.42x) so
  face planes do not draw scratch marks.
- **Bake** `tools/blender/mklib.py bake()`: per-vertex vertical value gradient (dark feet -> lighter shoulders/head),
  brighter top planes, painted highlight on convex top edges, cool-tinted occlusion, grime noise cut to 40%.
- **Models** `tools/blender/gen_creatures.py`: stylised faces (brow shelf, deep sockets painted in cool shadow, wedge
  nose, painted mouth line, small dark bead eyes with one glint; glowing eyes unchanged for creatures), chunky hair
  (3-7 big locks) and beards (3-5 locks), hands 1.3x (`HAND_S`, gloves use it too), broad squared shoulders, tapered
  waist, thicker forearms/calves, bigger boots (armour boots/gloves/relic sets resized to match). Creature/boss flesh
  is pushed ashen and a step darker (pale skins most) so glowing eyes stay the brightest point. Garment torsos bake
  softer (no "sculpted muscle" look). All 179 glbs regenerated; total triangles 732k -> 698k, no model went up.
- **Proportions** `core/models.gd`: head pivot scale `HEAD_S` 1.2 on every authored humanoid (~1/5.5 of height),
  hero 1.24 (`HERO_HEAD_S`, was 1.08), creatures/bosses 1.18 head + longer dangling arms (`CREATURE_ARM_S` on the arm
  pivots; weapons in creature hands scale with the arm). Pivot names/positions, anchors and hand pivots unchanged.
  Hero fill/lift slightly lowered and pushed blue-green in `_heroize`.
- **Grade** `Models.ashen_grade(env, parent)`: per-channel lift/gamma/gain curve in the existing tonemap adjustment
  (lifted blue-green blacks, warm highlights, saturation x0.94, contrast x1.04) + a soft vignette TextureRect on a
  CanvasLayer at layer -10 (under the HUD). `Models.grade_on = false` turns it off.
- **Dialogue portrait**: cooler ambient, warm lantern key, cool fill, same grade (no vignette).

## 1. Already added in files style only partly owns (please keep)
- `world/refuge.gd` build(): `Models.ashen_grade(env, self)` right after `at.build(...)`.
- `world/dungeon.gd` _build_env(): `Models.ashen_grade(env, self)` right after `atmos.build(...)`.

## 2. Requests (not done, other owners' files)
1. `world/town.gd:124` sets a child's head to `Vector3.ONE * 1.22` after build. Every humanoid head is now 1.2, so the
   child no longer has a relatively bigger head. Suggest `rig.parts.head.scale *= 1.12` instead.
2. `ui/dialogue.gd` portrait camera (not lighting, so untouched): heads are ~20% bigger now; the head top sits close
   to the frame top. Suggest `cam.position = Vector3(0.1, 1.94, 2.75)` and `cam.look_at(Vector3(0.0, 1.76, 0))`.
3. (checked, no change needed) Enemy HP bars sit at 2.1 x scale + 0.3; the bigger creature heads top out near
   2.06 x scale, so bars and the elite marker (2.3 x scale) still clear them.
4. If anything renders a humanoid authored rig outside `Models.build()` (none found), apply `Models.HEAD_S` to its head.

## Tools
`tools/shot_style.gd --shot=classes|classes34|face|survivors|creatures|bosses|townsfolk|road|refuge [--tag=x] [--low]`
writes `/tmp/style/<shot>_<tag>.png` (road/refuge print draws/prims). Regenerate art:
`blender -b -P tools/blender/gen_creatures.py -- all townsfolk kindred woods8` (~50 s), then `godot --headless --path . --import`.
