class_name MetaView
extends Control
## Everything outside a run: the main menu, the occultist choice, the vault
## (crypt with chests, altar, portraits and mirror) and the grimoire.
## Purchases change the MetaState and save it at once.

signal continue_run
signal start_run(occultist: String)
## Salven-Prototyp chosen in the main menu (read by RunView when the run starts).
static var salvo_mode := false

const PAGES_IN_VAULT := ["chests", "altar", "portraits", "mirror"]
const GRIMOIRE_TABS := ["figures", "relics", "tarot", "pacts", "masters", "recipes", "enemies"]
const COSMETIC_KINDS := ["back", "stage", "aura", "skin"]
const OCCULTIST_EMBLEMS := {"novice": "skull", "usurer": "coin", "fencer": "sword", "ember_mother": "burn",
	"tide_priestess": "suit_cups", "gravedigger": "skull", "forgemaster": "level", "fortune_knight": "coin"}
## Glow of a pack find by its rarity; legendary skins get their big reveal.
const FIND_RARITY := {"rare": 2, "epic": 3, "legendary": 4}
const RARITY_COLORS := {"rare": Color("6aa8ff"), "epic": Color("c27aff"), "legendary": Color("ffb040"),
	"set": Color("5fd39a")}

var _db: ContentDb
var _meta: MetaState
var _has_save := false
var _debug := false
var _page := "menu"
var _tab := "figures"
var _rng := RandomNumberGenerator.new()
var _last_chest: Array = []
var _info: RichTextLabel
## The run screen's detail panel, for the grimoire's full descriptions.
var detail_panel: DetailPanel


static func create(db: ContentDb, meta: MetaState, has_save: bool, debug: bool) -> MetaView:
	var view := MetaView.new()
	view._db = db
	view._meta = meta
	view._has_save = has_save
	view._debug = debug
	view._rng.randomize()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _ready() -> void:
	_show("menu")


func _show(page: String) -> void:
	_page = page
	Sound.music("menu" if page in ["menu", "occultists"] else "vault")
	for child in get_children():
		child.queue_free()
	# The crypt: the vault and its stations stand in the Krypta-Lager room;
	# the other pages lie over the battle background of the worn stage.
	var in_crypt := page == "vault" or page in PAGES_IN_VAULT
	if in_crypt:
		var room := CryptRoomView.create(page == "vault")
		if page != "vault":
			room.modulate = Color(0.55, 0.52, 0.56)
		room.station_pressed.connect(_show)
		_to_edges(room)  # the room's walls run under the notch, its stations stay inside
		add_child(room)
	else:
		var backdrop := TextureRect.new()
		backdrop.texture = FigureArt.background(Cosmetics.stage, 300, 130, 106)
		backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		backdrop.modulate = Color(0.55, 0.5, 0.55) if page == "menu" else Color(0.5, 0.47, 0.52)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_to_edges(backdrop)
		add_child(backdrop)
	if page != "vault":
		var vignette := _vignette()
		_to_edges(vignette)
		add_child(vignette)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the crypt room's stations lie below
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	match page:
		"menu":
			_build_menu(column)
		"occultists":
			_build_occultists(column)
		"vault":
			_build_vault(column)
		"chests", "altar", "portraits", "mirror":
			_build_station(column)
		"grimoire":
			_build_grimoire(column)
		"settings":
			_build_settings(column)


# --- Main menu ------------------------------------------------------------------------

