class_name FusionView
extends ColorRect
## Full-screen fusion overlay. Left: every fusion the row allows right now
## (A + B -> result, with its ability and a button). The button "Fusionswege"
## opens all eight paths as a big table of cards (tap one for its info).
## Shown whenever the run has a fusion offer (altar, ritual candle, blood moon).

## The run changed (a fusion happened or the offer ended): rebuild the screen.
signal finished(message_title: String, message_text: String)

var _run: RunState
var _db: ContentDb
var _detail: DetailPanel


static func create(run: RunState, db: ContentDb, detail: DetailPanel) -> FusionView:
	var view := FusionView.new()
	view.add_to_group("modal")
	view._run = run
	view._db = db
	view._detail = detail
	view.color = Color(0.03, 0.01, 0.04, 0.96)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	return view


var _big_rows := false


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	column.add_child(header)
	header.add_child(_label(tr("UI_FUSION_TITLE"), 40, Palette.GOLD))
	var source := _label(_source_text(), 20, Palette.PARCHMENT)
	source.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(source)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	# Left: what is possible now.
	var offers := VBoxContainer.new()
	offers.add_theme_constant_override("separation", 10)
	offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	offers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	offers.alignment = BoxContainer.ALIGNMENT_CENTER  # few offers sit in the middle, not at the top
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(offers)
	body.add_child(scroll)
	var pairs := _possible_pairs()
	if pairs.is_empty():
		var none := _label(tr("UI_FUSION_NONE"), 22, Palette.MUTED)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		offers.add_child(none)
	# Few offers get big rows (the screen is not half empty); many stay compact.
	_big_rows = pairs.size() <= 2
	# Blood moon (owner 07.12.): mark pairs that need the same figure - only one of them can happen.
	var uses := {}
	for pair in pairs:
		for index in pair:
			uses[index] = int(uses.get(index, 0)) + 1
	for pair in pairs:
		var shared := -1
		for index in pair:
			if int(uses[index]) > 1:
				shared = index
		offers.add_child(_offer_row(pair[0], pair[1], shared))
	# The fusion paths open as their own big table (owner: not squeezed in here).
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	buttons.add_child(_button(tr("UI_FUSION_BOOK"), Vector2(260, 60), _open_book))
	buttons.add_child(_button(tr("UI_FUSION_DONE") if int(_run.fusion_offer.get("done", 0)) > 0 else tr("UI_FUSION_LATER"),
		Vector2(260, 60), _on_skip))
	column.add_child(buttons)


## "1 free fusion" / "costs 2 souls per step" for the current occasion.
func _source_text() -> String:
	var source := String(_run.fusion_offer.get("source", ""))
	var left := int(_run.fusion_offer.get("left", 0))
	if source == "altar":
		return tr("UI_FUSION_ALTAR_COST")
	if left > 0:
		return tr("UI_FUSION_FREE_LEFT") % left
	return tr("UI_FUSION_CHAIN_COST") % RunState.CHAIN_SOULS


## Row index pairs [main, partner] that form a fusion path (each pair once).
func _possible_pairs() -> Array:
	var out: Array = []
	var seen := {}  # two equal figures would offer the same fusion twice
	for a in _run.row.size():
		for b in range(a + 1, _run.row.size()):
			if _run.row[a] == null or _run.row[b] == null:
				continue
			var reason := String(Fusion.preview(_run, a, b)["reason"])
			if reason == "" or reason == "souls":
				var ids := [String(_run.row[a]["def_id"]), String(_run.row[b]["def_id"])]
				ids.sort()
				var key := "+".join(ids)
				if seen.has(key):
					continue
				seen[key] = true
				out.append([a, b])
	return out


