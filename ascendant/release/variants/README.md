# ASCENDANT engine-test APKs (install side by side with the game)

The phone "crashes immediately" on the game and we cannot tell from here whether it is the Godot engine / the phone's GPU driver or our game code. These are tiny apps that contain NO game code: one screen of text, no shaders, no audio, no assets. They install next to the game and next to each other (own package names), signed with the same debug key as the game. Nothing here has ever run on a phone; that is what these are for.

| Icon label | File | Package | What it is | Size |
|---|---|---|---|---|
| ASCENDANT diag (already shipped) | `release/ASCENDANT-diag.apk` | com.ascendant.diag | variant A: the existing diagnostics APK built from the game project (the game's engine and export settings) | existing |
| ASC F gl | `ASC-F-gl.apk` | com.ascendant.etest.gl | variant F: the game's exact configuration (OpenGL "gl_compatibility" renderer, 64-bit arm only, same export template) with a minimal scene | 28.5 MB |
| ASC B vulkan | `ASC-B-vulkan.apk` | com.ascendant.etest.vk | variant B: the "mobile" renderer (Vulkan) with the OpenGL fallback on (`rendering/rendering_device/fallback_to_opengl3` = true), 64-bit arm only | 28.5 MB |
| ASC D arm32+64 | `ASC-D-arm32plus64.apk` | com.ascendant.etest.v7 | variant D: OpenGL like F but the APK also carries the 32-bit arm libraries (`armeabi-v7a` plus `arm64-v8a`) | 57.8 MB |

Suggested order: A, F, D, B. One message with the four results is enough.

## What the screen shows
Title `ENGINE TEST <id>` and "if you can read this, the engine started", then: GPU name and vendor, GPU driver and API version, the renderer in use (`gl_compatibility via opengl3`, or `mobile via vulkan`), Android version and phone model, the Godot version and CPU architecture (`arm64` or `arm32`), screen size and safe area, memory use, and a live line `FRAME n  t s  fps` plus a sweeping yellow bar and a spinning orange square (if they stop, the app froze). Touching anywhere changes the background colour and bumps the `touch` counter (proves input works). If the text is too tall for the screen it shrinks a little, never below 30 px.

## How to read the result
- Opens and shows the text: the engine starts on that phone with that renderer. Frame counter running, colour changes on touch: rendering and input both work.
- B shows `renderer: mobile via vulkan`: Vulkan works. B shows `gl_compatibility via opengl3`: Vulkan failed on this phone and the engine fell back to OpenGL (so F and B behave the same).
- D shows `arch: arm32`: the phone runs the 32-bit build (an old or 32-bit-only phone); `arm64`: it uses the 64-bit libraries as F does.
- Closes at once / black or white screen / "keeps stopping" / will not install: that variant is the failing configuration.

What it tells us (a guide, not a proof):
- F fails, B opens: the phone's OpenGL ES driver is the problem; ship the Vulkan build.
- F and B both fail, D opens: the phone wants 32-bit libraries.
- F opens but the game fails: the engine and renderer are fine, so the problem is in the game (memory, a boot step, a feature), and the game's own crash report is what we need next.
- All fail (A too): engine or device compatibility; the phone model and Android version below then matter most.
- A fails but F opens: something in the game project (not the engine) breaks at start.

The same text is written to `user://enginetest.txt`. On a phone that file is private to the app and only readable with a computer and adb, so the owner should simply read the screen or take a screenshot.

## Three questions to ask the owner
1. For each icon (ASCENDANT diag, ASC F gl, ASC D arm32+64, ASC B vulkan): did it install, and when tapped did it show the text, flash and close, or stay black or white? Any install message such as "not compatible" or "blocked by Play Protect"?
2. For the ones that opened: what do the GPU, renderer, OS and Godot / arch lines say (a screenshot is best), do the FRAME counter and the yellow bar keep moving, and does touching change the colour?
3. Which phone model and Android version is it (Settings, About phone), and does the game itself show anything at all (the Godot logo, a black screen) before it closes?

## Build and verification (done on the Linux box; no phone was available)
- Source: `variants/enginetest/` (own `project.godot`, `main.tscn`, `main.gd`, `export_presets.cfg`, icons copied from `art/icon/diag_*`). Rebuild: `variants/enginetest/build.sh [F B D]` (exports from a scratch copy whose `project.godot` is rewritten per variant; uses the Godot 4.7 template and the debug keystore from the editor settings, like the game).
- B setting, exactly: `rendering/renderer/rendering_method="mobile"` and `rendering/renderer/rendering_method.mobile="mobile"` (the second is Godot's default, so the exported `project.binary` stores only the first), `rendering/rendering_device/fallback_to_opengl3=true` (also the default in 4.7; the screen's project-config line in the file shows the value read at run time). On Linux without a Vulkan surface B printed "switching to OpenGL 3" and drew the screen through the fallback, so the fallback path itself works; it was not possible to run real Vulkan here.
- Static checks per APK with `tools/verify_apk.sh`: signature verifies (v2, v3), debug certificate SHA-256 `ab9a6f37...969806e` (same as the game), distinct packages, versionCode 1, minSdk 24, no permissions declared, ABIs: F and B arm64-v8a only, D arm64-v8a plus armeabi-v7a. The 64-bit libraries are 16 KB aligned (0x4000); the 32-bit libraries in D are only 4 KB aligned (0x1000), which matters only on phones that use 16 KB memory pages.
- Run on Linux (xvfb, opengl3, 1152x576): F and B drew correctly (I looked at the screenshots; D ran and printed the same lines but its screenshot was not viewed), the frame counter and bar run, and a synthetic touch and a mouse click each changed the background (checked with a throwaway script, not on a touchscreen).
