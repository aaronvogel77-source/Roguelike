class_name RankSeal
extends Control
## The level seal on a card: the PixelLab medallion with the roman numeral
## I / II / III drawn as pixel strokes, so it sits exactly in the middle
## (font glyphs sit off-centre because of their ascent and descent).

const STROKE := Color("ffe08a")
const OUTLINE := Color(0.1, 0.05, 0.02)

var level := 1:
	set(value):
		level = clampi(value, 1, 3)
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
