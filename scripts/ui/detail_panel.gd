class_name DetailPanel
extends PanelContainer
## Shows everything about a tapped card: name, suit/rank, level, stats,
## ability text with the value for the current level, and active statuses.

var _title: Label
var _subtitle: HBoxContainer
var _body: RichTextLabel
var _figures: Dictionary = {}  # figure definitions for fusion texts (loaded once)
## Left: a big picture of the card; below the text: the symbols it uses,
## each tappable for a one-line explanation.
var _visual: CenterContainer
var _legend: HBoxContainer
var _explain: RichTextLabel
## Optional action under the info (e.g. "Buy & open" for a pack).
var _action: Button
var _action_call: Callable
static var _db: ContentDb
## Suit counts of the player's row (set by the run screen) for the suit
## bonus explanations; the suits of the unit shown right now.
static var suit_counts: Dictionary = {}
var _pending_suits: Array = []
## Compact view: big stat numbers and object symbols; everything else sits
## behind the "Details" button.
var _stat_row: HBoxContainer
var _items_row: HBoxContainer
var _details_button: Button
var _details: RichTextLabel
var _keyword_text := ""

## Colors of the object categories, used everywhere the category is named.
const CATEGORY_COLORS := {
	"equipment": Color("b8c8dc"), "blessing": Color("ffd25a"), "tarot": Color(0.8, 0.65, 0.95),
	"relic": Color(0.4, 0.85, 0.8), "pact": Color(0.9, 0.3, 0.38), "ability": Color("e0b44a"),
}


## A category label in its color, e.g. "Ausrüstung:".
func _tag(key: String, color: Color) -> String:
	return "[b][color=#%s]%s:[/color][/b]" % [color.to_html(false), tr(key)]


## true: the window keeps its size to its content and sits in the middle of
## its parent (run screens); false: the owner places it (battle: at the bottom).
var centered := false


func _init() -> void:
	custom_minimum_size = Vector2(860, 0)
	visibility_changed.connect(func() -> void:
		if visible and centered:
			_center.call_deferred())
	minimum_size_changed.connect(func() -> void:
		if visible and centered:
			_center.call_deferred())
	z_index = 20  # above every screen element (band frames, glows, the guide frame)
	add_to_group("guide_blocker")
	add_to_group("modal")  # hint notes step aside while an info window is open
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.1, 1.0)
	style.border_color = Palette.GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 16)
	var frame := UiTheme.panel_frame()  # PixelLab panel; opaque behind it
	if frame != null:
		add_theme_stylebox_override("panel", frame)
	else:
		add_theme_stylebox_override("panel", style)

	# The screen behind the info window is dimmed, so nothing looks half covered.
	var dim := Node2D.new()
	dim.show_behind_parent = true
	dim.draw.connect(func() -> void:
		var view := get_viewport_rect().size
		dim.draw_rect(Rect2(-global_position - Vector2(8, 8), view + Vector2(16, 16)), Color(0, 0, 0, 0.55)))
	add_child(dim)
	item_rect_changed.connect(dim.queue_redraw)
	visibility_changed.connect(dim.queue_redraw)

	# The picture and text side by side; the action button below both, in the
	# middle of the whole window (layout rule: centred).
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 18)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(outer)
	_visual = CenterContainer.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(_visual)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 32)
	_title.add_theme_color_override("font_color", Palette.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close := Button.new()
	close.text = tr("UI_CLOSE")
	close.custom_minimum_size = Vector2(120, 48)
	close.add_theme_font_size_override("font_size", 20)
	close.pressed.connect(hide)
	header.add_child(close)

	_subtitle = HBoxContainer.new()
	_subtitle.add_theme_constant_override("separation", 6)
	column.add_child(_subtitle)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.add_theme_font_size_override("normal_font_size", 24)
	_body.add_theme_font_size_override("bold_font_size", 24)
	_body.add_theme_color_override("default_color", Palette.PARCHMENT)
	column.add_child(_body)
	_stat_row = HBoxContainer.new()
	_stat_row.add_theme_constant_override("separation", 18)
	_stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_stat_row)
	column.move_child(_stat_row, column.get_child_count() - 2)  # above the ability text
	_items_row = HBoxContainer.new()
	_items_row.add_theme_constant_override("separation", 10)
	_items_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_items_row)
	_legend = HBoxContainer.new()
	_legend.add_theme_constant_override("separation", 8)
	column.add_child(_legend)
	_explain = RichTextLabel.new()
	_explain.bbcode_enabled = true
	_explain.fit_content = true
	_explain.scroll_active = false
	_explain.add_theme_font_size_override("normal_font_size", 20)
	_explain.add_theme_color_override("default_color", Palette.MUTED)
	_explain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_explain)
	_details_button = Button.new()
	_details_button.text = tr("UI_DETAILS_MORE")
	_details_button.custom_minimum_size = Vector2(0, 44)
	_details_button.add_theme_font_size_override("font_size", 18)
	_details_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_details_button.pressed.connect(func() -> void:
		_details.visible = not _details.visible
		for chip in _legend.get_children():
			if chip.has_meta("keyword"):
				chip.visible = _details.visible
		_details_button.text = tr("UI_DETAILS_LESS") if _details.visible else tr("UI_DETAILS_MORE"))
	column.add_child(_details_button)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.fit_content = true
	_details.scroll_active = false
	_details.add_theme_font_size_override("normal_font_size", 19)
	_details.add_theme_font_size_override("bold_font_size", 19)
	_details.add_theme_color_override("default_color", Palette.PARCHMENT)
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_details)
	_action = Button.new()
	_action.custom_minimum_size = Vector2(200, 46)  # compact: fits its text, centred
	_action.add_theme_font_size_override("font_size", 19)
	_action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action.pressed.connect(func() -> void:
		var call := _action_call
		hide()
		if call.is_valid():
			call.call())
	_action.hide()
	root.add_child(_action)
	# Taps go through the panel (to the cards underneath); only "close" reacts.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [column, header, _title, _subtitle, _body]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func show_card(card: UnitCard) -> void:
	show_unit(card.definition, card.snapshot, card.is_enemy, card.extras)


