class_name RankSeal
extends Control
## The level seal on a card: the PixelLab medallion with the roman numeral
## I / II / III drawn as pixel strokes, so it sits exactly in the middle
## (font glyphs sit off-centre because of their ascent and descent).

const STROKE := Color("ffe08a")
const OUTLINE := Color(0.1, 0.05, 0.02)

var level := 1:
	set(value):
		level = clampi(value, 1, 5)
		queue_redraw()


static func create(seal_size: float) -> RankSeal:
	var seal := RankSeal.new()
	seal.custom_minimum_size = Vector2(seal_size, seal_size)
	seal.size = seal.custom_minimum_size
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := FigureActor._trial_sprite("ui_seal")
	if art != null:
		var rect := TextureRect.new()
		rect.texture = art
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.show_behind_parent = true
		seal.add_child(rect)
	return seal


func _draw() -> void:
	# Whole screen pixels so the strokes stay crisp.
	var stroke_w := maxf(2.0, roundf(size.x * 0.08))
	var stroke_h := roundf(size.y * 0.36)
	var gap := maxf(2.0, roundf(size.x * 0.06))
	if level >= 4:
		_draw_four_five(stroke_w, stroke_h, gap)
		return
	var total := level * stroke_w + (level - 1) * gap
	var left := roundf((size.x - total) / 2.0)
	var top := roundf((size.y - stroke_h) / 2.0)
	for i in level:
		var r := Rect2(left + i * (stroke_w + gap), top, stroke_w, stroke_h)
		draw_rect(r.grow(1.0), OUTLINE)
	for i in level:
		var r := Rect2(left + i * (stroke_w + gap), top, stroke_w, stroke_h)
		draw_rect(r, STROKE)
		draw_rect(Rect2(r.position, Vector2(stroke_w, 1)), Color.WHITE.lerp(STROKE, 0.4))


## IV and V (endless levels): a "V" of two slanted strokes, with an "I" before it for IV.
func _draw_four_five(stroke_w: float, stroke_h: float, gap: float) -> void:
	var v_w := roundf(stroke_h * 0.8)
	var total := v_w + ((stroke_w + gap) if level == 4 else 0.0)
	var left := roundf((size.x - total) / 2.0)
	var top := roundf((size.y - stroke_h) / 2.0)
	if level == 4:
		var r := Rect2(left, top, stroke_w, stroke_h)
		draw_rect(r.grow(1.0), OUTLINE)
		draw_rect(r, STROKE)
		left += stroke_w + gap
	var tip := Vector2(left + v_w / 2.0, top + stroke_h)
	for pass_i in 2:
		var width := stroke_w + (2.0 if pass_i == 0 else 0.0)
		var color := OUTLINE if pass_i == 0 else STROKE
		draw_line(Vector2(left + stroke_w / 2.0, top), tip, color, width)
		draw_line(Vector2(left + v_w - stroke_w / 2.0, top), tip, color, width)
