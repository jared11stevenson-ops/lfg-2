# Critique (keeper, pass 1)
Reviewed by eye: lineup_v2, mammals_v1, structure_gallery_v1, civ_real_seed12, ui_title, ui_new, craft_bench, craft_items, play2, play3. Tests: 772 checks pass (tools/run_tests.sh). Asset gate: 1 approved, 5 quarantined (assets/manifest).

## What works
- World/UI cohesion: ui_title.png is the strongest frame. Inked coast, foam, muted watercolour palette, parchment UI with gold studs read as one identity.
- Non-mammal creatures (frog, toad, spider, ant, bird, fish in lineup_v2.png) have distinct silhouettes; hue-shifted shadows give them volume.
- Structures (structure_gallery_v1, civ_real_seed12) share the creature lighting/ink rule; ruin variants are legible; ant mounds and granaries read at world zoom.

## What is bad (ranked)
1. **Mammal body plan still reads as lizard/newt.** mammals_v1.png: ears were added (pink on the hare) but every mammal is the same flat sausage torso with stick legs splayed sideways, huge glossy blue eyes, and a tail swapped in. A vole, hare and gnawer cannot be told apart at play zoom (play3.png: they look like crickets). Fix: upright/under-body limb posture, distinct head and snout shape per archetype, eyes scaled to head, ears on every mammal.
2. **Rock props are a visual and gameplay problem.** play2.png: hundreds of near-identical boulders, dark outline rings drawn offset from the fill (double outline), and they hide the player. Fix outline registration, cap density, vary form and add surface detail.
3. **UI text clipping.** ui_new.png: 'Meadow Vol', 'Canopy Squir', 'gra' truncated; a stale label ('THE WORLD') collides with the title; cards overlap borders; backdrop water is blocky/pixelated there while ui_title.png is smooth. craft_bench/craft_items: HUD panels bleed through the modal and the message box overlaps the hotkey bar (LMB 'Strike' is covered).
4. **Terrain, grey biome.** play2.png rocky ground is low-contrast mud grey; the hare nearly vanishes. civ_real_seed12.png also renders only ~60% of the viewport (grey right-hand panel): capture/viewport sizing bug.
5. **Eye language.** Every animal gets the same cartoonish ringed eye; it fights the 'illuminated bestiary' tone and makes predators look friendly.
6. **Structure distinctiveness.** Several mound types are brown blobs; dam arcs and the dotted arc (gallery row 2 col 8) are almost invisible on green.
7. **Plants repeat.** Tree canopies are one template (play3.png); flowers are uniform confetti dots.

## Gameplay evidence concerns (not art)
- docs/playtest run1-3: all 9 bot runs end 'playing', zero kills everywhere, species always vole: combat and permadeath are unevidenced.
- docs/oracle t9 overshot (82-206 sapient) and was halved by hand in t10 (9-180). Intelligence payoffs are tuned numbers; 'emergent, not scripted' is not yet defended. t1 runs at ~100 ms/tick.
- No runtime-generator output validator exists, so creature/structure generators cannot be approved under our own rules.

## Actions, in order
1. Redesign mammals (item 1) and resubmit with a new lineup.
2. Fix prop outline registration and density (2).
3. Fix UI clipping with ellipsis/word-wrap and resize cards (3).
4. Write a determinism test for creature/structure draw output across N seeds (unblocks approval).
5. Contrast pass on rocky biome; fix viewport sizing in captures.
6. Make playtest bots actually fight; report kills and deaths by cause.

# Critique, final consolidation pass
- Tests: 791 checks pass (rerun by keeper). Generator validation exists: 56/56 deterministic renders, but it checks determinism, fill and bounds, not beauty. It cannot see that mammals still look like lizards.
- creature.generator stays quarantined: determinism requirement now met, readability score still 5 (below floor). No fresh multi-plan lineup was rendered after the eye-shape change; I will not approve from stale images. Submit a new lineup capture.
- Multiplayer is a real protocol test (server + 2 headless bot processes, server-attributed kill), correctly described as a prototype in docs/MULTIPLAYER.md. It is PARTIAL: no graphical client, no persistence, no PvP governance (anyone may kill anyone anywhere, which the design forbids), no auth, no load test.
- play4.png (Ash Rook flying over water): bird silhouette and fan tail read well and the HUD is clean; the hotkey bar no longer collides with the message box. Water is pleasant but large and empty, with no life or depth cues.
- Still open from pass 1: mammal body plan, UI clipping on ui_new, boulder density, bots with zero kills, hand-tuned cognition payoffs, structure generator without determinism test.

