class_name Flicker extends OmniLight3D
## A flame's light: never quite still, and gone when nobody is near enough to see it.
var base := 2.0; var s := 0.0; var t := 0.0
static func make(col: Color, e: float, r: float) -> Flicker: var l := Flicker.new(); l.light_color = col; l.base = e; l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.2; l.distance_fade_enabled = true; l.distance_fade_begin = 38; l.distance_fade_length = 8; l.s = randf() * 50; return l
func _process(d: float) -> void: t += d; light_energy = base * (0.86 + 0.1 * sin(t * 9.0 + s) + 0.07 * sin(t * 23.0 + s * 2.0) + 0.05 * sin(t * 3.1 + s))
static func off(n: Node) -> void: ## a neighbour close by is lighting this spot already
	for c in n.get_children(): if c is Flicker: c.queue_free()
func _ready() -> void: if global_basis.get_scale().x < 0.5: queue_free() # candles made from tiny lamps
