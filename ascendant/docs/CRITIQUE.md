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
