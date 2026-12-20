# Requests from the ui helper

1. **core/items.gd `Items.tooltip`** crashes on items without a `value` key (the starting
   equipment, e.g. the Jawbone Club): `it.value` -> use `it.get("value", 0)`. The inventory works
   around it (`main._tip`), but the forge/stash/tooltips elsewhere still call `Items.tooltip` directly.
2. **Feel hooks are observer-based** (ui/feel.gd watches enemy hp / deaths / the player's dodge and
   velocity), so no actor edits were needed. If you want sharper hit-stop timing, call
   `Fx.hitstop(0.05)` from `Actor.take_hit` on crits instead (FeelDirector already does it a frame later).
3. **Enemy 3D health bars** (actors/enemy.gd `hp_bar`) still use the old flat look; restyling them
   (dark backing, blood fill, gold rim, white lag) would match the new HUD.
4. `Player.hitstop()` only slows the player; global hit-stop is now `Fx.hitstop(dur)` (Engine.time_scale,
   restored by an ignore-time-scale timer; disabled during `Game.autotest`). `main._clear_world` resets time_scale.
5. **world/loot.gd** ground-loot name labels stack on top of each other when several items drop
   together (seen in /tmp/ui_dissolve.png) — offset or fan them.
6. Lead wiring: nothing required. New class_name scripts (UiTheme, Icons, Widgets, FeelDirector,
   TitleBackdrop) need a `godot --headless --import` once so the class cache knows them.
