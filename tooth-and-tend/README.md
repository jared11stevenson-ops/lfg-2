# Tooth and Tend

A 3D animal fighting game where you also have to keep the animals alive. Open `index.html` in a browser with WebGL 2 (needs a connection the first time, for three.js and fonts).

- **Sanctuary**: food, water, rest, coat and spirits drain in real time. At zero food or water, health falls. At zero health the animal dies permanently. Condition carries into fights.
- **Circuit**: twelve best-of-three bouts across four arenas, with a boss in each. Winning earns coins, levels and new species.
- **Quick fight / Two players**: any two species, no consequences.

Controls: A D move, W jump, E dash, Space guard, J light, K heavy, L special, I throw, U ultimate, S+K launcher, S+J sweep. Gamepad and touch are supported.

## Code

| File | What it does |
| --- | --- |
| `js/species.js` | Skeleton landmarks, coats and stats for each animal |
| `js/beast.js` | Sculpts animals from distance fields, skins them, fur shells, IK and poses |
| `js/world.js` | Sanctuary and arenas |
| `js/fx.js` | Particles, impact effects, bloom and grading |
| `js/audio.js` | Synthesised sound and music |
| `js/fight.js` | Move data, combat rules, camera, rival AI |
| `js/care.js` | Needs, death, training, animal behaviour at home |
| `js/ui.js`, `js/main.js` | Interface, input, saves, scene flow |

There is no build step and no asset files. Add `?q=0`, `?q=1` or `?q=2` to the address to force a quality level. `.gdignore` keeps Godot from importing this folder.
