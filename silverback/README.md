# Silverback

A third-person action game for the browser. A gorilla troop takes you in and gives you eight missions. Fail one and you answer for it in the stone ring, against the gorillas.

## Run

It has no build step and makes no network requests. Serve this folder with any static server:

    cd silverback
    python3 -m http.server 8000

Then open http://localhost:8000. Opening `index.html` straight from disk won't work, because browsers block module scripts on `file://`.

## Android app

`android/` wraps this folder in a small full-screen app. It works offline: every file it loads is inside the app.

    ANDROID_HOME=/path/to/sdk silverback/android/build.sh

That writes `android/build/silverback.apk`. It needs Android 8 or later. The build is signed with a public sideload key, so use your own key for a store release.

## Controls

The full list for keyboard, gamepad and touch is under Controls on the title screen and in the pause menu.

## Quality

The game picks a quality level from your graphics card and lowers the resolution if the frame rate drops. Change it in Settings, or force it with `?q=low`, `medium`, `high` or `ultra`.

## Code

| File | What it holds |
| --- | --- |
| `js/missions.js` | Missions, dialogue, ring fights, skills |
| `js/game.js` | Game loop, camera, story flow, judgement |
| `js/actors.js` | Player, gorillas, leopards, poachers |
| `js/sculpt.js`, `creatures.js`, `rig.js`, `anim.js` | Generated bodies, fur, skeletons, animation |
| `js/terrain.js`, `flora.js`, `props.js`, `sky.js` | The valley |
| `js/post.js`, `fx.js`, `audio.js` | Image effects, particles, synthesised sound |
| `vendor/` | Three.js and the two typefaces, with their licences |

Everything you see and hear is generated in code. Progress is saved in the browser.
