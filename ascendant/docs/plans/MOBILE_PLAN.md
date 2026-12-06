# Mobile plan (phone-only player, Godot 4.7, GL Compatibility)

Status honesty: nothing here has been run on a real phone yet. The crash on the owner's phone is unreproduced.

## Pillars (what "AAA on a phone" needs)
1. **Starts every time.** Fallback ladder (core/touch.gd boot_*), frame-sliced boot, on-screen report of the last failed run.
2. **Playable by thumbs.** Floating stick, hold buttons, tap rows, panel pad (arrows, 1-5, tab, close), auto-aim, haptics. Done.
3. **Teaches itself without a keyboard.** Touch.say rewrites hints and first steps. Done.
4. **Readable.** Panels are drawn for 1280x720 canvas_items stretch; text 11-13 px is small on phones. NEXT: a phone text scale (UiKit) and larger panel fonts.
5. **Safe and smooth.** Safe-area insets for buttons (done); frame-time guard exists; NEXT: a quality tier picked from measured fps.
6. **Delivery.** Debug APK via GitHub link (Drive caps at 10 MB). NEXT: release template build, smaller textures.

## Backlog, in order
- DONE (5 Dec, unverified on a phone): phone view 1024x576 content scale (1.25x bigger everything, main.gd PHONE_VIEW); mate box re-fitted. Per-font tuning still open.
- PARTLY DONE (5 Dec): checkbox hit areas 24->34 px, Reroll button 48 px; the Interface size slider existed but did nothing: it now sets the window content scale (Settings.apply). Craft/end screens still unaudited.
- DONE (6 Dec, measured on the cloud VM only): quality tiers from measured fps (core/quality.gd, PerfTier): <40 fps for 8 s -> lighter drawing + 30 fps cap; <24 fps -> lightest + effects off. Per session, no recovery yet. Second pass (6 Dec, 04:47 run): art redraw cadence by time + creature-only mesh detail caps cut the dense-scene frame from 21-23 ms to 13-15 / 9-11 / 8 ms (tier 0/1/2) on the cloud VM. Creature art is still the biggest cost (~1.2-1.5 ms per draw): caching/batching is the next lever. Particles/shaders only when the phone proves it can.
- DONE (6 Dec): end screen buttons audited (340x52 px, fine for thumbs); title, pause, craft audited earlier.
- DONE (6 Dec): phone diagnostics app (diag/, release/ASCENDANT-diag.apk) for the unreproduced crash; see HANDOVER.md.
- DONE (5 Dec, tested only on the Linux build with --touch): the boot ladder steps down one level after 3 stable launches in a row (Touch.mark_stable). Full effects (safe mode off) are still a manual choice.
- Crash cause: needs the owner's on-screen report.

## Verified on the Linux build (5 Dec, not a phone)
tools/touch_ladder_sweep.sh: careful levels 0, 1 and 2 each reach the title and then start a new world into play with the player alive (software GL). Craft screen audited: buttons 40-52 px, list rows 36 px; fine.
