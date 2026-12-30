class_name Lan
extends Node
## Two keepers on one Wi-Fi. The host simulates; the guest sends inputs and renders snapshots.
signal found(ip: String, who: String); signal met(info: Dictionary); signal ready_both(); signal got_state(a: Array, ev: Array); signal got_cmd(m: Vector2, s: int, p: int); signal verdict(v: String); signal lost(); signal yielded()
const PORT := 24590; const BEACON := 24591; const PROTO := 6
var peer: ENetMultiplayerPeer; var hosting := false; var beacon: PacketPeerUDP; var ears: PacketPeerUDP; var bt := 0.0; var other := {}; var mine := {}; var n := 0; var pend: Array = []; var oks := {}
func _ready() -> void: multiplayer.peer_disconnected.connect(func(_i): _lost()); multiplayer.server_disconnected.connect(_lost); multiplayer.connection_failed.connect(_lost); multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, PROTO, mine)); multiplayer.peer_connected.connect(func(i): if hosting: hello.rpc_id(i, PROTO, mine))
## Whatever arrives is handed on once the engine has finished reading. Closing the connection from inside one of its own callbacks crashes the game.
func _tell(s: Signal, args := []) -> void: _tell_now.call_deferred(s, args, peer)
func _tell_now(s: Signal, args: Array, from: ENetMultiplayerPeer) -> void: if from and from == peer: s.emit.callv(args)   # nothing from a connection already dropped
func _lost() -> void: _tell(lost)
func host(info: Dictionary) -> int:
	mine = info; hosting = true; peer = ENetMultiplayerPeer.new(); var e := peer.create_server(PORT, 1); if e: peer = null; return e
	multiplayer.multiplayer_peer = peer; beacon = PacketPeerUDP.new(); beacon.set_broadcast_enabled(true); beacon.set_dest_address("255.255.255.255", BEACON); return OK
func listen() -> void: ears = PacketPeerUDP.new(); if ears.bind(BEACON) != OK: ears = null
func join(ip: String, info: Dictionary) -> int:
	mine = info; hosting = false; peer = ENetMultiplayerPeer.new(); var e := peer.create_client(ip, PORT)
	if e == OK: multiplayer.multiplayer_peer = peer
	return e
func close() -> void:
	var p := peer; peer = null; if p: multiplayer.multiplayer_peer = null; p.close()
	if ears: ears.close(); ears = null
	beacon = null; other = {}; oks = {}
func _process(d: float) -> void:
	bt -= d
	if beacon and other.is_empty() and bt <= 0: bt = 1.0; beacon.put_packet(("CARAPACE|%d|%s" % [PROTO, mine.get("keeper", "Keeper")]).to_utf8_buffer())
	while ears and ears.get_available_packet_count() > 0: var t := ears.get_packet().get_string_from_utf8().split("|"); if t.size() == 3 and t[0] == "CARAPACE": found.emit(ears.get_packet_ip(), t[2].left(24))
static func ips() -> Array: return Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"))
## never trust a bug from the wire: rebuild it from known keys and clamp every number
static func clean(b: Variant) -> Dictionary:
	if not b is Dictionary or not Data.SPECIES.has(b.get("species", "")): return {}
	var o := {"id": -1, "species": str(b.species), "name": str(b.get("name", "Bug")).left(16), "level": clampi(int(b.get("level", 1)), 1, Data.MAX_LEVEL), "xp": 0, "grade": clampi(int(b.get("grade", 0)), 0, 2), "wins": clampi(int(b.get("wins", 0)), 0, 9999), "gear": {}, "tint": "ffffff"}
	if b.get("morph") is String and Data.MORPHS.has(b.morph): o.morph = b.morph
	if b.get("tint") is String and Color.html_is_valid(b.tint): o.tint = b.tint
	if b.get("gear") is Dictionary:
		for s in Data.SLOTS: var g: Variant = b.gear.get(s); if g is Dictionary and Data.GEAR.has(g.get("key", "")) and Data.GEAR[g.key].slot == s and (Data.GEAR[g.key].has("tier") or Data.GEAR[g.key].has("relic")): o.gear[s] = {"id": 0, "key": str(g.key), "rarity": clampi(int(g.get("rarity", 0)), 0, 3)}; if g.get("etch") is String and g.etch in Data.etch_pool(g.key) and o.gear[s].rarity > 0: o.gear[s].etch = g.etch
	if b.get("trained") is Dictionary:   # points are capped here too, so a doctored save gains nothing
		var tr := {}; var left := Data.TRAIN_ALL
		for k in Data.TRAIN: var v := clampi(int(b.trained.get(k, 0)) if (b.trained.get(k, 0) is int or b.trained.get(k, 0) is float) else 0, 0, mini(Data.TRAIN_EACH, left)); left -= v; if v: tr[k] = v
		o.trained = tr
	if b.get("blood") is String and Data.SPECIES.has(b.blood) and b.blood != b.species: o.blood = b.blood
	if b.get("molts") is Array:
		var ms := []; for m in b.molts: if m is String and Data.MOLTS.has(m) and m not in ms and ms.size() < Data.MOLT_AT.filter(func(l): return o.level >= l).size(): ms.append(m)
		o.molts = ms
	return o
@rpc("any_peer", "reliable") func hello(proto: int, info: Dictionary) -> void:
	var b := clean(info.get("bug")); if proto != PROTO or b.is_empty(): _lost(); return
	other = {"keeper": str(info.get("keeper", "Keeper")).left(24), "bug": b, "seed": int(info.get("seed", 1)), "mate": clean(info.get("mate"))}; _tell(met, [other])
func agree() -> void: _ok(true); agreed.rpc()
@rpc("any_peer", "reliable") func agreed() -> void: _ok(false)
func _ok(me_: bool) -> void: oks[me_] = true; if oks.size() == 2: _tell(ready_both)
func send_state(a: Array, ev: Array) -> void:
	pend.append_array(ev); n += 1; if n % 2 and not a[1]: return
	state.rpc(a); if pend.size(): evs.rpc(pend); pend = []
	if a[1]: final_state.rpc(a)
@rpc("authority", "unreliable_ordered") func state(a: Array) -> void: _tell(got_state, [a, []])
@rpc("authority", "reliable") func final_state(a: Array) -> void: _tell(got_state, [a, []])
@rpc("authority", "reliable") func evs(e: Array) -> void: _tell(got_state, [[], e])
func send_cmd(c: FightSim.Cmd) -> void:
	if c.press or c.stance >= 0: act.rpc_id(1, c.move, c.stance, c.press)
	else: steer.rpc_id(1, c.move)
@rpc("any_peer", "unreliable_ordered") func steer(m: Vector2) -> void: _tell(got_cmd, [m.limit_length(1), -1, 0])
@rpc("any_peer", "reliable") func act(m: Vector2, s: int, p: int) -> void: _tell(got_cmd, [m.limit_length(1), clampi(s, -1, 2), p & 127])
func send_verdict(v: String) -> void: judged.rpc(v)
@rpc("any_peer", "reliable") func judged(v: String) -> void: if v in ["claim", "kill", "spare"]: _tell(verdict, [v])
func send_yield() -> void: gave_up.rpc_id(1)
@rpc("any_peer", "reliable") func gave_up() -> void: _tell(yielded)