## Details of any unit (cards in the shop/row, figures on the battle stage).
func show_unit(definition: Dictionary, snapshot: Dictionary, is_enemy: bool, extras: Dictionary = {}) -> void:
	_title.text = ContentDb.display_name(definition)
	var level: int = snapshot.get("level", 1)
	# Rank · suit · level, each with its emblem.
	for child in _subtitle.get_children():
		child.queue_free()
	var kinds := UnitCard.identity_kinds(definition, is_enemy, snapshot.get("suit", ""))
	var enemy_label := tr("UI_ELITE") if is_enemy and int(definition.get("min_act", 1)) >= 2 else tr("UI_ENEMY")
	var texts: Array = [enemy_label] if is_enemy else [
		tr("RANK_" + String(definition["rank"]).to_upper()),
		tr("SUIT_" + String(snapshot.get("suit", definition["suit"])).to_upper()),
	]
	if definition.get("salvo", false) and not is_enemy:  # Salven-Prototyp: rarity instead of the court rank
		texts[0] = tr("SALVO_RANK_" + String(definition["rank"]).to_upper())
	kinds.append("level")
	texts.append(tr("UI_LEVEL_ROMAN") % ["", "I", "II", "III", "IV", "V"][clampi(level, 1, 5)])
	for i in kinds.size():
		if i > 0:
			_subtitle.add_child(_subtitle_text("·"))
		var emblem := Emblem.create(kinds[i], 26)
		if kinds[i] == "level":
			emblem.count = level
		_subtitle.add_child(emblem)
		_subtitle.add_child(_subtitle_text(texts[i]))
	if definition.has("class"):  # Salven-Prototyp: the figure's class
		_subtitle.add_child(_subtitle_text("·"))
		var icon := TextureRect.new()
		icon.texture = load("res://assets/icons/keywords/class_%s.png" % definition["class"])
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_subtitle.add_child(icon)
		_subtitle.add_child(_subtitle_text(tr("CLASS_" + String(definition["class"]).to_upper())))

	# Short and to the point: what it does first, then the numbers, then where bonuses come from.
	var lines: Array[String] = []
	var class_lines: Array[String] = []
	if definition.has("class") and not is_enemy:  # Salven-Prototyp: what its class does at 2 and 4
		var klass := String(definition["class"]).to_upper()
		for tier in [2, 4]:
			class_lines.append("[color=#%s]%s %d:[/color] %s" % [Palette.GOLD.to_html(false), tr("CLASS_" + klass), tier,
				Keywords.colorize(tr("CLASS_%s_%d" % [klass, tier]))])
		var figure_data: Dictionary = extras.get("figure", {}) if extras.get("figure") is Dictionary else {}
		if int(figure_data.get("grown_attack", 0)) > 0:  # Grabräuber: its growth this run
			class_lines.append(Keywords.colorize(tr("UI_SALVO_GROWN") % int(figure_data["grown_attack"])))
	if definition.has("fusion"):
		lines.append_array(_fusion_lines(definition["fusion"], level))
	elif definition.has("ability") and not (definition.get("salvo", false) and String(definition["ability"].get("effect", "")) == "none"):
		var ability: Dictionary = definition["ability"]
		# The battle's own value (levels IV and V keep growing, like in the fight).
		var probe := BattleUnit.new()
		probe.level = level
		var value: float = probe.level_value(ability)
		var text := tr("ABIL_" + String(definition["id"]).to_upper())
		lines.append("[b]" + Keywords.colorize(text.replace("{v}", NumberFormat.ability_value(ability["effect"], value))) + "[/b]")
	lines.append_array(class_lines)
	var stats := tr("UI_STATS") % [snapshot["effective_attack"], maxi(snapshot["health"], 0), snapshot["max_health"]]
	var core_card: bool = definition.get("salvo", false) and not is_enemy
	if core_card:  # the core (owner 20.12.): Summe and Mult, nothing else
		stats = "[color=#6fb8ff]%s %d[/color]   [color=#ff6a5a]%s +%d[/color]" % [tr("UI_SALVO_KRAFT"), int(snapshot["effective_attack"]),
			tr("UI_SALVO_FAKTOR"), maxi(int(snapshot["health"]), 0)]
	var multiplier: float = snapshot.get("multiplier", 1.0)
	if absf(multiplier - 1.0) > 0.001 and not core_card:
		stats += " · ×" + NumberFormat.decimal(multiplier)
	if extras.has("base_attack") and not definition.get("salvo", false) and (int(extras["base_attack"]) != int(snapshot["effective_attack"])
			or int(extras["base_health"]) != int(snapshot["max_health"])):
		stats += "  [color=#%s]%s[/color]" % [Palette.MUTED.to_html(false), tr("UI_STATS_BASE") % [extras["base_attack"], extras["base_health"]]]
	var details: Array[String] = [stats if core_card else Keywords.colorize(stats)]
	var statuses: Dictionary = snapshot.get("statuses", {})
	var status_parts: Array = []
	for status in UnitCard.STATUS_ORDER:
		if statuses.get(status, 0) > 0:
			status_parts.append("[color=#%s]%s %d[/color]" % [(Emblem.COLORS[status] as Color).to_html(false),
				tr("STATUS_" + status.to_upper()), statuses[status]])
	if not status_parts.is_empty():
		lines.append(" · ".join(status_parts))
	var figure: Dictionary = extras.get("figure", {})
	if not figure.is_empty():
		# Every category in its own color; equipment also shows its rarity.
		if figure.has("equipment"):
			var item: Dictionary = figure["equipment"]
			var rarity := int(item["rarity"])
			var rarity_color: Color = ItemText.RARITY_COLORS[rarity]
			details.append("%s [color=#%s][b]%s[/b] · %s[/color]" % [_tag("UI_CAT_EQUIPMENT", CATEGORY_COLORS["equipment"]),
				rarity_color.to_html(false), ItemText.equipment_name(item), ItemText.rarity_line(rarity)])
			for line in ItemText.equipment_lines(extras["db"], item):
				details.append("   " + Keywords.colorize(line))
		if figure.has("blessing"):
			details.append("%s [color=#%s][b]%s[/b][/color] – %s" % [_tag("UI_CAT_BLESSING", CATEGORY_COLORS["blessing"]),
				CATEGORY_COLORS["blessing"].to_html(false), ItemText.tarot_name(figure["blessing"]),
				Keywords.colorize(ItemText.tarot_text_value(figure["blessing"], float(figure.get("blessing_power", 0.0)))
					if figure.has("blessing_power") else ItemText.tarot_text(figure["blessing"]))])
		if figure.has("blessing2"):
			details.append("%s [color=#%s][b]%s[/b][/color] – %s" % [_tag("UI_CAT_BLESSING", CATEGORY_COLORS["blessing"]),
				CATEGORY_COLORS["blessing"].to_html(false), ItemText.tarot_name(figure["blessing2"]),
				Keywords.colorize(ItemText.tarot_text_value(figure["blessing2"], float(figure.get("blessing2_power", 0.0)))
					if figure.has("blessing2_power") else ItemText.tarot_text(figure["blessing2"]))])
		if not figure.get("tarot_mods", {}).is_empty() or figure.has("world"):
			var tarot_line := ItemText.tarot_mods_line(figure.get("tarot_mods", {}))
			if figure.has("world"):
				tarot_line += (" · " if tarot_line != "" else "") + tr("UI_TAROT_WORLD")
			details.append("%s %s" % [_tag("UI_CAT_TAROT", CATEGORY_COLORS["tarot"]), Keywords.colorize(tarot_line)])
		if int(figure.get("bonus_attack", 0)) != 0 or int(figure.get("bonus_health", 0)) != 0:
			details.append("%s %s" % [_tag("UI_CAT_STRENGTH", CATEGORY_COLORS["tarot"]),
				Keywords.colorize(tr("UI_BONUS_STATS") % [figure.get("bonus_attack", 0), figure.get("bonus_health", 0)])])
		var relic_names: Array = []
		var pact_names: Array = []
		var suit_names: Array = []
		for source in extras.get("sources", []):
			if source == "tarot_strength" or (source == "hero" and figure.get("hero", false)):
				continue
			elif source in ["plague", "curse_fog"]:
				details.append("%s %s" % [_tag("UI_CAT_DANGER", Color(0.7, 0.45, 0.85)), Keywords.colorize(tr("SOURCE_" + String(source).to_upper()))])
			elif source in ["fusion_bond", "ante_blessing", "ritual", "hero"]:
				details.append("%s %s" % [_tag("UI_CAT_BLESSING", CATEGORY_COLORS["blessing"]), Keywords.colorize(tr("SOURCE_" + String(source).to_upper()))])
			elif String(source).begins_with("region_"):
				details.append("%s %s" % [_tag("UI_CAT_BLESSING", CATEGORY_COLORS["blessing"]), tr("SOURCE_" + String(source).to_upper())])
			elif String(source).begins_with("suit_"):
				suit_names.append(tr("SUIT_" + String(source).substr(5).to_upper()))
			elif source in extras["db"].items["pacts"]:
				pact_names.append(tr("PACT_" + String(source).to_upper()))
			else:
				relic_names.append(ItemText.relic_name(source))
		if not suit_names.is_empty():
			details.append("%s %s" % [_tag("UI_CAT_SUIT_BONUS", CATEGORY_COLORS["ability"]), ", ".join(suit_names)])
		if not relic_names.is_empty():
			details.append("%s [color=#%s]%s[/color]" % [_tag("UI_CAT_RELICS", CATEGORY_COLORS["relic"]),
				CATEGORY_COLORS["relic"].to_html(false), ", ".join(relic_names)])
		if not pact_names.is_empty():
			details.append("%s [color=#%s]%s[/color]" % [_tag("UI_CAT_PACTS", CATEGORY_COLORS["pact"]),
				CATEGORY_COLORS["pact"].to_html(false), ", ".join(pact_names)])
	_body.text = "\n".join(lines)
	_details.text = "\n".join(details)
	_keyword_text = _body.text + _details.text
	_details.visible = false
	_details_button.text = tr("UI_DETAILS_MORE")
	# A core card: its Summe and Mult stand above; "Details" only when more is there.
	_details_button.visible = not (core_card and details.size() <= 1)
	_fill_stat_row(snapshot, core_card)
	_fill_items_row(extras.get("figure", {}), extras.get("sources", []))
	var portrait := FigureActor._trial_sprite("portrait_" + String(definition.get("id", ""))) if definition.get("hero", false) else null
	if portrait != null:  # the hero: its big portrait instead of a card
		var picture := TextureRect.new()
		picture.texture = portrait
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(170, 170)
		_set_visual(picture, 1.0)
	else:
		var level_card := UnitCard.for_definition(definition, level, is_enemy)
		if snapshot.has("effective_attack"):  # the same numbers as the text beside it
			level_card.extras = extras
			level_card.apply_snapshot(snapshot)
		_set_visual(level_card, 1.15)
	_pending_suits = [] if is_enemy or definition.get("salvo", false) else snapshot.get("suits", [snapshot.get("suit", definition.get("suit", ""))])
	_open()


