class_name BackNav
extends RefCounted
## What the phone's Back button or back swipe does. Android's default is to close the app at once, and on a phone with gesture navigation a thumb dragging from the screen edge
## (where the move stick sits) can trigger it by accident, losing the run. So Back steps out of whatever is open instead, and only leaves the game from the title screen with a second press.
## decide() takes a plain state dictionary and returns the action name, so it can be tested without a running game.

## A second Back press on the title screen within this many seconds exits the app.
const EXIT_WINDOW := 2.5

## state keys: end (end card is up), title (title screen is up), title_mode (its screen), play (a run is loaded), death (the heir card is up), paused (pause menu is up), panel (id of an open full-screen panel or ""), since_last (seconds since the last Back press on the title)
## actions: "ignore", "title_back" (step back one title sub-screen), "exit_hint" (first press on the title: show "press back again"), "exit", "resume" (close the pause menu), "close_panel", "escape" (same as the on-screen pause button: closes the craft screen, else pauses)
static func decide(s: Dictionary) -> String:
	if s.get("end", false): return "ignore"
	if s.get("title", false):
		var m: String = s.get("title_mode", "title")
		if m == "generating": return "ignore"
		if m != "title": return "title_back"
		return "exit" if float(s.get("since_last", 99.0)) < EXIT_WINDOW else "exit_hint"
	if not s.get("play", false): return "ignore"
	if s.get("death", false): return "ignore"
	if s.get("paused", false): return "resume"
	if str(s.get("panel", "")) != "": return "close_panel"
	return "escape"
