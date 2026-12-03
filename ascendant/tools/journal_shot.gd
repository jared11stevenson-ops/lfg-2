extends SceneTree
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps); ps.start_new(3, "rook", 60)
	for i in 6: await process_frame
	var lines := ["The Ash Rook found Corvé Commons (aerial dwellers) and seek technological dominion", "Corvé Commons devise the Bone cutter", "Corvé Commons enter the Settled age: Perch-roosts", "Corvé Commons embrace the ★ Parliament of Rooks", "Corvé Commons complete the Hall of Echoes", "Corvé Commons enter the Engineered age: Signal flights", "Corvé Commons take up the thermal road of invention alongside their own", "Corvé Commons stumble at the threshold of the Industrial age: famine"]
	var t := 40
	for l in lines:
		ps.journal.append({"tick": t, "text": l, "scope": "me"}); t += 31
	ps.journal.append({"tick": 95, "text": "The Ash Rook found Corvé Commons (aerial dwellers, colony society) and seek technological dominion by the aerial way. A flock falls silent to watch one rook show another how.", "scope": "me"})
	ps.journal.append({"tick": 110, "text": "Dorn Roost collapses (famine); 14 structures stand abandoned. The roost falls silent; the last rooks scatter to other flocks.", "scope": "me"})
	ps.journal.append({"tick": 120, "text": "Generation 1 died (old age).", "scope": "life"})
	ps.journal.append({"tick": 121, "text": "Generation 2 takes up the line.", "scope": "life"})
	ps.show_journal = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/journal.png")
	quit()
