# Instant start (STORY-ONBOARDING scout, narrowed to one job)

The coordinator narrowed this scout at 14:00 UTC to ONE job: a phone player taps Begin on New World and is playing within a few seconds.
The story / chapters / narrator prototype from the first session (06:10-06:30) was dropped, apart from one narrator line on the first life.

## What it does
- **Baked Young worlds.** `assets/story/young_{7,4242,31337}.ckpt` are the Young world (120 ticks of pre-history) of three seeds, saved with
  `EcoSim.save_dict()` and zstd-compressed: 290-330 KB each, 0.9 MB in all (the APK is 29 MB). Loading one takes 5-13 ms.
- **The same world, not a lookalike.** `tests/test_instant_start.gd` generates seed 7 the way the loading screen does (8 ms slices) and checks that
  `var_to_bytes(save_dict())` of the baked and the generated world are byte-identical (rng state included), and still match one tick later.
  If a simulation change breaks this, rebuild: `tools/gslot.sh $GODOT --headless --path . -s res://tools/story_bake.gd`.
- **Phone preselect.** The New World screen already preselects the Young world on a phone; its seed field now starts on one of the baked seeds
  (`ui/title.gd`, one line). Desktop (Mature preselected), a typed seed, the dice / daily buttons, Mature / Ancient worlds all generate as before:
  the depth cards stay honest.
- **Through the normal flow.** `main._on_start_new` hands the baked world to the loading screen as an already finished generation
  (`gen_sim = StoryStart.load_baked(...)`), so the existing `_process` path launches it: Scenario.apply, PlayScene, the BLOODLINE life
  (`start_ascent(arch, true)`), the first autosave. Nothing new runs at boot (no file is opened until Begin). Any failure (missing file, bad data,
  wrong tick) returns null and falls back to generation.
- **The loading screen still shows for >= 3 frames and 0.5 s.** Launching on the next frame made the Begin finger's release land on the new touch
  controls; holding half a second lets the finger lift and paints a response to the tap before the launch frame.
- **Narrator.** `core/narrator.gd` (one voice, token-filled lines, a cooldown); only its first line is used: the chronicle of a new world opens with
  one of three "start" lines, e.g. "This is {name}. {name} is a {kind}. Nobody has told {name} that the world is very large." (on a phone the
  log shows its last 3 lines, so the line may scroll away quickly; not checked on screen).
- Exports: `include_filter="assets/story/*.ckpt"` in every preset of `export_presets.cfg` (the .ckpt files are not Godot resources).

## Measured (Linux VM, xvfb software GL, a box shared with ~12 agents: absolute numbers are noisy, the ratio is not)
| | before (generated) | after (baked) |
|---|---|---|
| Begin -> first controllable frame, `tools/instant_start_time.gd` --touch 2160x1080, seed 7 vole | **63.99 s** (218 frames) | **0.69 s / 1.17 s / 1.67 s** (3 runs, the 0.5 s hold added in the last) |
| Begin -> play, real synthetic taps, `tools/touch_bot_menus.gd` (LOAD line, includes a fixed 2 s bot wait) | **60.25 s** (`--no-baked`) | **3.5-3.8 s** (4 runs) |
| Worst frame on the way (the launch frame, same work on both paths) | 939 ms | 663-995 ms |
| Worst frame in the 3 s after | 144 ms | 165-235 ms |
| Static memory after launch / peak | 95 / 112 MB | 93-96 / 112 MB |
Headless CPU cost of the pre-history itself (`tools/story_gen_time.gd`): 1.8-2.4 s; the minute on the loading screen is the 8 ms-per-frame slicing at
the low frame rate of software GL. A phone's GPU frame is faster but its CPU slower: the generated path is unknown there; the baked path is a 10 ms read.

The launch frame by phase (`tools/launch_cost.gd`, headless): load 8 ms, Scenario 0 ms, **PlayScene.start_from_sim 380-420 ms** (GameWorld.build's
per-tile loop and the first critters), start_ascent 0 ms, autosave 7 ms, first frame 200 ms. This hitch existed before and is the same on both paths;
it sits behind the painted loading screen. It is above the 150 ms target: see next steps.

## Tests and bots
- `tests/test_instant_start.gd`: 27 checks, all pass (baked loads, byte-identical to generation, only Young + baked seeds skip generation,
  the switch, phone preselect, narrator tokens and cooldown).
- `tools/touch_bot_menus.gd`: 13 steps ok up to and including "tap Begin the Age -> a run starts"; "tap II -> pause menu" FAILS on BOTH paths
  (`--no-baked` run: same failure after a 60 s load), so it is not caused by this change: the bot's `_pause_tap` opens the PhoneHud menu drawer,
  but the run screen now shows a single II button at the top right (looked at: the failure screenshot shows Lv bar, Gen 1 4:54, AUTO, II, SPECIAL /
  STRIKE / DODGE). The bot now ends cleanly on that failure instead of hanging on a null (a hung bot killed by a timeout leaves the crash sentinel,
  and the next run opened on the "last run did not finish" report, which made later bot runs fail at the title for no real reason).
- `tools/touch_bot.gd` starts a 40-tick world through `_on_start_new` directly: not baked, unaffected, not re-run.
- Full suite (once, at 9575936 + docs): TOTAL passed=12538 failed=0 files=92.

## Risks
- Only three first worlds. The species choice and mode still vary the run; more seeds cost ~300 KB each (`StoryStart.SEEDS` + rebake).
- Stale bakes: any change to generation or the first 120 ticks makes the baked world differ from what that seed would generate. The game still
  works (it is a valid world), but the byte-identity test fails until `tools/story_bake.gd` is run: the lead should rebake after merging sim changes.
- Never run on a phone. `FileAccess.open_compressed` from `res://` inside an APK is standard Godot, but untested here; the fallback is generation.
- The launch frame (0.4-1 s here, maybe 1-3 s on a phone) is still one long main-thread block.

## Next steps (in order)
1. Frame-slice `GameWorld.build` (row bands across frames behind the loading screen) or bake its terrain image next to the checkpoint: removes most of the launch hitch.
2. Fix the menus bot's pause tap for the II button (or make II the drawer), then re-run the bot.
3. More baked seeds if variety matters; or bake one seed per animal so every species starts near good land.