## Big attack / health (/ multiplier) numbers with their emblems.
func _fill_stat_row(snapshot: Dictionary, core_card := false) -> void:
	for child in _stat_row.get_children():
		child.queue_free()
	if core_card:  # the core: blue Summe, red Mult, no attack/life emblems
		for part in [[tr("UI_SALVO_KRAFT") + " " + str(snapshot["effective_attack"]), Color("6fb8ff")],
				[tr("UI_SALVO_FAKTOR") + " +" + str(maxi(int(snapshot["health"]), 0)), Color("ff6a5a")]]:
			var value := Label.new()
			value.text = part[0]
			value.add_theme_font_size_override("font_size", 30)
			value.add_theme_color_override("font_color", part[1])
			_stat_row.add_child(value)
		return
	var parts := [["attack", str(snapshot["effective_attack"])],
		["life", "%d/%d" % [maxi(snapshot["health"], 0), snapshot["max_health"]]]]
	var multiplier: float = snapshot.get("multiplier", 1.0)
	for part in parts:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(Emblem.create(part[0], 34))
		var label := Label.new()
		label.text = part[1]
		label.add_theme_font_size_override("font_size", 30)
		label.add_theme_color_override("font_color", Palette.PARCHMENT)
		box.add_child(label)
		_stat_row.add_child(box)
	if absf(multiplier - 1.0) > 0.001:
		var mult := Label.new()
		mult.text = "×" + NumberFormat.decimal(multiplier)
		mult.add_theme_font_size_override("font_size", 30)
		mult.add_theme_color_override("font_color", Palette.GOLD)
		_stat_row.add_child(mult)


