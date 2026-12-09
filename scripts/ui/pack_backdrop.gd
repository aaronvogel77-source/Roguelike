class_name PackBackdrop
extends Control
## Full-screen PixelLab scene behind a pack opening and the pick overlay that
## follows: one scene per pack kind (forge, tarot study, reliquary, abyss, soul
## well, treasure hoard, crypt treasury). The 8-frame loop plays back and forth
## like the event scenes; a dark dim and a vignette keep the cards readable.

## Pack type → scene ("pack_<kind>.png" + "pack_<kind>_anim.png").
const KINDS := {"equipment": "equipment", "arcana": "arcana", "relic": "relic", "legend": "relic",
	"endless_relic": "endless_relic", "soul": "soul", "loot": "loot", "crypt": "crypt"}
## Dim over the scene (the centre stays calm under cards and title).
const DIM := 0.45

var _art: TextureRect
var _frames: Array = []
var _time := 0.0


## The scene for a pack kind, or null when there is no art (then the caller keeps its plain dim).
static func create(kind: String) -> PackBackdrop:
	var id := "pack_" + String(KINDS.get(kind, "arcana"))
	var still := FigureActor._trial_sprite(id)
	var strip := FigureActor._trial_sprite(id + "_anim")
	if still == null and strip == null:
		return null
	var view := PackBackdrop.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view._art = TextureRect.new()
	view._art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view._art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view._art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # crop, never stretch
	view._art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view._art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view._art.texture = still
	if strip != null:
		var frame_w := strip.get_width() / 8
		for i in 8:
			var frame := AtlasTexture.new()
			frame.atlas = strip
			frame.region = Rect2(i * frame_w, 0, frame_w, strip.get_height())
			view._frames.append(frame)
		view._art.texture = view._frames[0]
	view.add_child(view._art)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.02, DIM)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(dim)
	# Vignette: the edges fall off into darkness, the middle stays as it is.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.01, 0.005, 0.02, 0.0))
	gradient.set_color(1, Color(0.01, 0.005, 0.02, 0.8))
	gradient.add_point(0.55, Color(0.01, 0.005, 0.02, 0.15))
	var radial := GradientTexture2D.new()
	radial.gradient = gradient
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1.0, 0.5)
	radial.width = 128
	radial.height = 128
	var vignette := TextureRect.new()
	vignette.texture = radial
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE  # an ellipse over the whole screen
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(vignette)
	return view


func _process(delta: float) -> void:
	if _frames.is_empty():
		return
	_time += delta
	# Back and forth (0..7..1) like the event scenes: no jump from the last frame to the first.
	var count := _frames.size()
	var step := int(_time * 7.0) % maxi(count * 2 - 2, 1)
	_art.texture = _frames[step if step < count else count * 2 - 2 - step]
