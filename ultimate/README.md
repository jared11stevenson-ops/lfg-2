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
- `src/render/`: characters, procedural animation, stadium, effects, cameras, post-processing.
- `src/render/sets.js`: the beach, park and campus.
- `src/game.js`: joins simulation, rendering, input and replays. `src/ui.js`: the HUD. `src/menus.js` and `src/clubhouse.js`: the menus and career screens. `src/screens.js`: daily, tutorial, results and match cards.
- `src/icons.js`: every icon, club crest and play diagram. `src/portraits.js`: player faces, rendered from the 3D models.
- `src/career.js`, `src/daily.js`, `src/lesson.js`: the rules of those modes.
- `tools/bake_characters.mjs`: sculpts the player meshes and writes `assets/characters.js`. Run `node tools/bake_characters.mjs <node_modules>` with a folder that has `three` and `meshoptimizer`.
- `tools/shoot_pictures.cjs`: takes the menu pictures in `assets/pics/` from the game itself.
- `tools/simulate.mjs`: AI against AI, with completion rate and turnovers. `node tools/simulate.mjs 20 club`

## Test

    npm test

`vendor/` holds three.js (MIT). `fonts/` holds Archivo (SIL Open Font License).
