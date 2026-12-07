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
- DONE (6 Dec, measured on the cloud VM only): quality tiers from measured fps (core/quality.gd, PerfTier): <40 fps for 8 s -> lighter drawing + 30 fps cap; <24 fps -> lightest + effects off. Per session, no recovery yet. Second pass (6 Dec, 04:47 run): art redraw cadence by time + creature-only mesh detail caps cut the dense-scene frame (means of 4-5 runs, cloud VM) from 19.7 / 17.8 / 17.5 ms to 16.2 / 10.1 / 8.9 ms (tier 0/1/2). Creature art is still the biggest cost (~1.2-1.5 ms per draw): caching/batching is the next lever. Particles/shaders only when the phone proves it can. Third pass (6 Dec, 05:47 run): Ink.strip / Ink.dome compute shading colours once per body part and keep a strip's colours per creature; per creature draw (tier 0, means of 4 runs) 1.30 -> 1.00 ms, quadrupeds 2.08 -> 1.52 ms; output checked equal to the old code by tests and by a pixel diff.
- DONE (6 Dec): end screen buttons audited (340x52 px, fine for thumbs); title, pause, craft audited earlier.
- DONE (6 Dec): phone diagnostics app (diag/, release/ASCENDANT-diag.apk) for the unreproduced crash; see HANDOVER.md.
- DONE (5 Dec, tested only on the Linux build with --touch): the boot ladder steps down one level after 3 stable launches in a row (Touch.mark_stable). Full effects (safe mode off) are still a manual choice.
- DONE (6 Dec, 06:47 run, Linux-tested only): Android Back button / back swipe steps out of the open screen instead of closing the app (core/back_nav.gd, main.gd `_go_back`); crash flag restored on focus-in. See HANDOVER.md.
- DONE (6 Dec, 07:47 run, Linux-rendered only): phone screen shapes: New World screen fits 1024-1400 px wide and scrolls by Prev/Next/swipe (all 26 animals reachable), touch button cluster and HUD overlaps fixed (HANDOVER.md).
- DONE (6 Dec, 08:47 run, Linux-rendered at 1024x576 only): title Settings, in-run panels, help (touch page), craft (scrolling problem list, pack line), pause Settings / Save slots, death/heir card and end screen audited and fixed at the narrowest phone width (HANDOVER.md). STILL OPEN (then): the same screens at 1152 / 1250 wide, people panel with a real civilisation, doctrine pick buttons, toast vs the II button, a touch way to cycle between potential mates, everything on a real phone.
- DONE (6 Dec, 09:47 run, Linux-rendered only): all of the above except the real phone: tap-to-cycle mates, scrolling people panel, people box / captions / choice buttons clear of the touch buttons, disabled buttons readable, screens checked at 1152 and 1248 wide (HANDOVER.md). STILL OPEN: hall / oracle / diplomacy panels with a real civilisation, a notch / cut-out phone, everything on a real phone.
- DONE (6 Dec, 10:47 run, Linux-rendered only): all eight diplomacy actions reachable by touch (rows tappable; only five pad keys existed), no stuck hover tooltips on phones, phone wording in diplomacy / journal / oracle; hall / oracle / diplomacy panels with a real civilisation looked at. STILL OPEN: HUD safe-area insets for notch phones, everything on a real phone. Memory measured small on Linux (350 MB peak, 16 MB textures).
- DONE (6 Dec, 11:47 run, simulated notch on Linux only): HUD / minimap / buttons inside the OS safe area (HANDOVER.md). 12:47 run: pause slide, marker arrows and the left-handed minimap fixed; title / Settings / pause looked at (clear). 13:47 run: left-handed people box moved. STILL OPEN: New World / craft frames touch a 64 unit notch; real-phone check; everything else in this plan is done on Linux only.
- DONE (7 Dec, 03:47 run, Linux only): end-to-end touch bot (tools/touch_bot.gd): SPECIAL button fixed (was dead), Secrete reachable by ACT, all other buttons and the heir card confirmed by real touch events. Multi-finger play (stick + STRIKE + DODGE) checked by the bot. STILL OPEN: the observer camera has no touch route; real-phone check.
- DONE (7 Dec, 04:47 run, Linux only): menus driven end to end by touch (tools/touch_bot_menus.gd); first-world time: quick world preselected on phones, depth cards and loading screen honest about time. STILL OPEN: measure on a real phone; a cheaper world generation (cost ~ length squared) would help more than any label.
- DONE (7 Dec, 05:47 run, Linux only): touch monkey (tools/touch_monkey.gd) clean over 12 animals; craft screen guarded; smaller title backdrop on return. STILL OPEN: long-session behaviour (thermal, memory) and everything on a real phone.
- DONE (7 Dec, 06:47 run, Linux only): first-minutes filmstrip looked at (tools/phone_first_minutes.gd); stick hint label off the minimap; two soaks (9 min windowed, 8 min headless at x64 up to 776 ticks): no script errors, no node/object leak, memory about 33 KB per world tick. STILL OPEN: the same on a real phone; thermal behaviour.
- DONE (7 Dec, 07:47 run, Linux only): a touch "Full effects" tick box (title and pause Settings) so a phone-only player can leave safe mode (default unchanged, a crash restores it); frame cap of half the refresh rate on 100 Hz+ phone screens (unmeasured). STILL OPEN: landscape-flip (sensor landscape) once the crash is understood; everything on a real phone.
- Crash cause: needs the owner's on-screen report.

## Verified on the Linux build (5 Dec, not a phone)
tools/touch_ladder_sweep.sh: careful levels 0, 1 and 2 each reach the title and then start a new world into play with the player alive (software GL). Craft screen audited: buttons 40-52 px, list rows 36 px; fine.
