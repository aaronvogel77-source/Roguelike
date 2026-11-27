class_name WheelView
extends Control
## The wheel of fortune: coloured segments with a pointer on top. spin_to()
## turns it a few times and lands on the given segment.

signal stopped

var segments: Array = []  # [label, color, weight]
var _angle := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(300, 300)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_segments(new_segments: Array) -> void:
	segments = new_segments
	queue_redraw()


## Start angle (radians, clockwise from the top) and width of a segment.
func _span(index: int) -> Vector2:
	var total := 0.0
	for s in segments:
		total += float(s[2])
	var start := 0.0
	for i in index:
		start += float(segments[i][2]) / total * TAU
	return Vector2(start, float(segments[index][2]) / total * TAU)


func spin_to(index: int, duration := 2.4) -> void:
	var span := _span(index)
	# The pointer is at the top: the segment's middle must end up there.
	var target := -(span.x + span.y * randf_range(0.3, 0.7)) - TAU * 5.0
	var tween := create_tween()
	tween.tween_method(func(a: float) -> void:
		_angle = a
		queue_redraw(), _angle, target, duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: stopped.emit())


func _draw() -> void:
	if segments.is_empty():
		return
	var center := size / 2
	var radius := minf(size.x, size.y) / 2 - 14
	draw_circle(center, radius + 10, Color("2a1a10"))
	draw_circle(center, radius + 6, Palette.GOLD.darkened(0.3))
	for i in segments.size():
		var span := _span(i)
		var points := PackedVector2Array([center])
		var steps := maxi(int(span.y * 24), 3)
		for k in steps + 1:
			var a := _angle + span.x + span.y * k / steps - PI / 2
			points.append(center + Vector2(cos(a), sin(a)) * radius)
		var color: Color = segments[i][1]
		draw_colored_polygon(points, color if i % 2 == 0 else color.darkened(0.15))
		draw_polyline(PackedVector2Array([center, points[1]]), Color(0, 0, 0, 0.6), 2.0)
		# Label along the middle of the segment.
		var mid := _angle + span.x + span.y / 2 - PI / 2
		var font := ThemeDB.fallback_font
		var text: String = segments[i][0]
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var at := center + Vector2(cos(mid), sin(mid)) * radius * 0.66 - text_size / 2 + Vector2(0, text_size.y * 0.75)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PARCHMENT)
	draw_circle(center, 18, Palette.GOLD)
	draw_circle(center, 10, Color("2a1a10"))
	# The pointer at the top.
	var tip := Vector2(center.x, center.y - radius + 16)
	draw_colored_polygon(PackedVector2Array([tip, Vector2(center.x - 16, center.y - radius - 16),
		Vector2(center.x + 16, center.y - radius - 16)]), Palette.GOLD)
	draw_polyline(PackedVector2Array([tip, Vector2(center.x - 16, center.y - radius - 16),
		Vector2(center.x + 16, center.y - radius - 16), tip]), Color.BLACK, 2.0)
