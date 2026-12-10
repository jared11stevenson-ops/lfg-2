# Direction chosen (10 Dec 09:00 UTC): BLOODLINE

Evidence: docs/overhaul/audit_loop.md (measured: 12 s of danger in 105 bot-minutes, 24 of 25 deaths by old age, the Age layer ~70 min away at x1 and the animal cannot change it, 22 buttons on the phone screen) and docs/overhaul/research_design.md (BLOODLINE scored 37/40 against 29 and 27). The prototypes (docs/overhaul/wip/*.patch) are the raw material.

## One sentence
Every life is a short, dangerous, upgrade-filled run of one animal; its death names a killer who will hunt your heir; and every death turns the world forward so that what your bloodline did becomes a people, and the people's crises come back to you as cards.

## The loops, rewritten
- MOMENT (one life, 4-6 minutes, thumb only): instant action. A STORYTELLER (predator / rival director) sends a telegraphed threat from your species' REAL predators or competitors every 40-90 s (shadow, sound, arrow; escapable with your body's move). Eating, killing and surviving give XP; a level-up pauses and offers 3 MUTATION cards (the first at about 0:40) that change real genes / abilities and visibly redraw the body; named synergies evolve pairs. Old age is a soft clock that ends the life at ~5 minutes at the latest, so a sitting is one life.
- GENERATION (death): the death card names the killer (a NEMESIS: it remembers you, gains rank and a title, and hunts your heir; feuds are inherited), gives an epitaph, lets you pick the heir (traits + a mutation inherited), and pays out legacy.
- AGE (between lives, 'while you slept'): each death advances the world by a block of ticks (time-sliced across frames, never one long freeze) with a short montage: what your people built, who rose, what died; the first sapient awakening is a scripted scene; crises and doctrine offers arrive as COUNCIL cards with previewed consequences that visibly change the next life (a drought changes the map, a rival ultimatum spawns raiders). Your life's work (food brought home, kills, crafts) becomes the people's growth: the animal is the engine of the people.
- PHONE SCREEN: the animal, a thumb stick, three context buttons (STRIKE / EAT-or-ACT / SPECIAL), one menu button, a goal line, XP bar. Everything else is behind the menu.

## Build order (each step must be playable and tested on its own)
1. Ascent run core merged into the normal game: XP, mutation draft, named synergies, storyteller waves with telegraphs, a life that ends by ~5 min. (proto: wip/ascent.patch)
2. Nemesis: the killer becomes a named nemesis that hunts the heir; feud text. (wip/nemesis.patch)
3. Council cards at the between-lives screen, with preview == applied effect. (wip/council.patch)
4. 'While you slept' time block (time-sliced) + awakening scene + life's work feeding the people.
5. Phone HUD strip.
6. Safe-mode-cheap feel pass (wip/feel.patch), narrator lines (wip/story.patch), discovery POIs (wip/discovery.patch), pack followers (wip/pack.patch) if budget remains.

## Hard constraints (unchanged)
Safe mode default and the whole crash-hardening stack stay; boot path no heavier; nothing in this was ever run on a real phone; the existing 85 test files stay green (update tests only for deliberate design changes, and say so).
