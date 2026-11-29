# Keeper review, 3D animal models, 2026-11-29

Reviewer: independent Keeper (did not create the models). Evidence: the 18 animation sheets in captures/ (top 2 rows side view, bottom 2 rows three-quarter view, 16 frames), docs/validation/model_metrics.json, MODELS3D.md, CRITIQUE.md. No code or manifest was changed. Floor: every category >= 7 and no blocking defect.

**Result: 0 APPROVE, 18 QUARANTINE.** Nothing here enters the game.

## Score table
Columns: Sil = silhouette/recognisability, Anat = anatomy vs real animal, Def = deformation in frames, Anim = animation believability, Surf = surface/paint/outline, Dist = distinctness from other models.

| Model | Sil | Anat | Def | Anim | Surf | Dist | Verdict |
|---|---|---|---|---|---|---|---|
| hare | 6 | 5 | 5 | 5 | 6 | 5 | QUARANTINE |
| vole | 7 | 6 | 6 | 5 | 7 | 6 | QUARANTINE |
| stoat | 6 | 5 | 4 | 5 | 6 | 5 | QUARANTINE |
| porcupine | 7 | 5 | 6 | 5 | 6 | 6 | QUARANTINE |
| rook | 6 | 5 | 4 | 4 | 6 | 4 | QUARANTINE (fly3 shows a critical defect) |
| pike | 6 | 6 | 6 | 5 | 6 | 5 | QUARANTINE |
| oarfish | 5 | 5 | 5 | 3 | 5 | 4 | QUARANTINE |
| frog | 6 | 5 | 5 | 6 | 5 | 6 | QUARANTINE |
| weaver (spider) | 8 | 6 | 7 | 6 | 6 | 7 | QUARANTINE |
| ant | 7 | 5 | 7 | 5 | 6 | 6 | QUARANTINE |
| moonjelly | 6 | 4 | 5 | 3 | 6 | 5 | QUARANTINE |
| mossnail | 8 | 7 | 7 | 3 | 7 | 7 | QUARANTINE (animation) |
| abysscrab | 4 | 3 | 4 | 4 | 5 | 5 | QUARANTINE |
| nightbat | 4 | 3 | 3 | 4 | 5 | 4 | QUARANTINE |
| glowworm | 7 | 6 | 7 | 3 | 6 | 6 | QUARANTINE |
| seahorse | 6 | 5 | 6 | 2 | 5 | 5 | QUARANTINE |
| snapper | 6 | 5 | 6 | 2 | 6 | 5 | QUARANTINE |

Closest to approval: mossnail (only animation fails, but its "n" sheet is a near-static idle) and weaver. Neither is close in practice because the animation evidence is weak.

## Per-model notes (defect, with evidence)

**hare** (g0.25, g0.95). Reads as a hare from ears and long hind stance, but the body is a tube on four stilt posts; forelegs are straight rods with no elbow. g0.95: a visible angular flap pokes out of the shoulder (side view row 1 cols 3-4, row 2 col 3; 3/4 view row 3 col 1-2). No airborne phase in a "gallop 0.95", just scissoring legs. Feet look planted/sliding; no body lift. g0.25 is a slow walk with almost identical frames. Eye is a hard black bead with heavy lid. Metric (0.050 abs) agrees there is a real weak spot.

**vole** (idle). Best mammal surface: fur reads, pink-lined ears, whiskers, claws. Problems: leg tops are lumpy bulges stuck on the flank (side rows 1-2), thin pencil legs, heavy-lidded sleepy face. "Idle" shows only slight head/ear shifts; no breathing, no weight shift. Fine at rest, unproven in motion in this sheet.

**stoat** (attack). Worst deformation of the mammals. Row 1 cols 2-3 and 3/4 row 3 cols 2-3: the head and chest swell into a huge bulb as the neck lunges; volume is not preserved. Legs are short rods, reads more as a rat/weasel hybrid. The attack is a head dip, no spring, no jaw open. Metric 0.066 and stretch ratio 6.9 match what I see.