func _build_menu(column: VBoxContainer) -> void:
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label("ARCANA", 92, Palette.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var sub := _label(tr("UI_MENU_SUBTITLE"), 24, Palette.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(sub)
	column.add_child(_centered(_glut_badge()))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	if _has_save:
		buttons.add_child(_button(tr("UI_MENU_CONTINUE"), Vector2(360, 66), func() -> void: continue_run.emit()))
	buttons.add_child(_button(tr("UI_MENU_NEW_RUN"), Vector2(360, 66), func() -> void:
		salvo_mode = false
		_show("occultists")))
	# Salven-Prototyp (owner 15.12.): the same run with salvo battles and the 16 new figures.
	buttons.add_child(_button(tr("UI_SALVO_MODE"), Vector2(360, 66), func() -> void:
		salvo_mode = true
		_show("occultists")))
	buttons.add_child(_button(tr("UI_MENU_VAULT"), Vector2(360, 66), _show.bind("vault")))
	buttons.add_child(_button(tr("UI_MENU_GRIMOIRE"), Vector2(360, 66), _show.bind("grimoire")))
	buttons.add_child(_button(tr("UI_MENU_SETTINGS"), Vector2(360, 66), _show.bind("settings")))
	if _debug:
		buttons.add_child(_button("+250 Seelenglut", Vector2(360, 48), func() -> void:
			_meta.glut += 250
			_meta.save()
			_show("menu")))
	column.add_child(_centered(buttons))
	var stats := _label(tr("UI_MENU_STATS") % [_meta.runs, _meta.wins], 18, Palette.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(stats)


# --- Settings: sound and first-time hints -----------------------------------------------

func _build_settings(column: VBoxContainer) -> void:
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label(tr("UI_MENU_SETTINGS"), 44, Palette.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 18)
	var music := _slider(Sound.music_volume)
	var effects := _slider(Sound.sfx_volume)
	var mute := CheckButton.new()
	mute.button_pressed = Sound.muted
	mute.add_theme_font_size_override("font_size", 24)
	var apply := func(_value: Variant = null) -> void:
		Sound.set_volumes(music.value, effects.value, mute.button_pressed)
	music.value_changed.connect(apply)
	effects.value_changed.connect(func(value: float) -> void:
		apply.call()
		Sound.play("coins"))  # a sample at the new volume
	mute.toggled.connect(apply)
	for row in [[tr("UI_SET_MUSIC"), music], [tr("UI_SET_SFX"), effects], [tr("UI_SET_MUTE"), mute]]:
		grid.add_child(_label(row[0], 26, Palette.PARCHMENT))
		grid.add_child(row[1])
	_settings_extra(grid)
	column.add_child(_centered(grid))
	column.add_child(_centered(_button(tr("UI_BACK"), Vector2(260, 60), _show.bind("menu"))))


## First-time hints: on/off and "show them all again".
func _settings_extra(grid: GridContainer) -> void:
	var toggle := CheckButton.new()
	Hints.wants("")  # loads the saved settings
	toggle.button_pressed = Hints.enabled
	toggle.add_theme_font_size_override("font_size", 24)
	toggle.toggled.connect(Hints.set_enabled)
	var sizes := OptionButton.new()
	for i in UiText.CHOICES.size():
		sizes.add_item("%d %%" % int(round(UiText.CHOICES[i] * 100)), i)
		if is_equal_approx(UiText.CHOICES[i], UiText.scale):
			sizes.select(i)
	sizes.add_theme_font_size_override("font_size", 24)
	sizes.item_selected.connect(func(index: int) -> void:
		UiText.set_scale(UiText.CHOICES[index])
		_show("settings"))
	grid.add_child(_label(tr("UI_SET_TEXT"), 26, Palette.PARCHMENT))
	grid.add_child(sizes)
	grid.add_child(_label(tr("UI_SET_HINTS"), 26, Palette.PARCHMENT))
	grid.add_child(toggle)
	grid.add_child(Control.new())
	var reset := _button(tr("UI_SET_HINTS_RESET"), Vector2(320, 48), func() -> void:
		Hints.reset()
		_show("settings"))
	reset.disabled = Hints.seen.is_empty()
	grid.add_child(reset)


func _slider(value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(320, 48)
	return slider


# --- Occultist choice ------------------------------------------------------------------

func _build_occultists(column: VBoxContainer) -> void:
	column.add_child(_header(tr("UI_CHOOSE_OCCULTIST")))
	if salvo_mode:
		var note := _label(tr("UI_SALVO_MODE_DESC"), 20, Palette.GOLD)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	if _has_save:
		var warn := _label(tr("UI_NEW_RUN_WARNING"), 18, Palette.HEALTH)
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(warn)
	# Eight heroes in a grid of four: picture, name, family, rule, start; a
	# locked hero shows its quest and how far it is.
	if _meta.stake_unlocked > 0 or _debug:  # stakes: choose the tier (owner 04.12.; debug shows it always)
		column.add_child(_stake_picker())
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for entry in _db.meta["occultists"]:
		grid.add_child(_hero_card(entry))
	column.add_child(_fitted(grid))
	column.add_child(_back_button("menu"))


# --- Vault (crypt) ---------------------------------------------------------------------

## The Krypta-Lager is a room (CryptRoomView, added in _show): its chests,
## altar, portraits and mirror are tapped directly. Here only the title,
## the soul glow and the way back lie over it.
func _build_vault(column: VBoxContainer) -> void:
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 20)
	var title := _label(tr("UI_VAULT_TITLE"), 40, Palette.GOLD)
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	top.add_child(_glass(_glut_badge()))
	column.add_child(top)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(room)
	var back := _button(tr("UI_BACK"), Vector2(200, 52), _show.bind("menu"))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(back)
	column.add_child(row)


## Dark glass with a fine gold edge around a small control.
func _glass(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.045, 0.08, 0.86)
	style.border_color = Color(Palette.GOLD, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(content)
	return panel


## A soft dark edge around the screen (cheap radial gradient).
## Backgrounds run under the notch to the screen edges; the buttons stay inside.
## (Deferred: on the first screen the insets are measured after this page is built.)
func _to_edges(control: Control) -> void:
	var apply := func() -> void:
		if is_instance_valid(control):
			control.offset_left = -float(SafeArea.current[0])
			control.offset_right = float(SafeArea.current[2])
	apply.call()
	apply.call_deferred()


func _vignette() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0))
	gradient.set_color(1, Color(0.01, 0.0, 0.02, 0.7))
	gradient.add_point(0.55, Color(0, 0, 0, 0.08))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.45)
	texture.fill_to = Vector2(1.08, 1.0)
	texture.width = 128
	texture.height = 72
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _build_station(column: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	top.add_child(_label(tr("UI_STATION_" + _page.to_upper()), 40, Palette.GOLD))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_glut_badge())
	column.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.alignment = FlowContainer.ALIGNMENT_CENTER  # the cards stand in the middle
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	match _page:
		"chests":
			for chest in _db.meta["chests"]:
				grid.add_child(_chest_card(chest))
		"altar":
			for entry in _db.meta["upgrades"]:
				grid.add_child(_upgrade_card(entry))
		"portraits":
			for entry in _db.meta["occultists"]:
				if entry.has("price"):
					grid.add_child(_portrait_card(entry))
		"mirror":
			if not _meta.check_sets(_db).is_empty():  # sets owned some other way (old saves)
				_meta.last_sets = []
				_meta.save()
			for kind in COSMETIC_KINDS:
				for entry in _db.meta["cosmetics"]:
					if entry["kind"] == kind:
						grid.add_child(_cosmetic_card(entry))
	_info = _rich("", 18)
	column.add_child(_info)
	column.add_child(_back_button("vault"))


func _chest_card(chest: Dictionary) -> Control:
	var id: String = chest["id"]
	var price := int(chest["price"])
	var pool := MetaState.chest_pool(_db, id)
	var owned := pool.filter(func(p: Array) -> bool: return _owns(p[0], p[1])).size()
	var card := _panel(Vector2(300, 320), Cosmetics.back_colors()["border"])
	var box := _box(card)
	var chest_tex := FigureActor._trial_sprite("chest_%s_closed" % _pack_art(id))
	if chest_tex != null:  # the pack itself, pixel-sharp at 2x
		var art := TextureRect.new()
		art.texture = chest_tex
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(chest_tex.get_width(), chest_tex.get_height()) * 2.0
		box.add_child(_centered(art))
	else:
		box.add_child(_centered(Emblem.create("pack", 56)))
	box.add_child(_text_label(tr("CHEST_" + id.to_upper()), 24, Palette.GOLD))
	var odds: Array = chest.get("odds", [0, 0, 0])
	var odds_total := 0
	for weight in odds:
		odds_total += int(weight)
	var odds_lines: Array = []
	for i in MetaState.PACK_RARITIES.size():  # one coloured line per rarity the pack can give
		if i < odds.size() and int(odds[i]) > 0:
			var rarity: String = MetaState.PACK_RARITIES[i]
			odds_lines.append("[color=#%s]%s %s %%[/color]" % [RARITY_COLORS[rarity].to_html(false),
				tr("COSMETIC_RARITY_" + rarity.to_upper()), NumberFormat.decimal(100.0 * int(odds[i]) / maxi(odds_total, 1))])
	box.add_child(_rich(tr("CHEST_" + id.to_upper() + "_DESC") + "\n" + "\n".join(odds_lines)
		+ "\n" + tr("UI_CHEST_MISSING") % [owned, pool.size()], 15))
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	var push := Control.new()  # the price buttons of all packs on one line at the bottom
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)
	var open := _button(tr("UI_BUY_FOR") % price, Vector2(200, 50), func() -> void:
		_last_chest = _meta.open_chest(_db, id, _rng)
		_meta.save()
		_show("chests")
		_play_chest(id))
	open.disabled = _meta.glut < price
	box.add_child(open)
	return card


