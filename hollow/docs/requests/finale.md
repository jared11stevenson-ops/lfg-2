# Requests from finale (v1.0)

## To polish (Settings)
- **Replay the credits from Settings.** Add a "Credits" button to `main.open_settings()` (title and pause menu):
  `_close_panel(); Credits.roll(ui, func(): pass)` (standalone roll: dark background, its own music cue, Skip button,
  frees itself when done). From the title, call `show_title()` in the callback if you want the menu refreshed.
  No settings key is needed (`credits_seen` is not used; the ending state lives in `Game.profile.story.dawn`).
- The ending reads `Game.settings.get("reduced_motion", false)` (shorter camera moves, softer dips) and
  `Game.settings.get("text_scale", 1.0)` (Dawn Road subtitles, narration, credits). Keep those key names.

## To the lead
- `tools/story_logic_test.gd`: its last check expected the chain to end after Marta's finale. Chapter IX now follows,
  so finale changed the tail of that test to: finale -> chapter IX waits -> `Story.on_dawn_done()` -> epilogue.
  (Only those lines changed; STORY TEST OK.)
- `mus_title.ogg` was regenerated (new campfire title theme, `tools/audio/finale_defs.py`, which replaces the v0.4
  registration). New: `mus_dawn.ogg`, `mus_ending.ogg`.
