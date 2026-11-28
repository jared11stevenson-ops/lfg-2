# 3D study notes (research pass) and how each finding is applied
Sources are web search results (mostly practitioner forums, vendor docs, tutorials: informal, not authoritative). Claims below are what the sources said; "APPLY" is my decision.

## 1. Quadruped shoulder rigging
- Animals without clavicles have a free-floating scapula; the common production fix is to give the scapula its own bone, driven by the leg at partial strength (one source: ~half), and to bind the shoulder skin to the scapula (Gnomon quadruped rig workshop, SideFX KineFX scapula component, Blender/Maya forum threads: blenderartists.org quadruped spine/shoulders thread, 80.lv auto-scapula article).
- Ugly shoulder deformation often = the upper-arm bone having influence too far back along the shoulder.
- Automatic weights rarely hold; hand correction and testing in extreme poses is normal.
- APPLY: add a scapula bone per forelimb (parent spine2, child upper-leg). Scapula rotates ~40% of the upper-leg rotation about the same pivot; leg-top weights and nearby torso flank weights bind to the scapula. (My metric-measured worst flaw: shoulder flaps.)

## 2. Topology / edge flow
- Loops should follow deformation; extra loops around joints; shoulder = continuous ring around the deltoid; hip = waist loop splitting into leg loops (polycount/tutorial posts; Gnomon topology workshop).
- APPLY (limited, we use lofts): more stations around joints (done: 20 ring segments, 16 stations) and rings aligned to joint positions (done: blend centred on true knee/ankle). Shoulder blend into torso via scapula (item 1).

## 3. Skinning practice
- Cap influences ~4, prefer 2-3, drop tiny weights; tighten falloff near joints; twist bones for forearm/calf; paint weights in rings to keep volume; corrective bones/shapes only after weights; stress test with extreme poses (Autodesk, Epic MetaHuman skin weights docs, Unity twist correction docs).
- APPLY: keep <=3 influences (true now except torso+scapula needs 3); stress-pose tests exist (tools/model_metrics.gd); twist/corrective bones deferred.

## 4. Animal anatomy
- "Backward knee" on dogs/cats is the ankle (hock); animals are digitigrade/unguligrade. Front leg ~ human arm, main difference is scapula direction (Line of Action articles; Goldfinger "Animal Anatomy for Artists").
- APPLY: elbow points back, stifle (knee) forward, hock back — verified in rest poses (already so); paw structure: pads (done); hock/wrist emphasis (done).

## 5. Gaits (Hildebrand footfall)
- Walk = four-beat lateral sequence (e.g. LH, LF, RH, RF at ~25% offsets), 2-3 feet down; trot = diagonal two-beat (slow trot: all four can be down; fast trot: all four can be off); gallop = one stance + one flight per leg, transverse/rotary by phase-lag sign; duty factor falls with speed (arXiv gallop paper; patent text on trot/walk).
- My previous animation was ONE pattern (diagonal trot) at every speed. APPLY: speed-dependent gait blend walk -> trot -> gallop with proper phase offsets and duty factors.

## 6. Animation principles
- Overlapping action/follow-through: parts move at different rates; heavier parts lag more; tails/ears follow with delay; cat tail whips after a sudden turn (gamedeveloper.com principles articles).
- APPLY: ear bones with spring/lag from head motion; tail lag scaled by mass and tail length (partly done); head stabilisation (done).

## 7. Stylised shading and outlines
- Ramp shading; rim light from normal-vs-view angle; inverted-hull outlines with an outline-width map to avoid strokes around eyes (Unity Toon shader docs, Toon RP, Maxon toon docs).
- Shell+fin fur is the classic real-time fur (Lengyel et al.) but costs fill rate; no source on painterly fur.
- APPLY: outline thinner on hard parts (eyes/claws/nose via vertex alpha); outline width noise on soft parts so the silhouette reads tufted without shell cost.

## 8. Silhouette, shape language, appeal
- Silhouette readability at distance: shade the silhouette solid and test it (done: tools/silhouette_metrics.gd); detail must support the silhouette; shape language (round=friendly, angular=threat) and baby-schema cues (big head/eyes, short limbs) raise appeal (Lorenz; 80.lv, rocketbrush).
- APPLY: slightly larger eyes; head/eye ratios clamped for appeal; predators keep sharper shapes via genome (carniv) in later pass.