# 3D quadruped review
Evidence: captures/model_vole_p6, model_vole_p6close, model_hare_p6, model_mole_p7, model_stoat_p7. Tests: tools/run_tests.sh 1395 checks pass (includes test_model3d: determinism, 120-genome validity, symmetry, tri budget). Manifest: assets/manifest/model3d.quadruped.json.

**Verdict: QUARANTINED. Not approved.** Tier floor is 7 in every category; five categories are below it.

| Category | Score | Evidence |
|---|---|---|
| Silhouette / species readability | 6 | Rodent and mustelid read; hare ears distinct; vole, mole and gnawer are the same capsule with a different tail |
| Anatomical coherence | 5 | Thighs are faceted slabs glued to the flank, no hip/knee/hock logic, straight foreleg posts, ears at the back of the skull |
| Surface continuity | 5 | Facets and creases on thighs, step at head/shoulder, flat paddle tail with rim line, overlapping disc under the head in top view |
| Material / style cohesion | 6 | Ink outline and violet shadows match the constitution; fur is uniform noise without direction |
| Face / eyes | 4 | Nose is a black hole in front view, whiskers float off the cheeks, eye is a tiny dot, no mouth or expression |
| View consistency | 6 | Four views agree on form |
| Variation range | 5 | One template recoloured; no aquatic, burrower or large/small extremes shown |
| Game-camera readability | 4 | No game-camera render exists |
| Performance | 6 | Test bounds tris to 500-12000; real counts are not reported, 5-6k unverified |

No critical failure is claimed, but the face and legs are close to one.

## Ranked fixes
1. Rebuild the face: muzzle volume with a nose pad, mouth line, eye set into a socket with lid and highlight, whiskers rooted in pads.
2. Rebuild limbs as continuous hip-thigh-shin-foot lofts with knee/hock bend per archetype; blend into the torso instead of faceted blocks.
3. Fix surface continuity: smooth head-neck-shoulder join, replace the flat paddle tail with a tapered/furred loft, remove the disc under the head.
4. Produce the missing evidence: game-camera render in-scene, small-size lineup of all species, per-species tri counts.
5. Differentiate species by proportion (head size, torso length, limb ratio, ear shape), then re-render; add directional fur and ink thickness control.

## Still missing entirely
Animation, skeleton/rig, walk cycle, game-camera render, aquatic/avian/insect 3D plans (only quadruped template), texture seam close-ups. Nothing here may enter the game until re-reviewed.

## 3D quadruped review, round 2
New evidence: model_vole_f5 (face close-ups), model_vole_p8, model_hare_p8, model3d_gamecam_l2, model3d_lineup_l2, anim_vole_a1. **Verdict: still QUARANTINED** (floor 7; only view consistency reaches it).

| Category | R1 | R2 | Evidence |
|---|---|---|---|
| Silhouette | 6 | 6 | Plume and long-body variants help; vole/mole/gnawer still one fat tube with stub legs; short-legged animals merge at game-cam |
| Anatomy | 5 | 5 | Thigh/shoulder still rounded blocks on a tube; legs are posts with no hock or wrist; no waist or shoulder rise |
| Surface continuity | 5 | 6 | Nape and head join fixed, disc gone; flank creases and hard-rimmed paddle tail remain |
| Material / style | 6 | 6 | Constitution-consistent; fur directionless, patches read as paint blocks |
| Face / eyes | 4 | 6 | Nostrils, sockets, lids, catchlight are real progress; half-closed lids look sleepy on all species, muzzle front is a plain sphere, eyes a few pixels at game-cam |
| View consistency | 6 | 7 | Four views agree |
| Variation | 5 | 6 | Six species differ in tail, ears, paws, pattern; one template and size |
| Game-cam readability | 4 | 5 | Identity from tail/ears/colour only; faces and legs unreadable |
| Performance | 6 | 5 | ~8.1k tris (45% over 5-6k target) plus ink outline pass about 16k effective |
| Animation (new) | - | 4 | 16 frames show only small leg swaps; no body, head or tail motion |

