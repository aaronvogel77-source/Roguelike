class_name ObjectCard
extends PanelContainer
## Card for an object in a pack or the relic/tarot bar: emblem, name,
## rarity (equipment) and effect text with colored keywords.

signal tapped(card: ObjectCard)

const SIZE := Vector2(150, 222)
## Major arcana numbers (Rider-Waite) shown on tarot cards.
const TAROT_NUMERALS := {"magician": "I", "empress": "III", "chariot": "VII", "strength": "VIII",
	"wheel_of_fortune": "X", "hanged_man": "XII", "tower": "XVI", "star": "XVII", "moon": "XVIII", "sun": "XIX",
	"judgement": "XX", "world": "XXI"}

## PixelLab fronts: where the window (symbol + text) and the name plate sit,
## as parts of the card height (measured on the pictures).
const FRAMED := {
	# inset: the text's distance to the card edge (relic fronts have pillars beside the window).
	"relic": {"front": "relic", "window": [0.15, 0.74], "name": [0.83, 0.945], "inset": 0.25},
	"pact": {"front": "pact", "window": [0.16, 0.78], "name": [0.865, 0.945], "inset": 0.19},
	"equipment": {"front": "forge", "window": [0.15, 0.82], "name": [0.88, 0.96], "inset": 0.19},
	"mythic": {"front": "mythic", "window": [0.15, 0.82], "name": [0.88, 0.96], "inset": 0.19},
}

## {"kind": "equipment|tarot|relic", ...} as stored in the run.
var entry: Dictionary = {}
var title := ""
var lines: Array = []
var _style: StyleBoxFlat
var _dark_face := true  # light card faces (most equipment) need dark headings


static func create(db: ContentDb, object_entry: Dictionary, card_size: Vector2 = SIZE, compact := false) -> ObjectCard:
	var card := ObjectCard.new()
	card.entry = object_entry
	card._build(db, card_size, compact)
	return card