## A + B -> result, the result's ability in one line and the fuse button.
func _offer_row(main: int, partner: int, shared := -1) -> Control:
	var preview := Fusion.preview(_run, main, partner)
	var panel := PanelContainer.new()
	var frame := UiTheme.panel_frame()
	if frame != null:  # the frame's own margin keeps text off the ornaments
		panel.add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var part_scale := 0.72 if _big_rows else 0.5
	row.add_child(_scaled(_row_card(main), part_scale))
	row.add_child(_sign("+"))
	row.add_child(_scaled(_row_card(partner), part_scale))
	row.add_child(_sign("»"))
	var result_id := String(preview["recipe"])
	var definition: Dictionary = _db.figures[result_id]
	var result_card := UnitCard.for_definition(definition, _run.figure_level(_run.row[main]), false)
	result_card.tapped.connect(_detail.show_card)
	row.add_child(_scaled(result_card, 0.9 if _big_rows else 0.62))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	var stage_key := "UI_FUSION_ASCENDED" if int(preview["stage"]) >= 3 else ("UI_FUSION_FINAL_FORM" if int(preview["stage"]) >= 2 else "UI_FUSION_INTERMEDIATE")
	info.add_child(_label(tr(ContentDb.name_key(definition)), 28 if _big_rows else 24, Palette.GOLD))
	info.add_child(_label(tr(stage_key), 18 if _big_rows else 16, Palette.MUTED))
	var ability: Dictionary = definition["ability"]
	var text := tr("ABIL_" + result_id.to_upper()).replace("{v}",
		NumberFormat.ability_value(ability["effect"], float(ability["values"][0])))
	info.add_child(_rich(Keywords.colorize(text), 21 if _big_rows else 17, 300))
	if shared >= 0:
		info.add_child(_label(tr("UI_FUSION_SHARED") % tr(ContentDb.name_key(_db.figures[_run.row[shared]["def_id"]])),
			16, Palette.DANGER))
	var cost := _run.fusion_cost(preview)
	# The button sits beside the text (not below): the rows stay low, more fit on one screen.
	var fuse := _button(tr("UI_FUSE_FREE") if cost == 0 else tr("UI_FUSE_FOR_SOULS") % cost, Vector2(190, 52),
		_on_fuse.bind(main, partner))
	fuse.disabled = _run.fusion_block(main, partner) != ""
	fuse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(fuse)
	return panel


func _row_card(index: int) -> UnitCard:
	var entries := _run.player_battle_team()
	var entry: Dictionary = {}
	var position := 0
	for i in _run.row.size():
		if _run.row[i] == null:
			continue
		if i == index:
			entry = entries[position]
		position += 1
	var card := UnitCard.for_entry(entry, _run.row[index], _db)
	card.tapped.connect(_detail.show_card)
	return card


## The fusion paths as a big table over the fusion screen: every path as
## cards (A + B » intermediate + C » final form), tap a card for its info.
## Figures the row already has are bright, the others dimmed.
func _open_book() -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.03, 0.01, 0.04, 1.0)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_to_group("modal")
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var title := _label(tr("UI_FUSION_BOOK"), 34, Palette.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var owned: Array = []
	for figure in _run.row:
		if figure != null:
			owned.append(String(figure["def_id"]))
	var grid := GridContainer.new()
	grid.columns = 2  # 4 paths per column (7 cards each with the ascended forms)
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for chain in Fusion.chains(_db):
		var steps: Array = chain["steps"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		var path: Array = [steps[0][0], "+", steps[0][1], "»", steps[0][2], "+", steps[1][1], "»", chain["end"]]
		if steps.size() > 2:  # the ascended form: final form + the ace of its suit
			path.append_array(["+", steps[2][1], "»", steps[2][2]])
		for id in path:
			if id in ["»", "+"]:
				line.add_child(_sign(id))
			else:
				line.add_child(_path_card(String(id), String(id) in owned))
		grid.add_child(line)
	var close := _button(tr("UI_CLOSE"), Vector2(220, 52), layer.queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


## One figure in the paths table: its card, small; tap for the info window.
func _path_card(id: String, lit: bool) -> Control:
	var card := UnitCard.for_definition(_db.figures[id], 1, false)
	card.tapped.connect(_detail.show_card)
	card.modulate = Color.WHITE if lit else Color(0.55, 0.52, 0.6)
	return _scaled(card, 0.66)


func _on_fuse(main: int, partner: int) -> void:
	var preview := Fusion.preview(_run, main, partner)
	Sound.play("fusion")
	var free_left := int(_run.fusion_offer.get("left", 0))
	if not _run.fuse(main, partner):
		_rebuild()
		return
	var recipe := String(preview["recipe"])
	var definition: Dictionary = _db.figures[recipe]
	var title := tr("UI_FUSION_DISCOVERED") % tr(ContentDb.name_key(definition))
	var text := tr("ABIL_" + recipe.to_upper()).replace("{v}",
		NumberFormat.ability_value(definition["ability"]["effect"], float(definition["ability"]["values"][0])))
	if _run.fusion_offer.is_empty() and free_left > 1:  # owner 07.12.: say why the free fusion is gone
		text += "\n\n" + tr("UI_FUSION_FREE_LAPSED") % (free_left - 1)
	finished.emit(title, text)


func _on_skip() -> void:
	_run.decline_fusion()
	finished.emit("", "")


# --- Small builders -----------------------------------------------------------------

func _sign(text: String) -> Label:
	var label := _label(text, 34, Palette.GOLD)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _label(text: String, font_size: int, font_color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.04))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _rich(text: String, font_size: int, width: float) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size = Vector2(width, 0)
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("default_color", Palette.PARCHMENT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label


func _button(text: String, min_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(callback)
	return button


func _scaled(content: Control, factor: float) -> Control:
	var holder := Control.new()
	holder.add_child(content)
	content.scale = Vector2(factor, factor)
	var minimum := content.get_combined_minimum_size()
	content.size = minimum
	holder.custom_minimum_size = minimum * factor
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return holder