## The chest opens with the pack animation; every find is a card.
func _play_chest(id: String) -> void:
	if _last_chest.is_empty():
		return
	var cards: Array = []
	for found in _last_chest:
		var entry := MetaState.cosmetic(_db, String(found["id"]))
		var rarity := String(found.get("rarity", entry.get("rarity", "rare")))
		var legend_skin: bool = rarity == "legendary" and entry.get("kind", "") == "skin"
		cards.append({"face": _find_face(found), "rarity": 5 if legend_skin else int(FIND_RARITY.get(rarity, 2)),
			"suit": _find_suit(found),
			# Every legendary skin find gets its big reveal, also a duplicate.
			"skin": String(found["id"]) if legend_skin else ""})
	# A completed skin set: its card back joins the pack as the last card.
	for back_id in _meta.last_sets:
		cards.append({"face": _find_face({"kind": "skins", "id": back_id, "new": true, "set": true}),
			"rarity": 4, "suit": String(MetaState.cosmetic(_db, back_id).get("set", "coins")), "skin": ""})
	_meta.last_sets = []
	var opening := PackOpening.create(cards, tr("CHEST_" + id.to_upper()), false, "", _pack_art(id), "crypt")
	_to_edges(opening)  # the chamber runs to the screen edges, the cards stay centred
	add_child(opening)


## The art of a skin pack: its own sprite, else the older chest named in "art".
func _pack_art(id: String) -> String:
	if FigureActor._trial_sprite("chest_%s_closed" % id) != null:
		return id
	return String(MetaState.chest(_db, id).get("art", id))