**porcupine**. Recognisable by quills, but the quills are thin white sticks that read as pins stuck in a capybara; no layered quill mass, no tail quills. Body is a barrel, legs are blocky posts with a knee collapse in the walk (row 2 cols 3-4). The face is a capybara face with a hard brow. Gait is plausible but stiff.

**rook** (fly3). CRITICAL: detached feather blades float away from the wing in row 1 cols 2-4, row 2 cols 5 and 8, and 3/4 rows (e.g. row 3 cols 1-3, row 4 cols 1-2, plus floating dark slivers beside the shadow). The creator says fly6 fixed this; I was not given fly6 in this task, so this review cannot confirm it. Also: legs are single stiff sticks, extended and planted during flight (should be tucked), no body pitch, pink eye ring makes it look unwell.

**pike**. Reads as a generic green fish, not a pike (short body, no flat snout, dorsal fin not rearward). Fins are leaf-shaped paddles; pectorals/pelvics are thin stalks. Tail in 3/4 rows 4 cols 1-2 collapses to a one-pixel-thin line (zero-thickness fin seen edge-on). Swimming is a small tail wag, little body wave. Clean outline, no tearing seen.

**oarfish**. The side-view frames are cropped by the camera (the body runs off both edges), so total form and the animation cannot be judged. What is visible: a needle with a head-hugging dorsal sail and floating thin pelvic stalks. Almost no undulation is visible; an oarfish should show a long travelling wave. Insufficient evidence for a fair animation score.

**frog** (hop2). Hop reads (crouch, launch, extend, land), the best motion in the set. Defects: enormous yellow eyes with black bar pupils dominate and look cartoonish; black mouth dash floats under the head; hind legs become thin ribbon-like in flight (row 1 col 4, row 2 col 1-2); flank creases; saturated green/orange; webbed foot only visible in the last 3/4 frames.

**weaver (spider)**. Strongest silhouette and cleanest deformation; legs articulate with believable alternating gait. Defects: all legs identical rounded tubes with no hair, joints, or tapering; eight eyes unreadable; body is a smooth purple lump; the camera crops the legs on the left/right edges (rows 1-2). Feet appear to slide slightly between frames.

**ant**. Clear ant read (three body parts, elbowed antennae). Legs are straight rods with a single bend and no tarsus; bead head; mandibles tiny. Walk frames differ very little between columns, so gait quality is unproven. Distinct enough from the spider, but is colour-and-proportion distinct only.

**moonjelly**. Opaque; reads like a stool/table with a lid and rigid stilt tentacles. No bell pulse visible (frames near identical), no transparency, no trailing motion. Inner oral arms are a dark clump. Transparency is the core of a jellyfish look and it is absent.

**mossnail**. Good clean silhouette, spiral shell, eyestalks; the best-looking non-mammal. But eyestalk swing across 16 frames is tiny and there is no body wave or foot ripple. Black eye tips are plain beads. Fails on animation evidence only.

**abysscrab**. Not recognisable as a crab. Side view: a pink heap with a pair of tube legs fused like an elephant's; 3/4 view: legs are fused slabs with no joints, claws are blunt pink "hands" with two fingers. No walking is visible (frames nearly identical). Largest anatomy failure in the set.

**nightbat**. Wing is a flat brown rectangular plank hinged at the shoulder (side view rows 1-2); in 3/4 view it is a thin curved blade. No finger bones, no membrane between arm and body, no second wing visibly in the side view. Body is a rabbit-like lump with long ears. Flap is a rigid rotation. Deformation 3 because of the plank collapsing in thickness at various poses and wing extending outside the frame.

**glowworm**. Segmented body reads as a caterpillar/grub; the pale tail (the lure) is visible but no glow is visible in the render. Segments are clean. Frames are nearly identical, so there is no visible crawl, only a barely visible length change.

**seahorse**. Tiny in frame (about 15% of the cell), so detail is not judgeable. Shape is vertical with a curled tail and snout; reads as a seahorse at a glance, but the body is a stiff straight rod with no belly bulge or crown, tail curl is coarse. All 16 frames are essentially identical: no animation present.