**Triangle budget:** ~8.1k per animal is not acceptable as-is for 60-90 on-screen creatures. That is ~0.5-0.7M base tris, roughly double with outlines, with no LOD/instancing evidence and no measurement on target hardware. Acceptable only if far creatures drop to ~1.5-2k via LOD and distant ones become sprites/impostors.

## Next top-5 fixes
1. Anatomy: build legs with visible hock/wrist and longer shins, add shoulder blade rise, waist and ribcage taper, so the body is not a tube.
2. Animation: add body bob, spine flex, head counter-motion, tail follow-through, and idle/run/turn cycles; show 3D frames across at least four species.
3. Performance: LOD chain (8k, 3k, 1k, impostor), instanced outline, measured frame time with 90 animals in a real scene.
4. Face: raise eyelids (alert default, lids as expression), larger eyes sized for game-cam, brow/muzzle shape differing per species.
5. Variation and fur: vary size and leg proportions strongly per species and add directional fur strokes in the shader; remove hard rims on tails and thigh creases.

## 3D quadruped review, round 3
Evidence: model_vole_p9, model_hare_p9, anim_hare_a2, anim_vole_idle, model3d_crowd90. **Verdict: still QUARANTINED.** Only view consistency reaches 7.

| Category | R1 | R2 | R3 | Evidence |
|---|---|---|---|---|
| Silhouette | 6 | 6 | 6 | Hare now unmistakable; vole still a fat tube with a stepped shelf at the withers |
| Anatomy | 5 | 5 | 6 | Hare knee/hock/metatarsus legible; foreleg a straight stilt, thigh a flat flap, torso step reads as a box lid |
| Surface continuity | 5 | 6 | 5 | New hard crease at waist/withers; thigh flap folds and pops in run frames |
| Material / style | 6 | 6 | 6 | Directional fur reads as wood grain on the back; crowd shows saturation beyond the constitution gamut |
| Face / eyes | 4 | 6 | 6 | Bigger eyes with catchlights; vole still frowns; muzzle front is a plain sphere |
| View consistency | 6 | 7 | 7 | Agrees |
| Variation | 5 | 6 | 6 | Hare vs vole differ; most of the crowd shares body mass and leg length |
| Game-cam readability | 4 | 5 | 5 | Crowd reads as coloured tubes; faces and legs lost |
| Performance | 6 | 5 | 6 | LOD 8.3k/3.4k/1.9k and 1.1 ms animation are credible; GPU frame time unmeasured (240 ms on llvmpipe is meaningless), no impostors |
| Animation | - | 4 | 5 | Real diagonal gait, spine flex, head counter-motion; scissoring legs, straight forelegs, no airborne phase, thigh folds |

### Next top-5 fixes
1. Fix the torso: remove the stepped shelf at waist/withers, give a continuous spine curve and a ribcage taper; stop the thigh flap from folding (blend the hip mass).
2. Fur shader: break the parallel stripes into clumped, tapering strokes with colour variation; clamp saturation to the constitution gamut (yellow/green/blue crowd patches violate it).
3. Legs: add elbows and shoulder rotation to the foreleg; vary leg length and body mass strongly per species so the crowd is not one template.
4. Animation: add flight phase for the hare, walk/turn/attack cycles, ease timings to remove scissoring; show more than the vole and hare.
5. Measure on real GPU hardware with 90 animals, add impostors for far animals, and report frame time; resolve readability by boosting face/ear/tail contrast at LOD2.

## Avian (rook) first look
model_rook_b1.png: silhouette reads as a corvid and the blue-violet inked plumage fits the style, but: the wing is a stack of flat planks with no shoulder joint and sticks out like flippers from the front; one thin stick leg with no thigh; tail is a comb; pink lidded eye makes the bird look hungover; beak a plain wedge; static, no skeleton, no count of triangles, no test. Scores 6/5/5/6/4/6 with variation, game-cam, performance and animation at 3/4/4/1. Quarantined as assets/manifest/model3d.avian.json.

## 3D review, round 4 (quadruped, avian, fish)
tools/run_tests.sh: 1717 checks pass (keeper rerun). Gate: 9 manifests, 1 approved (terrain shader), 8 quarantined, 0 failed. **No 3D model is approved.** Floor 7 in every category.

