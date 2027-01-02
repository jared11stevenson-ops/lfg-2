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

## Session 7: combat
**Before.** What is weak, from reading the code: one three-punch string that always plays in the same order; one heavy; no way to defend except dodging; a grab that is only a throw; enemies that never defend, wait in a loose ring and swing one hit at a time; punches that slide or fall short because the lunge ignores distance; one global freeze for every hit; no use of walls or dropped weapons, although the bible says he "fights dirty, uses terrain, learns by losing".

**Plan**
1. **Offence:** light strings that branch into heavies, a charged haymaker, sprint attacks, strikes that close the exact distance to the target.
2. **Defence:** a guard, a timed parry, attacks that must be dodged, and damage you can win back by hitting straight back.
3. **Close work:** a clinch with knees, a headbutt, throws and a human shield; disarms; pipes you can pick up until they bend.
4. **Terrain:** bodies hit walls and each other; finishers use the nearest wall.
5. **Enemies:** posture that breaks, guards, two-hit strings, flanking, fair off-screen attacks, morale.
6. **Readability:** target state, off-screen warnings, two telegraph shapes (guardable and not), lock-on, a camera that keeps the fight in frame.
7. **Practice:** a fight-practice mode from the title screen.

**Canon limits.** No killing blows shown, no gore, no supernatural strikes. The Belljaw is still survived, not killed. Slow motion stays "rapid spatial reading". Nothing is signalled by colour alone.

**Measure.** Run the same fight with a player who only mashes and one who defends, before and after. Mashing should get worse and skill should pay.

**During.** The mechanics went in as data (`src/game/moves.js`) and one rules module (`src/game/combat.js`). A check per mechanic found what the duels hid: a held guard cancelled its own shove; a guard pressed during a swing was dropped; a tapped guard fell one frame before contact; quick presses skipped a step in the string. Drawn frames found the rest: the hit flash turned men into white cut-outs, his own back hid the man he was fighting, and the target bar and the off-screen arrows never appeared.

Older faults found on the way and fixed: replaying Issue 01 after finishing it left him unable to hit the Belljaw; route finding compared 32-bit costs with 64-bit ones and gave up on some long routes (6 of 39 random ones, now 0 of 299; worst search 139 ms, now 10 ms); the title text sat on the logo on phones held sideways.

**After.** Average health lost per fight, automated players, normal difficulty:

| Fight | Mashing, old | Skilled, old | Mashing, new | Skilled, new |
|---|---|---|---|---|
| Two breakers and a hook | 6 | 0 | 33 | 9 |
| Carrow, breaker, hook | not measured | not measured | 110 (lost 1 of 8) | 26 |
| Five, one with a rivet gun | not measured | not measured | 103 (lost 1 of 8) | 62 |

These totals can pass 100 because lost health can be won back. A player who only dodges still takes nothing from the three-man fight, on a machine's timing; people will not dodge that well, but it is the first thing to watch when somebody plays.

Not proven here: how it feels in the hand, how it sounds, and frame rate. There is still no graphics card, controller or speaker in this container.

## Session 8: the new opening

**Before.** The creator replaced the opening and said their direction overrides the bible. The change list is in `docs/CANON.md`.

**Plan**
1. New places and people: the trailer, the park with its commuter lot and scrap yard, Gram, Dutch.
2. New scenes for Issue 01: trailer, theft and sale, the stranger, the floor, waking as Nobody.
3. A mechanic for the theft that fits Eddie: no fighting, he can only be quiet.
4. Carry it through: every later scene that used the apartment, treated the dealer as a friend, or assumed Eddie knew Providence.
5. Revise the bible to V1.1.

**During**
- The theft: a torch to stay out of, then hold to work and let go to be quiet. How loud he may be depends on how close the attendant is. Three vehicles, each somebody's, and later scenes remember which.
- The trailer replaces the apartment in every issue. A Bellwether day can now include Gram's refill.
- A "Way home" line sits under the objective in Providence and changes with the story.
- Faults found by looking at it: seated characters were lifted onto their chairs' collision boxes; Eddie could stay see-through in a scripted shot if the play camera had just been close (older fault, every issue); and the on-screen meter for bearing a weight and pulling in time had never been visible at all (older fault, live since Session 6). A test that presses real keys caught the last one, because the automated player never needed to see the meter.

**After.** See the test list in the commit. Not proven here: feel, sound, frame rate.

## Session 9: one hour is one year

**Before.** New direction from the creator: an hour at home is a year on Alter Earth; gear, armor, weapons and gadgets there; at home, Gram and the fix, with the consequences of being an addict; the only superhero on a corrupt world; an assistant that locates crime; relationships of the player's choosing in both worlds, though at home he is a lowlife nobody.