## The suit family on a chest find's card back: a figure's (or skin's) own
## suit, else one per kind of find.
func _find_suit(found: Dictionary) -> String:
	var id := String(found["id"])
	match found["kind"]:
		"figures":
			return String(_db.figures[id].get("suit", "coins"))
		"skins":
			var figure_id := String(MetaState.cosmetic(_db, id).get("figure", ""))
			if _db.figures.has(figure_id):
				return String(_db.figures[figure_id].get("suit", "coins"))
			return {"back": "cups", "stage": "wands", "aura": "swords"}.get(String(MetaState.cosmetic(_db, id).get("kind", "")), "coins")
	return {"tarot": "cups", "relics": "coins", "pacts": "swords", "events": "wands"}.get(found["kind"], "coins")


## The face of a chest find: its card, plus "neu!" or the duplicate refund.
func _find_face(found: Dictionary) -> Control:
	var kind: String = found["kind"]
	var id: String = found["id"]
	var face: Control
	match kind:
		"figures":
			face = _scaled(UnitCard.for_definition(_db.figures[id], 1, false), 1.15)
		"skins":
			face = _cosmetic_face(MetaState.cosmetic(_db, id))
		"relics", "tarot", "pacts":
			var object_kind: String = {"relics": "relic", "tarot": "tarot", "pacts": "pact"}[kind]
			face = ObjectCard.create(_db, {"kind": object_kind, "id": id}, Vector2(150, 222))
		_:
			var panel := _panel(Vector2(150, 222), Palette.GOLD)
			var box := _box(panel)
			box.add_child(_centered(Emblem.create("skull", 46)))
			var title := _text_label(_content_name(kind, id), 16, Palette.GOLD)
			title.custom_minimum_size = Vector2(118, 0)  # wraps inside the card, never past its edge
			box.add_child(title)
			box.add_child(_text_label(tr("CHEST_EVENTS"), 13, Palette.MUTED))
			face = panel
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_centered(face))
	var note := tr("UI_COLLECT_DONE") % int(_db.meta.get("set_glut", 0)) if found.get("set", false) \
		else tr("UI_CHEST_NEW") if found["new"] else tr("UI_CHEST_DUPLICATE") % int(found.get("refund", 0))
	column.add_child(_text_label(note, 16, Color("ffe08a") if found["new"] else Palette.MUTED))
	return column


## A pack find as a card: a skin on its figure's card, the rest on a
## card with its kind, name, rarity and preview.
func _cosmetic_face(entry: Dictionary) -> Control:
	var id := String(entry.get("id", ""))
	var card: Control
	if entry.get("kind", "") == "skin" and _db.figures.has(String(entry.get("figure", ""))):
		var figure_id := String(entry["figure"])
		var worn := Cosmetics.skins.duplicate()
		Cosmetics.skins[figure_id] = id
		card = _scaled(UnitCard.for_definition(_db.figures[figure_id], 1, false), 1.15)
		Cosmetics.skins = worn
	else:
		# The same size as a skin's figure card (112 x 164 at 1.15), so all cards line up.
		var panel := _panel(UnitCard.CARD_SIZE * 1.15, RARITY_COLORS.get(String(entry.get("rarity", "rare")), Palette.GOLD))
		var box := _box(panel)
		if entry.get("kind", "") == "back":
			# One big back reads better than four tiny ones; it needs no kind label
			# ("Kartenrücken" would touch the ornate frame).
			var suit := String(entry.get("set", "coins"))
			box.add_child(_centered(CardBackArt.rect(id, suit, Vector2(66, 96))))
		else:
			box.add_child(_text_label(tr("COSMETIC_KIND_" + String(entry["kind"]).to_upper()), 11, Palette.MUTED))
			var preview := _cosmetic_preview(entry)
			if preview != null:  # never wider than the card (an aura tile is 190 px)
				var inner := UnitCard.CARD_SIZE.x * 1.15 - 56.0
				box.add_child(_centered(_scaled(preview, minf(0.58, inner / maxf(preview.get_combined_minimum_size().x, 1.0)))))
		card = panel
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 2)
	column.add_child(_centered(card))
	var title := _text_label(tr("COSMETIC_" + id.to_upper()), 14, Palette.GOLD)  # every find with its name
	title.custom_minimum_size = Vector2(130, 0)
	column.add_child(title)
	column.add_child(_rarity_label(entry, 14))
	return column


## "Selten" / "Episch" / "Legendär" in the rarity colour.
func _rarity_label(entry: Dictionary, size: int) -> Label:
	var rarity := String(entry.get("rarity", ""))
	return _text_label(tr("COSMETIC_RARITY_" + rarity.to_upper()) if rarity != "" else "", size, RARITY_COLORS.get(rarity, Palette.MUTED))


func _celebrate(emblem: String, title: String, color: Color, big: bool) -> void:
	add_child.call_deferred(UnlockFlash.create(emblem, title, color, big))


