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
