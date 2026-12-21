# endless requests (v0.95 The Endless Count)

Files I don't own that would finish the endgame. Everything works without them; these are the last touches.

## world/refuge.gd — the lodge's twelfth candle (Ascension cosmetic)
The plan gives each Ascension rank "a cosmetic flame colour on the refuge's lodge candle". The colour is ready:
`Endless.candle_color()` (gold at rank 0-1, then amber, red, rose, violet, blue, sky, teal, green, white at X).
In `_build_lodge` (~line 241, "the eleven-and-one candles") the flame of candle `i == 11` is built with
`Color(1, 0.8, 0.4)`. Suggest, for that one candle only:
```gdscript
var fc = Endless.candle_color() if i == 11 and Endless.rank() > 0 else Color(1, 0.8, 0.4)
Models.part(sb, "sphere", ..., fc, {"emit": ..., "noshadow": true})
```
(and the window OmniLights could take a 15% tint of it). Rebuilt on every refuge visit, so a new rank shows on
the way home.

## world/refuge.gd — milepost prompt (optional)
When a curse pick is owed (`Endless.pending_picks() > 0`) the milepost opens on the curse picker first. The
interactable's prompt could read "Milepost — a curse is owed" so the player isn't surprised.

## ui/touch.gd (optional)
The book button is the existing "codex" menu button; it now opens the collection book. A small red dot on it while
`Endless.toasts` is non-empty or a feat was earned since the book was last opened would be nice; not needed.

## Notes for the lead
- Ledger of Debts raises silver prices through `Game.spend/can_afford/cost_text`. main.gd's own silver labels use
  `_sv()`; `ui/mastery_ui.gd:326` (Siege Mark shop, silver costs) and `core/quests.gd:237` show their raw cost in
  their labels while paying the cursed price — harmless, but the label can read 30% low under that curse.
- Balance runs with curses: `tools/playtest.gd` takes `--endless_cycle=N --endless_curses=a,b` (read by
  `Endless.ensure` when a profile is made); pair with `--level=` = `Data.area_level(tier, cycle) + 1`.
