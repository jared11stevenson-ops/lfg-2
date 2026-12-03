# Improvements ledger (target: 700)

Requested by the owner on 3 Dec 2026: "add 700 improvements to the game". This file is the honest count.

**What counts.** One improvement is one distinct, player-visible content item or behaviour that did not exist before, and that a test or a screenshot I looked at backs. Many are content items (a name set, a tip line, a custom, a doctrine, a trait explanation); some are mechanics, interface changes or tools. The table says which, so the total cannot be read as 700 features.

**Not counted:** experiments E1 to E6 and everything before 3 Dec 2026; fixes to my own mistakes; documentation-only changes except where noted.

| Batch | What | Count | Kind | Backed by |
|---|---|---|---|---|
| 1 | Key innovations for aquatic and shelled lineages (E7): 8 evolutionary routes (shoal brains, mouth tool-use, fin-grip limbs, prehensile tail, beak and forelimbs, ganglion fusion, cephalopod route, box-jelly ganglia); species-level caps; gradual shell relaxation; daughter species inherit; adaptive pressure; progress decay; unlock events; People-panel route list with progress; needs in plain words with steering pointer; save round trip; report tool; corrected the fish diagnosis in the handover | 19 | 8 content + 11 mechanics/UI/tools | tests/test_innovations.gd (25 checks), screenshot captures/evo_routes.png, 4 world runs |
| 2 | Civilisation names in each kind's own idiom | 26 | content | tests/test_naming.gd |
| 3 | Species tips: three lines per kind (how it plays, what threatens it, how its people rise) plus the hint scheduler | 79 | 78 content + 1 mechanic | tests/test_species_tips.gd |
| 4 | New customs (40) and four new body gates (smell, vibration, glow, aquatic) | 44 | 40 content + 4 mechanics | tests/test_content_batch1.gd |
| 5 | New generic doctrines | 24 | content | tests/test_content_batch1.gd |
| 6 | Plain-language glossary for all 49 genome traits, shown under the selected trait in the Bloodline panel | 50 | 49 content + 1 UI | tests/test_trait_glossary.gd |
| 7 | Era chronicle lines for each kind at the Settled, Industrial and Orbital ages | 79 | 78 content + 1 mechanic | tests/test_era_flavor.gd |
| 8 | Hover tooltips on the HUD: vitals (name line, HP, food, stamina, age), the five action slots, world clock, species count, dawns of mind, each line of the people box, first steps, objectives, chronicle, mate box (25 tips) plus the hover mechanism (hidden while a panel is open or hints are off) | 26 | 25 content + 1 mechanic | tests/test_tooltips.gd, screenshots captures/tooltip_hp.png and tooltip_clock.png |
| 9 | Craft screen: a plain sentence for each of the 24 crafts, a "your body needs dexterity 25%+, strength 30%+" line, all 24 crafts now fit and are selectable (9 ran off the bottom of the screen before), and the empty-pack text no longer swallows its line breaks | 27 | 24 content + 3 UI | tests/test_craft_glossary.gd, screenshot captures/craft_screen.png |
| 10 | Situational teaching hints (18): a hunter is near, badly hurt, starving, out of stamina, still young, growing old, full pack, materials in hand, an heir, steering the bloodline, the journal, pause and help, and for a people: the Oracle, cultural norms, a neighbour who speaks a different tongue, a strained biosphere, rising unrest, an empty treasury; each shown once, in priority order, plus the state builder that feeds them | 19 | 18 content + 1 mechanic | tests/test_situation_hints.gd (78 checks), a 6000-frame real-scene run with 0 errors |
| 11 | New-world screen shows the selected animal's three tip lines (how it plays, its peril, how its people rise) | 1 | UI | screenshot captures/new_world.png |
| 12 | Tooltips inside the panels: People (age progress, the orbit blocker, doctrines on offer and held, each cultural norm), Diplomacy (relation bar, grasp and relation tags, tongue sentence, pidgin, rival personality), Oracle (odds row, levers, biosphere, emitters, accord); panel-aware hover (HUD tips are cleared while a panel is open) | 16 | 15 content + 1 mechanic | tests/test_tooltips.gd, screenshot captures/oracle_tip.png |
| 13 | Wording variety for recurring events: three new wordings for each of ten event kinds (plague ends, drought, flood, cold snap, heat wave, volcanic winter, plague, impact, famine, extinction), three new ways to die of old age, three new ways to be killed, six government-specific succession verbs (pair, elders, hierarchy, alpha, chorus, matriline); chosen by the tick, never the random stream (a test shows two identical worlds still agree) | 43 | 42 content + 1 mechanic | tests/test_flavor_text.gd |
| 14 | A separate saved "Hover tooltips" setting in the title and pause settings (they shared the teaching-hints switch) | 1 | UI | tests/test_tooltips.gd (save round trip), screenshot captures/settings.png |
| 15 | Personal names for individual animals in each kind's own sound (26 kinds: ants Tikix, bats Echro, crabs Palko...), used for mates, heirs and the bloodline | 27 | 26 content + 1 mechanic | tests/test_personal_names.gd |
| 16 | A death-card epitaph for each kind, shown under the cause of death | 27 | 26 content + 1 UI | tests/test_epitaphs.gd, screenshot captures/death.png |
| 17 | A founding line (26) and a collapse line (26) for each kind in the world feed and journal, and collapse events no longer show debug numbers (age, pop, regions, unrest) to the player (kept in a separate `detail` field) | 54 | 52 content + 2 mechanics | tests/test_kind_lines.gd, screenshot captures/journal.png |
| 18 | A line for each of the 13 wonders in the completion event; doctrine events now carry the doctrine's meaning; invention events carry what the craft is for (reusing the craft glossary) | 16 | 13 content + 3 mechanics | tests/test_event_lines.gd (strict: the staged people really builds the wonder) |
| | **Total so far** | **578 of 700** | 536 content, 42 mechanics/UI/tools | suite passes |

Correction made while building batch 16 (not counted): batch 13's new old-age wording made the death card read "You were the slow end of a long life." The card now uses full sentences (FlavorText.death_sentence); the shorter clause is only used in the chronicle line.

## Next batches (ideas, not yet counted)
Function (craft) glossary shown where crafts are named; per-kind disaster and plague wording; leader titles for the kinds that have none; more wonders; per-kind death and heir wording; UI hover help for HUD numbers; further accessibility and settings; more evolutionary routes for land kinds that stall (hares and voles).

Correction (batch 17, not counted): the journal clipped long lines at the panel edge, including batch 7's era lines; entries now wrap to as many lines as they need.