func _build(db: ContentDb, card_size: Vector2, compact: bool) -> void:
	custom_minimum_size = card_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var kind: String = entry["kind"]
	var emblem_kind := "star"
	var border := Palette.GOLD
	var subtitle := ""
	match kind:
		"equipment":
			var item: Dictionary = entry["item"]
			emblem_kind = Emblem.EQUIPMENT_KINDS.get(item["base"], "sword")
			title = ItemText.equipment_name(item)
			border = ItemText.RARITY_COLORS[int(item["rarity"])]
			subtitle = ItemText.rarity_name(int(item["rarity"]))  # rarity in its color under the name
			lines = ItemText.equipment_lines(db, item)
		"tarot":
			emblem_kind = "tarot"
			title = ItemText.tarot_name(entry["id"])
			border = Emblem.COLORS["tarot"]
			var rank := int(entry.get("rarity", 0))
			# The value it really gives (shares grow in endless, audit 07.12.).
			lines = [ItemText.tarot_text_value(entry["id"], float(entry["value"])) if entry.has("value")
				else ItemText.tarot_text(entry["id"], rank)]
			if entry.has("rarity"):  # rarity in its colour above the effect (owner 30.11.), common too, like equipment
				var scale_rarity: int = ItemText.TAROT_RARITY[clampi(rank, 0, 3)]
				lines.push_front("[color=#%s]%s[/color]" % [ItemText.RARITY_COLORS[scale_rarity].to_html(false),
					ItemText.rarity_name(scale_rarity)])
		"relic":
			emblem_kind = "relic"
			title = ItemText.relic_name(entry["id"])
			border = Emblem.COLORS["relic"]
			lines = [ItemText.relic_text(entry["id"])]
			if ItemText.salvo:  # the core: a relic is its rule, nothing grows on it
				pass
			elif int(entry.get("rarity", 0)) > 0:  # owned relic of a higher rarity: its colour
				var relic_rarity: int = ItemText.TAROT_RARITY[clampi(int(entry["rarity"]), 0, 3)]
				subtitle = ItemText.rarity_name(relic_rarity)
				border = ItemText.RARITY_COLORS[relic_rarity]
			if entry.has("power") and not compact and float(entry["power"]) > 1.001 and not ItemText.salvo:  # only once it is stronger
				lines.append(TranslationServer.translate("UI_RELIC_POWER").replace("{v}", NumberFormat.decimal(snappedf(float(entry["power"]), 0.01))))
			if entry.has("growth") and not ItemText.salvo:  # growing relic: step and progress to the next
				var growth: Dictionary = entry["growth"]
				lines.append(TranslationServer.translate("UI_GROWTH_NOW") % ItemText.relic_growth_text(
					String(entry["id"]), int(growth["steps"]), float(entry.get("power", 1.0))))
				lines.append(TranslationServer.translate("UI_GROWTH_NEXT") % [int(growth["count"]) % int(growth["per"]), int(growth["per"])])
		"pact":
			emblem_kind = "pact"
			var key := "PACT_" + String(entry["id"]).to_upper()
			title = TranslationServer.translate(key)
			border = Emblem.COLORS["pact"]
			lines = [TranslationServer.translate(ItemText.desc_key(key))]
			if not ItemText.desc_key(key).ends_with("_SALVO_DESC"):  # a salvo pact names its own price
				lines.append(TranslationServer.translate("PACT_COST_PREFIX") % TranslationServer.translate(key + "_COST"))
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0, 0, 0, 0)
	_style.border_color = border
	_style.set_border_width_all(0)
	_style.set_corner_radius_all(10)
	var margin := 4 if compact else 9
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		_style.set_content_margin(side, margin)
	add_theme_stylebox_override("panel", _style)
	# The pixel card face (rarity / category colour, gloss and polychrome).
	var rarity := int(entry["item"]["rarity"]) if kind == "equipment" else 0
	var face_holder := Control.new()
	face_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face_holder)
	var face_info := CardArt.for_object(kind, rarity, card_size)
	_dark_face = face_info.get("dark", false)
	var face := CardArt.face_rect(face_info)
	face_holder.add_child(face)
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["offset_left", "offset_top"]:
		face.set(side, -margin)
	for side in ["offset_right", "offset_bottom"]:
		face.set(side, margin)

	var unique := kind == "equipment" and int(entry["item"]["rarity"]) == Items.RARITY_UNIQUE
	if unique:
		_style.shadow_color = Color(border, 0.6)
		_style.shadow_size = 14
		_style.set_border_width_all(4)
	if compact:
		var holder := CenterContainer.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(_symbol(emblem_kind, card_size.y * 0.7))
		add_child(holder)
		_add_growth_badge(card_size)
		return
	if kind == "tarot":
		_build_tarot(card_size, margin)
		if int(entry.get("rarity", 0)) >= 2:  # rare and mythic cards glow like rare figures
			_add_rarity_shine(card_size, int(entry["rarity"]) >= 3)
		return
	if FRAMED.has(kind) and FigureActor._trial_sprite("front_" + String(FRAMED[kind]["front"])) != null:
		_build_framed(card_size, margin, emblem_kind, subtitle, border)
		if unique or _is_mythic():
			_add_unique_shine(card_size, _is_mythic())
		elif int(entry.get("fit", 0)) > 0:  # synergy hint: it glows (the "Passt: N" line is gone, owner 06.12.)
			_add_rarity_shine(card_size, false)
		return
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var emblem_box := CenterContainer.new()
	emblem_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind == "tarot":  # major arcana number above the picture, like a real tarot card
		var numeral := String(TAROT_NUMERALS.get(String(entry.get("id", "")), ""))
		column.add_child(_label(numeral, 15, Color("ffe08a")))
	var roomy := card_size.y >= 240
	emblem_box.add_child(_symbol(emblem_kind, (72 if roomy else 54) if kind == "tarot" else (56 if roomy else 44)))
	column.add_child(emblem_box)
	# Category label in the category color above the name.
	var category_keys := {"equipment": "UI_CAT_EQUIPMENT", "tarot": "UI_CAT_TAROT", "relic": "UI_CAT_RELIC", "pact": "UI_CAT_PACT"}
	if category_keys.has(kind) and kind != "tarot":
		var category_color: Color = DetailPanel.CATEGORY_COLORS[kind] if kind != "tarot" else Emblem.COLORS["tarot"]
		column.add_child(_label(TranslationServer.translate(category_keys[kind]).to_upper(), 13, category_color))
	var heading := _label(title, 18 if card_size.y >= 240 else 16, Palette.PARCHMENT if _dark_face else Color("2a1a10"))
	heading.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85) if _dark_face else Color(1, 0.97, 0.9, 0.9))
	heading.add_theme_constant_override("outline_size", 4)
	column.add_child(heading)
	if subtitle != "":  # rarity name on a small dark band so it reads on every face
		var rarity_label := _label(subtitle, 14, border.lightened(0.15))
		var band := StyleBoxFlat.new()
		band.bg_color = Color(0.03, 0.02, 0.06, 0.8)
		band.set_corner_radius_all(5)
		rarity_label.add_theme_stylebox_override("normal", band)
		column.add_child(rarity_label)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 14 if card_size.y >= 240 else 13)
	if kind in ["tarot", "relic", "pact", "equipment"]:  # a dark plate keeps the text readable on the card art
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.03, 0.02, 0.06, 0.82)
		plate.set_corner_radius_all(6)
		plate.content_margin_left = 3
		plate.content_margin_right = 3
		plate.content_margin_top = 2
		plate.content_margin_bottom = 2
		text.add_theme_stylebox_override("normal", plate)
		text.add_theme_color_override("default_color", Color("f6f0e2"))
		text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		text.add_theme_constant_override("outline_size", 3)
	text.add_theme_color_override("default_color", Palette.PARCHMENT)
	text.text = "[center]" + "\n".join(lines.map(func(l: String) -> String: return _highlight_label(Keywords.colorize(_keep_units(l), true, 15)).replace(" [", "\u00a0[").replace("[/img] ", "[/img]\u00a0").replace("\u00a0[img", "[img"))) + "[/center]"
	column.add_child(text)
	if unique:
		_add_unique_shine(card_size)