## 9. Godot tooling
- Godot 4.3+ SkeletonModifier3D; 4.4 LookAtModifier3D; 4.6 IK returned: TwoBoneIK3D/ChainIK3D (godotengine.org IK article). My own IK works; a later pass could replace it with TwoBoneIK3D to reduce custom code (not verified).

---
# PART 2: deeper study (full-page reads of primary sources). Quality flags: [P] peer-reviewed/primary, [D] official docs, [W] wiki/reference, [F] forum/blog/vendor.
Not readable (HTTP 403/503, so NOT studied): Animation Mentor quadruped tutorial, Blender manual (weight painting/skinning), Britannica locomotion, Project Gutenberg "Artistic Anatomy of Animals". Videos/courses cannot be taken in this environment; everything below is text.

## A. What I got wrong or oversimplified (found by this study)
1. **Godot rule I broke:** `Skeleton3D.set_bone_parent` requires parent index < bone index [D]. My half-applied scapula edit put scapula bones at 21/22 as parents of leg bones 9-20: invalid. Bone order must be parent-first.
2. **One gait for all speeds, all animals.** Real quadrupeds change gait with speed (Hildebrand), duty factor >50% = walk, <50% = run [W]; hares/rabbits "almost exclusively" bound/half-bound with synchronous hindlimbs and alternating forelimbs [P: Carneiro 2021 intro; Hall 2022 discussion]; squirrels use bounds/gallops, almost exclusively asymmetrical gaits [P]; stoats move by bounding with an arched back [W]. A diagonal trot for a stoat or hare is wrong.
3. **Spider gait numbers:** alternating tetrapod confirmed [P: Hao 2019, Grammostola, 3 spiders]: same-side legs two apart move together, diagonals together; duty factor 0.60-0.75 per leg (mean 0.68 hard ground), >=5 legs on ground at all times; cycle 1.55 s at 0.11 m/s; joint ranges are SMALL (10-50 degrees per joint per cycle): femur-patella ~130-90 degrees, others ~170-140 degrees; femur-patella and tibia-metatarsus are hydraulic (no extensor muscle). My spider swings far more than real ones and has no patella joint.
4. **Insects:** alternating tripod, duty ~0.5+; duty factor falls with speed, wave gait (5/6) at slowest, tripod at fastest [F/P mix].
5. **Fish:** amplitude along the body ~0.03 BL at head, median 0.18 BL at tail (up to 0.3), fitted y = 0.05 - 0.13x + 0.28x^2 (x: head 0 -> tail 1), max amplitude from ~90% of body; wavelength 0.75 (eel) - 1.14 (tuna) BL; tail-beat frequency tracks speed (r = 0.95) while amplitude does not [P: Di Santo et al. PNAS 2021, 44 species]. My fish scales amplitude with speed: wrong lever.
6. **Frog jump** [P: Li et al. 2021, Rana dybowskii]: preparation 0.75 s (knee/ankle ~40 degrees, deep crouch), takeoff 0.58 s (hindlimbs extend while forelimbs lift), flight 0.6 s, landing: forelimbs reach forward, "hands-belly-feet slap". Elbow 65-95 degrees at prep. My hop has no forelimb-lead landing.
7. **Rabbit foot posture** [P: Hall 2022]: digitigrade contact (70% of sole length contacts), ankle 66 degrees (dorsiflexion) -> 137 degrees (toe-off), stance 0.40 s walking. Rodent/lagomorph hind foot is long; tibia and tarsal segments are the most elongated hind segments (Britannica via search snippet [W]); forelimbs carry ~60% of weight [F].
8. **Birds** [W/F]: primaries attach to the hand (carpometacarpus), secondaries to the ulna; upstroke partially folds the wing, humerus twists, hand-wing sweeps back; downstroke carries most weight. My wing = one arm blob with all feathers bound to it: wrong chain (humerus-ulna-hand) and no fold.
9. **Gallop classes** [P: arXiv 2503.13716, robot sim]: transverse vs rotary by sign of fore/hind phase lags; flight classes G0 (none) ... G2 (two); pitch swing ~10-20 degrees, roll 4-11 degrees. Useful for body pitch/roll amplitude when galloping.
10. **Scapula** [F/D]: free-floating blade; rigs drive it from the leg at partial strength (~half) and parent the shoulder IK root to it; weights hand-corrected [Houdini KineFX doc, Blender/Maya threads]. Confirmed approach, with the parent<child rule above.

