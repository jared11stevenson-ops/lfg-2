class_name NetNode
extends Node
## Authoritative multiplayer. The SERVER runs the whole simulation; clients send ONLY inputs
## (move/aim/attack/dodge/ability) and receive snapshots. Clients never report positions or damage.
signal welcomed(seed_: int, ticks: int, my_id: int)
signal snapshot_received(snap: Array)
signal genomes_received(g: Dictionary)
signal died(cause: String)
const SNAP_RADIUS := 1300.0
var is_server := false
var play: PlayScene
var history_ticks := 40
var players := {}        # peer_id -> Critter (server)
var known := {}          # peer_id -> {critter_id: true}  genomes already sent
var snap_t := 0.0
var log_lines: Array = []

@rpc("any_peer", "reliable")
func join(arch: String) -> void:
	if not is_server: return
	var pid := multiplayer.get_remote_sender_id()
	if players.has(pid): return
	var c := play.spawn_player_critter(arch)
	players[pid] = c; known[pid] = {}
	c.died.connect(func(victim, killer):
		var kn := "nature"
		if killer is Critter: kn = "critter %d (%s%s)" % [killer.id, killer.sp_name, ", PLAYER" if killer.is_player else ""]
		_log("critter %d (peer %d) killed by %s" % [victim.id, pid, kn]))
	_log("peer %d joined as %s (critter %d)" % [pid, c.sp_name, c.id])
	rpc_id(pid, "welcome", play.sim.seed_, history_ticks, c.id)

@rpc("authority", "reliable")
func welcome(seed_: int, ticks: int, my_id: int) -> void:
	welcomed.emit(seed_, ticks, my_id)

## Inputs are clamped server-side; there is no way to send a position.
@rpc("any_peer", "unreliable_ordered")
func input(mx: float, my: float, aim: float, attack: bool, dodge: bool, ability: bool) -> void:
	if not is_server: return
	var pid := multiplayer.get_remote_sender_id()
	if not players.has(pid): return
	var c: Critter = players[pid]
	if not is_instance_valid(c): return
	var v := Vector2(clampf(mx, -1.0, 1.0), clampf(my, -1.0, 1.0))
	if v.length() > 1.0: v = v.normalized()
	c.move_dir = v
	c.aim = aim if is_finite(aim) else 0.0
	c.use_aim = true
	if attack: c.start_attack()
	if dodge: c.dodge()
	if ability: c.use_ability()

@rpc("authority", "unreliable_ordered")
func snapshot(arr: Array) -> void:
	snapshot_received.emit(arr)

@rpc("authority", "reliable")
func genomes(d: Dictionary) -> void:
	genomes_received.emit(d)

@rpc("authority", "reliable")
func you_died(cause: String) -> void:
	died.emit(cause)

func _log(s: String) -> void:
	log_lines.append(s)
	print("[net] ", s)

func _process(dt: float) -> void:
	if not is_server or play == null: return
	var alive := []
	for pid in players.keys():
		var c: Critter = players[pid]
		if not is_instance_valid(c) or c.is_queued_for_deletion():
			players.erase(pid); known.erase(pid)
			rpc_id(pid, "you_died", "slain or aged out")
			_log("peer %d's individual died" % pid)
		else: alive.append(c.position)
	if not alive.is_empty():
		var sum := Vector2.ZERO
		for p in alive: sum += p
		play.focus = sum / alive.size()
	snap_t -= dt
	if snap_t > 0.0: return
	snap_t = 0.1
	for pid in players.keys():
		var me: Critter = players[pid]
		var snap := []; var newg := {}
		for cc in play.critters:
			var o: Critter = cc
			if not is_instance_valid(o) or o.position.distance_to(me.position) > SNAP_RADIUS: continue
			snap.append([o.id, o.position.x, o.position.y, o.heading, o.hp, o.hp_max, 1 if o.is_player else 0])
			if not known[pid].has(o.id):
				known[pid][o.id] = true
				newg[o.id] = [o.genome, o.bp, o.sp, o.sp_name, o.id]
		if not newg.is_empty(): rpc_id(pid, "genomes", newg)
		rpc_id(pid, "snapshot", snap)
