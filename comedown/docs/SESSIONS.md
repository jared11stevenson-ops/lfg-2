# Session log

The plan for all six sessions was written first (`PLAN.md`). Session 1's "before" was logged at the time; the other entries were written up at the end of the build, from the plan and the commit history.

## Session 1: engine
**Before.** Goal: prove the renderer on a test scene. Risk: radiance cascades in WebGL2 without compute; answer it first.

**During.** Cascades are traced in fragment shaders into atlas slices, four levels, a quarter of the work per frame. Probes resolve to first-order SH. Software rendering only in this container, so every visual check is a still image and frame rate is unknown.

**After.** Deferred path, GI, shadows, occlusion, reflections, fog, TAA and the ink pass all render without GL errors. Open risk: real GPU performance.

## Session 2: the cast
**Before.** No outside models, so characters are sculpted as distance fields and meshed offline. Risk: faces.

**During.** 23 characters and the Belljaw share one skeleton scheme. Masks and strong silhouettes carry the most; bare faces were given heavier brows and simpler planes to suit the ink.

**After.** All bakes pass. Faces read as stylised, not photoreal. That is the ceiling of this method.

## Session 3: the places
**Before.** One connected Basin with five districts and the barrier quay; Bellwether as four separate, smaller places.

**During.** The Basin takes a stage from 0 to 5, so repairs, posters and paint follow the story. The first storm was a red wash; it was rebalanced so teal and amber survive.

**After.** The memorial wall, Hollow Court and the Orchard are the strongest places. A stall that hid the mural was removed.

## Session 4: play
**Before.** Combat, boss, camera, Notice, the connection and the mission runtime.

**During.** The connection is shown by symptoms only. The player never gets a number or a clock.

**After.** Core playable. Faults found later by full-volume runs are listed under Session 6.

## Session 5: six issues
**Before.** Follow section 10 and 11 of the bible beat for beat. Every issue answers the writers' room checklist.

**Continuity ledger**
| Issue | Bellwether | Providence | Promise | What persists |
|---|---|---|---|---|
| 01 | one day | severance, then 11 days | "I've got it." Tuesday on the porch | Kest is dead; Hollis is burned; the guitar is with Adler |
| 02 | one night | an afternoon, 4 days on | "Till it's empty." The chain | Luis loses two fingers; the Slipworks has its jack |
| 03 | six days | most of a week | No jobs until the finding | Ruth ends the money; the Widow has ten dates |
| 04 | one night | an evening | Inspector Tamm | Adler is done with him; two men have one face |
| 05 | one night, ten days owed | an evening | All three calls; the boiler | No apartment; a relay board that works |
| 06 | about two weeks | a night and a morning | Danny's request | A signed statement; a rota with no line for him |

**New canon for the creator to review.** Names and small facts invented here: Kest Arrow and her son, Dov Marrin, Inspector Oriel Tamm, Pim the clerk, Rill, Carrow, the night man, Hollis, Luis Ortega, Mr. Adler, Mrs. Okafor, Mr. Lindqvist, Denise, Dwyer, Ms. Parrish; the pump, the relay board and the rota; the Lantern's older accounts that "do not agree with each other". Nothing explains the connection or the Lantern's face.

## Session 6: proof
**Before.** Play everything with an automated player, then look at it.

**During.** Faults found and fixed: a Shield who had not seen the player crashed the chase; a grabbed enemy knocked out mid-throw froze the player; collectors could spawn inside scenery, able to hit but not be reached; a "caught" flag survived into the next patrol; Issue 04 crashed on a malformed light only when drawn; several cutscene cameras sat inside walls; the hand close-ups were framed in world space, so most of them showed coat.

**After.** See the test list in the README. Not proven here: frame rate on real hardware, how the combat feels in the hand, and how the sound mixes, since this container has no graphics card, no controller and no speakers.
