# Between lives (WP2, BLOODLINE build step 4)

`ui/between_lives.gd` (class `BetweenLives`): the AGE beat after a death. One call:

```
BetweenLives.begin(play, info, on_done)   # info: {gen, cause, killer_name, score, xp_total, level, picks, heir_picks, food_brought, kills, life_s?}
                                          # optional: ticks (override the block), force_awakening (shots/tests)
# on_done.call(result) if it takes an argument, else on_done.call(); result = {ticks, lines, effect, awakened, card, choice, frame/pump ms}
```

Stages: **block** ("WHILE YOU SLEPT", progress bar, SKIP) -> **summary** (CONTINUE, auto after 7 s / 2.5 s after SKIP) -> **awaken** (once per run) -> **card** (if one is due) -> **after_card** ("THE CHRONICLE OF CONSEQUENCES") -> `on_done`.

## What it does
1. **Time-sliced world block.** Uses the sim's existing `step_begin` / `step_slice(budget)`. `pump()` never completes more than one tick per call (tested). The budget per frame adapts to what the frame can afford (frame time minus our own sim work, aiming at <= 45 ms frames; 2.5-12 ms, 22 ms after SKIP); if our own work made a frame slower than 120 ms the next frame does no sim work. Ticks per life: `ticks_for(info)` = 14 at gen 1 for a 4-minute life, scaled by life length (x0.6-1.5) and +0.5 per generation, clamped 8-24 (`BLOCK_TICKS` etc. are consts at the top). A tick the play scene had already started is finished first and not counted.
   The scene tree is paused for the sequence (the life is over); `sfx` and `cam` are switched to PROCESS_MODE_ALWAYS for the stinger and the pull-back. **The world and the HUD layers are hidden behind the opaque montage** (big win: the block went from 21.3 s to 3.9 s in the same bot run, because llvmpipe stopped drawing the world; on a phone the creature art is the biggest per-frame cost too). Everything is restored on finish and in `_exit_tree` (abort: if the play scene is freed mid-block, no callback, the pause is undone, the sim stays mid-tick and finishes normally later; tested).
2. **Montage.** Events of the block (everything after the start tick, robust to the sim trimming its log) ranked by `drama()`: a type weight (dawn 100, orbit 95, hegemony/wonder 80, collapse 72 ... trade 15, build 12), +40 for the player's own kind (+10 if routine), +10 for a plague; council lines skipped; duplicates merged; at most 2 lines per event type; ties by tick then text (deterministic, tested). Top 5 shown with a rust headline (22 px) and the line (24 px), fading in as they happen; topped up to 3 with a nemesis line ("Old Grey Talon still hunts your blood.") and a seasons line when the world was quiet.
3. **Life's work feeds the people** (`feed()`, new path; applied once per generation via `planet_flags["bl_fed_gen"]`): kin = round(1.5 food + 2 kills + level + score/250), capped at 20 and at a quarter of the deme, added to the player's people's home deme (or the species' biggest deme). With a people: + lore (civ xp) = level + kills/2 + food/4, cap 8. Without one: + culture (deme `ratchet`, the 4th gate of the dawn) = (level + kills)/2, cap 6, so lives push the species toward awakening. Shown as one line: "Your life fed 20 of your kin; the warren-city grew to 232. Loam Delve learned from your deeds (+8 lore)."
4. **THE DAWN OF MIND.** Once per run (`planet_flags["bl_awakened"]`), when the player's kind has a living people that did not exist before the block (a people from before the first block, e.g. a Seven Peoples start, is marked "before" and gets no scene). Title card + 3 lines written from the body (flier / burrower / swimmer / walker) and the speech sense (chirp / scent / tremor / glow / song / sign) + the people's name; the "wonder" stinger; the world shown again under a dark veil with a slow camera pull-back (zoom x0.55 over 7 s); 10 s or CONTINUE.
5. **Council card.** `Council.deal_between_lives(sim)`; presented with a private `CouncilCards` (the 5 s "let it ride" timer, tap / swipe); its log line + chips shown as the chronicle of consequences. No card when nothing is eligible (young people, no crisis: common).

## Numbers (bot, this container: 4 shared cores, xvfb + llvmpipe software GL at 2160x1080; NOT a phone)
`tools/between_lives_bot.gd` (real play scene, `--touch`):
- mature (Seven Peoples, seed 11, mole, `awaken=1 crisis=1`): 16/16 ticks in 3.9 s, 79 frames, frame ms max 149.6 / p95 66.9, sim work per frame max 9.4 / p95 7.6 ms. 5 lines (first contacts, the mole people's warren and spread, a web hall: a young world's 16 seasons are not very dramatic). Effect: 20 kin, 212 -> 232, +8 lore. Awakening shown (forced: the people predates the block). Card: drought ("The rains fail"; the crisis was STAGED by the bot: unrest 0.6 + famine), rode after 5 s: -13 folk, +6% unrest, next life food -20%.
- young (origins, vole, no people): 16/16 ticks in 1.9 s, 44 frames, frame max 137 / p95 54 ms, sim max 10 / p95 9 ms. 2 event lines (a freeze, a speciation) + nemesis/seasons fillers. Effect 20 kin (1830 -> 1850: tiny for a vole) + culture. No awakening, no card (no people).
- The frame max (~140-150 ms) is the first frame / screenshot frames under software GL; p95 is the steady state. Our own sim work stays under the budget (<= 10 ms).
- Tests: `tools/gslot.sh tools/run_tests.sh between_lives` (7 tests, 43 checks). Full suite at the end: 12,431 passed, 0 failed, 89 files.

## Looked at (2160x1080, --touch)
`shots/between_lives_montage.jpg`, `shots/between_lives_awakening.jpg`, `shots/between_lives_card.jpg`. Fixed after looking: HUD panels showed through the awakening veil (now hidden), "FIRST CONTACT / First contact:" said twice (prefix stripped), routine own-kind lines (huts) outranked real events (own-kind bonus now +10 for routine types), the gold frame crossed the title.

## For WP1 (integration) and limits
- Call `BetweenLives.begin(self, info, cb)` from the death flow; the callback continues to the heir. It pauses the tree itself and restores the previous pause state. Then `Council.consume_life_modifiers(sim)` at heir start.
- Mid-life the council still deals cards through `Council.step` (play enables `planet_flags["council"]`); setting `planet_flags["council_between_lives_only"] = true` makes cards come only here. I did not set it (a design switch for the integrator).
- 20 kin is meaningful for a 40-200 deme, invisible for an 1800-vole deme; the culture push matters only if the species can meet the other dawn gates. Balance untested beyond the bots.
- The awakening beat was only seen forced (no natural dawn of the player's kind happened in a bot run); the detection path (people appears during the block) is covered by a unit test.
- Never run on a phone; ms numbers are from software rendering on a shared box.
