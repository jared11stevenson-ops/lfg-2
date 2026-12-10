# WP3 Phone HUD strip (BLOODLINE step 5)

The phone play screen is now the animal, a stick, four thumb buttons and one MENU button. Everything else is in a drawer.
Touch only (`Touch.active`). The desktop layout is unchanged. `PhoneHud.on = false` brings back the old layout (HUD and buttons) exactly as it was. It is a switch for the lead, not a player option.

## What is on screen (right-handed; left-handed mirrors everything)
- **STRIKE** (big), **DODGE**, **SPECIAL**, and the **context button**. The context button reads EAT. When there is something to do here it reads MATE / TRADE / SEARCH / SILK / WAX instead, with "hold: eat" under the word.
  - Hold it to EAT. While the bag has room it also gathers (this replaces the old GATHER button).
  - A short tap (under 300 ms) does the verb when one is shown. The verb fires when the finger lifts.
  - The first version fired the verb on press. tools/touch_bot.gd showed that eating was then impossible while a mate stood nearby (the "EAT" hold paired instead), so I changed it.
- **DODGE has its own button.** Evidence is the touch bot's MULTI line: stick, STRIKE and DODGE are held by three fingers at once and release cleanly. DODGE cannot share a button with STRIKE.
- **MENU**: top corner on the thumb side, 64 px across.
- **Vitals** (`game/phone_hud.gd`): a 212x66 box in the top corner. It holds the name, generation and stage, then HP / FOOD / STAM as thin bars (they blink below 25 %), and age as a hair line.
- **Goal line**: one line at the top centre. It shows, in this order:
  1. a doctrine waiting ("tap 1, 2 or 3");
  2. the next first step, in phone wording ("Next: Hold EAT to graze...");
  3. "You are starving";
  4. "Carry the line on: find a mate";
  5. the first unfinished objective.
- **Hint**: the first line of the teaching hint, as a slim strip under the goal line (it was a box).
- **Chronicle**: the newest line only, as a 6 s fading toast at the bottom (it was a three-line box).
- **Mate chip**: one 48 px line at the bottom: candidate, two trait deltas, and "tap here: next". It used to be a 92 px panel at the top.
- **XP hair line**: drawn across the top while an Ascent life runs (`play.ascent`). In Ascent mode the sandbox HUD is hidden and AscentHud draws its own XP bar, so in practice this only shows if WP1 keeps the HUD visible.
- **Removed from the phone screen**: the clock/species box, the peoples box, the first-steps and objectives lists, the minimap (off at start; MENU > Minimap turns it on), the time label and the senses line.

## The MENU drawer (`game/touch_controls.gd`, MENU const)
- The drawer opens on the thumb side, full height. Its header shows the year, season and time speed.
- Rows are 52 px tall, in two columns, coloured by group:
  - **Your life**: Journal, Bloodline, Craft, Help
  - **Your people**: Your kind, Diplomacy, Oracle. Diplomacy and Oracle only appear once a people exists.
  - **World**: Minimap on/off, Hall, Snapshot
  - **Time**: Slower, Faster, Pause/Settings, Effects light/full (this is `Settings.safe_mode`; light is still the default).
- TRADE and SEARCH are only reachable through the context button.
- A row runs its action and closes the drawer. The toggles (Minimap, Effects) and the speed steps keep it open.
- A tap off the drawer closes it and is used up, so it does not start the stick. Opening a panel, a card or the pause menu also closes it.
- While the drawer is open it sits on top (`z_index`), above the nemesis plate.
- The old ids still resolve through `button_center`:
  - `graze`, `gather`, `act`, `mate`, `trade` and `search` give the context button.
  - A menu id gives its row while the drawer is open, else the MENU button. This keeps the tutorial spotlight pointing at something tappable.

## Unchanged
- The panel pad (< > UP DOWN 1-5 TAB OK CLOSE) and its per-panel table.
- The heir/doctrine buttons 1-3.
- Panel page ownership, the Hall tap/swipe and the Journal/People swipe.
- The mate-chip tap (cycles to the next mate) and death-row taps.
- Safe-area insets.
- Ascent mode's own button filter.