## Object places of the figure (or the hero): weapon, blessing and Strength
## cards as symbols in PixelLab sockets, free places as empty sockets; relics
## that act on it as a count.
func _fill_items_row(figure: Dictionary, sources: Array) -> void:
	for child in _items_row.get_children():
		child.queue_free()
	_items_row.visible = not ItemText.salvo  # the core has no equipment or blessing places
	if ItemText.salvo:
		return
	# Fixed places like the hero: weapon, blessing, then the extra places
	# (level III, fusion stages) for Strength cards. Empty places stay empty boxes.
	var objects: Array = [[], []]  # [emblem kind, colour] or [] for an empty place
	# A third entry: what tapping the place shows (owner 06.12.: worn objects open their info).
	if figure.has("equipment"):
		objects[0] = [Emblem.EQUIPMENT_KINDS.get(figure["equipment"]["base"], "sword"),
			ItemText.RARITY_COLORS[int(figure["equipment"]["rarity"])], {"kind": "equipment", "item": figure["equipment"]}]
	if figure.has("blessing"):
		objects[1] = ["blessing_" + String(figure["blessing"]), Color.WHITE, {"kind": "tarot", "id": String(figure["blessing"])}]
	if figure.has("blessing2"):  # the Heiligenschein's second blessing place
		objects.append(["blessing_" + String(figure["blessing2"]), Color.WHITE, {"kind": "tarot", "id": String(figure["blessing2"])}])
	for i in int(figure.get("strength", 0)):
		if objects[1].is_empty():
			objects[1] = ["tarot", Color.WHITE, {"kind": "tarot", "id": "strength"}]  # Strength in the blessing place
		else:
			objects.append(["tarot", Color.WHITE, {"kind": "tarot", "id": "strength"}])
	if figure.has("xp"):
		while objects.size() < RunState.slots_for(figure):
			objects.append([])
	else:
		objects = objects.filter(func(o: Array) -> bool: return not o.is_empty())
	if not objects.is_empty():
		_items_row.add_child(_label_small(tr("UI_OBJECT_PLACES")))
	for object in objects:
		_items_row.add_child(_socket(object))
	var relic_count := 0
	for source in sources:
		if _db != null and (String(source) in _db.items.get("pacts", {})):
			continue
		if not (String(source).begins_with("suit_") or String(source).begins_with("region_") or source in ["tarot_strength", "plague", "curse_fog", "hero", "ritual", "fusion_bond", "ante_blessing"]):
			relic_count += 1
	if relic_count > 0:
		# PixelLab relic symbol + count (the font has no star glyph: it showed a box).
		_items_row.add_child(Emblem.create("relic", 28))
		var relics := Label.new()
		relics.text = "%d" % relic_count
		relics.add_theme_font_size_override("font_size", 22)
		relics.add_theme_color_override("font_color", CATEGORY_COLORS["relic"])
		relics.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_items_row.add_child(relics)
	_items_row.visible = _items_row.get_child_count() > 0