**Plan**
1. *Time.* Two clocks in the save. An errand at home costs an hour, which costs a year there. A month there costs five minutes here. Issue 01's "eleven days" becomes eleven hours and eleven years. Mara and Danny get older models, picked by the year. Danny was a baby on the stair, so he is still twelve when he asks his question.
2. *Home.* Three things pull at each hour: Gram, money, the need. Going without is always possible, always costs something, and is never a dead end.
3. *Gear.* Weapon, armor, gadget. Real effects in the fight rules and visible on him. Bought with marks at a bell loft.
4. *SEXTON.* A voice in the mask that finds crime, briefs him on the years he missed, and is dry about it.
5. *Relationships.* Three people in each world, all adults. Any of them can say no. Danny is never one of them, at any age.

**Limits kept.** No dose, method, sourcing or price guidance for a real drug, and no attractive picture of using. No new powers: gear is equipment. No sexual content.

**During**
- The clock lives in one file. Scenes ask for their hour; it never runs backwards. All six issues were moved onto it, which changed Danny to a baby on the first night, Kest's funeral to the year the lower stair was drained, and the hearing to a twenty-four-year-old file.
- Changed from the plan: four people on Alter Earth instead of three, and the bell loft became a bench near where he wakes, so gear is never a walk away.
- Faults found by testing: an equipped baton was dropped in the street after five calm seconds; the first patrol's bench had two overlapping prompts and the wrong one won, which would have stopped every new player; the off-screen gunner warning could crash before the first frame.
- Faults found by looking: two new characters had no forearms, Mara looked older at 38 than at 60, the mantle was on backwards, SEXTON's strip sat under the tips.
- Tuning: the fix rises from $20 to $92 and does less each time; a neglected body now has a consequence (he collapses, and somebody goes through his pockets); the baton and hammer were brought down to near the fists.

**After.** 37 combat checks, 18 checks of the new systems, full campaigns with several sets of choices, start-up, practice, theft, old saves, and both lives through real keys. Not proven here: feel, sound, frame rate, or the claude.ai page itself.

## Session 10: the look

**Before.** "Continue towards triple aaa quality." Looked at the game cold, at high quality. The systems are ahead of the picture. Worst first:

1. Clothes read as clay: no weave, no folds, blotches, sleeves that look stuck on.
2. Soft furniture is a bevelled box with a weave fifteen millimetres wide.
3. Fighters sink into the street at night. Nothing separates them from it.
4. The trailer is the first thing anyone sees, and its window looks out on a grey block.
5. Character files do not load for anybody on a public link, so the game cannot be shown to anyone.

**Plan**
1. *Surfaces.* Cloth with real weave scale, folds that follow the limb and deepen where a joint bends, seams. Skin and hair to match.
2. *Sculpt.* Finer bake, set-in sleeves, folds cut into the form. Every character rebaked.
3. *Sets.* Soft shapes for soft things; dress the trailer and its view.
4. *Light.* Separation for people, cooler night, warmer lamps.
5. *Delivery.* Characters packed smaller and in a form a public link can load.
6. Look again at the same shots, run every test, update the live game.

**During.**
- Cloth folds are worked out in the bind pose from where a point sits on the limb, tighten where a joint bends, and turn with the body. Mirrored folds met in a V down every chest until the torso stopped being mirrored.
- The opening says it is Sunday night but was lit like noon. It is now night: her lamp, one bare bulb, the television.
- `geo.js` has `cushion`, `drape` and `curve`. The trailer went from 6,500 triangles to 61,000, all of it furniture and forty years of things.
- Street night was brown soup. Moonlight is cool now, lamps are warm, fog is thinner, and people carry a rim of sky light.
- Rust, stains and streaks moved from the tiling textures into world space, so they no longer repeat.
- The freight yard has a skyline, a bank, a water tower and poles.
- Balloons choose the spot that hides least of a face. SEXTON moves to the lower bar during scenes.
- Characters are script modules in `src/cast/`: `tools/bakeall.sh` bakes to `tools/baked/` (not committed), packs and checks. 19.2 MB became 10.7 MB. Every byte checked against the bake; positions are within a tenth of a millimetre.

**After.** Combat 37 of 37, life 18 of 18, three full campaigns, start-up, practice, theft, old saves, home days, both lives. Frame time against the last version, on a processor with no graphics card: the street the same within noise; the trailer close-up about half as slow again, from its lamps and furniture, not the cloth. Not proven here: frame rate on a real card, feel, sound, or that a public link loads (the file type that blocked it is gone).

**Still short of the bar.** Faces are the weakest thing on screen: mouths barely shape words and eyes do not settle on things. Hair is clumps. Ruth's kitchen and the street at home still use hard boxes for soft things.

