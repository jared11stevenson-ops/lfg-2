extends Node
func _ready():
	var ok := true
	for d in ["res://core", "res://actors", "res://world", "res://ui"]:
		var da := DirAccess.open(d)
		if da == null: continue
		for f in da.get_files():
			if f.ends_with(".gd"):
				var s = ResourceLoader.load(d + "/" + f, "", ResourceLoader.CACHE_MODE_IGNORE)
				if s == null: print("FAILED ", d, "/", f); ok = false
	print("LOAD_ALL_DONE ", ok)
	get_tree().quit()