func _upgrade_card(entry: Dictionary) -> Control:
	var id: String = entry["id"]
	var level := int(_meta.upgrades.get(id, 0))
	var max_level: int = entry["prices"].size()
	var price := _meta.upgrade_price(_db, id)
	var card := _panel(Vector2(300, 250), Palette.GOLD if level > 0 else Color(1, 1, 1, 0.25))
	var box := _box(card)
	box.add_child(_text_label(tr("UPGRADE_" + id.to_upper()), 24, Palette.GOLD))
	box.add_child(_rich(tr("UPGRADE_" + id.to_upper() + "_DESC"), 15))
	box.add_child(_text_label(tr("UI_UPGRADE_LEVEL") % [level, max_level], 18, Palette.PARCHMENT))
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	var push := Control.new()  # the buttons of all upgrades on one line at the bottom
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)
	if price < 0:
		box.add_child(_text_label(tr("UI_MAXED"), 20, Palette.MUTED))
	else:
		var buy := _button(tr("UI_BUY_FOR") % price, Vector2(200, 50), func() -> void:
			if _meta.buy_upgrade(_db, id):
				_meta.save()
				_celebrate("star", tr("UPGRADE_" + id.to_upper()), Palette.GOLD, false)
			_show("altar"))
		buy.disabled = _meta.glut < price
		box.add_child(buy)
	return card


## "◀  [seal] Einsatz III – Zinsgrenze −1 (+ alle vorherigen)  ▶".
func _stake_picker() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	# Debug shows every tier without unlocking anything in the save.
	var unlocked := RunState.MAX_STAKE if _debug else _meta.stake_unlocked
	var stake := clampi(_meta.stake_choice, 0, unlocked)
	var step := func(delta: int) -> void:
		_meta.stake_choice = clampi(stake + delta, 0, unlocked)
		_meta.save()
		_show("occultists")
	var left := _button("◀", Vector2(56, 48), step.bind(-1))
	left.disabled = stake <= 0
	row.add_child(left)
	var seal := FigureActor._trial_sprite("icon_stake_%d" % stake) if stake > 0 else null
	if seal != null:
		var icon := TextureRect.new()
		icon.texture = seal
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(48, 48)
		row.add_child(icon)
	var text := tr("UI_STAKE_NONE") if stake == 0 else tr("UI_STAKE") % [ROMAN[stake], tr("STAKE_%d" % stake)]
	if stake > 1:
		text += "  ·  " + tr("UI_STAKE_ALL_BEFORE")
	var label := _label(text, 20, Palette.GOLD if stake > 0 else Palette.PARCHMENT)
	row.add_child(label)
	var right := _button("▶", Vector2(56, 48), step.bind(1))
	right.disabled = stake >= unlocked
	row.add_child(right)
	return row


const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]


func _hero_card(entry: Dictionary) -> Control:
	var id: String = entry["id"]
	var owned := id in _meta.occultists or salvo_mode  # the core: every hero is a start rule to try
	var card := _panel(Vector2(260, 250), Palette.GOLD if owned else Color(1, 1, 1, 0.2))
	var box := _box(card)
	var picture := _hero_picture(id, owned)
	picture.custom_minimum_size = Vector2(96, 96)
	box.add_child(_centered(picture))
	var won_stake := int(_meta.stake_wins.get(id, -1))
	var hero_name: String = tr("OCC_" + id.to_upper()) + (("  · " + ROMAN[won_stake]) if won_stake > 0 else "")
	box.add_child(_text_label(hero_name, 16 if hero_name.length() > 18 else 18, Palette.GOLD if owned else Palette.MUTED))
	# One short line instead of the full rule (the rule is in the portrait gallery).
	var rule := _text_label(tr("OCC_" + id.to_upper() + ("_CORE" if salvo_mode else "_TAG")), 16, Palette.PARCHMENT if owned else Palette.MUTED)
	rule.custom_minimum_size.y = 3 * 20  # three lines: every "Wählen" button sits at the same height
	rule.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(rule)
	if owned:
		box.add_child(_button(tr("UI_CHOOSE"), Vector2(170, 48), func() -> void: start_run.emit(id)))
	else:
		var quest: Dictionary = entry.get("quest", {})
		if not quest.is_empty():
			var bar := ProgressBar.new()
			bar.max_value = int(quest["amount"])
			bar.value = mini(_meta.quest_value(String(quest["stat"])), int(quest["amount"]))
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(200, 12)
			box.add_child(_centered(bar))
			box.add_child(_text_label(tr("QUEST_" + String(quest["stat"]).to_upper()) % int(quest["amount"]), 14, Palette.MUTED))
	return card


## The hero's figure (finished sprite when there is one, else its emblem).
func _hero_picture(id: String, owned: bool) -> Control:
	# The big PixelLab portrait first, else the figure.
	var tex := FigureActor._trial_sprite("portrait_hero_" + id)
	if tex == null:
		tex = FigureActor._trial_sprite("hero_" + id)
	if tex == null:
		return Emblem.create(OCCULTIST_EMBLEMS.get(id, "skull"), 56)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(72, 72)
	if not owned:
		rect.modulate = Color(0.25, 0.25, 0.3)  # a dark silhouette until unlocked
	return rect