## Turquoise rays behind a unique item and an "Einzigartig!" tag above it.
func _add_unique_shine(card_size: Vector2, mythic := false) -> void:
	var shine := RareShine.new()
	shine.unique = not mythic
	shine.epic = mythic
	shine.show_behind_parent = true
	shine.top_level = false
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.show_behind_parent = true
	add_child(holder)
	holder.add_child(shine)
	# Anchored to the card: the rays stay centred whatever size it ends up with.
	shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := card_size * 0.4
	shine.offset_left = -pad.x
	shine.offset_right = pad.x
	shine.offset_top = -pad.y
	shine.offset_bottom = pad.y
	var rarity := Items.RARITY_MYTHIC if mythic else Items.RARITY_UNIQUE
	var tag := _label(TranslationServer.translate("UI_RARE_MYTHIC" if mythic else "UI_RARE_UNIQUE"), 16, ItemText.RARITY_COLORS[rarity])
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 6)
	tag.size = Vector2(card_size.x, 24)
	resized.connect(func() -> void: tag.size.x = size.x)
	tag.position = Vector2(0, -26)
	holder.add_child(tag)


## "Grundwirkung:" / "Zusatz:" / "Nachteil:" labels in their own colors.
func _highlight_label(line: String) -> String:
	for pair in [["UI_BASE_EFFECT", Palette.PARCHMENT], ["UI_EXTRA_EFFECT", Color(0.5, 0.75, 1.0)], ["UI_DRAWBACK", Palette.HEALTH],
			["UI_UNIQUE_EFFECT", ItemText.RARITY_COLORS[Items.RARITY_UNIQUE]]]:
		var label := TranslationServer.translate(pair[0]) + ":"
		if line.begins_with(label):
			return "[color=#%s][b]%s[/b][/color]%s" % [(pair[1] as Color).to_html(false), label, line.substr(label.length())]
	return line