**snapper (snapping turtle?)**. Reads as a turtle-crocodile hybrid. Shell is a smooth dome with no scutes; legs are rectangular blocks; spiked tail only. Frames are essentially identical: no walk. Face is a black wedge with a yellow eye.

## Cross-cutting problems
1. **Camera framing.** Fixed framing crops spider (left/right legs), oarfish (head/tail off-frame), nightbat wing, and makes the seahorse tiny. Per-model framing is needed.
2. **Many "_n" sheets have no animation.** seahorse, snapper, crab, glowworm, moonjelly, mossnail, oarfish show near-identical frames. Animation cannot be approved on a still.
3. **Transparency not supported.** The jelly is opaque; a core part of that species is missing. Same for membranes (bat).
4. **Shared shader/outline.** Black beadlike eyes and a uniform ink line across all species; fur noise looks like blotchy dirt on mammals; zero-thickness parts (pike tail, bat wing) vanish in outline.
5. **Scale inconsistency.** Each cell auto-fits, so relative size between species is not shown (ant looks as large as the hare). No size-comparison lineup was provided.
6. **Template sharing.** Hare/vole/stoat/porcupine are one quadruped body with different tweaks; all share stilt legs and the same eye and brow style.
7. **Metrics blind spots** (see CRITIQUE round 6): stretch only, compression and volume loss not measured, 8 genomes, fixed sampling. The stoat head swell is visible but not captured as a defect by the numbers. model_metrics.json covers only 8 of the 18 species; crab, bat, jelly, snail, worm, seahorse, snapper, oarfish have no tearing metric at all.
8. **Insufficient evidence.** No real-GPU frame time; no extreme-pose coverage (full gallop contact, turns, attack on all quads, flight takeoff/landing, wing fold); no game-camera in-scene render of these models; no per-species triangle counts for the new species; no comparison against the real animals; no rook fly6 in this batch. I did not judge colour accuracy or lighting at game scale.

## Ranked fix list (top 10 across all models)
1. Rook: confirm no detached feathers across all flap frames (fly3 shows them in at least 6 frames); resubmit current fly sheet with legs tucked.
2. Stoat/hare: remove the neck/shoulder volume swell and shoulder flap (stoat attack rows 1 and 3, cols 2-3; hare g0.95 rows 1-3).
3. Animate every "_n" model: crab, seahorse, snapper, jelly pulse, snail ripple, glowworm crawl, oarfish wave. Frames must change visibly.
4. Crab: rebuild legs as jointed segments, a recognisable carapace and proper claws; currently not a crab.
5. Nightbat: make a membrane wing with finger bones, a real arm, and both wings visible; stop the plank rotation.
6. Per-model camera framing and a same-scale size lineup; no cropping.
7. Quadrupeds: replace stilt posts with tapered legs, elbows and paws; add a gallop airborne phase; reshape the brow/eye (hare, vole, stoat, porcupine).
8. Moonjelly: add transparency or fake-translucent shading and a pulsing bell with trailing tentacles.
9. Fish: fins with rays and thickness (fix the pike's vanishing tail), a real pike body shape, a visible oarfish dorsal along its length.
10. Provide real-GPU frame time with a crowd, the missing metrics for the 10 unmeasured species, and extreme-pose sheets.

## Overall judgement
The set shows real range (18 body plans, a hop that reads, a good snail and spider silhouette), but nothing meets the floor and the gap is mostly in animation and anatomy rather than in a single bug. Seven of the sheets show no meaningful motion at all, the rook evidence still shows floating geometry, the stoat and hare deform visibly at the shoulder and neck, and the crab and bat do not read as their species. Scores are from rendered images only; my uncertainty is highest for oarfish, seahorse, and the spider legs where cropping or size hides detail. I would re-review on fresh, un-cropped sheets with real motion and a GPU timing, and I would expect the snail, spider, vole and frog to be the first candidates.
