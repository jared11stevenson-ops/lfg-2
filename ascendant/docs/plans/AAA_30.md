# 30 major AAA implementations (brainstorm, plan and honest status)

## Brainstorm: what separates a AAA game from a good prototype
1. **Feel** - every action answers back (hit-stop, combo, perfect timing, mercy moments, low-HP heartbeat).
2. **Clarity** - the player always knows what is dangerous, what to do next, where things are (telegraphs, markers, minimap, context prompt, status icons).
3. **Progression that outlives a run** - achievements, trials, marks and perks, a bestiary, a daily seed.
4. **A living world that talks** - world events, season and age banners, a pickup feed.
5. **Respect for the device** - options (left-handed, size, haptics, battery saver), adaptive performance, a touch tutorial, photo mode.
6. **Constraints we obey**: phone-only owner; the crash is unreproduced, so NOTHING here may run at boot, everything is drawn on the CPU (safe-mode friendly), and every system is a small pure-logic module with a test.

## The 30 (module -> what the player sees)
| # | Item | Module |
|---|------|--------|
| 1 | Hit-stop on heavy hits | core/feel.gd |
| 2 | Strike combo chain (+8% per hit, max +40%) with counter | core/feel.gd |
| 3 | Perfect dodge: refund stamina, next strike doubled | core/feel.gd |
| 4 | Second wind: one lethal hit per life is survived | core/feel.gd |
| 5 | Hurt vignette and damage-direction wedge | core/feel.gd, game/aaa_layer.gd |
| 6 | Low-HP heartbeat (sound + screen pulse) | core/feel.gd |
| 7 | Enemy attack telegraphs (warning ring on wind-up) | game/aaa_layer.gd |
| 8 | Status icon row | core/status.gd |
| 9 | Off-screen markers (mate, ruin, people, food, threat) | core/markers.gd |
| 10 | Minimap (M) | game/aaa_layer.gd |
| 11 | Context action prompt + ACT button | core/context_action.gd |
| 12 | Run stats and a life summary on the death card | core/run_stats.gd |
| 13 | 24 achievements with toasts | core/achievements.gd |
| 14 | Trials: three rotating goals per run | core/trials.gd |
| 15 | Legacy marks and 5 buyable perks | core/meta.gd |
| 16 | Bestiary of every kind met (persists across runs) | core/bestiary.gd |
| 17 | Difficulty: Gentle / Standard / Harsh | core/difficulty.gd |
| 18 | World events: storm, bloom, eclipse, heatwave | core/world_events.gd |
| 19 | Age title cards when your people advance | game/aaa_layer.gd |
| 20 | Season banners | core/banners (Toasts) |
| 21 | Pickup feed ("+1 stone") | core/toasts.gd |
| 22 | Photo mode (hides the HUD, saves a PNG) | core/photo.gd |
| 23 | Left-handed touch layout | game/touch_controls.gd |
| 24 | Touch size and opacity options | game/touch_controls.gd |
| 25 | Haptics strength option | core/touch.gd |
| 26 | Battery saver (30 fps) and adaptive performance | core/perf_tier.gd |
| 27 | Touch tutorial spotlight | core/touch_tutorial.gd |
| 28 | Daily world seed button on the title | core/daily.gd |
| 29 | The Hall: pad-navigable panel for Achievements / Perks / Bestiary / Options | core/hall.gd |
| 30 | Toast and banner system (the shared voice of all of the above) | core/toasts.gd |

Counting rule (as in IMPROVEMENTS.md): an item counts only if it is player-visible AND has a test. Nothing is verified on a real phone.

## Status (5 Dec 2026)
All 30 built, wired into the play scene and covered by tests (117 checks) with two screenshots looked at (phone view). Not verified: any real phone, haptics, photo on a phone, battery saver on a phone. Known weak spots: markers can get busy in crowded areas (capped per kind), the minimap sits in the left column and can overlap the objectives panel on desktop, banners overlay the HUD for a few seconds. Keys: H Hall, M minimap, F2 photo (fixed keys, not yet rebindable).