## A growing relic shows its reached step as "+N" in the corner.
func _add_growth_badge(card_size: Vector2) -> void:
	var steps := int(entry.get("growth", {}).get("steps", 0))
	if steps <= 0:
		return
	var badge := _label("+%d" % steps, 15, Palette.GOLD)  # the step count; the text spells out what it gives
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.add_theme_constant_override("outline_size", 5)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.position = Vector2(card_size.x - 34, card_size.y - 22)
	badge.size = Vector2(30, 20)
	add_child(badge)


func set_selected(selected: bool) -> void:
	_style.set_border_width_all(4 if selected else 0)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Where the finger went down; a release far from it was a drag, not a tap.
var _press_at := Vector2.INF


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
		else:
			var was_tap: bool = _press_at != Vector2.INF and event.position.distance_to(_press_at) < 16.0
			_press_at = Vector2.INF
			if was_tap:
				tapped.emit(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_press_at = Vector2.INF  # a drag started: the release is no tap


## The object's own hand-drawn icon (each relic and tarot card has one), else
## the emblem of its kind. Icons are scaled by whole pixels so they stay crisp.
func _symbol(emblem_kind: String, symbol_size: float) -> Control:
	var id := String(entry["item"]["base"]) if entry.get("kind", "") == "equipment" else String(entry.get("id", ""))
	var icon: Texture2D = FigureActor._trial_sprite("icon_" + id)  # style trial first
	if icon == null:
		icon = HandmadeArt.icon("icon_" + id)
	if icon == null:
		return Emblem.create(emblem_kind, symbol_size)
	var rect := TextureRect.new()
	rect.texture = icon
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var side := maxf(18.0, floorf(symbol_size / 18.0) * 18.0)
	rect.custom_minimum_size = Vector2(side, side)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Tarot cards have fixed areas matching CardArt._tarot: the numeral and the
## picture inside the arch, the name on the plate, the text in its own field.
func _build_tarot(card_size: Vector2, margin: int) -> void:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(area)
	var h := card_size.y
	var w := card_size.x
	var place := func(node: Control, top: float, bottom: float, inset := 16.0) -> void:
		node.position = Vector2(inset - margin, h * top - margin)
		node.size = Vector2(w - inset * 2.0, h * (bottom - top))
		area.add_child(node)
	var numeral := _label(String(TAROT_NUMERALS.get(String(entry.get("id", "")), "")), 14, Color("ffe08a"))
	place.call(numeral, 0.105, 0.165)
	var picture := CenterContainer.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(_symbol("tarot", 54 if h < 240 else 72))
	place.call(picture, 0.165, CardArt.TAROT_ARCH_END - 0.01)
	# The name shrinks until it fits on the plate (long names like "Das Rad des Schicksals").
	var font_size := 14 if h < 240 else 16
	var font := get_theme_default_font()
	while font_size > 9 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > w - 32.0:
		font_size -= 1
	var name := _label(title, font_size, Palette.PARCHMENT)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.clip_text = true
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	place.call(name, CardArt.TAROT_NAME[0], CardArt.TAROT_NAME[1], 14.0)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 13 if h < 240 else 14)
	text.add_theme_color_override("default_color", Color("f6f0e2"))
	text.text = "[center]" + "\n".join(lines.map(func(l: String) -> String: return Keywords.colorize(_keep_units(l), true, 15))) + "[/center]"
	place.call(text, CardArt.TAROT_TEXT[0] + 0.01, CardArt.TAROT_TEXT[1] - 0.005, 18.0)



