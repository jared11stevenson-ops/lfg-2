extends "res://tools/balance_sweep.gd"
## v1.0.2 balance round 6 (feel): balance_sweep.gd hands the three area-level weapons out once per character and tier,
## and they are gone after the first road (sheet dps at tier 4: Watchman 228-299 on the first road, 75-109 on every
## road after it; Horseman 240-365 -> 77-104). A player who walked the earlier tiers keeps a weapon of the area level,
## so here the three weapons (magic, magic, rare; smart loot leans toward the kit) are handed out again at the start of
## every road; last road's unused ones are taken back so the bag never fills. Same arguments as playtest.gd.
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep6.gd --touch --noquests --roads=barrow --tier=4 --runs=7 --classes=watchman

var _road_geared := {}

func _equip_upgrades(p: Player) -> int:
	var c = Game.ch()
	var key = "%s|%d|%d" % [str(c.get("name", "")), int(Game.profile.get("tier_max", 0)), report.runs.size()]
	if (gauntlet_mode or full_road or g_tier > 0) and not _road_geared.has(key):
		_road_geared[key] = true
		var bag: Array = Game.bag()
		for i in range(bag.size() - 1, -1, -1):
			if bag[i].get("sweep6", false): bag.remove_at(i)
		var r = RandomNumberGenerator.new(); r.seed = hash(key) ^ rng.randi()
		var lvl = maxi(1, int(c.level) - 1)
		for rar in ["magic", "magic", "rare"]:
			var it: Dictionary = Items.generate(lvl, r, rar, 0.0, "weapon")
			it["sweep6"] = true
			Game.add_item(it, false)
	return super(p)
