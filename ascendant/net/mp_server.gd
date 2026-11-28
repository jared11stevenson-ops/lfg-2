extends SceneTree
## Dedicated authoritative server: godot --headless --path . -s res://net/mp_server.gd -- port=24680 seed=7 secs=60
var net: NetNode
func _initialize():
	var port := 24680; var seed_ := 7; var secs := 60.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("port="): port = int(a.substr(5))
		if a.begins_with("seed="): seed_ = int(a.substr(5))
		if a.begins_with("secs="): secs = float(a.substr(5))
	var s := EcoSim.new(); s.generate(seed_)
	for i in 40: s.step()
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(s, "", true)
	ps.backdrop = false
	net = NetNode.new(); net.name = "Net"; net.is_server = true; net.play = ps
	root.add_child(net)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 8)
	if err != OK:
		print("[server] cannot listen: ", err)
		quit(1)
		return
	get_multiplayer().multiplayer_peer = peer
	get_multiplayer().peer_connected.connect(func(id): print("[server] peer connected ", id))
	get_multiplayer().peer_disconnected.connect(func(id):
		print("[server] peer disconnected ", id)
		if net.players.has(id) and is_instance_valid(net.players[id]): net.players[id].queue_free()
		net.players.erase(id))
	print("[server] listening on ", port, " seed ", seed_)
	await create_timer(secs).timeout
	print("[server] shutting down")
	quit()
