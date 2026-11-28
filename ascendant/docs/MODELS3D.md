# 3D animal models — pipeline, status, gate

## RULE (user requirement)
No 3D animal model may be used by the game until it is APPROVED by the independent reviewer (assets/manifest/model3d.*.json state "approved", checked by tools/asset_gate.gd). The creator (lead) may not approve. As of this commit NOTHING 3D is approved; the game still renders 2D (art/creature_art.gd). `Animal3D` is only used by review tools.

## Pipeline (all procedural, driven by genome -> Phenotype)
- `art3d/loft.gd`: lofted-surface builder (parallel-transport frames, superellipse sections, cosine station spacing, smooth normals, vertex colour paint callbacks, bone weights, UVs for fur flow, LOD via `Loft.quality`).
- `art3d/quad3d.gd` (quadruped/reptile), `art3d/avian3d.gd` (bird, static), `art3d/fish3d.gd` (fish, skeleton).  Not yet built: amphibian, arachnid, insect.
- `art3d/animal3d.gd`: skinned mesh + Skeleton3D, painterly shader (`art3d/shaders/painterly.gdshader`), inverted-hull ink outline, procedural animation (quad trot/gallop/idle with spine flex, head counter-motion, tail follow-through, two-bone IK legs; fish undulation).
- Review tools (run via tools/shot.sh): `model_turnaround.gd` (4-view, `close`, `face` options), `model_anim.gd` (16-frame gait sheets), `model_lineup3d.gd` (game-camera lineup + tri table), `lod_check.gd` (LOD tris, animation cost, crowd frame time on SOFTWARE GL only).
- Tests (tests/test_model3d.gd, 926 checks incl. rest of suite): determinism by mesh hash, validity over 120 quad/reptile + 80 bird/fish genomes, symmetry, genome-driven proportions, LOD tiers.

## Measured facts
- Tris per animal: LOD0 ~8.3k, LOD1 ~3.4k, LOD2 ~1.9k (quadruped); fish ~2.7k; rook ~9.4k.
- Animation of 90 quadrupeds: ~1.1 ms/frame (GDScript). 90-animal crowd on llvmpipe (software): ~240 ms/frame — NOT a GPU number; real-hardware frame time is UNMEASURED. No impostors yet.

## Review history (docs/CRITIQUE.md has the full evidence)
Quadruped round 1/2/3 by the independent Keeper: all quarantined (best category scores 6-7, floor 7). Rook: quarantined (static, no skeleton). Fish: not yet submitted. Fixes made after round 3 (not yet re-reviewed): nape/waist smoothing, fur toned down, palette gamut clamped (saturation, no complement accents), species proportions amplified, earless mole, hip/thigh slimming, fish fins/gill, avian wing-splay fix.

## Next (from reviewer's list)
Torso/hip blending (thigh flap), clumped tapering fur strokes with colour variation, forelimb elbow/shoulder rotation, per-species leg/mass variety, walk/turn/attack cycles with eased timing, impostors + real-GPU timing, LOD2 face/ear/tail contrast, rook wing shoulder joint + skeleton + legs, fish/amphibian/arachnid/insect review.

## What "perfecting" a model means (measurable definition, added after user asked to brainstorm it)
1. No tearing under animation: `tools/model_metrics.gd` CPU-skins every vertex of every triangle (edges >0.5% of body length) through walk/run/turn/idle (+attack for quads, hop, flight) for 8 genomes per species. After the reviewer's round-6 audit it reports, per species: max ABSOLUTE edge-length change in body-length units (what you can see), plus ratio stretch and min compression (secondary: dominated by tiny blend-zone edges, so not used as a gate).
   Current abs change (docs/validation/model_metrics.json): rook 0.010, pike 0.007, frog 0.021, spider 0.011, ant 0.024, mole 0.032, hare 0.050, stoat 0.066. Quadruped forelegs/shoulders are the visible weak spot (angular flaps where the leg top pokes out of the body); a smaller leg-top bulge reduced them visually (captures/pose_check2.png) but the numbers barely moved, so the numbers still need work. Ratios: quads 3.4-6.9x / compression to 0.07 (blend zones). tests/test_model3d.gd enforces abs limits (hare 0.07, stoat 0.075, mole 0.045, rook 0.02, pike 0.015, frog 0.03, spider 0.02, ant 0.035): these are set just above the measured values, so they only guarantee "no worse than now".
   Audit caveats from the independent reviewer still open: the measure never detects self-penetration or volume loss; only 8 jittered genomes per species; extreme poses not covered; frame sampling is fixed.
2. Silhouette distinctness: `tools/silhouette_metrics.gd` (run via shot.sh) renders all 15 founders in a fixed-scale side view and reports pairwise 1-IoU. Result in docs/validation/silhouette_metrics.txt: closest pairs frog/toad 0.20 (was 0.01: identical), vole/mole 0.24 (visually distinct by snout/ears/legs/paws, but overlap % undervalues that), next 0.36+. Target for same-plan species is 0.35; frog/toad and vole/mole are BELOW it.
3. Anatomy sanity ranges across random genomes (not yet automated).
4. Genome fidelity: one gene moves only its part (not yet automated).
5. Palette gamut: 400 random genomes, max saturation 0.49, 0 over the 0.62 limit.
6. Real-GPU frame time: still UNMEASURED.
Fixes found via the metric: neck/head skin blends widened, tail swing scaled by tail length (stubs no longer whip), leg skin blend re-centred on the true knee/ankle positions (the blend was off by ~0.15 of leg length).

## Study-driven pass 1 (applied techniques)
Done:
- Quadruped rig: added scapula bones (parent spine2, children = front legs; parent<child preserved by inserting them before the leg bones). The scapula follows ~40% of the limb swing.
- Quadruped gait repertoire: duty factor 0.72 -> 0.52 -> 0.38 and footfall offsets blend walk (lateral sequence) -> trot (diagonal) -> gallop (transverse) with speed.
- Spider duty factor 0.65, insect tripod duty 0.6 (planted legs overlap, as in the notes).
- `Animal3D.pose_global()` computes global poses from local poses; the old code read `Skeleton3D.get_bone_global_pose`, which only updates on a rendered frame (one-frame lag in IK, stale in headless).
- **Correction:** `test_no_mesh_tearing_under_animation` previously read stale global poses in headless, so it compared the rest mesh with itself and could not fail. It now uses `pose_global`. The numeric limits were set from `tools/model_metrics.gd`, which does await frames, and the corrected test passes at those limits.
- New tests: parent index < child for all rigs; hare duty factor falls with speed; paw lifts; stance foot velocity is steady.
Not done / still open:
- Quadruped shoulder still shows a visible flap at gallop (see captures/anim_hare_g0.95.png). Hare tearing 0.055, stoat 0.067 (limit 0.07/0.075), basically unchanged.
- No bounding gait for hare/stoat/squirrel, no spider 7-segment legs, no frog crouch/takeoff phases, no bird hand/ulna fold, no passive ear/tail chains, no per-vertex outline width. Models remain unapproved.