## One object place: the PixelLab socket, with the object's symbol when filled.
func _socket(object: Array) -> Control:
	var holder := Panel.new()
	holder.custom_minimum_size = Vector2(44, 44)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiTheme.empty_box()  # the PixelLab place, empty or holding the object
	if box != null:
		holder.add_theme_stylebox_override("panel", box)
	if not object.is_empty():
		var emblem := Emblem.create(object[0], 28)
		if object[1] != Color.WHITE:
			emblem.color = object[1]
		emblem.position = Vector2(8, 8)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(emblem)
		if object.size() > 2:  # tap = the object's own info
			var entry: Dictionary = object[2]
			holder.mouse_filter = Control.MOUSE_FILTER_STOP
			holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			holder.gui_input.connect(func(event: InputEvent) -> void:
				if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
						or (event is InputEventScreenTouch and event.pressed):
					if _db == null:
						_db = ContentDb.load_default()
					show_object(ObjectCard.create(_db, entry, Vector2(120, 178))))
	return holder


func _label_small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Palette.MUTED)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


## Fusion: stage, contained figures, kept abilities and the master ability.
func _fusion_lines(fusion: Dictionary, level: int) -> Array[String]:
	var lines: Array[String] = []
	var names: Array = fusion["parts"].map(func(id: String) -> String: return tr("FIG_" + id.to_upper()))
	lines.append("[color=#%s]%s · %s[/color]" % [Palette.GOLD.to_html(false), tr("UI_FUSION_STAGE") % int(fusion["stage"]),
		tr("UI_FUSION_PARTS") % ", ".join(names)])
	var figures: Dictionary = ContentDb.load_default().figures if _figures.is_empty() else _figures
	_figures = figures
	for id in fusion["abilities"]:
		var ability: Dictionary = figures[id]["ability"]
		var at := maxi(level, int(fusion.get("ability_levels", {}).get(id, 1)))
		var probe := BattleUnit.new()
		probe.level = at
		var value: float = probe.level_value(ability)
		var text := tr("ABIL_" + String(id).to_upper()).replace("{v}", NumberFormat.ability_value(ability["effect"], value))
		lines.append("[b]" + Keywords.colorize(text) + "[/b] " + tr("UI_ABILITY_LEVEL") % ["", "I", "II", "III", "IV", "V"][clampi(at, 1, 5)])
	if fusion.get("master", "") != "":
		var key := "MASTER_" + String(fusion["master"]).to_upper()
		lines.append(Keywords.colorize(tr("UI_FUSION_MASTER") % ("[b]%s[/b]" % tr(key)) + " – " + tr(key + "_DESC")))
	return lines