## Session 11: hands and ink

**Before.** "Better controls, more esthetically pleasing as well." Went through every device. Faults, worst first: a browser that refuses to capture the mouse leaves no way to turn the camera; heavy attack is on K, out of reach of a hand on the mouse; a gamepad cannot work the menus, its sticks jump at the edge of the dead zone, and one button both uses things and slows time; no key can be changed; touch has no visible stick and eleven word buttons at once; prompts sit at the bottom of the screen, away from the thing they are about. To look at: flat dark boxes with a red stripe, next to that cover.

**Plan**
1. *Input.* Changeable keys and buttons, round dead zones with a curve, mouse without capture, heavy by the left hand, rumble, run as hold or press.
2. *Response.* Quicker starts, stops and turns; a dodge pressed a moment early still counts; the thing he is facing is the thing he uses; the camera comes round by itself for people who do not steer it.
3. *Face.* One printed world: bone paper, ink line, oxblood. Real button pictures for the device in use. Prompts on the thing itself. Menus that a pad can work. Settings in four tabs.
4. *Proof.* A test for each control fault above, then everything else again.

**During.** Button names became tokens (`‹use›`) that turn into a picture of the real key, pad button or touch icon wherever text is drawn. All defaults live at the top of `src/game/input.js`. Heavy moved from K alone to F and K; take hold moved from F to V. Pad: use is A when something is in reach and nobody is fighting, and right on the cross otherwise; RB only slows time now.

**Found on the way.** A question put its highlight back on the first answer if the computer was slow and the player had already moved it. On touch, pulling with other people had no button. SEXTON could sit on top of the "Way home" line. All fixed.

**After.** `tests/controls.cjs` covers pad, mouse with capture refused, changed keys and touch. Combat, life, the whole volume three ways, start-up, practice, theft, old saves, both lives and sixty days at home were run again.

**Still short of the bar.** How it feels in the hand is untested: no real pad, phone or frame rate here. Faces, hair and the kitchen are where session 10 left them.

## Session 12: the other way of asking

**Before.** "Take inspiration from the ps2 punisher games for the alter earth gameplay." Checked the 2005 game first. What it was known for: questioning men by keeping pressure inside a band, special frightening places to do it in, guns in both hands, men used as shields, one-button quick takedowns, a rage meter that turns the picture black and white, clearing buildings room by room, style points that reward variety, and medals. None of its characters, places, names or art are used here.

What Alter Earth had: street fights and errands. A man in a hold broke free in under three seconds and had nothing to say. Gunners dropped nothing. Nobody was ever unaware of him. There was no indoors.

**Rules.** Nobody does not kill, and the game never asks him to. Questioning is fear and nerve, never gore: nothing is cut, burned or broken, and the men keep their dignity better than they expect to. A man who passes out is a failure and costs something. Everything shown by colour is also shown by shape, word or sound. No new powers: rage is temper.

**Plan**
1. *Street.* Questioning from any hold; walls, drops and named places change it. Rivet guns taken from gunners, one or two. Men as shields who stay shields. Quiet takedowns on men who have not seen him. Seeing red.
2. *Indoors.* Three buildings cleared room by room: men who stand, talk and patrol; doors opened quietly or kicked in; a lieutenant; a safe; an official when three proofs have made a name.
3. *Why.* A questioned man gives up something real: an address, a room, a combination, a friend. Each raid is a proof. Being feared helps him and costs him.
4. *Score.* Points for variety, lost when hit. A card at the end, three medals, buildings replayable from Fight practice.
5. *Proof.* A check for every rule, the bot taught to use all of it, everything else again.

**During.** Questioning lives in `src/game/street.js`, with the rage, the rivet guns, the takedowns and the points. The buildings are laid out as rooms and doors in `src/world/raidhouse.js`; walls and openings come from that plan, so a room can be moved by changing four numbers. The night itself is `src/story/raid.js`: who stands where, who has the key, what they say. Points: the same trick twice running is worth less each time; being hit puts the multiplier back to one. Medals start at 1,500, 3,500 and 5,200.

**Found on the way.** One serious and old: the page at the end of every issue was invisible. A person finishing Issue 01 got a black screen and no way on. The automated player skipped that page, so every "finished campaign" in the sessions above hid it. Fixed in the live version the same hour. `tests/pages.cjs` now ends three issues with a real click and a real key, and `hands=1` makes the automated player read every line and press only buttons that are truly on the screen. The new score card had the same fault.

Also: men woken behind a shut door stood against it for ever; they now walk to it and open it.

**Invented here, for the creator to keep or cut.** Nobody does not kill. Hask, Brill and Usher Vane. The three buildings and all the talk in them. The eel rail. A verdict made out to "Nobody", dated before Eddie was born.

