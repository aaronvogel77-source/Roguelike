class_name Guide
extends Control
## Guided first run: a pulsing frame around the one thing to do next, with a
## short line ("Zieh eine Figur ins Team"), step by step. Never blocks input;
## "Führung beenden" ends it for good. Progress lives in user://guide.cfg.

const SAVE_PATH := "user://guide.cfg"
## Steps in order: choose the easy band, buy a figure, fight, take a reward,
## open a pack.
const STEPS := ["choose", "buy", "fight", "reward", "pack"]
const TEXTS := {"choose": "GUIDE_CHOOSE", "buy": "GUIDE_BUY", "fight": "GUIDE_FIGHT",
	"reward": "GUIDE_REWARD", "pack": "GUIDE_PACK"}

static var step := -2  # -2 = not loaded yet, -1 = finished

var target: Control
var _label: Label
var _end: Button
var _time := 0.0


static func load_state() -> void:
	if step != -2:
		return
	var config := ConfigFile.new()
	step = int(config.get_value("guide", "step", 0)) if config.load(SAVE_PATH) == OK else 0


static func save_state() -> void:
	var config := ConfigFile.new()
	config.set_value("guide", "step", step)
	config.save(SAVE_PATH)


static func active() -> bool:
	load_state()
	return step >= 0 and step < STEPS.size()


static func current() -> String:
	return STEPS[step] if active() else ""


## Moves on to the step after `name` (if that is the current one).
static func passed(name: String) -> void:
	if current() == name:
		step += 1
		if step >= STEPS.size():
			step = -1
		save_state()


static func finish() -> void:
	step = -1
	save_state()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	set_meta("text_fixed", true)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Palette.MONEY)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_end = Button.new()
	_end.text = tr("GUIDE_END")
	_end.add_theme_font_size_override("font_size", 16)
	_end.custom_minimum_size = Vector2(0, 48)
	_end.pressed.connect(func() -> void:
		Guide.finish()
		queue_free())
	add_child(_end)


var _placed_for := Rect2()


func show_step(text_key: String, at: Control) -> void:
	_placed_for = Rect2()
	target = at
	_label.text = tr(text_key)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(target) or not target.is_visible_in_tree() or _blocked():
		visible = false
		return
	visible = true
	var rect: Rect2 = target.get_global_transform() * Rect2(Vector2.ZERO, target.size)  # scaled shop cards: their real screen rect
	position = Vector2.ZERO
	# The playing area is the parent's rect (the window can be larger).
	size = (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	_label.reset_size()
	# Layout rule: the text goes where it covers no button, card or other text
	# (looked up again only when the target moves).
	if rect != _placed_for:
		_placed_for = rect
		var avoid: Array = FreeSpot.obstacles(get_tree().root, [self, target]).map(func(r: Rect2) -> Rect2: return r.grow(12.0))  # room for frame ornaments
		_label.position = FreeSpot.find(_label.size, rect, avoid, size, 28.0)  # clear of the shop frame around the target
		# "End guide" at the right edge, on a free spot (never on another button).
		_end.reset_size()
		var wish := Vector2(size.x - _end.size.x - 16 - float(SafeArea.current[2]), size.y * 0.4)  # clear of the notch
		avoid.append(Rect2(_label.position, _label.size))
		avoid.append(rect.grow(8))  # never on the element the guide points at
		if FreeSpot.cover(wish, _end.size, Rect2(), avoid) > 0.5:
			wish = FreeSpot.find(_end.size, Rect2(wish + _end.size / 2, Vector2.ONE), avoid, size, 4.0)
		_end.position = wish
	queue_redraw()


## An open info window has the stage: the frame and line step aside.
func _blocked() -> bool:
	for node in get_tree().get_nodes_in_group("hint_note"):  # one explanation at a time
		if node is CanvasItem and node.is_visible_in_tree():
			_placed_for = Rect2()
			return true
	for group in ["guide_blocker", "modal"]:  # overlays (wheel, warnings, info) have the stage
		for node in get_tree().get_nodes_in_group(group):
			if node is CanvasItem and node.is_visible_in_tree():
				return true
	return false


func _draw() -> void:
	if not is_instance_valid(target):
		return
	var rect := target.get_global_rect().grow(3)  # tight: never over the price below
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	draw_rect(rect.grow(2 + pulse * 3), Color(Palette.MONEY, 0.25 * (1.0 - pulse)), false, 3.0)
	draw_rect(rect, Color(Palette.MONEY, 0.6 + 0.4 * pulse), false, 3.0)
