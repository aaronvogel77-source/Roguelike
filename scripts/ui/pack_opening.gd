class_name PackOpening
extends Control
## Opening a pack or vault chest: the pack shakes, tears open in a flash and
## its cards fly out face down. Each card glows in its rarity colour and turns
## over when tapped ("Alle aufdecken" turns the rest). Legendary skins get
## their own big reveal (LegendaryReveal).
##
## A card is {"face": Control, "rarity": 0..5 (5 = legendary), "skin": skin id or "",
## "suit": optional suit family of its card back (else the pack's suit).

signal finished

const CARD := Vector2(150, 214)
const GAP := 26.0
## Glow colours: common, magic, rare, epic, unique/legend-figure, legendary skin.
const GLOW := [Color(0.85, 0.82, 0.75), Color(0.4, 0.6, 1.0), Color(1.0, 0.78, 0.3),
	Color(0.78, 0.35, 1.0), Color(0.45, 0.95, 0.88), Color(1.0, 0.5, 0.2)]

var _cards: Array = []
var _slots: Array = []  # {"root", "back", "face", "rarity", "skin", "open"}
var _title := ""
var _pack: Control
var _flash: ColorRect
var _bursts: Array = []  # {"at", "color", "time"}
var _time := 0.0
var _button: Button
var _ready_to_flip := false
var _busy := false
## Loot of a hard band: golden pack, "Beute!" banner, coin rain, bells.
var _loot := false
var _coins: Array = []  # {"p", "v"}
## Suit family of the card back ornament (the region's suit for shop packs).
var _suit := "coins"
## Vault chest ("figures", "relics", "events"): a pixel chest that rattles,
## bursts open in golden light and throws the cards out (instead of a pack).
var _chest := ""
var _chest_art: TextureRect
var _rays: Control
var _rays_from := -1.0
## Pack kind of the PixelLab scene behind everything (PackBackdrop.KINDS), "" = plain dark.
var _backdrop_kind := ""
## Optional: index -> the card's rect (in this view) on the pick screen that
## follows. The cards then fly straight to their full size and place there
## (owner 09.12.: full card size right away, no jump afterwards).
var target_rect: Callable
## Title size; the run's pick screen uses the same title (owner 09.12.: one place).
var title_size := 34


