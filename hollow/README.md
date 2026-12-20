# ASHWICK: Roads That Return
Godot 4.7 (GL Compatibility) 3D horror action RPG roguelite. Open this folder in Godot and press Play.

Controls: WASD move · Space dodge · LMB/RMB/Q/E/R skills · 1/2 flasks · F interact · I bag · K skills · P passive tree · J codex · Esc menu.

Loop: refuge → milepost (pick a road) → procedural woods → fight, loot, rescue survivors, beat the boss → extract at a stone → refuge.
Dying loses unsecured run loot. Rescued survivors unlock forge, infirmary, workshop, ritual circle, lab, kitchen, scouting.
Content is JSON in `data/`; art and audio are generated in code.

Tests: `godot --headless --path . -- --autotest` (panel/boss/extraction smoke test).