**After.** Combat 58 of 58. Buildings 12 checks in each of the three, including one that hunts for corners he could be knocked into and not walk out of (it found four, all closed). The whole volume three ways with real buttons. Issue endings, controls, life, practice, theft, old saves, start-up, both lives and sixty days at home were run again. Medal scores are set from the automated player, which mashes its way to bronze; nobody has yet earned gold by hand.

**Still short of the bar.** Feel, sound, real frame rate and a real pad are untested here. The buildings have the heaviest lighting in the game after the trailer. Faces and hair are where session 10 left them.

## Session 13: a street that goes on without him

**Before.** "After take inspiration from dcuo specifically their city encounters, missions, and loot system then do a large polishing pass." Checked DC Universe Online first. What is borrowed is structure: streets where people are already fighting when you get there; named bounties; missions that run street, then hideout, then boss, and close on a comic strip; drops with tiers and sets; taking unwanted things apart for parts; a choice from a picker instead of only luck; looks that stay yours once found. None of its characters, places, names or art are used, and nothing here is ever for sale for money.

What Alter Earth has now: two calls at a time and nothing in between. The street between calls is scenery. Gear is twelve things in a shop, all seen by the second visit. A building begins with an address and ends with a score.

**Rules.** Everything dropped was somebody's. Things are made, mended and named by people there; no magic, no new powers. Tiers are shown by pips and a word as well as colour. Luck never decides whether a fight can be won. A missed encounter is not a punishment. He can only carry one of each.

**Plan**
1. *Finds.* Drops on the street and in buildings; four tiers; traits; four makers with a bonus for wearing two or three of theirs; a fourth slot for small things people gave him; parts from what he takes apart, spent on making a thing better; looks and coat dyes kept for good; a proper screen for it all.
2. *Streets.* Crews already in a fight that he can join; men standing on corners who have not seen him; named bounties; a lamplighter's round against the clock; lost things that belong to sets. Crates that break.
3. *Cases.* A count to fill in the street, a building that is emptier the better that went, a chief with stages and floor he has to keep off, a comic strip made of pictures from the night, a choice of three finds.
4. *Polish.* Faces and hair, the kitchen, the street at home, words that overlap, whatever the look at every screen turns up.
5. *Proof.* A check for each rule, the whole volume with real buttons, everything else again.

