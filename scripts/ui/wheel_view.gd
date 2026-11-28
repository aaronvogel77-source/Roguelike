class_name WheelView
extends Control
## The wheel of fortune in pixel art: drawn small in its own viewport and
## shown 4x, so the disc, the rim with its blinking bulbs and the ticking
## pointer are real pixels (also while it turns). spin_to() turns it a few
## times and lands on the given segment.

signal stopped

const PIXEL := 3  # screen pixels per art pixel
const BULBS := 16
const RIM := Color("2a1a10")
const GOLD_DARK := Color("8a6420")

var segments: Array = []  # [label, color, weight]
var _angle := 0.0
var _spinning := false
var _won := -1.0  # time of the landing flash
var _time := 0.0
var _kick := 0.0  # pointer kick when a segment border passes
var _last_border := -1
var _box: SubViewportContainer
var _labels: Control
var _view: SubViewport
var _disc: Node2D
var _front: Node2D
var _font: Font


func _init() -> void:
	custom_minimum_size = Vector2(400, 400)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.stretch_shrink = PIXEL
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_box)
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_box.add_child(_view)
	# Labels at full resolution on top, upright, riding along with their segment.
	_labels = Control.new()
	_labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.draw.connect(_draw_labels)
	add_child(_labels)
	_disc = Node2D.new()
	_disc.draw.connect(_draw_disc)
	_view.add_child(_disc)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	_view.add_child(_front)
	_font = ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font


func set_segments(new_segments: Array) -> void:
	segments = new_segments
	_disc.queue_redraw()


## Start angle (radians, clockwise from the top) and width of a segment.
func _span(index: int) -> Vector2:
	var total := 0.0
	for s in segments:
		total += float(s[2])
	var start := 0.0
	for i in index:
		start += float(segments[i][2]) / total * TAU
	return Vector2(start, float(segments[index][2]) / total * TAU)


func spin_to(index: int, duration := 3.2) -> void:
	var span := _span(index)
	# The pointer is at the top: the segment's middle must end up there.
	var target := -(span.x + span.y * randf_range(0.3, 0.7)) - TAU * 6.0
	_spinning = true
	_won = -1.0
	var tween := create_tween()
	tween.tween_method(func(a: float) -> void:
		_angle = a
		_disc.rotation = a, _angle, target, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_spinning = false
		_won = _time
		stopped.emit())


func _process(delta: float) -> void:
	_time += delta
	var half := _view.size / 2.0
	_disc.position = half
	_front.position = half
	# The pointer kicks each time a segment border passes under it.
	if not segments.is_empty():
		var at := fposmod(-_angle, TAU)
		var border := 0
		for i in segments.size():
			if at >= _span(i).x:
				border = i
		if border != _last_border:
			if _spinning and _last_border >= 0:
				_kick = 1.0
				Sound.play("card_flip", -14.0)
			_last_border = border
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	_front.queue_redraw()
	_labels.queue_redraw()


## PixelLab parts: the gold rim with its bulbs, the pointer and the hub.
var _rim := FigureActor._trial_sprite("wheel_rim")
var _pointer := FigureActor._trial_sprite("wheel_pointer")
var _hub := FigureActor._trial_sprite("wheel_hub")


func _radius() -> float:
	if _rim != null:
		return 42.0  # just under the rim's inner edge (inner radius 41 art pixels)
	return minf(_view.size.x, _view.size.y) / 2.0 - 8.0


## The turning disc: segments with a lighter inner edge, spokes and labels.
func _draw_disc() -> void:
	if segments.is_empty():
		return
	var r := _radius()
	for i in segments.size():
		var span := _span(i)
		var color: Color = segments[i][1]
		var steps := maxi(int(span.y * 20), 3)
		var outer := PackedVector2Array([Vector2.ZERO])
		var inner := PackedVector2Array([Vector2.ZERO])
		for k in steps + 1:
			var a := span.x + span.y * k / steps - PI / 2
			outer.append(Vector2(cos(a), sin(a)) * r)
			inner.append(Vector2(cos(a), sin(a)) * (r - 3))
		_disc.draw_colored_polygon(outer, color.lightened(0.25))  # bright edge
		_disc.draw_colored_polygon(inner, color)
		var edge := Vector2(cos(span.x - PI / 2), sin(span.x - PI / 2))
		_disc.draw_line(Vector2.ZERO, edge * r, RIM, 1.0)