## Numbers (measured here, xvfb + llvmpipe software GL; nothing has run on a real phone)
| | before (classic) | after (strip) |
|---|---|---|
| buttons on screen, first minute, 1152x576 view | 21-22 | **5** |
| buttons with the Journal open | 5 (pad) | 5 (pad) |
| buttons with the menu open | n/a | 1 + 12 drawer rows |
| HUD boxes on screen | vitals, clock, first steps (3 lines), minimap, hint box, chronicle box (2-3 lines), time label, senses | vitals (compact), goal line, hint line |
| avg frame ms over 240 idle frames, 2160x1080 / 1920x1080 | 141.8 / 150.6 | 139.8 / 120.7 |
| draw calls per frame, 2160 / 1920 | 1223 / 1165 | 1118 / 1066 |
| primitives per frame, 2160 / 1920 | 69 468 / 67 220 | 68 138 / 61 585 |

The frame times come from a shared 4-core box with other agents running, so they are relative only. Draw calls and primitives are deterministic enough to say the frame cost is not worse; it is about 8 % fewer draw calls.

## Evidence
- Shots are in `docs/overhaul/shots/wp3_*`, all taken through `tools/phone_hud_shot.gd` (`--classic` gives the before set):
  - 2160x1080: before/after for the first minute, a threat (a predator next to you, a chronicle line, a hint) and left-handed; after only for the Journal open, the menu open and the left-handed menu.
  - 1920x1080: before/after for the threat, and the menu open.
- What I saw in the shots:
  - The world fills the screen, and the goal and hint read at the top.
  - The nemesis plate sits in the free centre column.
  - At 1024 width the nemesis plate was drawn over the drawer; this is fixed with `z_index`.
- tools/touch_bot.gd (1920x1080): every BTN line is ok, plus MULTI, the death card and pick0. The bot opens MENU before a drawer row. Diplomacy and Oracle report "no row before a people exists, by design".
- tools/touch_bot_menus.gd: 0 steps failed. Pause now goes MENU > Pause.

## Tests
- **New**: `tests/test_phone_strip.gd`. It checks:
  - 5 buttons on screen and the drawer rows (48 px+, inside the drawer);
  - Diplomacy and Oracle hidden before a people exists;
  - a row opening its panel and closing the drawer;
  - toggles staying open, and a tap off the drawer closing it without walking;
  - EAT holding graze + gather, and the old ids finding the context button;
  - the goal-line order;
  - the left-handed mirror;
  - the classic switch.
- **Updated on purpose, because the layout changed**:
  - `test_touch.gd`: oracle/bloodline/time/search/trade "have buttons" became drawer rows plus the context button.
  - `test_aaa30_play.gd`: the "ACT, HALL, MAP and SNAP buttons exist" check became context button + MENU + rows.
  - `test_touch_actions.gd`: graze/gather are polled through the context button.

## Hooks into others (minimal)
- `game/hud.gd`: a touch branch at the top of `_draw` calls `PhoneHud.draw`. The panel chain moved into `_draw_panels` (shared, same order).
- The touch controls set `play.show_minimap = false` once at start.
- Nothing is edited in ascent.gd, between_lives.gd, core/nemesis.gd or aaa_layer.gd.
- **For WP1**: if the life loop keeps `play.ascent` set and hides the sandbox HUD, the goal line will not show. Show it by calling `PhoneHud.goal(play)` from AscentHud. To get the strip buttons in a life, drop the Ascent filter line in `TouchControls._visible_btn`.

## Limits and judgement
- "Fewer buttons = better" is my judgement, backed by the audit (#6). Fun was not measured.
- The first steps are still in their old order, so a herbivore is told about STRIKE early (audit #11). That is not changed here.
- The ACT prompt the AAA layer draws over the animal now repeats the context button's word. I did not remove it, because it is not in my files.
