# Carapace

Catch bugs, arm them, and send them into the pit. A landscape mobile game for Godot 4.7.

- **Hunt.** Turn-based tile field. Walk next to a wild bug and Link with it: a rhythm lane whose score fills that bug's meter. The meter mostly survives between turns, and a wounded bug listens better.
- **Stalk.** Tall grass hides your bugs and makes a link stronger; bait pulls wild ones in and calms them. About one in sixteen is a rare morph.
- **Fight.** Three-stance duels (up, left, right) with blocks, parries, guard breaks, feints, dodges and stamina, in the middle of a swarm you mow down to charge Frenzy.
- **Keep or lose.** Beat a bug and you take it, kill it or spare it, then pick one of three weapons, armour pieces or body grafts. Lose, and the rival takes yours (win it back in a rematch) or kills it for good.
- **Grow.** Bugs molt at set levels into one of two lasting changes; gear can be tempered, etched and worn as sets.
- **The Long Night.** One bug, bout after bout, wounds and all. Walk out with the purse or lose the bug.
- **Habitats.** One per region. Bugs that live there train a little with every bout, hunt and watch, faster on home ground and at a built-up station. Lead a drill or hold a spar once a day.
- **Den works.** Six lasting improvements, bought with amber.
- **Ledger and circuits.** Daily bounties, feats, a codex and records; beat the Emperor and a harder circuit opens.
- **Partners.** A second bug waits at the rail and leaps in when you call. Strike, snare, shield or mend, by species.
- **Titans.** One colossal bug sleeps under each region. Beat the champion and it wakes. Three of yours go in, one after another: break its legs, bring it down, strike the heart.
- **Broods.** Two residents lay an egg; the young one carries both lines.
- **Wi-Fi duel.** Two phones on one network, real stakes on both sides.

## Controls

| Touch | Pad / keyboard |
|---|---|
| Left thumb: move | Left stick / WASD |
| Swipe up, left or right on the right side: set guard | Right stick / arrow keys |
| Tap LIGHT or HEAVY: strike from the current side. Swipe on them: strike from that side | see `fight_hud.gd` |
| HEAVY as an attack is about to land, from the same side: parry | |
| BREAK: grab a turtle; tap it when grabbed to counter | |
| LOCK: drop the duel and fight the swarm | |

## Build

Open the folder in Godot 4.7. For Android, install the export templates, set the SDK, JDK 17+ and a keystore in Editor Settings, then:

    godot --headless --path . --export-debug Android build/carapace.apk

The phone build that ships uses half-size textures, from a generated copy of the project. The browser build uses the same copy:

    tools/light.sh <dir>                        # then --import and --export-debug Android from <dir>
    GODOT=/path/to/godot tools/web.sh <dir>     # packed page in <dir>/page; needs the web_nothreads_release template

A store release needs your own upload key and an `.aab` export.

## Tests

    godot --headless -s tests/compile.gd      # every script compiles; no dangling else
    godot --headless -s tests/rules.gd        # saves, economy, whole circuit, hostile network data
    godot tests/play.tscn -- <journey> <out>  # new menus pit loss resume yard comfort molt night second ledger books feed field works habitat spar keepers brood mate titan titan_loss; lan_host with lan_guest
    godot --headless -s tests/lanstress.gd -- 200   # connect and drop a Wi-Fi duel in every way, 200 times
    godot --headless -s tests/sound.gd        # every cue exists, fight layers match
    godot tests/audit.tscn -- quick           # draw calls, triangles, memory, leaks (lairs: the four titans; no word: everything)
    tests/bal.sh species|weapon|skill|career|molt|arena|night|titan 3
    CIRCUITS=2 tests/career.sh                # whole bot careers, permadeath included

`tests/bal.sh` finds the engine through `GODOT`.

## Art

Every model is sculpted in code: `art_src/` builds signed-distance sculpts, retopologises, bakes and rigs them with Blender's `bpy`. `art_src/run.sh` rebuilds them. Sound and music come from `art_src/audio.py`. Fonts are Grenze Gotisch and Barlow Semi Condensed (OFL, texts in `assets/fonts`).

## Layout

`src/core` rules and saves, `src/sim` the deterministic 60 Hz fight and the tile hunt, `src/view` 3D, `src/ui` screens and touch HUD, `src/net` LAN.
