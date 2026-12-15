class_name HintNote
extends Control
## A small parchment note with an arrow pointing at the element it explains,
## one or two sentences and "Verstanden". The rest of the screen stays usable.

const WIDTH := 380.0
const ARROW := 18.0
const PARCHMENT := Color(0.86, 0.79, 0.62)
const INK := Color(0.2, 0.13, 0.08)

var hint_id := ""
var _target: Control
var _panel: PanelContainer
var _below := true


static func create(id: String, target: Control) -> HintNote:
	var note := HintNote.new()
	note.hint_id = id
	note._target = target
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_to_group("hint_note")
	return note


func _ready() -> void:
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PARCHMENT
	style.border_color = Color(0.45, 0.3, 0.15)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var title := Label.new()
	title.text = tr("HINT_" + hint_id.to_upper() + "_TITLE")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.12, 0.08))
	title.add_theme_constant_override("outline_size", 0)  # dark ink on parchment: no black edge
	column.add_child(title)
	var text := Label.new()
	_text = text
	var key := "HINT_" + hint_id.to_upper()
	if ItemText.salvo and tr(key + "_SALVO") != key + "_SALVO":  # Salven-Prototyp: its own explanation
		key += "_SALVO"
	text.text = tr(key)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(WIDTH - 24, 0)
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)
	var ok := Button.new()
	ok.text = tr("HINT_OK")
	ok.add_theme_font_size_override("font_size", 18)
	ok.custom_minimum_size = Vector2(140, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(_dismiss)
	column.add_child(ok)
	add_child(_panel)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	_place.call_deferred()
	# The screen may still be settling (containers, scaled cards): look again once it has.
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_inside_tree():
			_place())


func _dismiss() -> void:
	Hints.mark_seen(hint_id)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_callback(queue_free)


## Below the target if there is room, otherwise above; kept on screen.
var _side := 0  # 0 above/below, 1 right of the target, -1 left of it
var _spotlight := false
var _text: Label


func _place() -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		queue_free()
		return
	var rect := _target.get_global_rect()
	var note_size := _panel.get_combined_minimum_size()
	var view := get_viewport_rect().size
	# Layout rule: the note sits where it covers no button, card or text.
	var avoid := FreeSpot.obstacles(get_tree().root, [self, _target])
	var at := FreeSpot.find(note_size, rect, avoid, view, ARROW)
	# No free place at full width: a narrower (taller) note may fit beside the
	# target instead of half covering its neighbour (owner rule: no overlap).
	if FreeSpot.cover(at, note_size, rect, avoid) > 1.0:
		for width in [WIDTH * 0.8, WIDTH * 0.66, WIDTH * 0.56]:
			var narrow := _size_at(width, note_size)
			var spot := FreeSpot.find(narrow, rect, avoid, view, ARROW)
			if FreeSpot.cover(spot, narrow, rect, avoid) <= 1.0:
				_panel.custom_minimum_size.x = width
				_text.custom_minimum_size.x = width - 24.0
				_panel.size = narrow
				note_size = narrow
				at = spot
				break
	# No free place on a full screen: the note becomes a small dialog - the
	# screen is dimmed except the explained element, so nothing is half covered.
	# (It keeps the place that covers the least: cards like the hero stay visible.)
	_spotlight = FreeSpot.cover(at, note_size, rect, avoid) > 1.0
	_panel.global_position = at
	var box := Rect2(at, note_size)
	_below = box.position.y >= rect.end.y
	_side = 0
	if box.position.x >= rect.end.x:
		_side = 1
	elif box.end.x <= rect.position.x:
		_side = -1
	elif box.end.y <= rect.position.y:
		_below = false
	queue_redraw()


## The note's size at another width: the text wraps into more lines.
func _size_at(width: float, full: Vector2) -> Vector2:
	var font := _text.get_theme_font("font")
	var lines := func(w: float) -> float:
		return font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, w, 18).y
	var extra: float = float(lines.call(width - 24.0)) - float(lines.call(WIDTH - 24.0))
	return Vector2(width, full.y + maxf(0.0, extra))


func _process(_delta: float) -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		queue_free()
		return
	# A full-screen overlay (wheel, talents, fusion ...) has the stage: hide meanwhile.
	var covered := false
	for node in get_tree().get_nodes_in_group("modal"):
		if node is CanvasItem and node.is_visible_in_tree():
			covered = true
			break
	visible = not covered


func _draw() -> void:
	if _panel == null or not is_instance_valid(_target):
		return
	var rect := _target.get_global_rect()
	rect.position -= global_position  # draw in this note's own space
	var panel_pos := _panel.global_position - global_position
	if _spotlight:  # dim everything but the target, gold edge around it
		var dim := Color(0, 0, 0, 0.62)
		var full := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(0, 0, full.size.x, rect.position.y), dim)
		draw_rect(Rect2(0, rect.end.y, full.size.x, full.size.y - rect.end.y), dim)
		draw_rect(Rect2(0, rect.position.y, rect.position.x, rect.size.y), dim)
		draw_rect(Rect2(rect.end.x, rect.position.y, full.size.x - rect.end.x, rect.size.y), dim)
		draw_rect(rect.grow(2), Palette.GOLD, false, 3.0)
	if _side != 0:  # arrow points sideways at the target
		var tip_y_side := clampf(rect.get_center().y, panel_pos.y + 16, panel_pos.y + _panel.size.y - 16)
		var base_x := panel_pos.x if _side > 0 else panel_pos.x + _panel.size.x
		var tip_x_side := base_x - ARROW + 2 if _side > 0 else base_x + ARROW - 2
		var side_points := PackedVector2Array([Vector2(base_x, tip_y_side - 12), Vector2(base_x, tip_y_side + 12), Vector2(tip_x_side, tip_y_side)])
		draw_colored_polygon(side_points, PARCHMENT)
		draw_polyline(PackedVector2Array([side_points[0], side_points[2], side_points[1]]), Color(0.45, 0.3, 0.15), 3.0)
		return
	var tip_x := clampf(rect.get_center().x, panel_pos.x + 16, panel_pos.x + _panel.size.x - 16)
	var base_y := panel_pos.y if _below else panel_pos.y + _panel.size.y
	var tip_y := base_y - ARROW + 2 if _below else base_y + ARROW - 2
	var points := PackedVector2Array([Vector2(tip_x - 12, base_y), Vector2(tip_x + 12, base_y), Vector2(tip_x, tip_y)])
	draw_colored_polygon(points, PARCHMENT)
	draw_polyline(PackedVector2Array([points[0], points[2], points[1]]), Color(0.45, 0.3, 0.15), 3.0)