## B. Anatomy facts to build from
- Digitigrade hind "backward knee" = ankle (hock); true knee (stifle) hidden high near body [F]. Plantigrade list on the same source: bears, mice, raccoons, weasels, humans [F]; the rabbit paper shows rabbits behave digitigrade [P].
- Mole [P/F]: short broad humerus, enlarged attachments, second humerus-clavicle articulation, digging by humeral long-axis rotation, shovel hand with extended digits.
- Stoat [W]: near-tube torso, long neck, head well ahead of shoulders, greatest circumference a bit over half the length, tail > 1/3 of body length, short legs, flexible spine.
- Frog [P/W]: long ilium, fused urostyle, elongated tarsals add a lever segment.
- Spider [P]: 7 leg segments (coxa, trochanter, femur, patella, tibia, metatarsus, tarsus); leg 1 or 4 usually longest, leg 3 shortest in 2 of 3 specimens.
- Ant [W]: head, mesosoma (legs), petiole (flexible waist joint), gaster; antenna = long scape + shorter funiculus meeting at an angle.

## C. Tools (Godot 4.7 class reference) [D]
- `Skeleton3D`: bone pose is local; set_bone_pose_rotation is relative to the parent; `set_bone_global_pose` is expensive; parent_idx must be < bone_idx; bone_skin_scale exists (visual thickness only).
- `Skin`: list of inverse bind poses + bone indices (vertex space -> bone space).
- `TwoBoneIK3D` (4.6+, deterministic): settings array (`setting_count`); per index: root/middle/end bone names, target node, pole node, pole direction (+vector), virtual end. `LimitAngularVelocityModifier3D`, `BoneTwistDisperser3D` exist for smoothing/twist. Verdict: my hand-written IK is equivalent for two-bone legs; migrating buys little except less custom code.

## D. What this changes in the plan (the "large pass")
1. Fix bone ordering (scapulae first). Scapula follow ~0.4-0.5 of upper-leg swing.
2. Per-species gait repertoire driven by phenotype: walk (4-beat lateral, duty 0.65) -> trot (diagonal, duty ~0.5) for cursorial generalists; BOUND/half-bound for hare, stoat, squirrel, vole at speed (hind pair synchronous, forelimbs alternate/near-synchronous, spine flexion, suspension); mole/vole mostly walk-trot with sprawl; reptiles/frog separate.
3. Spider: 7-segment legs with patella joint, small joint ranges, duty ~0.68, cycle ~1.5 s at walking pace, leg-length variation by pair.
4. Ant/insect: tripod, duty ~0.5-0.6 decreasing with speed.
5. Fish: quadratic amplitude envelope (0.03 -> 0.18 BL), wavelength ~0.75-1.1 BL, frequency (not amplitude) scales with speed.
6. Frog: crouch (0.75) -> takeoff (0.58, forelimb lift) -> flight (0.6) -> forelimb-first landing absorb; hind knee/ankle 40 -> ~170 degrees.
7. Bird: humerus-ulna-hand chain; secondaries on ulna, primaries on hand; upstroke fold + hand sweep; downstroke weight support.
8. Body proportions per species checked against facts above (stoat tube torso, tail > 1/3 length; hare long tibia/tarsus; mole broad humerus/shovel hand and rotation).
9. Skinning: <=3 influences, ring-wise weights, smooth falloff at joints; twist handled by bone chain not blending.
10. Keep measuring: tearing metric, silhouette metric; add foot-slip metric (stance foot should not slide) and a gait-duty verification test.

---
# Part 3 — Primary-source reading (PDFs extracted with local `pdftotext`)