## "Quest: … (12 / 100)".
func _quest_text(entry: Dictionary) -> String:
	var quest: Dictionary = entry.get("quest", {})
	if quest.is_empty():
		return ""
	var stat := String(quest["stat"])
	return tr("UI_QUEST") % [tr("QUEST_" + stat.to_upper()) % int(quest["amount"]),
		mini(_meta.quest_value(stat), int(quest["amount"])), int(quest["amount"])]


func _portrait_card(entry: Dictionary) -> Control:
	var id: String = entry["id"]
	var owned := id in _meta.occultists
	var card := _panel(Vector2(320, 280), Palette.GOLD if owned else Color(1, 1, 1, 0.25))
	var box := _box(card)
	box.add_child(_text_label(tr("OCC_" + id.to_upper()), 26, Palette.GOLD))
	box.add_child(_rich(tr("OCC_" + id.to_upper() + ("_CORE" if salvo_mode else "_RULE")), 15))
	box.add_child(_centered(_hero_picture(id, owned)))
	if owned:
		box.add_child(_text_label(tr("UI_OWNED"), 20, Palette.LIFE))
	else:
		box.add_child(_rich("[color=#%s]%s[/color]" % [Palette.MUTED.to_html(false), _quest_text(entry)], 15))
	return card


func _cosmetic_card(entry: Dictionary) -> Control:
	var id: String = entry["id"]
	var owned := id in _meta.cosmetics
	var worn := _is_worn(entry)
	var card := _panel(Vector2(240, 196), Palette.GOLD if worn else (Palette.PARCHMENT if owned else Color(1, 1, 1, 0.2)))
	var box := _box(card)
	box.add_child(_text_label(tr("COSMETIC_KIND_" + String(entry["kind"]).to_upper()), 14, Palette.MUTED))
	var name_label := _text_label(tr("COSMETIC_" + id.to_upper()), 20, Palette.GOLD if owned else Palette.PARCHMENT)
	name_label.custom_minimum_size = Vector2(200, 52)  # two lines, so every preview starts at the same height
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var preview := _cosmetic_preview(entry)
	if preview != null:
		box.add_child(_centered(preview))
	if entry.has("rarity"):
		box.add_child(_rarity_label(entry, 14))
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	var push := Control.new()  # the buttons of all cards on one line at the bottom
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)
	if owned:
		box.add_child(_button(tr("UI_WORN") if worn else tr("UI_WEAR"), Vector2(170, 48), func() -> void:
			_meta.equip(_db, id)
			_meta.save()
			Cosmetics.apply(_meta)
			_show("mirror")))
	elif entry.has("set"):  # a set back: won by owning every pack skin of its suit
		var suit := String(entry["set"])
		var skins := MetaState.set_skins(_db, suit)
		var have := 0
		for skin_id in skins:
			have += int(skin_id in _meta.cosmetics)
		box.add_child(_text_label(tr("UI_COLLECT_PROGRESS") % [tr("SUIT_" + suit.to_upper()), have, skins.size()], 14, RARITY_COLORS["set"]))
	else:  # cosmetics only come from the skin packs now
		box.add_child(_text_label(tr("UI_SKIN_FROM_CHEST"), 14, Palette.MUTED))
	return card


## The look of a cosmetic: a skin before and after, the battle background,
## a small stage with the aura, or the card back in each suit.
func _cosmetic_preview(entry: Dictionary) -> Control:
	var id := String(entry["id"])
	match String(entry["kind"]):
		"skin":
			return _skin_preview(entry)
		"stage":
			var stage_tex := FigureActor._trial_sprite("bg_" + id)
			if stage_tex == null:
				return null
			var stage_rect := TextureRect.new()
			stage_rect.texture = stage_tex
			stage_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			stage_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			stage_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			stage_rect.custom_minimum_size = Vector2(180, 78)
			stage_rect.clip_contents = true
			return stage_rect
		"aura":
			return _aura_preview(id)
		"back":
			var backs := HBoxContainer.new()
			backs.alignment = BoxContainer.ALIGNMENT_CENTER
			backs.add_theme_constant_override("separation", 4)
			for suit in CardBackArt.SUITS:
				backs.add_child(CardBackArt.rect(id, suit, Vector2(40, 58)))
			return backs
	return null


## A legendary skin: the plain figure, an arrow, and the figure in its skin.
func _skin_preview(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for sprite_id in [String(entry.get("figure", "")), String(entry["id"])]:
		var tex := FigureActor._trial_sprite(sprite_id)
		if tex == null:
			continue
		if row.get_child_count() > 0:
			var arrow := _label("»", 30, Palette.GOLD)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(arrow)
		var rect := TextureRect.new()
		rect.texture = tex
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = Vector2(64, 84) if sprite_id == String(entry["id"]) else Vector2(46, 62)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rect)
	return row


