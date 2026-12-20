# story (round 3) — notes for the lead

Owned and added: core/story.gd, data/story.json, ui/dialogue.gd, ui/hints.gd, tools/shot_story.gd, tools/story_logic_test.gd.
Hooks: main.gd (story node creation, go_refuge/go_run/_on_run_done/show_text/open_station hooks, title "Continue" chapter line), core/game.gd ("story" profile default + load default), ui/hud.gd (goal card, completion flash, chapter banner).

Wiring already done; nothing required. Optional, outside my files:
- Title screen (pre-existing): with a save present there are 4 menu buttons and the footer "A cursed town. Every road returns." overlaps the Quit button (main.show_title, foot.position). Move the footer lower or the menu up.
- If touch controls are ever created after main._ready, keep `main.story` as the LAST child of main so dialogue/hint taps are handled before TouchControls (_input runs last-child-first).
- Any new place that rescues a survivor and shows a "<name> — <role>" card through main.show_text gets the rescue scene automatically.
- Screenshot/test tools: any --tool whose path does not contain "story" runs the story layer in quiet mode (goal card still drawn, no dialogue/hints/banners), so other helpers' shots are unaffected.
- Test: `xvfb-run -a godot --path . --resolution 2340x1080 -- --tool=res://tools/story_logic_test.gd` prints STORY TEST OK (it overwrites user://ashwick_save.json, like shot_ui does).
