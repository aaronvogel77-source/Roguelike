class_name EventAmbience
extends Control
## Gentle animation over an event's PixelLab background: rising embers,
## drifting mist, sparks, soul wisps or falling blood drops, drawn as square
## pixels so they match the art. Purely visual, ignores input.

const PIXEL := 4.0
const LOOKS := {
	"altar": ["embers", Color("ff5a3a")], "duel": ["embers", Color("ffb050")],
	"tax_raid": ["sparks", Color("ffd860")], "fusion_altar": ["sparks", Color("ffd860")],
	"fortune_teller": ["sparks", Color("c8a0ff")], "mirror": ["sparks", Color("b8dcff")],
	"soul_trader": ["wisps", Color("8fd8ff")], "blood_moon": ["drops", Color("d0202c")],
	"cursed_well": ["mist", Color("a070e0")], "curse_fog": ["mist", Color("9060d0")],
	"plague": ["mist", Color("90c060")], "grave_robber": ["mist", Color("a0b0c0")],
	"ambush": ["eyes", Color("fff0a0")],
}

var kind := "embers"
var tint := Color.WHITE
var _parts: Array = []  # [position, velocity, phase, size]
var _time := 0.0
var _rng := RandomNumberGenerator.new()


static func create(event_id: String) -> EventAmbience:
	var view := EventAmbience.new()
	var look: Array = LOOKS.get(event_id, ["embers", Color("ffb050")])
	view.kind = look[0]
	view.tint = look[1]
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view._rng.seed = hash(event_id)  # visual only: its own generator, not the run's
	return view


func _ready() -> void:
	var count := 14 if kind in ["mist", "eyes"] else 40
	for i in count:
		_parts.append(_spawn(true))


func _spawn(anywhere: bool) -> Array:
	var view := size if size.x > 0 else Vector2(1280, 720)
	var x := _rng.randf_range(0, view.x)
	var y := _rng.randf_range(0, view.y) if anywhere else (view.y + 10.0 if kind in ["embers", "sparks", "wisps"] else -10.0)
	var speed := Vector2.ZERO
	match kind:
		"embers":
			speed = Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-60, -30))
		"sparks":
			speed = Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-30, -12))
		"wisps":
			speed = Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-22, -10))
		"drops":
			speed = Vector2(0, _rng.randf_range(120, 200))
		"mist":
			speed = Vector2(_rng.randf_range(8, 20), 0)
			y = _rng.randf_range(view.y * 0.45, view.y)
		"eyes":
			y = _rng.randf_range(view.y * 0.3, view.y * 0.8)
	var part_size := PIXEL * (_rng.randi_range(14, 30) if kind == "mist" else _rng.randi_range(1, 2))
	return [Vector2(x, y), speed, _rng.randf() * TAU, part_size]


func _process(delta: float) -> void:
	_time += delta
	var view := size
	for i in _parts.size():
		var p: Array = _parts[i]
		p[0] += p[1] * delta
		var at: Vector2 = p[0]
		if at.y < -20 or at.y > view.y + 20 or at.x < -200 or at.x > view.x + 200:
			_parts[i] = _spawn(false)
			if kind == "mist":
				_parts[i][0].x = -150.0
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var at: Vector2 = (p[0] / PIXEL).floor() * PIXEL  # stay on the pixel grid
		var s: float = p[3]
		var flicker := 0.5 + 0.5 * sin(_time * 3.0 + float(p[2]))
		match kind:
			"mist":
				draw_rect(Rect2(at, Vector2(s * 2.0, s * 0.5)), Color(tint, 0.06 + 0.05 * flicker))
			"eyes":
				var open := fmod(_time + float(p[2]), 4.0) > 0.25  # they blink
				if open:
					var c := Color(tint, 0.45 + 0.4 * flicker)
					draw_rect(Rect2(at, Vector2(PIXEL, PIXEL)), c)
					draw_rect(Rect2(at + Vector2(PIXEL * 3, 0), Vector2(PIXEL, PIXEL)), c)
			"drops":
				draw_rect(Rect2(at, Vector2(PIXEL, PIXEL * 3)), Color(tint, 0.7))
			_:
				draw_rect(Rect2(at, Vector2(s, s)), Color(tint, 0.35 + 0.6 * flicker))
