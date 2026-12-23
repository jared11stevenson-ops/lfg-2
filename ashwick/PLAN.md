# Plan: 1.2.0 "Omens"

Goal: no two runs play the same, every weapon feels different, every boss asks a question, and the town talks back.
Out of scope: multiplayer, new classes, higher level cap, hand-made art (Tripo key is refused).

| Stage | Build | Done when |
|---|---|---|
| 1. Omens | Pick 1 of 3 powers at 40, 110, 200 and 300 kills, plus event rewards. 14 active, 12 passive, 4 wagers, 6 fusions, and class omens drawn from the skill tree. Rerolls from elites. | Every omen is applied and ticked by a test; bots clear all biomes |
| 2. Combat | Per-weapon strings with 5 new animations, 4 charge attacks chosen by taps before a hold, thrust hits, juggling, perfect dodge, Ultimate camera | All 13 weapons run without errors; damage per second within 25% of 1.1 |
| 3. Encounters | 5 optional forest events in the loot phase, a signature arena mechanic for every boss, 3 new bosses, 3 new elites, 5 new fodder | Bots finish every event and beat every boss at a fair level |
| 4. Town | Daily events with choices, requests, rival leaders face to face, spoken lines, visible breakdown in the streets | Every choice of every event is executed by a test |
| 5. Sound and proof | Music that builds with the horde and boss phases, new cues, on-device performance report to copy and send | Report opens and copies; stems loop in step |
| 6. Ship | Balance from bot runs, screenshots on Medium, docs, signed APK, push | All tests pass on the packaged build |

Rules: data first (every new thing lives in a JSON table), no save-breaking changes, sim cost stays under 2 ms per frame at 200+ here.

## Result
All six stages built. Differences from the plan:
- Omens come at 40, 110 and 200 kills and on clearing (the clear *is* 300 kills).
- Gavel and hammer sit about 10 to 16% above 1.1 on damage per second, the Rider's Lance about 18%.
- Measured here, not on a phone: frame rate on a Galaxy S25 is still unknown. Settings > Performance report exists to answer that.