## Relic, pact and forge cards on their PixelLab fronts: symbol and text in
## the window, the name on the name plate (like the tarot cards).
func _build_framed(card_size: Vector2, margin: int, emblem_kind: String, subtitle: String, border: Color) -> void:
	var layout: Dictionary = FRAMED["mythic" if _is_mythic() else entry["kind"]]
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(area)
	var h := card_size.y
	var w := card_size.x
	var place := func(node: Control, top: float, bottom: float, inset: float) -> void:
		node.position = Vector2(inset - margin, h * top - margin)
		node.size = Vector2(w - inset * 2.0, h * (bottom - top))
		area.add_child(node)
	var window: Array = layout["window"]
	var split: float = window[0] + (window[1] - window[0]) * 0.36
	var picture := CenterContainer.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(_symbol(emblem_kind, 72 if h >= 240 else 54))
	place.call(picture, window[0] + 0.01, split, 18.0)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	if subtitle != "" and not _is_mythic():  # equipment rarity in its colour (mythic: the tag above says it)
		column.add_child(_label(subtitle, 12 if h < 240 else 13, border.lightened(0.15)))
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 13 if h < 240 else 14)
	text.add_theme_color_override("default_color", Color("f6f0e2"))
	text.text = "[center]" + "\n".join(lines.map(func(l: String) -> String: return _highlight_label(Keywords.colorize(_keep_units(l), true, 15)).replace(" [", "\u00a0[").replace("[/img] ", "[/img]\u00a0").replace("\u00a0[img", "[img"))) + "[/center]"
	column.add_child(text)
	# A little air under the picture and to the frame (icons in the text never touch either).
	var text_top := split + 0.02
	place.call(column, text_top, window[1] - 0.015, w * float(layout["inset"]))
	_fit_text.call_deferred(text, h * (window[1] - 0.015 - text_top) - 4.0)
	# The name shrinks until it fits on the plate.
	var name_box: Array = layout["name"]
	var font_size := 15 if h < 240 else 17
	var font := get_theme_default_font()
	while font_size > 9 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > w * 0.68:
		font_size -= 1
	var name := _label(title, font_size, Palette.PARCHMENT)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.clip_text = true
	place.call(name, name_box[0], name_box[1], w * 0.15)


## PixelLab light burst behind a rare (gold) or mythic (polychrome) tarot card.
func _add_rarity_shine(card_size: Vector2, mythic: bool) -> void:
	var shine := RareShine.new()
	shine.epic = not mythic
	shine.legend = mythic
	shine.show_behind_parent = true
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.show_behind_parent = true
	add_child(holder)
	holder.add_child(shine)
	# Just past the card: the rays end in the gap, never on the neighbours.
	shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := card_size * 0.08
	shine.offset_left = -pad.x
	shine.offset_right = pad.x
	shine.offset_top = -pad.y
	shine.offset_bottom = pad.y


## Mythic equipment has its own molten PixelLab frame.
func _is_mythic() -> bool:
	return entry["kind"] == "equipment" and int(entry["item"].get("rarity", 0)) == Items.RARITY_MYTHIC \
		and FigureActor._trial_sprite("front_mythic") != null


## A number and its unit stay on one line: "+8 %" becomes "+8%" (Godot's
## line breaking does not keep a non-breaking space together).
static func _keep_units(line: String) -> String:
	return line.replace(" %", "%")


## Long texts (pacts) shrink until they fit in the window, never over the plate.
## The text stays hidden until it fits, so it never flashes over the plate.
func _fit_text(text: RichTextLabel, room: float) -> void:
	if not is_inside_tree():
		return
	var font_size := text.get_theme_font_size("normal_font_size")
	text.self_modulate.a = 0.0
	for i in 6:
		if not is_instance_valid(text):
			return
		if text.get_content_height() <= room or font_size <= 10:
			break
		font_size -= 1
		text.add_theme_font_size_override("normal_font_size", font_size)
		await get_tree().process_frame
	if is_instance_valid(text):
		text.self_modulate.a = 1.0
