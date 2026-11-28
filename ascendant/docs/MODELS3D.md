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
1. No tearing under animation: `tools/model_metrics.gd` CPU-skins every vertex through walk/run/turn/idle/(attack, hop, flight) and reports the max triangle-edge stretch (edges >2cm at rest). Enforced in tests/test_model3d.gd with per-model limits.
   Current (docs/validation/model_metrics.json): rook 1.39, pike 1.13, frog 1.35, spider 1.18, ant 1.25; quadruped hare ~2.0, stoat ~2.0, mole ~1.8 (SHOULDER STILL STRETCHES ~2x; known unsolved limit; limit set at 2.2 so it cannot get worse). Before this work: quads up to 3.7-6.2x, rook 2.1x.
2. Silhouette distinctness: `tools/silhouette_metrics.gd` (run via shot.sh) renders all 15 founders in a fixed-scale side view and reports pairwise 1-IoU. Result in docs/validation/silhouette_metrics.txt: closest pairs frog/toad 0.20 (was 0.01: identical), vole/mole 0.24 (visually distinct by snout/ears/legs/paws, but overlap % undervalues that), next 0.36+. Target for same-plan species is 0.35; frog/toad and vole/mole are BELOW it.
3. Anatomy sanity ranges across random genomes (not yet automated).
4. Genome fidelity: one gene moves only its part (not yet automated).
5. Palette gamut: 400 random genomes, max saturation 0.49, 0 over the 0.62 limit.
6. Real-GPU frame time: still UNMEASURED.
Fixes found via the metric: neck/head skin blends widened, tail swing scaled by tail length (stubs no longer whip), leg skin blend re-centred on the true knee/ankle positions (the blend was off by ~0.15 of leg length).