### Quadruped (R3 -> R4)
Silhouette 6->6, anatomy 6->6, surface 5->6 (shard creases gone), material 6->6 (wood grain gone; magenta squirrel patch off-gamut), face 6->6 (droopy lids), view consistency 7->7, variation 6->7, game-cam 5->6, performance 6->6, animation 5->6 (stoat lunge reads). Two of ten at 7.
Top-5 fixes: 1) legs: replace uniform pencil tubes with tapered limbs, elbows and shoulder rotation, thicker for burrowers; 2) lift eyelids and give species-specific brow/muzzle expressions; 3) clamp pattern accents to the constitution gamut and remove the squirrel's magenta; 4) walk, turn and idle for every species, not only vole/hare/stoat; 5) real-GPU frame time with 90 animals plus impostors.

### Avian
Silhouette 6, anatomy 5, surface 4, material 6, face 5, view consistency 6, variation 3, game-cam 4, performance 4, animation 4. **Critical failure: detached feather meshes float beside the wing in the flap cycle** (anim_rook_fly3.png frames 3, 4, 6, 9-10).
Top-5 fixes: 1) bind every feather to the wing surface so none detach, with covert layers filling gaps; 2) real legs with thigh feathering and a tarsus bend, retracted in flight; 3) body pitch and bob during flap, tail steering; 4) beak with nostril, gape and shading, remove the pink eye ring; 5) triangle count, LOD, and a second bird species.

### Fish (first review)
Silhouette 6, anatomy 5, surface 7, material 6, face 5, view consistency 7, variation 4, game-cam 4, performance 7 (2.7k tris as stated), animation 3 (no frames supplied).
Top-5 fixes: 1) show the swim animation (tail beat, body wave, fin motion) as frames; 2) make the pike actually pike-shaped (long body, flat snout, rear dorsal), distinct from the minnow; 3) shrink the googly eyes and give a real mouth and jaw; 4) fins with rays, thickness and attached bases, close the pelvic fin gap; 5) tone fin colours into the palette gamut and add scales or sheen.

### Closest to approval
None is close. The fish has the cleanest static surface and the quadruped the most evidence, but each has at least seven categories below 7 (quadruped 8, fish 8 counting unevidenced animation and game-cam, avian 9 plus a critical failure). What blocks the quadruped most directly is thin stilt legs, droopy faces, unmeasured GPU cost, and animation for only three species.

## 3D review, round 5 (six models)
tools/run_tests.sh: 2244 checks pass (keeper rerun). Gate: 12 manifests, 1 approved (terrain shader), 11 quarantined, 0 failed. **No 3D model is approved.** Order of columns: Sil / Anat / Surf / Mat / Face / Views / Var / GameCam / Perf / Anim.

| Model | Scores | At floor 7 | Exact blockers |
|---|---|---|---|
| Quadruped | 7/6/7/6/6/7/7/6/6/6 | 4 | peg feet and tube torso, smooth fur, stern brow and plain muzzle, no GPU timing, animation for 3 species only |
| Avian | 6/5/6/6/5/6/3/4/4/4 | 0 | stiff plank wing, planted legs, one bird, game-cam and performance unevidenced |
| Fish | 7/6/7/6/6/7/5/4/7/6 | 4 | fin construction (stalk pectorals), flat colour, bulgy front-view eyes, only two species, no game-cam |
| Frog | 6/5/5/5/5/6/2/4/4/1 | 0 | no hop frames, awkward folded hind legs, flank creases, off-gamut green and orange, floating mouth bar |
| Spider | 8/6/6/6/5/7/3/4/4/6 | 2 | uniform tube legs, illegible eyes, no markings or hair, one specimen |
| Insect/ant | 7/5/6/6/4/6/2/4/4/1 | 1 | no walk sheet, straight rod legs, bead head, one specimen |

**Rook:** the round-4 critical failure (floating feathers) is resolved: no feather appears detached in any of the 16 frames of anim_rook_fly6.png. The price is that the wing is now a stiff paddle without a fanned feather surface, so the flight reads weaker than fly3 did in silhouette.

