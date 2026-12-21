extends "res://tools/playtest.gd"
## v1.0 balance sweep: tools/playtest.gd with fairer gauntlet gear. The gauntlet's 8 items are random slots seeded
## per class+boss, so some classes walked tier 4 with a level-1 weapon every time (Watchman 70 dps, Horseman 60, the
## others 140-380). Here each geared character also finds three weapons of the area level (magic, magic, rare; the
## game's smart loot leans 55% toward the kit's melee/ranged), as a player who has walked the earlier tiers would.
## Same arguments as playtest.gd, e.g.:
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/balance_sweep.gd --touch --noquests --roads=parish --tier=5 --runs=2

var _geared := {}

func _equip_upgrades(p: Player) -> int:
	var c = Game.ch()
	var key = "%s|%d" % [str(c.get("name", "")), int(Game.profile.get("tier_max", 0))]
	if (gauntlet_mode or full_road or g_tier > 0) and not _geared.has(key):
		_geared[key] = true
		var r = RandomNumberGenerator.new(); r.seed = hash(key) ^ rng.randi()
		var lvl = maxi(1, int(c.level) - 1)
		for rar in ["magic", "magic", "rare"]:
			Game.add_item(Items.generate(lvl, r, rar, 0.0, "weapon"), false)
	return super(p)