## Rim, bulbs, hub and pointer (they do not turn).
func _draw_front() -> void:
	var r := _radius()
	if _rim != null:
		# The rim lights up while spinning and flashes on landing.
		var glow := 1.0
		if _spinning:
			glow = 1.15 + 0.15 * sin(_time * 20.0)
		elif _won >= 0.0 and _time - _won < 1.6:
			glow = 1.4 if int((_time - _won) * 8.0) % 2 == 0 else 1.0
		_front.draw_texture(_rim, -_rim.get_size() / 2.0, Color(glow, glow, glow))
		if _hub != null:
			_front.draw_texture(_hub, -_hub.get_size() / 2.0)
		if _pointer != null:
			_front.draw_set_transform(Vector2(0, -r - 6), -_kick * 0.45)
			_front.draw_texture(_pointer, Vector2(-_pointer.get_width() / 2.0, -_pointer.get_height() + 10))
			_front.draw_set_transform(Vector2.ZERO, 0.0)
		return
	# Rim: dark band with a gold ring inside and out.
	_front.draw_arc(Vector2.ZERO, r + 3, 0, TAU, 64, RIM, 6.0)
	_front.draw_arc(Vector2.ZERO, r + 0.5, 0, TAU, 64, GOLD_DARK, 1.0)
	_front.draw_arc(Vector2.ZERO, r + 6, 0, TAU, 64, Palette.GOLD, 1.0)
	# Bulbs: chase while spinning, all flash on landing, slow blink at rest.
	for i in BULBS:
		var a := TAU * i / BULBS - PI / 2
		var on: bool
		if _spinning:
			on = (i + int(_time * 14.0)) % 4 == 0
		elif _won >= 0.0 and _time - _won < 1.6:
			on = int((_time - _won) * 8.0) % 2 == 0
		else:
			on = (i + int(_time * 2.0)) % 2 == 0
		var at := Vector2(cos(a), sin(a)) * (r + 3)
		_front.draw_rect(Rect2(at.round() - Vector2(1, 1), Vector2(2, 2)), Color("fff1b0") if on else Color("5a4020"))
	# Hub: gold disc with a dark gem.
	_front.draw_circle(Vector2.ZERO, 6, RIM)
	_front.draw_circle(Vector2.ZERO, 5, Palette.GOLD)
	_front.draw_circle(Vector2(-1, -1), 2, Color("7a1830"))
	# Pointer at the top, kicked aside when a border passes.
	_front.draw_set_transform(Vector2(0, -r - 4), -_kick * 0.45)
	var tip := PackedVector2Array([Vector2(0, 8), Vector2(-5, -4), Vector2(5, -4)])
	_front.draw_colored_polygon(PackedVector2Array([Vector2(0, 10), Vector2(-7, -5), Vector2(7, -5)]), RIM)
	_front.draw_colored_polygon(tip, Palette.GOLD)
	_front.draw_rect(Rect2(-2, -3, 2, 2), Color("fff1b0"))
	_front.draw_set_transform(Vector2.ZERO, 0.0)


## Segment labels, big and upright, at the middle of each segment.
func _draw_labels() -> void:
	if segments.is_empty():
		return
	var center := size / 2.0
	var r := _radius() * PIXEL
	for i in segments.size():
		var span := _span(i)
		var mid := _angle + span.x + span.y / 2 - PI / 2
		var text: String = segments[i][0]
		var narrow := span.y < 0.5  # thin segments: smaller text further out
		var font_size := 22 if narrow else 34
		var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := center + Vector2(cos(mid), sin(mid)) * r * (0.78 if narrow else 0.6) - Vector2(text_size.x / 2, -text_size.y * 0.3)
		_labels.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0.05, 0.02, 0.04))
		_labels.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.PARCHMENT)