## A tile of the worn battle background with one own figure wearing the aura.
## The free "suit colours" only shine on fusions, so it shows a small fusion.
func _aura_preview(id: String) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(190, 100)
	tile.clip_contents = true
	tile.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW  # no spark leaves the tile
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var floor_y := 110.0  # where the stage puts the feet (BattleStage.FLOOR)
	var region := Rect2(58, floor_y - 58, 100, 60)  # brick wall, not the dark arch
	var atlas := AtlasTexture.new()
	atlas.atlas = FigureArt.background(Cosmetics.stage, 300, 130, 106)
	atlas.region = region
	var backdrop := TextureRect.new()
	backdrop.texture = atlas
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.size = tile.custom_minimum_size
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(backdrop)
	var definition: Dictionary = _db.figures["executioner"]
	if id == "aura_suits":
		var parts := ["executioner", "blood_drinker"]
		definition = Fusion.definition(_db, {"uid": 0, "def_id": parts[0], "xp": 0, "fusion": {"parts": parts,
			"suits": parts.map(func(part: String) -> String: return String(_db.figures[part]["suit"])),
			"abilities": [], "attack": 1, "health": 1, "partner": parts[1]}})
	var worn := Cosmetics.aura
	Cosmetics.aura = id  # the actor reads the aura while it is built
	var actor := FigureActor.new()
	actor.portrait = true
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor.setup(definition, {"uid": 0}, false)
	Cosmetics.aura = worn
	actor._fx.z_index = 0  # stay inside the clipped preview tile
	actor.scale = Vector2(2, 2)
	actor.position = Vector2(95, minf((floor_y - region.position.y) * 2.0, 98.0))
	tile.add_child(actor)
	return tile


func _is_worn(entry: Dictionary) -> bool:
	if entry["kind"] == "skin":
		return _meta.equipped["skins"].get(entry["figure"], "") == entry["id"]
	return _meta.equipped.get(entry["kind"], "") == entry["id"]


func _owns(kind: String, id: String) -> bool:
	return id in _meta.cosmetics if kind == "skins" else _meta.is_unlocked(kind, id)


# --- Grimoire ------------------------------------------------------------------------------

func _build_grimoire(column: VBoxContainer) -> void:
	column.add_child(_header(tr("UI_GRIMOIRE_TITLE")))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	for tab in GRIMOIRE_TABS:
		var all := _grimoire_entries(tab)
		var known := all.filter(func(id: String) -> bool: return _known(tab, id)).size()
		var button := _button("%s %d/%d" % [tr("GRIMOIRE_" + tab.to_upper()), known, all.size()], Vector2(0, 48), func() -> void:
			_tab = tab
			_show("grimoire"))
		button.add_theme_font_size_override("font_size", 17)
		if tab == _tab:
			button.add_theme_color_override("font_color", Palette.GOLD)
		tabs.add_child(button)
	column.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for id in _grimoire_entries(_tab):
		grid.add_child(_grimoire_card(_tab, id))
	_info = _rich(tr("UI_GRIMOIRE_HINT"), 16)
	column.add_child(_info)
	column.add_child(_back_button("menu"))


## One picture card: figures and enemies as their animated pixel figure,
## objects with their emblem; tapping opens the full description.
func _grimoire_card(tab: String, id: String) -> Control:
	if not _known(tab, id):
		var unknown := _panel(Vector2(112, 150), Color(1, 1, 1, 0.15))
		var box := _box(unknown)
		box.add_child(_centered(Emblem.create("star", 34)))
		box.get_child(0).modulate = Color(0.3, 0.3, 0.35)
		box.add_child(_text_label("???", 26, Palette.MUTED))
		return unknown
	match tab:
		"figures", "recipes", "enemies":
			var enemy := tab == "enemies"
			var definition: Dictionary = _db.enemies[id] if enemy else _db.figures[id]
			var card := UnitCard.for_definition(definition, 1, enemy)
			if detail_panel != null:
				card.tapped.connect(detail_panel.show_card)
			return _scaled(card, 0.9)
		"relics", "tarot", "pacts":
			var kind: String = {"relics": "relic", "tarot": "tarot", "pacts": "pact"}[tab]
			var object := ObjectCard.create(_db, {"kind": kind, "id": id}, Vector2(150, 222))
			if detail_panel != null:
				object.tapped.connect(detail_panel.show_object)
			return object
	# Master abilities: the two suits of the combination and the effect.
	var master := Fusion.master_by_id(_db, id)
	var panel := _panel(Vector2(200, 222), Palette.GOLD)
	# Master abilities wear the polychrome legend face (they crown an F3 fusion).
	var panel_style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	panel_style.bg_color = Color(0, 0, 0, 0)
	panel_style.border_color = Color(0, 0, 0, 0)
	var face_holder := Control.new()
	face_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(face_holder)
	var face := CardArt.face_rect(CardArt.for_unit({"rank": "legend", "suit": master["suits"][0]}, false, master["suits"][0], Vector2(200, 222)))
	face_holder.add_child(face)
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.offset_left = -12
	face.offset_top = -10
	face.offset_right = 12
	face.offset_bottom = 10
	var box := _box(panel)
	var suits := HBoxContainer.new()
	suits.alignment = BoxContainer.ALIGNMENT_CENTER
	for suit in master.get("suits", []):
		suits.add_child(Emblem.create("suit_" + String(suit), 34))
	box.add_child(suits)
	box.add_child(_text_label(_content_name(tab, id), 19, Palette.GOLD))
	box.add_child(_rich(_content_text(tab, id), 14))
	return panel