**During.** Built in the planned order. New files: `src/game/loot.js` (finds), `src/game/city.js` (crates, places about to be hit, chiefs in stages), `src/story/streets.js` (what goes on between calls), `src/game/face.js` (mouths, brows, eyes), `src/world/hometown.js` (Ruth's kitchen, cars, houses, trees). The whole cast was sculpted again with finer heads, thinner hair and one clean sheet of lips.

**Found and fixed**
- Men on a corner stood in a ring facing each other, so the hint to come from behind was never true. They now look one way.
- Two calls off the same side of the screen printed their names on top of each other.
- The camera under the van sat inside the car next to it once the cars had a real shape. It now looks out from under that car.
- Skin shone like plastic on darker faces. It now has a broad sheen and a faint one.
- A closed mouth was a dark slot. It is now a line with lips round it.
- Balloons could cover the target bar, the case counter and messages.
- A ragged edge on both braided rugs.
- A wanted man who had noticed him never gave up, and would follow him across the whole city. The first check for this switched him off by hand and so hid it. He now turns back after about twenty-six metres, goes home and gets his breath back.
- Two building checks knocked everybody out in one go; a chief with stages no longer allows that. The checks were changed, not the chief.

**Invented, for the author to keep or cut.** The five wanted names and their lines; the four makers; every named find; the three cases and their names; the three sets of lost things, including a page of the Courier with a man in it who looks like Eddie; coat dyes; Ruth having painted her own cupboards; the water tower that has lost the town's name.

**After.** Twenty-six new checks for streets, finds, chiefs and cases (`?streets=1`, parts a, b, c). Combat 58, buildings 36, life 18, controls 51, practice 8, start-up 7, issue endings 3, old saves 2, theft, both lives and sixty days at home all pass. Three full campaigns with real buttons run to the end. Not known from here: frame rate on a real graphics card, how any of it feels in the hands, what it sounds like.

---

# Session 14: One Hundred Issues

**Direction (from the user, overrides the bible):** Issue 01 is the tutorial and the backstory. From Issue 02 to the ending the player's own actions tell the story. One hundred issues, each three to six missions long. Hundreds of side quests. Each issue must produce an actual comic made from what the player did.

## Before

- Six issues exist, joined by days at home and patrols. Issues 02 to 06 are scripted; a handful of flags change a line here and there.
- The campaign knows nothing about the people he has met. A rescued person is forgotten when the street unloads.
- The page that closes an issue is a few screenshots of whatever the game camera was doing, usually the back of his head.

## Rules for this session

1. **One week.** The book opens on a Sunday night and closes on the next. 168 hours at home, 168 years over there. Every issue costs an hour or two.
2. **Nobody is forgotten.** Whoever he saves, fails, beats, lets go or walks past goes into a book of people with a name, a birth year and a reason. Years later they come back, older, or their children do, and say why.
3. **Three to six missions, always.** The player decides how many: after two, the last one is open, and he can go now or answer something else first. A sixth is always the last.
4. **Ignoring something is a decision.** A story he walks past twice goes on without him, and there is a different issue about what it turned into.
5. **The comic is evidence.** Every panel is a moment that happened, staged again from the real positions with a better camera. Every balloon was said. Every caption is true. Nothing is drawn that the player did not do.
6. **Be honest about the writing.** What is by hand and what is assembled from parts is counted and reported.
7. Kept from before: he does not kill; no child is harmed; the fix is never named, shown or explained; Leon, the mask's first owner and SEXTON's maker stay open questions.

## Plan

| Part | What | File |
|---|---|---|
| Memory | people, ages, grudges, debts | `story/folk.js` |
| Shapes | the kinds of things a mission can be, both worlds | `story/shapes.js`, `story/home2.js` |
| Tales | stories by hand, each with sequels that depend on how he left it | `story/tales.js` |
| Echoes | stories built out of his own record | `story/echoes.js` |
| Sides | side quests by hand, and a builder | `story/sides.js` |
| Turns | the fixed points in the calendar, and Issue 100 | `story/turns.js` |
| Book | picks, offers, counts, remembers, saves | `story/book.js` |
| Comic | recorder, restaging, inking, pages, long box | `game/comic.js`, `game/pages.js` |

## During

Built in the order above. Also new: `story/home2.js` (thirty-six small jobs in Bellwether), `story/hearts2.js` (four people to love later in the century), `game/reader.js` and `game/shelf.js` (reading a finished issue, the long box, saving a copy), `story/save.js` (old saves are carried over).

**What is by hand and what is not**

| | Count |
|---|---|
| Issues written as fixed scenes | 12 (01, 04, 07, 12, 16, 19, 30, 42, 55, 70, 85, 100) |
| Stories by hand | 27, with 62 follow-ups between them |
| Returns, written once and filled in from his record | 18 |
| Side quests by hand | 58 there, 36 at home |
| Everything else | put together from written parts |

Over sixty simulated books, one playthrough sees about 45 to 55 different stories in its 88 free issues. No story was offered more than three times.

**Found and fixed**
- Control never came back after a building; the book stopped there.
- Calls got harder with the issue number and, by the fifties, one could not be done at all. They now stop getting harder at the level the old sixth issue had.
- Closing the game half way through an issue and opening it again offered the same story a second time.
- Two people in a search could stand inside each other.
- Two panels in a row could be drawn from the same place.
- Errands at home came up in the same order in every playthrough. Each book now has its own order.
- Fog took the blacks out of the pictures. The inker puts them back.
- Two style names clashed, and the ledger's progress bars broke the comic reader.

**Invented, for the author to keep or cut.** Listed on page 30 of the bible, V1.5: the one-week calendar, when Mara and Danny die, the six fixed nights, the endings, every story title and new name.

## After

New checks: `tests/stories.cjs` plays every handwritten mission once; `tests/endings.cjs` takes each last choice with each kind of life behind it; `tests/book.cjs` plays stretches of the book; `tests/resume.cjs` closes the page in the middle of an issue; `tests/reader.cjs`, `tests/letgo.cjs`, `tests/comic.cjs`. Every older check still passes. The book has been played in stretches, not in one sitting from 01 to 100. Not known from here: how long the whole thing takes a person, frame rate on a real graphics card, how it feels, what it sounds like.

# Session 15: The Live Game Catches Up With Its Comic

## Before

Asked for: keep going towards the standard. The comic the game prints had become better looking than the game it was printed from, and the sound had not been touched since the second session. Plan: bring the comic's blacks, shadow shapes and dots into live play; turn finishers into panels; replace the sound; let the game find out how fast the machine is; fix what had been seen and not fixed.

## During

**Picture**
- A print stage at the end of the frame (`FINAL_FS`). The exposure pass now also measures the dark and light ends of the picture, so fog no longer lifts the blacks. Shadows get an edge and a dot. One slider in Settings; the comic turns it off because it does its own.
- `game/splash.js`: a finisher becomes a panel for a third of a second, with gutters and the same word that will be printed in the comic. Knockouts, throws and catches get a smaller word. It can be turned off.
- Gram was falling through her chair several times a second, and had been since seats were added. Gravity now leaves seated people alone.
- Eight family photographs, drawn in the book's own line, replace the ovals on Gram's wall.
- Balloons took the jaw for the middle of the face. They now keep off the eyes.
- Missions without a closing line said "Done." They now have one.

**Sound** (`src/audio/`)
- `inst.js`: ten instruments and about thirty-five noises rendered from small physical models in about two and a half seconds, a slice at a time, while the title is up.
- `songs.js`: nine pieces and four stings, written out. One idea runs through them: a five-note fall, A G F E D. In Providence the horns finish it. At home the guitar stops one note short, every time, for a hundred issues. It finishes on the last page only if things went well.
- `audio.js`: parts join as a fight gets worse; music steps back for speech and heavy blows; three rooms to echo in; far things are duller; weather and distant life in both worlds.

**Speed** (`src/perf.js`)
- A third-of-a-second test on the first visit picks the picture quality. Ultra is never picked for anyone. If it is still slow, the next visit is simpler, unless the player chose the quality. Settings has a plain readout that can be copied.
- The automatic resolution ignored any frame slower than a quarter of a second, so the slowest machines were never helped.

**Walking map**
- 154 places where the map ran straight off or up a ledge too high to step. Found because one automated player in a hundred got stuck. `tests/nav.cjs` now walks every pair of squares in the city.

## After

Sound was checked by measurement only: every instrument within a few cents of its note, no clipping, fights between -14 and -17 dB, quiet pieces between -20 and -26 dB, and no more than about a fifth of a fight's energy below 80 Hz, where small speakers cannot follow. Nobody has listened to it. The speed test's thresholds are estimates; only a software renderer was available. `tests/sound.cjs` writes any piece or noise to a file.

`tests/lives.cjs` had fallen behind the new book: it never turned past the title card, started a day without saying which issue came next, and expected the old calendar. It is up to date again, and can be run in halves (`home`, `there`, `phone`).

Bringing that check up to date showed two faults no measurement had caught: the "Where?" list ran off the screen at eight choices, and the place title sat on the meters at home. Both fixed. `tests/lists.cjs` measures long lists on five screen sizes.

# Session 16: who Leon is, and the endings the player writes

## Before

Direction: the dealer moves between realities and years and places people by what a reality needs. Alter Earth's government is corrupt and was done to it; Eddie's world is free, so what he did wrong was his own choice. The player writes the ending: die as either man, save Alter Earth, or save it and then go on to make Eddie's life better.

Plan: say it once, late, in Leon's own mouth, after the player has had a chance to notice him. Make each ending something the player does, never a roll of the dice, and always warned about first.

## During

- `story/ending.js`: Leon's sightings (six issues, SEXTON has no entry for him), the truth at the air pump (two names, or Issue 50), what saving the city takes, the offer, the last night (`Read It Out`), both deaths, and the scene after them.
- `story/mine.js`: the book after that one. Six issues across thirty-one days with no other world, then open days. A slip costs him, and does not end it.
- Falls count. `Game.carriers()` is how many people would still come for him tonight: two, one more in the first issues, one more once he has built something, two more on softer fights. It is on the screen and SEXTON says it. At none, the next fall is the end.
- Collapses at home count: two warnings in plain words, then the end. Eating back to 70 or eight nights without clears them. Going out at 17 or less is asked twice.
- A copy of the save is kept at the start of every issue. After a death the title offers that night again; "Death is final" in Settings takes the offer away. The comic of a death is kept next to the issue it ended.
- The ledger lists what it would take, once Leon has said.
- One line of Leon's in Issue 01 would have been a lie. He does not lie. Changed.

Found on the way
- `refill` in `book.js`: a comment had swallowed the code after it, so offers from people who had died since were never withdrawn. Fixed.
- "Light the round" and the bench could sit exactly on top of something a mission needed, and always won the button. Both now give way. Checked in `tests/combat.js`.
- The check for routes picked sixty squares at random and failed now and then. It now walks the whole map: 0.5% is closed off, and every mission spot can be reached.

Invented here, and listed on page 33 of the bible: Leon's reasons and the eleven before Eddie, the numbers, the charter, Speaker Cassian Vell, the vote with lamps, the thirty-one days.

## After

`tests/ends.cjs` plays all of it: 13 parts. `tests/ends-ui.cjs` checks the title, going back, the ledger and the count on a desk and a phone. Combat, streets, raids, stories, book stretches, home, old saves, resume, reader, lists, controls and start-up all pass. The touch drag check failed once with two other suites running and passed alone.

Not tested: how hard the limit on falls feels to a person, the whole book from 1 to an ending in one sitting, frame rate, and sound by ear.

# Session 17: the game is the canon, and Issue 01 is optional

## Before

Direction: permanent death is optional; rewrite the lore in a large pass; let a player read Issue 01 as the tutorial instead of playing it. Then, over that: drop the old bible. The game is the real canon, so shape the lore from it, with dialogue and storylines of a high standard.

Plan: find the one story that is already under all of this and tell it. Gram said "Ask me how I am. And mean it" in the first scene. Make that the law of the other place. Then give the three names on the list a reason, give everybody their own way of talking, print Issue 01 as a comic, and write the lore book last, from the game.

## During

- `story/first.js`: Gram was the first Saint Nobody. Nine small clues, never more than one to an issue; the night she tells him, with her week in the Flood to play; telling SEXTON; carrying the argument between the two of them.
- `story/loops.js`: naming Vell, Pryce or Onn is a whole scene each, with their side of it. None of them gets a speech about being evil.
- `tools/voices.py`: 297 lines. Ordinary people got their contractions back. Officials and SEXTON did not.
- The opening, the endings, Issues 30 to 100, the side quests and the echoes were gone through for lines that disagreed.
- `story/print01.js`: Issue 01 in 32 pages. The pictures are the game's own, staged by `tests/bake.cjs` and sized by `tools/print01.py`. The controls are taught along the foot of the page, in whatever buttons the reader has set. `readSave()` leaves them where somebody who played it would be.
- The start screen asks: play it, read it, and whether death is final. Anybody part of the way through playing it can read the rest from the pause menu.
- The reader shows a page as soon as its own pictures are in, and the left and right arrows turn the page.

## After

Two new checks: `tests/begin.cjs` (the start screen, reading, and going on to Issue 02) and `tests/rest.cjs` (part of the way through playing, read the rest). `tests/lore.cjs` plays the new story, all three houses, and compares the save of somebody who read Issue 01 with the save of somebody who played it: they match. `tests/print01.cjs` draws every page.

Everything else was run again: combat (60), streets, raids, the handwritten missions, every ending, both lives, home, routes, old saves, resume, letting go, the page between issues, the reader, pad, mouse, keys, touch, theft, practice, start-up, and five stretches of the book.

Found on the way: the close-up at the moment he lets go was behind his own arm. It is in front of his face now. The printed lessons named the wrong button for "use" on a pad.

Not tested: frame rate, feel and sound by ear; the whole book in one sitting; keeping a copy as a PDF on the live page.

Invented here, for the author to keep or cut: Gram as the first Nobody, the Flood, the Asking and its line of law, the houses' history, Tolliver, and SEXTON sounding like Walter.


# Session 18: his grandfather, and the choice he gets every time he comes down

## Before

Direction: the first Saint Nobody is a family member who is presumed to have died of an overdose, and was really placed somewhere else; Eddie takes that place. And after he comes down he has to go home for his fix, so the player chooses between ruining his life further to play as Saint Nobody, and getting things in order first.

The note says "gram" and then "he", and Gram is alive in the trailer, so this is read as his grandfather, Walter. Said so in the report.

Plan: rewrite `first.js` around Walter and correct every older line that disagrees. Then make coming down a decision with a price on both sides, where neither side is a trap that cannot be climbed out of.

## During

- `story/first.js`: seven clues, the night she tells him what the box weighed, the flood as SEXTON tells it, the minute in the battery seller's pitch, and going home to say so.
- `story/home.js`: `undone` (five things that go wrong by themselves), `reckon` (go straight back, or put it straight first), `scrape` (where the money comes from when there is none), `slide` (four steps down, one at a time, and back up the same way).
- Small errands take ten minutes and not an hour. An hour with Gram or Ruth no longer makes the need louder. He has two hours at least, until the week has slipped by six.
- `story/there.js`: leave with four or five things straight and he arrives steady; leave with one or none and he does not. The more he has used, the sooner it wears off.
- `world/park.js`: the trailer with the power off.
- The ledger lists the five things and what it has cost so far. The page at the end of an issue says which way he went.
- Save version 5. Older saves lose the clues about Gram and start on the new ones.

## After

`tests/life.js` has three new checks: both roads compared, each place the money can come from, and the whole way down and back up. `tests/lore.js` plays the new scenes.

Invented here, for the author to keep or cut: that it was his grandfather, the empty box, the watch, the fortnight, the five things, and what goes wrong in which order.

Not decided: whether anybody gets to see Walter again.


# Session 19: more to do with his hands, on both worlds

## Before

Direction: lore on pause. Ten improvements and three loops were proposed; the author asked for all of them except team fights (6) and difficulty levels (10), so neither is here.

Plan: climbing first, because it changes every minute on Alter Earth; then fighting styles, crews that learn, rivals and injuries; then rescues and work at home; then the three loops, which only work if the years between visits do something to them.

## During

- `game/climb.js`: vault, climb, ledges, wires, trams, drop attacks, crates to kick down, lights to cut.
- `game/styles.js`: three ways of fighting with five ranks, what crews have learned (0 to 1 per move, and it fades), injuries, rivals. `story/rivals.js` is the meeting.
- `story/perils.js`: fire, flood and cellar boards. The clocks come from a route that is known to be possible, so there is always an order that saves everybody, and it is often not nearest first.
- `story/hands.js`: finding a fault by sound, letting a gauge up slowly, keeping a pan at the right heat. Need and a bad hand make all three harder.
- `story/land.js`: districts and the Night Watch. Nothing is rolled: the choice shows what will happen before it is made. Somebody already hurt can be sent on something too hard, and the screen says they would not come back from it.
- `story/shop.js`: the scrap business, customers, orders, heat, the knock.
- The bench has two new pages, Fighting and City. Save version 6.

## After

New checks: `tests/climb.js`, `fight2.js`, `perils.js`, `loops.js`, run with `node tests/one.cjs file:function`.

Invented here, for the author to keep or cut: the names of the ways of fighting, the five marks of rank a rival climbs through, who runs each district, and the deputy at the door.

Not proven: how climbing and the home jobs feel in the hand, how hard the rescues are for a person, and frame rate with more on screen.

Open: once, in issue 14, the automated player stood in a street fight for more than four minutes without the mission moving on. It did not happen again in several hours of game time at the same place, so the cause is not known. Letting go of the mission from the pause menu gets a player out of anything like it.

Also fixed: starting at a written issue could stop the game because somebody at home had not been loaded; a new building could stand where nobody could walk up to it.

# Sessions 20 and 21: a city with people in it, and a better Eddie

## Before

Direction: keep building, make Alter Earth feel alive, better character models with Eddie first, then another large world building and polishing pass.

Plan: Eddie, then the rest of the cast, because everything else is looked at past a face. Then streets that fill themselves. Then places worth walking to. Then the same for Bellwether.

## During

- `tools/strands.mjs`, `cast.mjs`: Eddie resculpted (face, hair in strands, hands, seams and wear in his clothes), and the rest of the cast rebaked with the same hair and seams.
- `game/life.js`: the crowd. People have a place and a job (stalls, carts, nets, brooms, a queue, a band), talk to each other, put umbrellas up in the rain, run from a fight and come back. Birds, cats, steam, weather that changes. The crowd shrinks by itself when the picture slows down, and when the city is badly bought or frightened of him.
- `world/districts.js`: twelve new places. The Low Kettle, the Fish Steps, the Tide Office, the riggers' canteen, a ship nobody has finished, the Listening Room, the Ear, the Queue Office, the Petitions desk, the plinths, the press house, and a scarecrow in his coat.
- `game/words.js`: twenty-six things to read. Eleven or so say something else after enough years. They are kept in the ledger. Five bells can be rung; the order is the tune.
- `game/town.js`, `world/green.js`: Bellwether gets passing cars that stop for anybody, people walking past on ordinary days (never in a told scene), crows on the wire, leaves, and real bushes and grass. The court has washing out, a bicycle, a paddling pool. The yard has a forklift.
- Plaster peels by where it is in the world and not by a repeating picture. Night in Bellwether is lighter, because it could not be walked.

## After

New checks in `tests/crowd.js`: `lifeTest`, `placesTest` (every notice and bell can be walked to, and nothing stands where a mission starts) and `townTest`.

Invented here, for the author to keep or cut: every place, notice and name on a notice, the three statues and the empty fourth plinth, and what the bells do.

Fixed, and it had been there since session 13: in a street brawl everybody's health was refilled on every frame once he was 17 m from where it began, so a man who followed him that far could not be beaten. This is the stall in issue 14 that session 19 could not explain. `brawlTest` covers it.

Not proven: frame rate with the streets full, and how any of it sounds.

### Last fixes before this went live
- Pale hair: the scalp under it was painted dark and every strand was inked. The scalp now follows the hair colour, and hair gets a lighter pen the paler it is.
- The printed Issue 01: numbers for moments move when a fight runs longer or the timed snapshots are switched on (only scenes 1, 3 and 4 use them). `tools/print01.want.json` says what each number should be a picture of, and `tools/print01.py` writes nothing if one does not match.
- `tests/theft.cjs` waits on frames, not timers: with no graphics card the browser starves page timers and the check never saw the game get there.
