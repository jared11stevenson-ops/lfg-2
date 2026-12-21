# Ashwick: Roads That Return — roadmap to 1.0 (done)

Pitch (keep it): a town nobody can leave; every road returns; the woods are different each time; the mystery is told by the place, never fully explained. Seven KJV-inspired callings on one shared passive tree. Refuge -> road -> fight, loot, rescue -> return alive. Phone first (Galaxy S25, 2340x1080, touch), Mobile renderer.

Each version is built, tested (autotest, story test, playtest bot batches, screenshot pass), and shipped to the From folder as `Ashwick-vX-android-arm64.apk` (version code +1), `ashwick-vX-source.zip` and `screenshots-vX/`. Plans for each version live in `docs/plans/vX.md` before building. Saves stay compatible (profile migration with safe defaults).

| Version | Name | Headline |
|---|---|---|
| 0.1–0.4 | (done) | Loop, 7 callings, tree, loot, 6 woods, 7 bosses; Blender art, phone HUD, audio, 8-chapter story, balance, performance |
| 0.5 | Night Siege (done) | Every few roads the dark comes to the refuge: defend the palisade in waves. Salt lines and wards, survivors man their posts by building, siege upgrades, a siege boss. Day and night in the refuge. |
| 0.6 | Relics and Masteries (done) | Skills level with use and branch at mastery ranks into transformative forms; 14 new uniques with visible effects; class relic sets that change your look; Workshop appearance slots. |
| 0.7 | The Town Remembers (done) | The refuge opens onto Ashwick proper: square, chapel, inn, mill, graveyard. Townsfolk with side quests and errands, a quest log, a notice board with weekly bounties, more found lore. |
| 0.8 | Deeper Woods (done) | Two new woods (The Orchard of Hands, The Drowned Mill with rising water), six new anomalies, two new bosses, tiers 5–6 and new road modifiers. |
| 0.9 | Kindred (done) | Rescued survivors can walk a road with you as companions with their own kit, bond ranks, banter and a personal quest each. |
| 0.95 | The Endless Count (+ the Ashen look) (done) | Endgame: cycles with stacking curses, seeded weekly "Tallied Road" challenge, ascension ranks, the collection book and achievements. |
| 1.0 | Roads That Return (done) | Final chapter and ending, credits, accessibility (text size, colour-safe telegraphs, haptics, reduced motion), real performance presets, launcher icons, balance sweep, showcase video. |

**1.0 is the finished game.** Every version above shipped as an APK with its source and screenshots. After 1.0 the
game continues through the Endless Count (cycles, curses, the weekly Tallied Road); any later work is maintenance:
balance from real play, device-specific performance (confirm the light/shadow budgets on the S25 with Godot's
profiler), and bug fixes. Build instructions are in README.md; balance history in docs/BALANCE.md.

## After 1.0

| Version | Name | What it added |
|---|---|---|
| 1.0.1 | Playtest build | Android back gesture, save on app switch, touch test, version on title. |
| 1.0.2 | Depth and models | Wayside encounters (20), the Forge (rework, sockets, 12 shards), better faces/clothing/creatures, Godot 4.7 project, 71 MB APK, shader warm-up, camera fix, balance round 6. |
| 1.0.3 | Motion and Paths | Living animation (gaits, attack shapes, hit reactions, deaths), 14 calling Paths with capstones, shard and wayside marker models, balance round 7. |