## A plain message (title + text), e.g. instructions.
## Messages and objects show no stat row, symbols or details.
func _clear_unit_parts() -> void:
	for row in [_stat_row, _items_row]:
		for child in row.get_children():
			child.queue_free()
	_items_row.visible = false
	_details.text = ""
	_details.visible = false
	_details_button.visible = false
	_keyword_text = ""


func show_message(title_text: String, text: String) -> void:
	_clear_unit_parts()
	_title.text = title_text
	for child in _subtitle.get_children():
		child.queue_free()
	_body.text = text
	_set_visual(null, 1.0)
	_open()


## Adds a hint line under the current content (e.g. how to use a tarot card).
func show_hint(text: String) -> void:
	_body.text += "\n[color=#%s]%s[/color]" % [Palette.GOLD.to_html(false), text]


## Shows an object (relic, tarot, equipment) in the same panel.
func show_object(object_card: ObjectCard) -> void:
	_clear_unit_parts()
	_title.text = object_card.title
	for child in _subtitle.get_children():
		child.queue_free()
	_body.text = "\n".join(object_card.lines.map(func(l: String) -> String: return Keywords.colorize(l)))
	if _db == null:
		_db = ContentDb.load_default()
	_set_visual(ObjectCard.create(_db, object_card.entry, Vector2(120, 178)), 1.0)
	_open()


