# Layout: ultimate disc

A 3D seven-a-side ultimate frisbee game for the browser. It is separate from the Godot project in the repository root; `.gdignore` keeps Godot from importing this folder.

## Run it

There is no build step, but the page has to be served rather than opened as a file:

    cd ultimate
    npm start          # then open http://localhost:8080

It needs a browser with WebGL 2.

## Modes

- **Quick match**: eight clubs, three difficulties, first to 3, 5, 7 or 11, four conditions, three wind settings.
- **Harbour Cup**: an eight-team knockout that is saved in the browser.
- **Throwing range**: 75 seconds of hoops.

## Controls

| | Mouse and keyboard | Gamepad | Touch |
|---|---|---|---|
| Throw | Hold left click, aim, release | Right stick, hold and release A | Tap a teammate, or hold, drag and lift |
| Curve and float | A/D and W/S while aiming | Left stick while aiming | Left stick while aiming |
| Hammer | Right click | X | Hammer button |
| Fake | Q | LB | Fake button |
| Pivot round the marker | WASD while holding the disc | Left stick | Left stick |
| Run, sprint | WASD, Shift | Left stick, RT | Left stick, pushed fully |
| Block, dive, jump | Space or click | B | Block / Dive button |
| Switch defender | E | Y | Switch button |

## Layout of the code

- `src/sim/`: the match with no rendering: disc flight, rules, player movement, AI. Seeded, runs in Node.
- `src/render/`: characters, procedural animation, stadium, effects, cameras, post-processing.
- `src/game.js`: joins simulation, rendering, input and replays. `src/ui.js`: menus and HUD.
- `tools/bake_characters.mjs`: sculpts the player meshes and writes `assets/characters.js`. Run `node tools/bake_characters.mjs <node_modules>` with a folder that has `three` and `meshoptimizer`.
- `tools/simulate.mjs`: AI against AI, with completion rate and turnovers. `node tools/simulate.mjs 20 club`

## Test

    npm test

`vendor/` holds three.js (MIT). `fonts/` holds Archivo (SIL Open Font License).
