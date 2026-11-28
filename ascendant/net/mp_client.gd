extends SceneTree
## Headless protocol client / scripted bot. godot --headless -s res://net/mp_client.gd -- name=A arch=vole behavior=chase port=24680 secs=25
var net: NetNode
var cname := "A"
var behavior := "idle"
var my_id := -1
var seen := {}
var genomes := {}
var min_hp := {}
var t := 0.0
func _initialize():
	var port := 24680; var arch := "vole"; var secs := 25.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("name="): cname = a.substr(5)
		if a.begins_with("arch="): arch = a.substr(5)
		if a.begins_with("behavior="): behavior = a.substr(9)
		if a.begins_with("port="): port = int(a.substr(5))
		if a.begins_with("secs="): secs = float(a.substr(5))
	net = NetNode.new(); net.name = "Net"; root.add_child(net)
	net.welcomed.connect(func(seed_, ticks, id):
		my_id = id
		print("[%s] welcomed seed=%d my_critter=%d" % [cname, seed_, id]))
	net.snapshot_received.connect(_on_snap)
	net.genomes_received.connect(func(g): for k in g: genomes[k] = g[k])
	net.died.connect(func(c): print("[%s] I DIED: %s" % [cname, c]))
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client("127.0.0.1", port) != OK:
		print("[%s] connect failed" % cname)
		quit(1)
		return
	get_multiplayer().multiplayer_peer = peer
	get_multiplayer().connected_to_server.connect(func():
		print("[%s] connected" % cname)
		net.rpc_id(1, "join", arch))
	get_multiplayer().connection_failed.connect(func():
		print("[%s] connection failed" % cname)
		quit(1))
	await create_timer(secs).timeout
	var others := 0
	for id in seen:
		if id != my_id and genomes.has(id): others += 1
	var mine: Array = seen.get(my_id, [])
	print("[%s] SUMMARY my_id=%d snapshots=%d distinct=%d others_with_genomes=%d my_hp=%s min_hp=%s" % [cname, my_id, int(t * 10), seen.size(), others, str(mine[2] if mine.size() > 2 else "n/a"), str(min_hp.get(my_id, "n/a"))])
	quit()

func _on_snap(snap: Array) -> void:
	t += 0.1
	var me: Array = []
	for e in snap:
		seen[e[0]] = [e[1], e[2], e[4], e[5], e[6]]
		min_hp[e[0]] = minf(min_hp.get(e[0], 9999.0), e[4])
		if e[0] == my_id: me = e
	if me.is_empty(): return
	var mx := 0.0; var my := 0.0; var aim := 0.0; var atk := false
	match behavior:
		"chase":
			var best: Array = []; var bd := 1e9
			for e in snap:
				if e[0] != my_id and e[6] == 1:
					var d := Vector2(e[1] - me[1], e[2] - me[2]).length()
					if d < bd: bd = d; best = e
			if not best.is_empty():
				var dv := Vector2(best[1] - me[1], best[2] - me[2])
				mx = dv.normalized().x; my = dv.normalized().y; aim = dv.angle(); atk = bd < 70.0
		"wander":
			mx = cos(t * 0.3); my = sin(t * 0.3)
	net.rpc_id(1, "input", mx, my, aim, atk, false, false)