## The picture on the left (null = none), scaled.
func _set_visual(control: Control, factor: float) -> void:
	for child in _visual.get_children():
		child.queue_free()
	_visual.visible = control != null
	if control == null:
		return
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node in control.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(control)
	control.scale = Vector2(factor, factor)
	var base := control.custom_minimum_size if control.custom_minimum_size != Vector2.ZERO else control.get_combined_minimum_size()
	holder.custom_minimum_size = base * factor
	_visual.add_child(holder)


## Shows the panel with a symbol legend for the current text.
func _open() -> void:
	_action.hide()
	for child in _legend.get_children():
		child.queue_free()
	_explain.text = ""
	var found := RegEx.create_from_string("keywords/(\\w+)\\.png").search_all(_body.text if _keyword_text == "" else _keyword_text)
	_keyword_text = ""
	var kinds: Array = []
	for match in found:
		if not match.get_string(1) in kinds:
			kinds.append(match.get_string(1))
	for kind: String in kinds:
		var chip := Button.new()
		chip.icon = load(Keywords.ICON_PATH % kind)
		chip.text = tr(LEGEND_NAMES[kind])
		chip.add_theme_font_size_override("font_size", 18)
		chip.custom_minimum_size = Vector2(0, 48)
		chip.pressed.connect(func() -> void:
			_explain.text = "%s [b]%s:[/b] %s" % [Keywords.icon(kind, 22), tr(LEGEND_NAMES[kind]), tr(LEGEND_DESCS[kind])])
		chip.set_meta("keyword", true)
		chip.visible = not _details_button.visible  # with a details button: only when opened
		_legend.add_child(chip)
	# Suit bonus of the figure's family (all suits for a fusion).
	for suit in _pending_suits:
		if not SUIT_KEYS.has(suit):
			continue
		var chip := Button.new()
		chip.text = tr("UI_SUIT_BONUS_CHIP") % tr("SUIT_" + String(suit).to_upper())
		chip.add_theme_font_size_override("font_size", 18)
		chip.add_theme_color_override("font_color", Palette.SUIT_COLORS.get(suit, Palette.PARCHMENT))
		chip.custom_minimum_size = Vector2(0, 48)
		chip.pressed.connect(func() -> void:
			_explain.text = "[b]%s:[/b] %s %s" % [tr("SUIT_" + String(suit).to_upper()), tr(SUIT_KEYS[suit]),
				tr("UI_SUIT_BONUS_NOW") % int(suit_counts.get(suit, 0))])
		_legend.add_child(chip)
	_pending_suits = []
	_legend.visible = _legend.get_child_count() > 0
	show()


## Fits the window to its content and puts it in the middle of its parent.
func _center() -> void:
	var parent := get_parent() as Control
	if parent == null:
		return
	size = get_combined_minimum_size()
	position = Vector2((parent.size.x - size.x) / 2.0, maxf(8.0, (parent.size.y - size.y) / 2.0))


const SUIT_KEYS := {"coins": "SUIT_BONUS_COINS", "cups": "SUIT_BONUS_CUPS", "swords": "SUIT_BONUS_SWORDS",
	"wands": "SUIT_BONUS_WANDS"}


const LEGEND_NAMES := {"shield": "STATUS_SHIELD", "burn": "STATUS_BURN", "bleed": "STATUS_BLEED", "curse": "STATUS_CURSE",
	"attack": "KW_ATTACK", "health": "KW_HEALTH", "gold": "KW_GOLD"}
const LEGEND_DESCS := {"shield": "STATUS_SHIELD_DESC", "burn": "STATUS_BURN_DESC", "bleed": "STATUS_BLEED_DESC",
	"curse": "STATUS_CURSE_DESC", "attack": "KW_ATTACK_DESC", "health": "KW_HEALTH_DESC", "gold": "KW_GOLD_DESC"}


func _subtitle_text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Palette.MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Adds an action button to the info shown right now.
func show_action(text: String, call: Callable, enabled := true) -> void:
	_action.text = text
	_action_call = call
	_action.disabled = not enabled
	_action.show()


func _notification(what: int) -> void:
	# While a card is dragged the info steps aside (it would cover the targets).
	if what == NOTIFICATION_DRAG_BEGIN and visible:
		hide()