## Debug mode ("?debug=1") shows the whole grimoire.
func _known(tab: String, id: String) -> bool:
	return _debug or _meta.is_discovered(tab, id)


func _scaled(content: Control, factor: float) -> Control:
	var holder := Control.new()
	holder.add_child(content)
	content.scale = Vector2(factor, factor)
	var minimum := content.get_combined_minimum_size()
	content.size = minimum
	holder.custom_minimum_size = minimum * factor
	return holder


func _grimoire_entries(tab: String) -> Array:
	var ids: Array = []
	match tab:
		"figures":
			for f in _db.figures.values():
				if not f.get("recipe", false):
					ids.append(f["id"])
		"recipes":
			for f in _db.figures.values():
				if f.get("recipe", false):
					ids.append(f["id"])
		"relics":
			ids = _db.items["relics"].map(func(r: Dictionary) -> String: return r["id"])
		"tarot":
			ids = _db.items["tarot"].duplicate()
		"pacts":
			ids = _db.items["pacts"].duplicate()
		"masters":
			ids = _db.fusion["masters"].map(func(m: Dictionary) -> String: return m["id"])
		"enemies":
			for e in _db.enemies.values():
				ids.append(e["id"])
	ids.sort()
	return ids


func _content_name(kind: String, id: String) -> String:
	match kind:
		"figures", "recipes":
			return ContentDb.display_name(_db.figures[id])
		"enemies":
			return ContentDb.display_name(_db.enemies[id])
		"relics":
			return ItemText.relic_name(id)
		"tarot":
			return ItemText.tarot_name(id)
		"pacts":
			return tr("PACT_" + id.to_upper())
		"masters":
			return tr("MASTER_" + id.to_upper())
		"events":
			return tr("EVENT_" + id.to_upper())
		"skins":
			return tr("COSMETIC_" + id.to_upper())
	return id


func _content_text(kind: String, id: String) -> String:
	match kind:
		"figures", "recipes", "enemies":
			var definition: Dictionary = _db.figures[id] if kind != "enemies" else _db.enemies[id]
			var stats := "%d/%d" % [int(definition.get("attack", 0)), int(definition.get("health", 0))]
			if not definition.has("ability"):
				return stats
			var ability: Dictionary = definition["ability"]
			var text := tr("ABIL_" + id.to_upper())
			return stats + " · " + text.replace("{v}", NumberFormat.ability_value(ability["effect"], ability["values"][0]))
		"relics":
			return ItemText.relic_text(id)
		"tarot":
			return ItemText.tarot_text(id)
		"pacts":
			return tr("PACT_" + id.to_upper() + "_DESC")
		"masters":
			return tr("MASTER_" + id.to_upper() + "_DESC")
	return ""


# --- Building blocks -------------------------------------------------------------------

func _glut_badge() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(Emblem.create("soul", 30))
	row.add_child(_label(tr("UI_GLUT") % _meta.glut, 28, Color("ffb060")))
	return row


func _header(text: String) -> Label:
	var label := _label(text, 42, Palette.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _back_button(page: String) -> Control:
	return _centered(_button(tr("UI_BACK"), Vector2(220, 54), _show.bind(page)))


func _panel(min_size: Vector2, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	var frame := UiTheme.panel_frame()  # the PixelLab frame; dim when locked, bright when chosen
	if frame != null:
		frame.set_content_margin_all(22)
		frame.modulate_color = Color(1.15, 1.05, 0.85) if border == Palette.GOLD else (Color(0.55, 0.52, 0.6) if border.a < 0.5 else Color.WHITE)
		panel.add_theme_stylebox_override("panel", frame)
		return panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.065, 0.1, 0.94)
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _box(panel: PanelContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


## Scales content down (never up) so it fits the space left on the screen.
func _fitted(content: Control) -> Control:
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(content)
	var fit := func() -> void:
		content.size = content.get_combined_minimum_size()
		var factor := minf(holder.size.x / maxf(content.size.x + 16.0, 1.0), holder.size.y / maxf(content.size.y + 8.0, 1.0))
		factor = clampf(factor, 0.4, 1.0)
		content.scale = Vector2(factor, factor)
		content.position = Vector2((holder.size.x - content.size.x * factor) / 2, 0)
	holder.resized.connect(fit)
	content.minimum_size_changed.connect(func() -> void: fit.call_deferred())
	fit.call_deferred()
	return holder


func _centered(control: Control) -> CenterContainer:
	var center := CenterContainer.new()
	center.add_child(control)
	return center


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _text_label(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	return label


func _rich(text: String, font_size: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(200, 0)
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("default_color", Palette.PARCHMENT)
	label.text = "[center]" + Keywords.colorize(text) + "[/center]" if text != "" else ""
	return label


func _button(text: String, min_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(callback)
	return button
