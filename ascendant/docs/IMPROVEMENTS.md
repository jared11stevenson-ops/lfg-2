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
| | **Total so far** | **321 of 700** | 295 content, 26 mechanics/UI/tools | suite 8050 checks pass |

## Next batches (ideas, not yet counted)
Function (craft) glossary shown where crafts are named; per-kind disaster and plague wording; leader titles for the kinds that have none; more wonders; per-kind death and heir wording; UI hover help for HUD numbers; further accessibility and settings; more evolutionary routes for land kinds that stall (hares and voles).
