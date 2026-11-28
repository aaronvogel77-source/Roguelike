class_name UiTheme
extends RefCounted
## Shared placeholder theme (buttons with clear frames) until the art pass in M8.


static func build() -> Theme:
	var theme := Theme.new()
	# PixelLab buttons: dark stone plates with gold trim and rivets (nine-patch),
	# one picture per state.
	var normal := _frame("ui_button", 16)
	if normal != null:
		var states := {"normal": "ui_button", "hover": "ui_button_hover", "pressed": "ui_button_pressed",
			"hover_pressed": "ui_button_pressed", "disabled": "ui_button_disabled"}
		for state in states:
			var box := _frame(states[state], 16)
			if state in ["pressed", "hover_pressed"]:
				box.content_margin_top += 2
				box.content_margin_bottom -= 2
			theme.set_stylebox(state, "Button", box)
	else:  # fallback: the drawn pixel buttons
		for state in ["normal", "hover", "pressed", "disabled"]:
			theme.set_stylebox(state, "Button", pixel_button(state))
		theme.set_stylebox("hover_pressed", "Button", pixel_button("pressed"))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Palette.PARCHMENT)
	theme.set_color("font_hover_color", "Button", Color("fff1c4"))
	theme.set_color("font_pressed_color", "Button", Palette.GOLD)
	theme.set_color("font_hover_pressed_color", "Button", Palette.GOLD)
	theme.set_color("font_disabled_color", "Button", Color(0.78, 0.74, 0.68, 0.9))
	theme.set_color("font_outline_color", "Button", Color(0.05, 0.02, 0.04))
	theme.set_constant("outline_size", "Button", 4)
	return theme


const PX := 3  # screen pixels per art pixel
const ART := 16  # art size of the nine-patch picture
const EDGE := 5  # art pixels of each corner
static var _button_cache := {}


## A nine-patch pixel button ("normal", "hover", "pressed", "disabled").
static func pixel_button(state: String) -> StyleBoxTexture:
	if not _button_cache.has(state):
		_button_cache[state] = ImageTexture.create_from_image(_paint_button(state))
	var box := StyleBoxTexture.new()
	box.texture = _button_cache[state]
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_texture_margin(side, EDGE * PX)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8 + (3 if state == "pressed" else 0)
	box.content_margin_bottom = 10 - (3 if state == "pressed" else 0)
	return box


static func _paint_button(state: String) -> Image:
	var rim := Palette.GOLD
	var fill_top := Color("3a2c44")
	var fill_bottom := Color("1c1424")
	match state:
		"hover":
			rim = Color("ffd77a")
			fill_top = Color("4c3a5a")
			fill_bottom = Color("2a1e36")
		"pressed":
			rim = Palette.GOLD.darkened(0.15)
			fill_top = Color("140e1a")
			fill_bottom = Color("2a1e30")
		"disabled":
			rim = Color("5a5258")
			fill_top = Color("26222a")
			fill_bottom = Color("18151b")
	var art := Image.create(ART, ART, false, Image.FORMAT_RGBA8)
	var outline := Color(0.04, 0.02, 0.03)
	for y in ART:
		for x in ART:
			var cx := mini(x, ART - 1 - x)
			var cy := mini(y, ART - 1 - y)
			var color := Color(0, 0, 0, 0)
			if cx + cy <= 1:
				color = Color(0, 0, 0, 0)  # cut corner
			elif cx == 0 or cy == 0 or cx + cy == 2:
				color = outline
			elif cx == 1 or cy == 1 or cx + cy == 3:
				# Gold rim: light on top/left, dark on bottom/right.
				color = rim.lightened(0.25) if (y < ART / 2 and cy == 1) or (x < ART / 2 and cx == 1) else rim.darkened(0.3)
			elif cx == 2 or cy == 2:
				color = outline.lerp(fill_top, 0.4)  # inner shadow line
			else:
				color = fill_top.lerp(fill_bottom, float(y) / ART)
			art.set_pixel(x, y, color)
	# Rivets in the four corners.
	if state != "disabled":
		for p in [Vector2i(3, 3), Vector2i(ART - 4, 3), Vector2i(3, ART - 4), Vector2i(ART - 4, ART - 4)]:
			art.set_pixelv(p, rim.lightened(0.35))
	art.resize(ART * PX, ART * PX, Image.INTERPOLATE_NEAREST)
	return art


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box


## A nine-patch box from a finished frame picture ("" when there is none).
static func _frame(id: String, margin: int) -> StyleBoxTexture:
	var tex := FigureActor._trial_sprite(id)
	if tex == null:
		return null
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = margin
	box.texture_margin_bottom = margin
	box.content_margin_left = maxi(14, margin)
	box.content_margin_right = maxi(14, margin)
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


## The decorative panel frame (ui_panel), or null.
static func panel_frame() -> StyleBoxTexture:
	var box := _frame("ui_panel", 30)
	if box != null:
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			box.set_content_margin(side, 26)  # content stays off the ornamented edge
	return box


## The value box (gold, souls, slots ...): the plain plate of the buttons.
static func value_frame() -> StyleBoxTexture:
	var box := _frame("box_empty", 12)
	return box if box != null else _frame("ui_button", 16)


## An empty PixelLab place (relic, tarot, pact, equipment): the box only.
static func empty_box() -> StyleBoxTexture:
	var box := _frame("box_empty", 12)
	if box != null:
		box.set_content_margin_all(0)
	return box


## The PixelLab title plaque (stage titles, turn counter), or null.
static func plaque_box(side_room := 40) -> StyleBoxTexture:
	var tex := FigureActor._trial_sprite("ui_plaque")
	if tex == null:
		return null
	var box := StyleBoxTexture.new()
	box.texture = tex
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_texture_margin(side, 14)
	box.content_margin_left = side_room
	box.content_margin_right = side_room
	box.content_margin_top = 6
	box.content_margin_bottom = 8
	return box
