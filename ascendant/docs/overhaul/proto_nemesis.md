# Prototype: NEMESIS (scout NEMESIS, 10 Dec)

Named rivals that remember the bloodline. Branch `worktree-agent-afe9476257be2882e`; build step 2 of DIRECTION.md (BLOODLINE).

## What it does now
- **Promotion.** An animal of another species that **kills** the player always becomes a nemesis. One that took **45 %** of the player's health and lost them (more than 420 px away) becomes one too. A people the line wronged (standing -2), or a war the player's people lost, sends a **champion**. A rook becomes kind `rook`. At most 3 hostile rivals: a new killer pushes out the weakest.
- **Identity.** The name comes from the species' own tongue (`Naming.personal(kind, seed)`), with a harsh syllable name as fallback. The title grows from what it has done: *the Watcher → the Vole-Breaker → Bane of the Line of X → Who Took N Generations*, or *the Scarred / the Twice-Scarred / the Unkillable* from scars and escapes. Rank 1-5 adds health, bite and speed.
- **Memory and behaviour.** Every win records the victim (name, generation, line), adds grudge and teaches one new behaviour: hunts heirs, waits at the nest, calls kin (2 allies), bluffs (rears up, then backs off), or flees below 35 % health and comes back a rank stronger with a scar. Rivals know each other. If one kills another, it takes the dead one's fame and grudge.
- **Inheritance.** A feud belongs to the bloodline. When the heir takes up the line, every feud passes on. Hunters set out at once (45 s at rank 1, 6 s sooner per rank) and wait in ambush about 420 px from where the heir woke. If the line dies out and a new one starts in the same people, the feud carries on at half grudge.
- **Beating it.** A lethal blow from the player does not kill it. It lies beaten and the player picks **Slay / Maim / Spare / (Recruit)** with 48 px+ buttons; with no tap in 12 s it is spared. Slaying a rival of rank 2 or more makes its kin send an *Avenger of X*. Maim leaves a scar and lowers its rank, but its grudge grows. Spare cools the grudge. Only champions and rooks can be recruited, and only once their grudge is low. A recruited rival follows you.
- **HUD (game/nemesis_hud.gd).** A name plate with rank stars and a GRUDGE tension meter sits in the free column between the status panel and the button grid. It shows a pulsing **IT IS HUNTING YOU** (or *X IS COMING FOR YOUR LINE*), skull edge arrows with the distance, a red ring and name tag on the body, and the latest line of feud prose. All of it hides while the death card or a full-screen panel is open.
- **Death card.** No hud.gd edit was needed. The card's line reads *"You were killed by Soless the Vole-Breaker, a Salt Skink (rank 2)."* and the epitaph slot carries one line of feud prose.
- **Chronicle.** core/nemesis_prose.gd writes the feud prose. Each line goes to `play.journal` (scope `life`, so it shows on the "Your story" tab) and to `play.chronicle`. Saves carry the feuds (`core/save_game.gd`, `NemesisLayer.adopt`); bodies are re-made after loading.

## Entry points (for ASCENT-RUN; also documented at the top of core/nemesis.gd)
- `play.nemesis.on_player_death(cause, killer, run_info := {name, sp_name, gen}) -> Dictionary`: returns `{nid, name, title, full, sp_name, rank, line, prose}` for the card, or `{}`. `play._on_died` already calls it.
- `play.nemesis.on_heir_spawn(heir, new_line := false) -> Array`: returns the hunting records. `resolve_death` and `_begin_new_line` already call it.
- Hooks in existing files: play.gd has 9 lines (var, attach x2, `_on_died`, `_player_died`, `resolve_death`, `_begin_new_line`, `_process`, `load_game`), critter.gd has 1 line (the lethal-blow guard in `take_hit`) and save_game.gd 1 field.