static func create(cards: Array, title: String, loot := false, suit := "", chest := "", backdrop := "") -> PackOpening:
	var view := PackOpening.new()
	view._backdrop_kind = backdrop
	if FigureActor._trial_sprite("chest_%s_closed" % chest) != null:
		view._chest = chest
	if CardBackArt.GEMS.has(suit) or suit == "abyss":  # abyss: its own PixelLab back
		view._suit = suit
	view._cards = cards
	view._title = title
	view._loot = loot
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.add_to_group("modal")
	return view


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.02, 1.0)  # opaque: the pack view below must not shine through (its title showed twice)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.show_behind_parent = true  # coin rain and bursts (drawn by this view) stay on top
	add_child(dim)
	# Each pack kind opens in its own PixelLab scene (forge, tarot study, abyss ...).
	var scene := PackBackdrop.create(_backdrop_kind) if _backdrop_kind != "" else null
	if scene != null:
		scene.show_behind_parent = true
		add_child(scene)
	var title := Label.new()
	title.text = _title
	title.add_theme_font_size_override("font_size", title_size)
	title.add_theme_color_override("font_color", Palette.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 24
	add_child(title)
	if _chest != "":
		_rays = Control.new()
		_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rays.draw.connect(_draw_rays)
		add_child(_rays)
		_pack = _chest_view()
	else:
		_pack = _card_back(Vector2(170, 240), 2, true, _suit)
		_pack.pivot_offset = Vector2(85, 120)
	add_child(_pack)
	if _loot:
		title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		var style: StyleBoxFlat = _pack.get_meta("style")
		style.border_color = Palette.GOLD
		style.set_border_width_all(3)
		style.set_expand_margin_all(3)  # a gold edge around the pixel back
		style.shadow_color = Color(1.0, 0.8, 0.3, 0.9)
		style.shadow_size = 18
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.97, 0.85, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button = Button.new()
	_button.custom_minimum_size = Vector2(260, 60)
	_button.add_theme_font_size_override("font_size", 22)
	_button.visible = false
	_button.pressed.connect(_on_button)
	add_child(_button)
	add_child(_flash)
	_layout.call_deferred()
	if _loot:
		_loot_intro.call_deferred()
	elif _chest != "":
		_open_chest.call_deferred()
	else:
		_tear_open.call_deferred()


## Loot: a big "Beute!" stamps in, coins rain on the golden pack, then it tears open.
func _loot_intro() -> void:
	Sound.play("coins")
	Sound.play("bell_big", -2.0)
	var banner := Label.new()
	banner.text = tr("UI_LOOT_BANNER")
	banner.add_theme_font_size_override("font_size", 96)
	banner.add_theme_color_override("font_color", Palette.GOLD)
	banner.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	banner.add_theme_constant_override("outline_size", 14)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.size = Vector2(size.x, 120)
	banner.position = Vector2(0, size.y / 2 - 200)
	banner.pivot_offset = Vector2(size.x / 2, 60)
	banner.scale = Vector2(2.4, 2.4)
	banner.modulate.a = 0.0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 60:
		_coins.append({"p": Vector2(rng.randf_range(0, size.x), rng.randf_range(-400, -20)),
			"v": Vector2(rng.randf_range(-30, 30), rng.randf_range(260, 520))})
	var tween := create_tween()
	tween.tween_property(banner, "modulate:a", 1.0, 0.12)
	tween.parallel().tween_property(banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.7)
	tween.tween_property(banner, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func() -> void:
		banner.queue_free()
		_tear_open())


func _layout() -> void:
	_pack.position = size / 2 - _pack.size / 2
	_button.position = Vector2(size.x / 2 - 130, size.y - 84)


## The closed chest, 6x pixel size, standing on its bottom edge.
func _chest_view() -> Control:
	var tex := FigureActor._trial_sprite("chest_%s_closed" % _chest)
	var holder := Control.new()
	holder.size = Vector2(tex.get_width(), tex.get_height()) * 6.0
	holder.pivot_offset = Vector2(holder.size.x / 2, holder.size.y)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_art = TextureRect.new()
	_chest_art.texture = tex
	_chest_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chest_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chest_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chest_art.size = holder.size
	_chest_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_chest_art)
	return holder


