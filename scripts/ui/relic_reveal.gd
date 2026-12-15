class_name RelicReveal
extends Control
## A found relic (grave chamber): a chest opens, the relic rises in a glow,
## then flies to its place in the relic row. About two seconds; a tap skips.

signal done

const CHEST := Vector2(220, 150)
## The risen card, big enough to read on a phone (supervisor 15.12.).
const CARD := Vector2(230, 340)

var _lid_open := 0.0  # 0 closed .. 1 open
var _glow := 0.0
var _card: Control
var _target := Vector2.ZERO
var _chest_node: TextureRect
var _glow_node: TextureRect


static func play(parent: Control, db: ContentDb, relic_id: String, target: Vector2) -> RelicReveal:
	var reveal := RelicReveal.new()
	reveal.add_to_group("modal")  # hint notes step aside while the relic rises
	reveal._target = target
	parent.add_child(reveal)
	reveal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reveal._card = ObjectCard.create(db, {"kind": "relic", "id": relic_id}, CARD)
	reveal._card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reveal._card.modulate.a = 0.0
	reveal.add_child(reveal._card)
	reveal._run.call_deferred()
	return reveal


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel chest stays sharp


var _age := 0.0


func _process(delta: float) -> void:
	_age += delta


func _gui_input(event: InputEvent) -> void:
	# The tap that bought the relic must not skip its own reveal (touch sends
	# a late emulated click): skipping only works after a moment.
	if event is InputEventMouseButton and event.pressed and _age > 1.0:
		_finish()


## Chest and the risen card (CARD above it) fit the screen together,
## centred vertically on any screen height.
func _chest_rect() -> Rect2:
	var total := CARD.y + 10.0 + CHEST.y
	var top := maxf(8.0, (size.y - total) / 2)
	return Rect2(Vector2(size.x / 2 - CHEST.x / 2, top + CARD.y + 10.0), CHEST)


func _run() -> void:
	var chest := _chest_rect()
	_card.position = chest.get_center() - _card.size / 2
	_card.scale = Vector2(0.4, 0.4)
	_card.pivot_offset = _card.size / 2
	Sound.play("chest", -4.0)
	var tween := create_tween()
	tween.tween_method(_set_lid, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_glow, 0.0, 1.0, 0.25)
	tween.parallel().tween_property(_card, "modulate:a", 1.0, 0.25)
	tween.parallel().tween_property(_card, "position:y", chest.position.y - _card.size.y - 10, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_card, "scale", Vector2.ONE, 0.6)
	tween.tween_interval(1.3)  # time to read it
	# Off to the relic row.
	tween.tween_property(_card, "global_position", _target - _card.size * 0.4, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_card, "scale", Vector2(0.2, 0.2), 0.45)
	tween.parallel().tween_method(_set_glow, 1.0, 0.0, 0.45)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.2)
	tween.tween_callback(_finish)


func _set_lid(value: float) -> void:
	_lid_open = value
	queue_redraw()


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	done.emit()
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.72))
	var chest := _chest_rect()
	# Glow behind the opening.
	# Glow: the PixelLab light ring behind the opening (a TextureRect child).
	var shine := FigureActor._trial_sprite("shine_rare")
	if shine != null:
		if _glow_node == null:
			_glow_node = TextureRect.new()
			_glow_node.texture = shine
			_glow_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_glow_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_glow_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_glow_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_glow_node)
			move_child(_glow_node, 0)  # behind chest and card
		_glow_node.size = Vector2(380, 380)
		_glow_node.position = Vector2(chest.get_center().x, chest.position.y) - _glow_node.size / 2
		_glow_node.modulate.a = _glow
	# Style trial: finished chest pictures (closed until the lid is half open).
	var chest_tex := FigureActor._trial_sprite("chest_relics_open" if _lid_open > 0.5 else "chest_relics_closed")
	if chest_tex != null:
		# The PixelLab chest is a TextureRect child (drawing it here showed a white box on the web).
		if _chest_node == null:
			_chest_node = TextureRect.new()
			_chest_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_chest_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_chest_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_chest_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_chest_node)
			move_child(_chest_node, _glow_node.get_index() + 1 if _glow_node != null else 0)  # above the glow, under the card
		_chest_node.texture = chest_tex
		_chest_node.position = chest.position
		_chest_node.size = chest.size
		return
	var wood := Color("5a3a22")
	var dark := Color("2e1c10")
	var band := Color("c9a14a")
	# Body.
	var body := Rect2(chest.position + Vector2(0, 50), Vector2(CHEST.x, CHEST.y - 50))
	draw_rect(body.grow(4), dark)
	draw_rect(body, wood)
	draw_rect(Rect2(body.position + Vector2(0, 30), Vector2(body.size.x, 10)), band)
	draw_rect(Rect2(body.get_center() - Vector2(14, 6), Vector2(28, 30)), band)
	# Lid: tilts back as it opens (drawn shorter and higher).
	var lid_height := 50.0 * (1.0 - 0.75 * _lid_open)
	var lid := Rect2(chest.position + Vector2(0, 50 - lid_height - 40 * _lid_open), Vector2(CHEST.x, lid_height))
	draw_rect(lid.grow(4), dark)
	draw_rect(lid, wood.lightened(0.08))
	draw_rect(Rect2(lid.position + Vector2(0, lid.size.y * 0.45), Vector2(lid.size.x, 8)), band)
