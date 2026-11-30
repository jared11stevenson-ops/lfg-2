# Depth roadmap (user-approved order: one system at a time, playable each step)
Player: bloodline hero who grows into ruler (modes 1+2). Priorities chosen: life-paths/doctrines, wonders, diplomacy/trade/first contact, visible trait evolution.

1. **Doctrines (DONE, sim/doctrine.gd)**: 16 doctrines, 3 offered per age, gated by body (wing/aquatic/burrow/communication). AI picks by ambition; the player's people picks with keys 1-3 (elders choose after 200 ticks). Bonuses feed Society.bonus; doctrines lean inventors toward their functions. HUD shows offer + held doctrines.
2. **Wonders**: 5-6 per species-kind, need rare processed materials + a structure, race between peoples (first builder claims it), grant a lasting bonus. Hook: Civ._build, Materials.processed_for, structure_art styles.
3. **Diplomacy/trade/first contact**: treaties, embargoes, tribute, espionage (tech theft), cultural influence; uses civ["rel"], allies, trade routes (civ.interact).
4. **Visible trait evolution**: per-trait trend panel from deme genomes, named mutations, selective breeding with costs for the player's bloodline.
Also open: legacy goals per species, creature-level opening, scenarios (Seven Peoples as a mode).