## The chest drops in, rattles with little hops (harder and harder), then the
## lid bursts open: golden light rays, a flash, and the cards fly out of it.
func _open_chest() -> void:
	var best := 0
	for card in _cards:
		best = maxi(best, int(card["rarity"]))
	var home := _pack.position
	_pack.position = home - Vector2(0, 260)
	_pack.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_pack, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(_pack, "position", home, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: Sound.play("coins", -6.0))
	tween.tween_interval(0.2)
	for i in 3:  # three rattles, each harder, with a small hop
		var strength := 0.05 + i * 0.04
		tween.tween_property(_pack, "position", home - Vector2(0, 10 + i * 8), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for k in 4:
			tween.parallel().tween_property(_pack, "rotation", strength if k % 2 else -strength, 0.04).set_delay(k * 0.04)
		tween.tween_property(_pack, "position", home, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(_pack, "rotation", 0.0, 0.08)
		tween.tween_callback(func() -> void: Sound.play("card_flip", -6.0))
		tween.tween_interval(0.18 - i * 0.04)
	tween.tween_property(_pack, "scale", Vector2(1.12, 0.9), 0.08)
	tween.tween_callback(func() -> void:
		_chest_art.texture = FigureActor._trial_sprite("chest_%s_open" % _chest)
		Sound.play("pack_open")
		if best >= 4:
			Sound.play("bell_big", -4.0)
		_flash.color = Color(GLOW[best]).lerp(Color.WHITE, 0.6)
		_flash.color.a = 0.8
		_rays_from = _time
		_burst(_chest_mouth(), GLOW[best], 40)
		_burst(_chest_mouth(), Palette.GOLD, 30)
		_deal())
	tween.tween_property(_pack, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_flash, "color:a", 0.0, 0.45)
	# Once the cards are out, the chest sinks back into the dark.
	tween.tween_interval(0.5)
	tween.tween_property(_pack, "modulate:a", 0.0, 0.4)


## Where the cards come out: the chest's opening (upper middle).
func _chest_mouth() -> Vector2:
	return _pack.position + Vector2(_pack.size.x / 2, _pack.size.y * 0.3)


## Soft golden rays turning behind the open chest, fading out.
func _draw_rays() -> void:
	if _rays_from < 0.0:
		return
	var age := _time - _rays_from
	var fade := clampf(1.0 - (age - 0.6) / 0.8, 0.0, 1.0) * clampf(age / 0.1, 0.0, 1.0)
	if fade <= 0.0:
		return
	var at := _chest_mouth()
	for i in 12:
		var a := TAU * i / 12.0 + age * 0.6
		var spread := 0.09
		var far := 900.0
		var c := Color(1.0, 0.85, 0.4, 0.22 * fade if i % 2 else 0.12 * fade)
		_rays.draw_colored_polygon(PackedVector2Array([at, at + Vector2(cos(a - spread), sin(a - spread)) * far,
			at + Vector2(cos(a + spread), sin(a + spread)) * far]), c)
	_rays.draw_circle(at, 60.0 + sin(age * 8.0) * 6.0, Color(1.0, 0.9, 0.5, 0.35 * fade))


## The pack shakes harder and harder, then bursts in a flash.
func _tear_open() -> void:
	var best := 0
	for card in _cards:
		best = maxi(best, int(card["rarity"]))
	var tween := create_tween()
	for i in 10:
		var strength := 0.03 + i * 0.012
		tween.tween_property(_pack, "rotation", strength if i % 2 else -strength, 0.06)
	tween.tween_property(_pack, "rotation", 0.0, 0.05)
	tween.parallel().tween_property(_pack, "scale", Vector2(1.15, 1.15), 0.1)
	tween.tween_callback(func() -> void:
		Sound.play("pack_open")
		if best >= 4:
			Sound.play("bell_big", -4.0)
		_flash.color = Color(GLOW[best]).lerp(Color.WHITE, 0.6)
		_flash.color.a = 0.9
		_burst(size / 2, GLOW[best], 40)
		if _loot:  # a second, golden burst for the loot
			_burst(size / 2, Palette.GOLD, 50)
		_pack.visible = false
		_deal())
	tween.tween_property(_flash, "color:a", 0.0, 0.45)


## Cards fly from the centre to their places, face down.
func _deal() -> void:
	# Without a pick screen (crypt chests) the cards are as big as the screen
	# allows (owner 09.12.: full size right away).
	var fill := _big()
	var step := (CARD.x + GAP) * fill
	var first_center := Vector2(size.x / 2 - step * (_cards.size() - 1) / 2.0, size.y / 2 - 5)
	for i in _cards.size():
		var card: Dictionary = _cards[i]
		var face: Control = card["face"]
		var card_size: Vector2 = CARD
		var target := first_center + Vector2(i * step, 0) - CARD / 2  # scaled around the card's centre
		var big := fill
		if target_rect.is_valid():
			var rect: Rect2 = target_rect.call(i)
			if rect.size.x > 1.0:
				card_size = face.get_combined_minimum_size().max(Vector2.ONE)
				big = rect.size.x / card_size.x
				target = rect.position - card_size / 2.0 * (1.0 - big)  # scaled around the centre
		var root := Control.new()
		root.size = card_size
		root.pivot_offset = card_size / 2
		root.position = (_chest_mouth() if _chest != "" else size / 2) - card_size / 2
		root.scale = Vector2(0.2, 0.2)
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(root)
		move_child(root, _button.get_index())
		var face_holder := CenterContainer.new()
		face_holder.size = card_size
		face_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face_holder.add_child(face)
		face_holder.visible = false
		root.add_child(face_holder)
		var back := _card_back(card_size, int(card["rarity"]), false, String(card.get("suit", _suit)))
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(back)
		var slot := {"root": root, "back": back, "face": face_holder, "rarity": int(card["rarity"]),
			"skin": String(card.get("skin", "")), "open": false, "big": big}
		_slots.append(slot)
		root.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_flip(slot)
			elif event is InputEventScreenTouch and event.pressed:
				_flip(slot))
		var tween := create_tween().set_parallel(true)
		tween.tween_property(root, "position", target, 0.35).set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(root, "scale", Vector2(big, big), 0.35).set_delay(i * 0.08)
	get_tree().create_timer(0.45 + _cards.size() * 0.08).timeout.connect(func() -> void:
		_ready_to_flip = true
		_auto_reveal())


## The cards turn by themselves one after another (a legendary skin still
## gets its big reveal), then the opening hands over to the big choice view -
## no buttons in between.
func _auto_reveal() -> void:
	for slot in _slots:
		if not slot["open"]:
			_flip(slot)
		while _busy:
			await get_tree().process_frame
		await get_tree().create_timer(0.16).timeout
	if _chest != "":
		# A crypt find stays on show until the player taps "Weiter" (owner: look at it).
		while _busy:
			await get_tree().process_frame
		_button.text = tr("UI_CONTINUE")
		_button.visible = true
		return
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree() and not is_queued_for_deletion():
		finished.emit()
		queue_free()


func _flip(slot: Dictionary) -> void:
	if slot["open"] or not _ready_to_flip or _busy:
		return
	slot["open"] = true
	var root: Control = slot["root"]
	var rarity: int = slot["rarity"]
	if slot["skin"] != "":
		# Legendary skin: the big reveal first, the card turns afterwards.
		_busy = true
		var reveal := LegendaryReveal.create(slot["skin"])
		reveal.finished.connect(func() -> void:
			_busy = false
			_turn(slot))
		add_child(reveal)
		return
	_turn(slot)
	if rarity >= 3:  # epic and better: a flash and a short shake
		_flash.color = Color(GLOW[rarity], 0.55)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
		var shake := create_tween()
		for i in 4:
			shake.tween_property(root, "rotation", 0.06 if i % 2 else -0.06, 0.04)
		shake.tween_property(root, "rotation", 0.0, 0.04)


## Card scale without a pick screen: as large as the screen allows between the
## title and the button (a single crypt find is not blown up past 1.7).
func _big() -> float:
	var n := maxi(_cards.size(), 1)
	var by_width := (size.x - 80.0) / (n * CARD.x + (n - 1) * GAP)
	var by_height := (size.y - 200.0) / CARD.y
	return clampf(minf(by_width, by_height), 0.6, 1.7)


func _turn(slot: Dictionary) -> void:
	var root: Control = slot["root"]
	var tween := create_tween()
	tween.tween_property(root, "scale:x", 0.0, 0.12)
	tween.tween_callback(func() -> void:
		Sound.play("card_flip", -2.0)
		if slot["rarity"] >= 4:
			Sound.play("bell")
		elif slot["rarity"] >= 2:
			Sound.play("gem", -4.0)
		slot["back"].visible = false
		slot["face"].visible = true
		if slot["rarity"] >= 1:
			_burst(root.position + root.size / 2, GLOW[slot["rarity"]], 10 + slot["rarity"] * 6))
	tween.tween_property(root, "scale:x", float(slot["big"]), 0.12)
	tween.tween_callback(_check_done)


func _check_done() -> void:
	if _slots.all(func(s: Dictionary) -> bool: return s["open"]) and not _busy:
		_button.text = tr("UI_CONTINUE")


func _on_button() -> void:
	if _slots.all(func(s: Dictionary) -> bool: return s["open"]):
		finished.emit()
		queue_free()
		return
	# Turn the rest one after another (legendary skins still get their reveal).
	for slot in _slots:
		if not slot["open"]:
			_flip(slot)
			if _busy:
				return
			await get_tree().create_timer(0.18).timeout


## A face-down card in the worn card back (pixel art with the ornament of its
## suit family), glowing in its rarity colour around the edge.
func _card_back(card_size: Vector2, rarity: int, is_pack: bool, suit: String) -> Panel:
	var panel := Panel.new()
	panel.size = card_size
	var colors := Cosmetics.back_colors()
	var style := StyleBoxFlat.new()
	style.bg_color = colors["bg"]
	style.border_color = colors["border"]
	style.set_border_width_all(0)
	style.set_corner_radius_all(4)
	if not is_pack and rarity >= 1:
		style.shadow_color = Color(GLOW[rarity], 0.85)
		style.shadow_size = 6 + rarity * 4
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(CardBackArt.rect(Cosmetics.back, suit, card_size))
	panel.set_meta("style", style)
	panel.set_meta("rarity", rarity)
	return panel


func _burst(at: Vector2, color: Color, count: int) -> void:
	_bursts.append({"at": at, "color": color, "time": _time, "count": count})


func _process(delta: float) -> void:
	_time += delta
	for coin in _coins:
		coin["v"] += Vector2(0, 300) * delta
		coin["p"] += coin["v"] * delta
	_coins = _coins.filter(func(c: Dictionary) -> bool: return c["p"].y < size.y + 20)
	# Rarer face-down cards shimmer and tremble; legendary ones cycle colours.
	for slot in _slots:
		if slot["open"]:
			continue
		var back: Panel = slot["back"]
		var rarity: int = slot["rarity"]
		var style: StyleBoxFlat = back.get_meta("style")
		if rarity >= 4:
			style.shadow_color = Color.from_hsv(fmod(_time * 0.6, 1.0), 0.7, 1.0, 0.9)
		elif rarity >= 1:
			style.shadow_color.a = 0.55 + 0.35 * sin(_time * (3.0 + rarity))
		if rarity >= 3 and _ready_to_flip:
			slot["root"].rotation = sin(_time * 30.0) * 0.012 * (rarity - 2)
	_bursts = _bursts.filter(func(b: Dictionary) -> bool: return _time - float(b["time"]) < 0.8)
	queue_redraw()
	if _rays != null:
		_rays.queue_redraw()


func _draw() -> void:
	for coin in _coins:
		var spin := absf(sin(_time * 9.0 + coin["p"].x))
		draw_rect(Rect2(coin["p"] - Vector2(4 * spin, 4), Vector2(maxf(8 * spin, 2), 8)), Palette.GOLD)
		draw_rect(Rect2(coin["p"] - Vector2(2 * spin, 2), Vector2(maxf(3 * spin, 1), 3)), Color(1.0, 0.95, 0.6))
	for burst in _bursts:
		var q := (_time - float(burst["time"])) / 0.8
		var color: Color = burst["color"]
		var count: int = burst["count"]
		for i in count:
			var a := TAU * i / count + float(i % 3) * 0.2
			var r := q * (90.0 + (i % 5) * 22.0)
			var p: Vector2 = burst["at"] + Vector2(cos(a), sin(a)) * r + Vector2(0, q * q * 40.0)
			var c := color.lerp(Color.WHITE, 0.3 if i % 2 else 0.0)
			c.a = 1.0 - q
			draw_rect(Rect2(p, Vector2(6, 6) if i % 3 == 0 else Vector2(4, 4)), c)
