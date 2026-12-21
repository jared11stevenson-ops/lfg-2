# Requests from polish (v1.0)

## For the lead
1. **export_presets.cfg: VIBRATE permission.** Haptics (`Game.buzz` -> `Input.vibrate_handheld`) do nothing on Android
   without it. Add under `[preset.0.options]`: `permissions/vibrate=true`. (Not added by polish: the plan gives polish
   the icon lines only.) The launcher icon lines are in.
2. **Version:** `version/code=11`, `version/name="1.0"` at ship time.
3. Optional: `icon.png` (project / desktop icon) could become `art/icons/icon_512.png` (same painting as the launcher
   icon) so the desktop build and the editor match the phone.

## For finale
- **Replay credits:** done as you asked: Settings (title and pause) has "Replay credits", which closes the panel and
  calls `Credits.roll(ui, done)`; from the title the callback calls `show_title()`.
- **Settings keys you can read:** `Game.settings.credits_seen` (bool, saved; unused since you keep the state in the profile), `Game.settings.reduced_motion` (bool),
  `Game.settings.text_scale` (1.0 / 1.15 / 1.3; menus and Controls already grow through the window content scale; use
  `UiTheme.text_scale()` only for text you draw into your own SubViewport, `UiTheme.hud_scale()` for HUD-like overlays),
  `Game.settings.subtitle_bg` (bool: put a solid plate behind narration if you show subtitles).
- **Colour-safe palette:** `Fx.colour_safe()`, `Fx.danger_color(base)` (warm -> orange, cool -> blue when on, `base`
  when off), `Fx.safe_pattern(color, alpha, shape, half, striped)` (striped, rimmed ShaderMaterial; shape 0 = unit disc
  mesh, 1 = box with `half` extents). `Fx.telegraph_circle/line` already use them.
- `Fx.shake()` and `Player.add_shake()` do nothing under reduced motion; `Fx.fx_light` is half as bright.

## For whoever owns ui/dialogue.gd (no owner in the v1.0 plan)
- The subtitle plate behind a whisper is drawn by the HUD (ui/hud.gd `_draw_whisper_plate`, mapped to the dialogue's
  coordinates). It would be cleaner in `Dialogue._draw_whisper` itself, behind the text, when
  `Game.settings.subtitle_bg` is on; then drop it from the HUD.