## Evidence (all measured here, nothing on a phone)
- Full suite at the final code: **10,989 passed, 0 failed, 86 files**. Unit tests: `tools/gslot.sh tools/run_tests.sh nemesis`. 8 tests and 41 checks pass. They cover promotion, the cap, rank, titles, behaviours, the choices, inheritance across heirs and lines, rival-kills-rival, tension, the save round trip, and that no prose keeps a placeholder.
- Story bot (real main.tscn, `--touch`, 2160x1080): `xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/nemesis_bot.gd -- --touch /tmp/nemesis/shot` gives **0 failures, 20 checks**. A predator mauls the player and is promoted. It kills the player and reaches rank 2 with a title and a new behaviour, and the death card names it. The heir is chosen and the nemesis sets out (arrives in 33 s), spawns, and hunts the heir (target == heir). The HUD warning shows. The heir's lethal blow brings up the choice, and the Maim button is tapped through its own rectangle with synthetic touch, which gives a scar. The journal has 6 lines of the feud. Honest limits: the bot cuts the 33 s wait to 1 s, kills the player with `die()` directly (the second-wind perk had saved the player from `take_hit` in the first run), and lands the heir's "lethal blow" as a direct call from a distance. The first run of this bot failed 12 checks for exactly that second-wind reason.
- Rate (headless playtest-style bot, no scripting of the nemesis, 10 min of game time each): `$GODOT --headless --path . -s tools/nemesis_bot.gd -- rate seeds=1,2,3,4,5 secs=600 species=vole,stoat`

| run | vole 1 | 2 | 3 | 4 | 5 | stoat 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|---|---|---|---|
| nemeses / 10 min | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 3 | 2 | 1 |
| heir hunts | 0 | 0 | 3 | 0 | 0 | 0 | 0 | 1 | 3 | 0 |
| player kills by nemeses | 0 | 0 | 4 | 1 | 0 | 0 | 0 | 3 | 2 | 0 |

  Mean: **0.8 per 10 min**. 5 of 10 runs had none. Species spread over 8 rivals: Sun Kestrel 3, Ash Toad 2, Dusk Bat 1, Coconut Crab 1, Ash Rook 1 (5 species, not always the same). Causes: wounded 6, killed 2. Champions: 0. No bot run met a people at standing -2 or a lost war, so the **champion path is untested in play**; only the unit tests cover it. An earlier run on the first build gave 6 in 5 vole seeds, mostly Sun Kestrel. **Judgement: too rare in today's game.** That matches the audit: there is little danger, and most deaths come from old age. The storyteller from DIRECTION.md step 1 is what should feed it. Once it lands, an early wave's predator can be promoted on "wounded", and that is the natural tuning knob (WOUND_PROMOTE). When a rival exists, it does dominate: in vole seed 3, the Dusk Bat *Umbis Who Took 4 Generations* killed 4 generations.
- Screenshots, looked at: `docs/overhaul/shots/nemesis_death_card.png` (the card names the killer, title and rank, plus prose), `nemesis_hunted.png` (plate, grudge meter, IT IS HUNTING YOU, feud ticker, skull edge arrow), `nemesis_choice.png` (Slay / Maim / Spare). Problems I saw and fixed: in the first shots the plate and ticker covered the death card and the journal, and the warning covered the top-right buttons. I moved everything into the free column and hid it under panels. Still open: in the choice shot the beaten rival is not next to the heir (an artefact of the bot), and the choice box covers the middle of the screen.

## Not done / risks
- No portrait of the nemesis on the death card. No taunts in the tongue's words (`Tongue.word`). No grudge reward such as gaining its strongest gene as a mutation (research M3). No rank cap tied to the player's level, so the "unfair line-ender" risk is real: *Umbis* took 4 generations in a row.
- `calls_kin` spawns 2 full critters (per-frame cost on a phone: small, but unmeasured).
- The rate bot prints repeated engine `!is_inside_tree` errors from `get_viewport_rect` in play.gd while it runs PlayScene without frames. The same happens with tools/playtest.gd's pattern, and the errors do not come from the nemesis code.
- The "deaths" column of the RATE line is approximate (the chronicle is capped at 60 lines).

## Charter score (judgement, 1-5)
| Hook 60 s | Decisions/min | Juice | Replay | Sim strength | Phone fit | Cost 6 h | Risk | Total |
|---|---|---|---|---|---|---|---|---|
| 3 | 3 | 4 | 5 | 4 | 4 | 4 | 4 | **31** |
The hook score is held down by the rate: in the first minute there is usually no nemesis yet.

## Next 6 hours
1. The storyteller's waves promote their wounding predator (rate target: one nemesis in the first life, 2-3 per 10 min). 2. A death card portrait (CreatureNode) with a scar overlay. 3. A grudge reward: slaying it grants its strongest gene as a mutation card. 4. Rank capped at heir level + 1. 5. Taunts in the tongue on approach and a sound stinger. 6. Champions from `Civ._raid` and leaders, tested in a bot with a scripted war. 7. Measure the per-frame cost on the low tier.