Quality flags: [P] primary text read in full/part by me; [S] secondary summary by a subagent; [X] could not read.

## Source status
- [P] Hecker et al., *Real-time Motion Retargeting to Highly Varied User-Created Morphologies* (Spore, SIGGRAPH 2008).
- [P] Kavan, *SIGGRAPH 2014 Skinning course, Part I: Direct Skinning Methods* (first ~60%; weight-design part II not in this file).
- [P-partial] Kavan et al., *Skinning with Dual Quaternions* (grepped, not read in full).
- [P-partial] Alqaham et al., *16 Ways to Gallop* (abstract/intro only).
- [S] SIGGRAPH HyperGraph pages for Lasseter (5 of ~11); ASW Academy toon-line lecture (outline only); Pressbooks appendicular skeleton chapter; Muybridge via archive.org OCR summary; 3 Blender Artists threads.
- [X] Blender manual (GitHub paths 404), Reddit (tool blocks it), Polycount/CG Cookie (403), Lasseter PDF (404), Xrd shading PDF (503), Gutenberg (503). Blender weight-paint tools remain UNSTUDIED.

## A. Spore animation (Hecker) — most relevant to procedural animals
- Morphology-independent animation: author in a generalized space, specialize per body. Movement modes: rest-relative, limb-length scaling, creature-size scaling, ground-relative (0=rest height, 1=ground), target-relative.
- **Gait = duty factor + per-foot step-trigger offset per leg group.** Legs clustered into groups of roughly equal length; group length ratios approximated by small rational numbers set relative cycle frequency. Speed maps to gait parameters via authored tables for 1–6 feet, procedurally generated for >=7 feet. Foot flight arc is a normalized path scaled by leg length. Hips translate/rotate as feet move. Different leg groups can be in different gait styles at once.
- **Particle IK:** skeleton as 3-DOF particles with 1-DOF length constraints, SHAKE/Jakobsen-style nonlinear length correction, soft constraints allowed to stretch/compress. Two phases: spine first, limbs second. Aim preconditioner (rotate+scale limb toward goal before iterating) is what gives natural poses. They tried CCD, Jacobian, constrained dynamics and found them slower and harder to tune. Spine uses splines between IK branch points plus anti-buckling toward rest pose. Limbs may compress to 10% in the spine phase; reconstruction clamps stretch to 10%/120%.
- **Jiggles:** parts not driven by IK get highly damped passive secondary motion that never feeds back into keyed motion (their first version, which did feed back, hurt animators' work).
- Cost: ~0.2 ms/frame for 25 bodies (2008 CPU). Pass rate ~90% on stochastic test grid of creatures x animations — a model for my own test grid.
- Lessons: semantic info from a human beats algorithmic discovery; generalization needs a validation grid across many morphologies; "branching" per morphology is a last resort.
- **Applicable to me:** (1) replace the single diagonal trot with duty-factor + phase-offset gaits per leg group; (2) feet planted during stance (no slip) as a test; (3) spine bends before limbs; (4) passive jiggle for ears/tails that does not feed back; (5) a creature x animation validation grid.

## B. Skinning theory (Kavan)
- LBS: v' = sum_j w_j T_j v. Weights >=0, sum to 1; GPU norm is <=4 influences/vertex. Rigid (1-influence) skinning is the old alternative.
- Candy-wrapper: blending rotations linearly is not a rotation; 0.5*I + 0.5*Rz(180) is a rank-1 projection that collapses an edge loop to a point. **Cannot be fixed by weight painting** — only by more parameters, nonlinear blending, or extra bones/correctives.
- Dual quaternion skinning (DQS): blend unit dual quaternions linearly then normalize; must pick consistent sign (double cover). Eliminates candy-wrapper; no explicit centre of rotation. **Limits:** cannot represent non-uniform scale/shear (workaround: rescale rest pose first, then DQS); **bulging on bend** (reduces to spherical blending about the joint); not a true manifold average (minor).
- Fixes: Maya blends LBS+DQS but any LBS re-introduces candy-wrapper; swing-twist deformer (LBS for swing, SLERP for twist) avoids both; stretchable/twistable bones via endpoint weight; spline/OCD deformers; example-based (MWE, animation space).
- **Applicable to me:** Godot's skinning is LBS. For limbs I should (a) keep bend joints modest in angle, (b) add twist-distribution by splitting a long segment's weights along its length across 2–3 bones where twist matters (wings, forelimbs), (c) never expect weights alone to fix twist collapse, (d) keep ≤4 influences.

## C. Lasseter principles via HyperGraph [S]
- Squash/stretch preserves volume; stretch along motion; rigid parts don't deform.
- Heavier parts lag farther and stop slower (follow-through); overlap starts the next action before the last ends; secondary action stays subordinate to primary.
- Anticipation precedes action and signals weight. Timing (spacing) conveys mass.
- Directly mappable: tails/ears as lagged damped chains with per-joint stiffness; anticipation crouch before bound/jump/strike.

## D. Toon outline (ASW) [S, outline only]
- Inverted hull; per-vertex width via vertex-colour alpha (0.5 default; 0 = none, 1 = double); depth offset in vertex colour to hide interior lines; separate smoothed normal set for outlines when lighting normals are hard/spherised; width must scale with distance*tan(FOV/2) for constant on-screen weight; gaps in creases closed by ~0 width verts; no line at mesh intersections.
- My `ink_outline.gdshader` has constant world width and no per-vertex control: concrete gap.

## E. Anatomy (Pressbooks, [S]) and gaits
- Mammal pectoral girdle: scapula with spine, clavicle often reduced; girdle connects to trunk only via muscle sling => scapula slides, which is why shoulders need a scapula bone driven partially by the humerus. Pelvis fused, acetabulum lateral. Limb = stylopod / zeugopod / autopod. Calcaneal lever lengthens ankle extensors; olecranon lever for elbow extension. Birds: fused carpometacarpus, furcula, reduced fibula, fused tarsometatarsus, crouched stance. Frogs: elongated ilium for jump muscles. The chapter has NO plantigrade/digitigrade/unguligrade content — those stay from Part 1.
- Muybridge [S-OCR]: walk order is invariant (hind, fore on same side, then other hind, fore); trot is diagonal pairs with two suspensions; canter/gallop spring from a fore foot; dog gallop is rotary with two suspensions. Numeric figures in the summary conflict with the verbatim text, so not used.
- 16 Ways to Gallop [P-partial]: transverse vs rotary footfall sequences show no energetic difference; number of flight phases matters (none best at low speed, two best at high speed). So a speed-dependent suspension phase is justified.

## F. Rigging practice from forums [S, 2010–2014, Blender 2.4–2.6]
- Experienced voices (Cessen, K_Horseman, kastoria, GordGoodwin): shoulder is three problems — pivot placement, scapula following, deltoid deformation. Auto weights rarely work unaltered; remove upper-arm influence from torso and test by dropping the arm. Loops should wrap around the limb root, not run straight down. IK target must not be a child of its own chain. Test by posing extreme shoulders/hips.
- Disagreement on rest pose and shape-keys vs bones is unresolved in the threads.

## Gaps (honest)
Blender manual/weight tools, Reddit, Polycount, Xrd shading model, DQS paper body, Lasseter paper body, Part II of the skinning course (weights), and any real hands-on modelling in a DCC. I have read about rigging; I have not practised it in Blender, and I will not claim that I have.

## Plan for the model pass (not started)
1. Fix bone ordering rule (parent index < child) before any scapula work; add a test.
2. Quadruped: scapula bone driven ~0.4–0.5 by upper leg; duty-factor gaits (walk ~0.6–0.75, trot 0.5, gallop <0.4) with speed-driven selection; feet planted in stance; foot-slip test.
3. Spider: 8 legs, alternating tetrapod, duty ~0.65, more segments, small joint ranges. Ant: tripod.
4. Fish: amplitude envelope growing toward the tail; frequency scales with speed. Frog: crouch / takeoff / flight / forelimb landing. Bird: humerus-ulna-hand chain with fold on upstroke.
5. Ears/tails: passive damped chains that do not feed back.
6. Outline shader: per-vertex width + distance/FOV compensation.
7. Re-run all metrics; resubmit to the Keeper; nothing 3D ships until approved.
