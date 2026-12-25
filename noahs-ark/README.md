# Two of Every Sort

A 3D game for phones and desktop. You are Noah, aged 400. In 200 years the flood comes. Build the ark in its ten stages and gather a male and a female of 30 kinds.

## Play

    node tools/serve.mjs      # then open http://localhost:8080

There is no build step and nothing to install. Any static web host works; over HTTPS it can be added to a phone's home screen and played offline after the first visit.

| | Touch | Keyboard |
|---|---|---|
| Walk | left thumb | WASD or arrows |
| Walk softly | push the stick halfway | Shift |
| Look | right thumb, pinch to zoom | drag, wheel, Z and X |
| Act | gold button | Space |
| Snare, call | small buttons | E, Q |

Standing beside a tree, the ark, the field, the flax or a pitch pit is enough: Noah works by himself.

### Android app

`android/build.sh` packs the game into an offline APK (see the comment at the top of the script for the two paths it needs).

## Ways to win a beast

- **Net:** walk softly, throw when the closing ring turns gold, then lead it home on the rope.
- **Snare:** set it in the wild and come back in a few years.
- **Trade:** with Jabal, or with Jubal's caravan when it camps by the yard.
- **Breed:** a fed pair always leaves an heir, and spare young buy rarer kinds.
- **Call:** spend faith and the beasts come to you (Genesis 6:20).

## What is scripture and what is not

Verses are quoted from the King James Version, some shortened. The genealogy, the ark's measure, its three storeys, window, door and pitch, the seven days' warning, and the order of the flood, Ararat, the raven, the dove and the rainbow follow Genesis 6 to 9. The Scripture page inside the game lists the liberties taken: the hunting, trading and raids, the 200 years, and the choice of 30 kinds.

## Layout

- `js/sim/` rules only, no graphics, fully deterministic
- `js/world/` terrain, sky, water, plants, animals, the ark, post-processing
- `js/game/` play, beasts, folk, the flood sequence
- `js/ui/`, `js/audio.js` interface, generated music and sound
- `tests/` `npm test`

The world, the ark, the music and the sounds are generated in code. The animals and people are sculpted models in `models/pack/`, built by `tools/pipeline/`; their source sculpts and authors are listed there and on the game's Scripture page. Other third-party files: three.js (`vendor/`, MIT) and the Marcellus and Alegreya Sans typefaces (`fonts/`, SIL Open Font License).
