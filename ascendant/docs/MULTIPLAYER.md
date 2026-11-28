# Multiplayer — status (honest)

## What is implemented and was demonstrated
- `net/net_node.gd`: authoritative ENet protocol. Server runs the full simulation and critters; clients send ONLY inputs (move, aim, attack, dodge, ability) which the server clamps; there is no message that carries a client position or damage. Snapshots (10 Hz, 1300px radius) + one-time genome delivery for rendering.
- `net/mp_server.gd` (headless dedicated server), `net/mp_client.gd` (headless protocol client / scripted bot).
- `tools/mp_test.sh`: starts 1 server + 2 client PROCESSES. Observed output (2026-11-28): both clients connected and were welcomed with the world seed; each received snapshots of 40-50 other creatures with genomes; client A (behavior=chase) bit client B; server log: `critter 20 (peer ...) killed by critter 19 (Meadow Vole, PLAYER)`; B received `you_died`.

## NOT implemented / NOT claimed
- No graphical multiplayer client (clients are headless bots; the world-regeneration-from-seed + snapshot rendering path is not built).
- No persistence of multiplayer worlds/characters across server restarts.
- No PvP governance: no laws, protected social spaces, reputation, safe zones, criminal consequences. As it stands any player may kill any other anywhere, which the design forbids as an optimal strategy.
- No authentication, anti-cheat beyond input clamping, lag compensation, or load testing (tested with 2 clients on localhost).
- Server spawns world critters around the mean of player positions only; widely separated players will see sparse worlds.
- The test uses the species the sim provides: in seed 7 both bots ended up as Meadow Voles (the stoat founder lineage was not alive).