### Top-3 fixes per model
- Quadruped: (1) real paws and thicker foot structure, shoulder/elbow rotation, ribcage definition; (2) fur strands/clumps and calmer brow, per-species muzzle; (3) real-GPU timing and cycles for all species.
- Avian: (1) restore a fanned, layered wing that stays attached; (2) legs with thigh and tarsus, retracted in flight, body pitch and bob; (3) second species, game-cam render, tri count.
- Fish: (1) fins with rays and bases, remove stalk pectorals; (2) scales/sheen and subtle palette variation; (3) a third, differently shaped fish plus game-cam render.
- Frog: (1) render the hop; (2) rebuild hind legs and remove flank creases and the floating mouth bar; (3) bring colours into the constitution gamut and soften eyes.
- Spider: (1) tapered legs with hair and varied segment length; (2) readable eye cluster and abdomen markings; (3) size variation and game-cam render.
- Insect: (1) render the walk (tripod gait); (2) jointed, tapered legs with proper thorax attachment and longer antennae; (3) caste variants and a real head with mandibles.

### Can the 3D quadruped be approved as a hero asset?
No. It has 4 of 10 at 7 and the other six are exactly 6, with no GPU frame time and animation for only three species. The nearest gaps are anatomy (feet, ribcage), face, fur material and measured performance. It is the closest model to approval, not close to approved. Spider has the best silhouette but only two categories at floor.

## 3D review, round 6 and audit of the creator's metrics
tools/run_tests.sh: 2252 checks pass (keeper rerun). Gate: 12 manifests, 1 approved, 11 quarantined, 0 failed.

### Scores now (Sil/Anat/Surf/Mat/Face/Views/Var/GameCam/Perf/Anim)
Quadruped 7/6/7/7/6/7/7/6/6/6 (5 at floor). Avian 7/6/7/6/5/7/3/4/4/4 (3). Fish 7/6/7/6/6/7/5/4/7/6 (4, no new visual). Frog 6/5/5/6/5/6/3/4/4/2 (0). Spider 8/6/6/6/5/7/3/4/4/6 (2, no new visual). Ant 7/5/6/6/4/6/2/4/4/1 (1, no new visual). Evidence for each is in assets/manifest/model3d.*.json.
**No model clears the floor in all ten categories.** The quadruped, closest, still has five categories at 6.

### Biggest remaining blockers
- Quadruped: stilt legs and ~2x shoulder stretch, face, no real-GPU timing, animation for few species.
- Avian: no flight frames since the wing rebuild, legs, one bird.
- Fish: fin and face quality unreviewed visually since round 5, one more species needed, no game-cam.
- Frog: floating mouth bar, hind legs, flank creases, no hop frames.
- Spider: uniform tube legs, eyes, one specimen. Ant: no walk sheet, rod legs, bead head.
- All: no game-camera render of the new models, no performance on real hardware.

### Are the metrics honest?
Useful: they found real skinning bugs and the frog/toad clone (0.01 overlap), and the palette check has 400 genomes.
Weaknesses, ranked:
1. Stretch only. The tear metric reports edge lengthening (ratio >= 1) and never compression, collapse, volume loss ("candy wrapper" twists) or self-penetration; a limb that crushes to zero length passes.
2. Thresholds are fitted to the output: the limit for the quadruped (2.2) is just above measured values, and an edge that doubles in length is visibly torn, so the limit proves "not worse than now", not "good". The json shows stoat 2.23, above the 2.2 limit, while the test samples fewer frames and passes; the committed json and the test disagree.
3. Gameable and incomplete sampling: edges under 2 cm are dropped (a 2 cm filter lets dense micro-triangles in the worst joints hide), only every third triangle (or ninth in the test) is checked, one genome per species with seed 31, and the animation sets omit extreme poses (full gallop, attack, turn at high speed in the test).
4. Silhouette: one orthographic side view, rest pose, one genome per species; 1-IoU without alignment tuning; pairs below its own 0.35 target (frog/toad 0.20, vole/mole 0.24) are still accepted as "fixed" in docs; adding a tail or ear lifts the number without making animals distinguishable, and colour, animation and top view are ignored.
5. Palette gamut: measured on the palette dictionary, not on rendered pixels, so shader tint, patch overlays and lighting can leave the gamut unseen.
6. Nothing measures what the Keeper rubric cares about: face appeal, leg anatomy, float or penetration, game-camera readability, GPU cost, animation quality. These stay human judgments and must have fresh renders.
Recommendation: report compression and min edge ratios, per-triangle (not sampled) worst case, no edge filter below 0.5 cm, 20 genomes per species, and make the test limit tighter than 2.0 for quadrupeds.
