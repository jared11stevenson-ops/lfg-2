class_name Interactable
extends Node3D
## Anything the player can press F on in the world.

var kind := "chest"
var prompt := "Interact"
var data: Dictionary = {}
var used := false
var radius := 2.4
var _anim: Node3D
var _light: OmniLight3D
var lid: Node3D

func setup(k: String, pos: Vector3, d: Dictionary = {}) -> Interactable:
	kind = k
	data = d
	Game.world.add_child(self)
	global_position = pos
	add_to_group("interactables")
	_build()
	return self

func _build() -> void:
	match kind:
		"chest":
			prompt = "Open Chest"
			var body := Models.part(self, "box", Vector3(1.0, 0.5, 0.65), Vector3(0, 0.25, 0), Color(0.35, 0.22, 0.1))
			Models.part(self, "box", Vector3(1.04, 0.08, 0.69), Vector3(0, 0.1, 0), Color(0.55, 0.5, 0.25), {"metal": 0.6})
			lid = Node3D.new(); lid.position = Vector3(0, 0.5, 0.32); add_child(lid)
			Models.part(lid, "box", Vector3(1.0, 0.18, 0.65), Vector3(0, 0.09, -0.32), Color(0.4, 0.26, 0.12))
			Models.part(lid, "box", Vector3(0.1, 0.12, 0.05), Vector3(0, 0.0, -0.66), Color(0.9, 0.8, 0.3), {"emit": 1.2})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.8, 0.4); _light.light_energy = 0.5; _light.omni_range = 3.5; _light.position.y = 1.0
			add_child(_light)
		"exit":
			prompt = "Leave by the Road (hold still)"
			radius = 3.0
			Models.part(self, "box", Vector3(0.7, 2.6, 0.5), Vector3(0, 1.3, 0), Color(0.35, 0.35, 0.36))
			Models.part(self, "box", Vector3(0.5, 0.3, 0.52), Vector3(0, 2.7, 0), Color(0.3, 0.3, 0.32))
			Models.part(self, "box", Vector3(0.3, 0.18, 0.04), Vector3(0, 1.8, -0.26), Color(1, 0.9, 0.7), {"emit": 1.0})
			Models.part(self, "sphere", Vector3(0.28, 0.34, 0.28), Vector3(0.5, 2.0, 0), Color(1, 0.7, 0.3), {"emit": 4.0, "noshadow": true})
			Models.part(self, "cyl", Vector3(5.0, 0.04, 5.0), Vector3(0, 0.03, 0), Color(1, 0.8, 0.4, 0.3), {"emit": 1.0, "alpha": 0.3, "noshadow": true})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.75, 0.4); _light.light_energy = 2.2; _light.omni_range = 9.0; _light.position.y = 2.2
			add_child(_light)
		"shrine":
			var sd: Dictionary = Data.mods.shrine[data.id]
			prompt = sd.name
			var col := Color(0.9, 0.3, 0.3) if data.id in ["blood", "dread"] else Color(1, 0.8, 0.3) if data.id in ["greed", "haste"] else Color(0.5, 0.9, 0.8) if data.id == "mending" else Color(0.5, 0.6, 1.0)
			Models.part(self, "box", Vector3(1.2, 0.8, 1.2), Vector3(0, 0.4, 0), Color(0.3, 0.3, 0.3))
			Models.part(self, "box", Vector3(0.9, 0.12, 0.9), Vector3(0, 0.86, 0), Color(0.25, 0.25, 0.27))
			Models.part(self, "sphere", Vector3(0.45, 0.6, 0.45), Vector3(0, 1.4, 0), col, {"emit": 3.5, "noshadow": true})
			_light = OmniLight3D.new(); _light.light_color = col; _light.light_energy = 1.6; _light.omni_range = 7.0; _light.position.y = 1.5
			add_child(_light)
			_anim = get_child(2)
		"note":
			prompt = "Read"
			radius = 2.0
			Models.part(self, "box", Vector3(0.5, 0.05, 0.35), Vector3(0, 0.35, 0), Color(0.85, 0.8, 0.65), {"emit": 0.6, "rot": Vector3(-0.3, 0, 0)})
			Models.part(self, "cyl", Vector3(0.06, 0.35, 0.06), Vector3(0, 0.17, 0.05), Color(0.3, 0.2, 0.1))
			_light = OmniLight3D.new(); _light.light_color = Color(0.9, 0.85, 0.6); _light.light_energy = 0.6; _light.omni_range = 3.0; _light.position.y = 0.8
			add_child(_light)
		"cage":
			var sv: Dictionary = Data.survivors[data.sid]
			prompt = "Free %s" % sv.name
			radius = 3.0
			for i in 10:
				var a := TAU * float(i) / 10.0
				Models.part(self, "cyl", Vector3(0.06, 2.2, 0.06), Vector3(cos(a) * 1.1, 1.1, sin(a) * 1.1), Color(0.3, 0.28, 0.26), {"metal": 0.5})
			Models.part(self, "cyl", Vector3(2.4, 0.08, 2.4), Vector3(0, 2.2, 0), Color(0.3, 0.28, 0.26))
			var rig := Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": sv.color, "hair": "#443322", "eyes": "#201010", "stoop": 0.3})
			rig.position = Vector3(0.0, 0, 0)
			add_child(rig)
			_anim = rig
		"breaker":
			prompt = "Throw the Breaker"
			Models.part(self, "box", Vector3(0.9, 1.4, 0.4), Vector3(0, 0.7, 0), Color(0.25, 0.28, 0.3))
			Models.part(self, "box", Vector3(0.1, 0.5, 0.1), Vector3(0, 1.0, -0.25), Color(0.8, 0.2, 0.2), {"emit": 2.0, "rot": Vector3(0.5, 0, 0)})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.2, 0.2); _light.light_energy = 1.5; _light.omni_range = 5.0; _light.position.y = 1.8
			add_child(_light)
		"altar_exit":
			prompt = "Walk the Road Home"
			radius = 3.5
			Models.part(self, "cyl", Vector3(3.0, 0.2, 3.0), Vector3(0, 0.1, 0), Color(0.3, 0.3, 0.32))
			Models.part(self, "cyl", Vector3(0.5, 6.0, 0.5), Vector3(0, 3.0, 0), Color(1, 0.85, 0.5, 0.4), {"emit": 3.0, "alpha": 0.4, "noshadow": true})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.85, 0.5); _light.light_energy = 3.0; _light.omni_range = 12.0; _light.position.y = 2.0
			add_child(_light)
		"station":
			var sv2: Dictionary = Data.survivors[data.sid]
			prompt = "Speak with %s (%s)" % [sv2.name, sv2.role]
			radius = 3.2
		"milepost":
			prompt = "Read the Milepost (choose a road)"
			radius = 3.2
			Models.part(self, "box", Vector3(0.35, 2.4, 0.35), Vector3(0, 1.2, 0), Color(0.4, 0.35, 0.3))
			for i in 3:
				Models.part(self, "box", Vector3(1.2, 0.3, 0.06), Vector3(0.5, 1.4 + i * 0.38, 0), Color(0.5, 0.42, 0.3), {"rot": Vector3(0, i * 0.35 - 0.3, 0)})
			Models.part(self, "sphere", Vector3(0.2, 0.26, 0.2), Vector3(0, 2.55, 0), Color(1, 0.7, 0.3), {"emit": 4.0, "noshadow": true})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.7, 0.35); _light.light_energy = 1.6; _light.omni_range = 8.0; _light.position.y = 2.6
			add_child(_light)
		"stash":
			prompt = "Open the Stash (Quartermaster)"
			radius = 3.0
		"board":
			prompt = "Read the Codex Board"
			radius = 2.6
			Models.part(self, "box", Vector3(1.8, 1.2, 0.08), Vector3(0, 1.5, 0), Color(0.3, 0.2, 0.12))
			Models.part(self, "box", Vector3(0.1, 1.8, 0.1), Vector3(-0.8, 0.9, 0), Color(0.25, 0.18, 0.1))
			Models.part(self, "box", Vector3(0.1, 1.8, 0.1), Vector3(0.8, 0.9, 0), Color(0.25, 0.18, 0.1))
			for i in 6:
				Models.part(self, "box", Vector3(0.3, 0.38, 0.01), Vector3(-0.6 + (i % 3) * 0.55, 1.3 + (i / 3) * 0.5, -0.05), Color(0.85, 0.8, 0.65), {"rot": Vector3(0, 0, randf_range(-0.1, 0.1))})
		"gate":
			prompt = "Take the Road"
			radius = 3.0

func use(p: Player) -> void:
	if used and kind not in ["station", "milepost", "stash", "board", "exit", "altar_exit"]: return
	Game.world.on_interact(self, p)

func mark_used() -> void:
	used = true
	if _light: _light.light_energy = 0.0
	if kind == "chest" and lid:
		var tw := create_tween()
		tw.tween_property(lid, "rotation:x", -1.2, 0.4)
	if kind == "shrine" and _anim:
		_anim.visible = false
	prompt = ""

func _process(dt: float) -> void:
	if _anim and kind == "shrine" and not used:
		_anim.position.y = 1.4 + sin(Time.get_ticks_msec() * 0.003) * 0.08
	if _light and kind in ["exit", "milepost", "note", "shrine"] and not used:
		_light.light_energy *= 1.0
