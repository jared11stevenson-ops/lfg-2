# Layout: ultimate disc

A 3D seven-a-side ultimate frisbee game for the browser. It is separate from the Godot project in the repository root; `.gdignore` keeps Godot from importing this folder.

## Run it

There is no build step, but the page has to be served rather than opened as a file:

    cd ultimate
    npm start          # then open http://localhost:8080

It needs a browser with WebGL 2.

## Modes

- **Quick match**: eight clubs, three difficulties, four venues (stadium, beach, city park, campus), first to 3, 5, 7 or 11, four conditions, three wind settings.
- **Career**: found a club, pick your seven on the pitch, choose the week's training and a sponsor's goal, sign players, build up the ground, and play a seven-game league and playoffs over any number of seasons. Players tire, get hurt, find form, grow and age.
- **Harbour Cup**: an eight-team knockout.
- **Daily challenge**: one scenario a day, fixed by the date, with a streak.
- **Two players**: same screen. Two gamepads, or one gamepad and a keyboard, or a shared keyboard.
- **Learn to play**: a seven-step playable tutorial.
- **Throwing range**: 75 seconds of hoops.

The field is 100 by 42 metres, a little wider than regulation. Progress is saved in the browser. There is no online play.

## Controls

| | Mouse and keyboard | Gamepad | Touch |
|---|---|---|---|
| Throw | Hold left click, aim, release | Right stick, hold and release A | Tap a teammate, swipe, or hold, drag and lift |
| Curve and float | A/D and W/S while aiming | Left stick while aiming | Left stick while aiming |
| Hammer | Right click | X | Hammer button |
| Fake | Q | LB | Fake button |
| Pivot round the marker | WASD while holding the disc | Left stick | Left stick |
| Run, sprint | WASD, Shift | Left stick, RT | Left stick, pushed fully |
| Block, dive, jump | Space or click | B | Block / Dive button |
| Guard and read the thrower | Hold Space | Hold B | Hold Block / Dive |
| Time a catch | Space as the ring closes | B | Catch button |
| Call a play before the point | 1 to 5 | D-pad left and right | Tap it |
| Foul: first or second option | 1 or 2 | A or B | Tap it |
| Switch defender | E | Y | Switch button |

On a shared keyboard, player 2 has the arrows, Enter to pass, full stop to block or dive, comma to switch and right Shift to sprint.

## Layout of the code

- `src/sim/`: the match with no rendering: disc flight, rules, player movement, AI. Seeded, runs in Node.
- `src/render/`: characters, animation, stadium, effects, cameras, post-processing.
- `src/render/sets.js`: the beach, park and campus.
- `src/game.js`: joins simulation, rendering, input and replays. `src/ui.js`: the HUD. `src/menus.js` and `src/clubhouse.js`: the menus and career screens. `src/screens.js`: daily, tutorial, results and match cards.
- `src/render/light.js`: the key light: one sun, shaded by the stadium roof and passing cloud, plus the rim and portrait lights.
- `src/render/stadium.js`: grows each club's ground (roof, seat pattern, banners, stands) from its name. `src/render/soup.js` merges small parts into one mesh.
- `src/audio.js`: samples, crowd layers and a synthesised fallback. `src/commentary.js`: what the two commentators say and when.
- `src/icons.js`: every icon, club crest and play diagram. `src/portraits.js`: player faces, rendered from the 3D models.
- `src/career.js`, `src/daily.js`, `src/lesson.js`: the rules of those modes.
- `src/render/world.js` and `src/render/props.js`: photographed skies, horizons, trees and crowd; the sideline props.
- `tools/people/`, `tools/world/`, `tools/props/`, `tools/sound/`: the scripts that made everything in `assets/`. They are kept as a record, and expect the source files listed below in their working folder. The game never runs them.
- `tools/shoot_pictures.cjs`: takes the menu pictures in `assets/pics/` from the game itself.
- `tools/simulate.mjs`: AI against AI, with completion rate and turnovers. `node tools/simulate.mjs 20 club`

## Test

    npm test

## How the assets were made

- **People**: MakeHuman bodies, fitted to the game's skeleton in Blender (`bpy`), dressed with simulated cloth, and packed at three levels of detail.
- **Movement**: motion capture, retargeted and trimmed into loops, blended with procedural reaches, throws and dives.
- **Places**: photographed skies and horizons, scanned trees and textures. The palm trees and turf are procedural Blender models. The crowd is the game's own characters, photographed from four sides.
- **Props**: a sentence goes to an image model (`t2i.py`), the picture goes to TripoSR for a 3D model (`i3d.py`), and `props.py` stands it upright, thins it out and packs it. It all runs on an ordinary processor, with no online service. The bench, table and lamp are scans.

- **Close-ups**: on High graphics, players near the lens are subdivided when the match loads, so outlines stay round.
- **Sound**: `enc.py` and `gen.py` turn the sentences in `clips.txt` into sound, `listen.py` checks each take against its description with an audio recognition model, `say.py` speaks the commentary, and `pack.py` cuts and levels everything into two files.

## Credits

- Motion: the data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
- MakeHuman and MPFB assets (CC0). Tennis shoes by punkduck (CC BY).
- Poly Haven (CC0): skies kloofendal_48d_partly_cloudy_puresky, kloppenheim_06_puresky, kloofendal_overcast_puresky, belfast_sunset_puresky; horizons eilenriede_park, green_point_park, durban_north_beach; trees tree_small_02, island_tree_01, jacaranda_tree; textures concrete_floor, aerial_sand, gravel_floor, red_brick; models painted_wooden_bench, wooden_picnic_table, street_lamp_01.
- LCM_Dreamshaper_v7 by SimianLuo (MIT) and TripoSR by Tripo AI and Stability AI (MIT), used to make the props. ISNet (Apache 2.0) cut the pictures out.
- MOSS-SoundEffect v2.0 by OpenMOSS (Apache 2.0) made the crowd and effects. Kokoro (Apache 2.0) speaks the commentary. CLAP by LAION (Apache 2.0) checked the takes.
- three.js (MIT), in `vendor/`. Archivo (SIL Open Font License), in `fonts/`.
