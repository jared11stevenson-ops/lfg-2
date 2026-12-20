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
			Props.add(self, "chest_base", Vector3.ZERO)
			lid = Node3D.new(); lid.position = Vector3(0, 0.5, 0.31); add_child(lid)
			Props.add(lid, "chest_lid", Vector3.ZERO, PI)
			Props.add(self, "candles", Vector3(0.75, 0, 0.2), 0.0, 0.6, false)
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.8, 0.4); _light.light_energy = 0.5; _light.omni_range = 3.5; _light.position.y = 1.0
			add_child(_light)
		"exit":
			prompt = "Leave by the Road (hold still)"
			radius = 3.0
			Props.add(self, "waystone", Vector3.ZERO, PI)
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.75, 0.4); _light.light_energy = 2.2; _light.omni_range = 9.0; _light.position.y = 2.2
			add_child(_light)
		"shrine":
			var sd: Dictionary = Data.mods.shrine[data.id]
			prompt = sd.name
			var col := Color(0.9, 0.3, 0.3) if data.id in ["blood", "dread"] else Color(1, 0.8, 0.3) if data.id in ["greed", "haste"] else Color(0.5, 0.9, 0.8) if data.id == "mending" else Color(0.5, 0.6, 1.0)
			Props.add(self, "shrine", Vector3.ZERO)
			var orb := Models.part(self, "sphere", Vector3(0.4, 0.5, 0.4), Vector3(0, 1.75, 0), col, {"emit": 3.5, "noshadow": true})
			_light = OmniLight3D.new(); _light.light_color = col; _light.light_energy = 1.6; _light.omni_range = 7.0; _light.position.y = 1.5
			add_child(_light)
			_light.position.y = 1.9
			_anim = orb
		"note":
			prompt = "Read"
			radius = 2.0
			Props.add(self, "note_stand", Vector3.ZERO, PI)
			_light = OmniLight3D.new(); _light.light_color = Color(0.9, 0.85, 0.6); _light.light_energy = 0.6; _light.omni_range = 3.0; _light.position.y = 0.8
			add_child(_light)
		"cage":
			var sv: Dictionary = Data.survivors[data.sid]
			prompt = "Free %s" % sv.name
			radius = 3.0
			Props.add(self, "cage", Vector3.ZERO)
			var rig := Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": sv.color, "hair": "#443322", "eyes": "#201010", "stoop": 0.3})
			rig.position = Vector3(0.0, 0, 0)
			add_child(rig)
			_anim = rig
		"breaker":
			prompt = "Throw the Breaker"
			Props.add(self, "breaker", Vector3.ZERO, PI)
			Models.part(self, "box", Vector3(0.08, 0.45, 0.08), Vector3(0, 1.0, -0.3), Color(0.8, 0.2, 0.2), {"emit": 2.0, "rot": Vector3(0.5, 0, 0)})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.2, 0.2); _light.light_energy = 1.5; _light.omni_range = 5.0; _light.position.y = 1.8
			add_child(_light)
		"altar_exit":
			prompt = "Walk the Road Home"
			radius = 3.5
			Props.add(self, "altar", Vector3.ZERO)
			Models.part(self, "cyl", Vector3(0.6, 8.0, 0.6), Vector3(0, 4.6, 0), Color(1, 0.85, 0.5, 0.3), {"emit": 3.0, "alpha": 0.3, "noshadow": true, "top": 1.6})
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.85, 0.5); _light.light_energy = 3.0; _light.omni_range = 12.0; _light.position.y = 2.0
			add_child(_light)
		"station":
			var sv2: Dictionary = Data.survivors[data.sid]
			prompt = "Speak with %s (%s)" % [sv2.name, sv2.role]
			radius = 3.2
		"milepost":
			prompt = "Read the Milepost (choose a road)"
			radius = 3.2
			Props.add(self, "milepost", Vector3.ZERO, 0.3)
			_light = OmniLight3D.new(); _light.light_color = Color(1, 0.7, 0.35); _light.light_energy = 1.8; _light.omni_range = 9.0; _light.position.y = 2.9
			add_child(_light)
		"stash":
			prompt = "Open the Stash (Quartermaster)"
			radius = 3.0
		"board":
			prompt = "Read the Notice Board"
			radius = 2.6
			Props.add(self, "board", Vector3.ZERO, 0.0)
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
