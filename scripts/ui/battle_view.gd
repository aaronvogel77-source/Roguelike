extends Control
## Battle screen: replays the simulator's event list turn by turn
## (1x / 2x / 4x speed).
##
## Sandbox mode (scenes/battle.tscn on its own): random teams, "new battle".
## Run mode (embedded by the run screen): play_battle() starts a given fight,
## "continue" emits finished(result) when it is over.

signal finished(result: Dictionary)

const SPEEDS := [1.0, 2.0, 3.0]
const DEFAULT_SPEED := 2.0
## Chosen speed, kept between battles (and saved to the settings file).
static var saved_speed := 0.0
const SETTINGS_PATH := "user://settings.cfg"
const ROW_GAP := 56
const CARD_SPACING := 6

## Run mode sets this to false before adding the node to the tree.
var sandbox := true

var _db: ContentDb
var _rng_streams: RngStreams
var _speed := 1.0
var _stage: BattleStage
var _specials_shown: Dictionary = {}  # uid -> true (special scene once per figure and battle)
var _special_title: Label
var _special_sub: Label
## The player's battle entries; battle uid i+1 belongs to entry i.
var _player_entries: Array = []
var _skipping := false
var _battle: Dictionary = {}
var _battle_gold := 0
var _url_seed_used := false
var _playback_token := 0  # increments to cancel an older playback

var _turn_label: Label
var _turn_plate: Control  # the plaque, hidden while there is no turn yet
var _gold_label: Label
var _detail_panel: DetailPanel
var _seed_label: Label
var _banner: Label
var _start_button: Button
var _new_button: Button
var _speed_buttons: Array[Button] = []
var _fx_layer: Control
## Large status icons (shield, burn, bleed, curse) above each figure.
var _status_layer: Control
var _status_boxes: Dictionary = {}  # uid -> HBoxContainer
var _stat_rows: Dictionary = {}  # uid -> [row, attack label, health label]
## Pause and step-by-step: a step plays until the next turn begins.
var _paused := false
var _step_requested := false
var _stepping := false
var _pause_button: Button
var _battle_menu: Control
var _step_button: Button
## Battle statistics for the summary: uid -> {dealt, taken, healed, blocked}.
var _stats: Dictionary = {}
var _names: Dictionary = {}  # uid -> [name, is_enemy]
var _clash_pair: Array = []  # [player_uid, enemy_uid] of the current exchange
var _last_trigger := -1
var _summary: Control


func _ready() -> void:
	TranslationServer.set_locale("de")
	theme = UiTheme.build()
	FigureActor.draw_status_icons = false  # this screen shows them big
	FigureActor.draw_stat_numbers = false  # and attack/health as readable text
	_db = ContentDb.load_default()
	if sandbox and OS.has_feature("web"):
		# Arena preview of a pack background or aura (?stage=stage_x&aura=aura_y).
		var query := str(JavaScriptBridge.eval("window.location.search", true))
		if query.contains("stage="):
			Cosmetics.stage = query.get_slice("stage=", 1).get_slice("&", 0)
		if query.contains("aura="):
			Cosmetics.aura = query.get_slice("aura=", 1).get_slice("&", 0)
	_build_layout()
	if sandbox:
		_new_battle()


## Run mode: shows the given fight and starts it right away.
func play_battle(player_team: Array, enemy_team: Array, gold: int, info: String,
		options: Dictionary = {}, rule_text: String = "", boss_name: String = "") -> void:
	_playback_token += 1
	_battle_gold = gold
	_player_entries = player_team
	_options = options
	_battle = BattleSimulator.simulate(player_team, enemy_team, gold, options)
	_seed_label.text = info
	_set_gold(gold)
	_turn_label.text = ""
	if _turn_plate != null:
		_turn_plate.visible = false
	_banner.text = ""
	_start_button.hide()
	_new_button.text = tr("UI_CONTINUE")
	_new_button.hide()
	_show_start_state(_battle["events"][0])
	_setup_trial(_battle["events"][0])
	_banner.text = rule_text
	if boss_name != "":
		await _announce_boss(boss_name, rule_text)
	else:
		await get_tree().create_timer(0.6).timeout
	_start_battle()


## The boss banner (PixelLab, drawn at a fixed pixel scale so its ornaments
## stay sharp) slides in with the boss name and rule, before the first turn.
func _announce_boss(boss_name: String, rule_text: String) -> void:
	var tex := FigureActor._trial_sprite("ui_boss_banner")
	var scale_factor := 7.0
	var view := get_viewport_rect().size  # (the view may not have its size yet)
	var banner_size := Vector2(128, 48) * scale_factor if tex == null else Vector2(tex.get_size()) * scale_factor
	banner_size *= minf(1.0, (view.x - 32.0) / banner_size.x)  # narrow screens: smaller
	var stripe := Control.new()
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.size = banner_size
	add_child(stripe)
	if tex != null:
		var art := TextureRect.new()
		art.texture = tex
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.size = banner_size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.add_child(art)
	# The text sits inside the banner's dark field (inside the gold trim).
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.position = Vector2(banner_size.x * 0.12, banner_size.y * 0.2)
	column.size = Vector2(banner_size.x * 0.76, banner_size.y * 0.6)
	stripe.add_child(column)
	var inner_width := banner_size.x * 0.76
	for line in [[tr("UI_BOSS_APPEARS"), 22, Palette.PARCHMENT], [boss_name, 48, Palette.GOLD], [rule_text, 20, Palette.PARCHMENT]]:
		if String(line[0]) == "":
			continue
		var label := _make_label(line[0], line[1], line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(inner_width, 0)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		column.add_child(label)
	stripe.z_index = 20
	var y := (view.y - banner_size.y) / 2
	stripe.position = Vector2(-banner_size.x, y)
	var tween := create_tween()
	tween.tween_property(stripe, "position:x", (view.x - banner_size.x) / 2, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_interval(3.5 / _speed)  # long enough to read the rule (shorter on fast forward)
	tween.tween_property(stripe, "position:x", view.x, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_callback(stripe.queue_free)
	await tween.finished


# --- Layout -----------------------------------------------------------------

func _build_layout() -> void:
	var background := ColorRect.new()
	# Half see-through: the run's region scene fills the screen around the stage.
	background.color = Color(Palette.BACKGROUND, 0.55)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	# Full screen (owner 29.11.): the pixel stage fills the whole screen; the
	# turn plate, the rule and the menu lie over its top edge, the buttons over
	# its bottom edge - no separate bars around it.
	_stage = BattleStage.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.unit_tapped.connect(_on_unit_tapped)
	add_child(_stage)

	var top := _build_top_bar()
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	SafeArea.fit.call_deferred(top)  # the menu button clear of the notch (owner 09.12.)
	top.offset_top = 8
	top.offset_bottom = 8 + top.custom_minimum_size.y

	var bottom := _build_bottom_bar()
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var bottom_height := maxf(bottom.get_combined_minimum_size().y, 64.0)
	bottom.offset_top = -bottom_height - 8
	bottom.offset_bottom = -8
	if sandbox:  # the test arena has buttons below: the stage ends above them
		_stage.offset_bottom = -bottom_height - 12

	_status_layer = Control.new()
	_status_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_status_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_layer)

	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.z_index = 8  # above the figures and their status badges (they reach z 4 + 1)
	add_child(_fx_layer)

	_detail_panel = DetailPanel.new()
	_detail_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_detail_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_detail_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_detail_panel.position.y -= 110
	add_child(_detail_panel)


## Minimal top bar: the turn (and short notes) in the middle; pause, step,
## speed and skip at the right.
func _build_top_bar() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 72)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	holder.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	# One menu button only; speed and skipping live in its small menu.
	# Pause/step stay as hidden helpers (the menu pauses the battle).
	_pause_button = _make_button(tr("UI_PAUSE"), Vector2(120, 56))
	_pause_button.visible = false
	bar.add_child(_pause_button)
	_step_button = _make_button(tr("UI_STEP"), Vector2(150, 56))
	_step_button.visible = false
	bar.add_child(_step_button)
	var menu := _make_button(tr("UI_MENU_BUTTON"), Vector2(140, 56))
	menu.pressed.connect(_open_battle_menu)
	bar.add_child(menu)
	_set_speed(_load_speed())
	var margin_right := Control.new()
	margin_right.custom_minimum_size = Vector2(16, 0)
	bar.add_child(margin_right)

	# Turn counter and notes (decay, result) exactly in the middle.
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 0)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_label = _make_label("", 30, Palette.GOLD)
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plaque := UiTheme.plaque_box(36)
	if plaque != null:  # the turn counter sits on the PixelLab plaque
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", plaque)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(_turn_label)
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # the wide rule line must not stretch it
		center.add_child(plate)
		_turn_plate = plate
		plate.visible = false
	else:
		center.add_child(_turn_label)
	_banner = _make_label("", 18, Palette.PARCHMENT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Long rule lines (omen + boss rule) wrap inside the middle, never under
	# the Menü button on the right (owner 30.11.).
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fit_banner()
	_fit_banner.call_deferred()  # again once the notch insets are measured
	center.add_child(_banner)
	holder.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.position.y = 6
	# Gold is not shown in the bar; its changes float in under the turn.
	_gold_label = _make_label("", 1, Palette.GOLD)
	_gold_label.visible = false
	holder.add_child(_gold_label)
	return holder


## Room kept free left and right of the rule line (the Menü button sits on the right).
const BANNER_SIDE_ROOM := 190.0


## The rule line keeps clear of the Menü button and the notch on both sides.
func _fit_banner() -> void:
	if not is_instance_valid(_banner) or not is_inside_tree():
		return
	var notch := maxf(float(SafeArea.current[0]), float(SafeArea.current[2]))
	_banner.custom_minimum_size.x = maxf(get_viewport_rect().size.x - (BANNER_SIDE_ROOM + notch) * 2.0, 240.0)
	# The middle column does not shrink by itself: size it anew and centre it again.
	var column := _banner.get_parent() as Control
	var holder := column.get_parent() as Control if column != null else null
	if column != null and holder != null:
		column.size = column.get_combined_minimum_size()
		column.position.x = (holder.size.x - column.size.x) / 2.0


## The battle menu: pauses the fight; speed 1x/2x/3x, skip, continue.
func _open_battle_menu() -> void:
	if is_instance_valid(_battle_menu):
		return
	var was_paused := _paused
	_set_paused(true)
	_battle_menu = ColorRect.new()
	_battle_menu.color = Color(0.02, 0.01, 0.03, 0.75)
	_battle_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_battle_menu.z_index = 30
	add_child(_battle_menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_menu.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	var title := _make_label(tr("UI_BATTLE_SPEED"), 28, Palette.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var speeds := HBoxContainer.new()
	speeds.alignment = BoxContainer.ALIGNMENT_CENTER
	speeds.add_theme_constant_override("separation", 12)
	column.add_child(speeds)
	_speed_buttons.clear()
	for speed in SPEEDS:
		var button := _make_button("%d×" % int(speed), Vector2(96, 64))
		button.toggle_mode = true
		button.set_pressed_no_signal(is_equal_approx(saved_speed, speed))
		button.pressed.connect(_set_speed.bind(speed, true))
		_speed_buttons.append(button)
		speeds.add_child(button)
	var close := func() -> void:
		_speed_buttons.clear()
		_battle_menu.queue_free()
		_set_paused(was_paused)
	var skip := _make_button(tr("UI_SKIP_BATTLE"), Vector2(320, 60))
	skip.pressed.connect(func() -> void:
		close.call()
		_skipping = true
		_set_paused(false))
	column.add_child(skip)
	var resume := _make_button(tr("UI_CONTINUE"), Vector2(320, 60))
	resume.pressed.connect(close)
	column.add_child(resume)


func _toggle_pause() -> void:
	_set_paused(not _paused)


func _set_paused(paused: bool) -> void:
	_paused = paused
	_stepping = false
	_step_requested = false
	_pause_button.text = tr("UI_RESUME") if paused else tr("UI_PAUSE")
	_step_button.disabled = not paused


func _build_bottom_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.custom_minimum_size = Vector2(0, 96)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 24)

	_seed_label = _make_label("", 18, Palette.MUTED)
	_seed_label.custom_minimum_size = Vector2(240, 0)
	bar.add_child(_seed_label)

	_start_button = _make_button(tr("UI_START_BATTLE"), Vector2(260, 72))
	_start_button.pressed.connect(_start_battle)
	bar.add_child(_start_button)

	_new_button = _make_button(tr("UI_NEW_BATTLE"), Vector2(260, 72))
	_new_button.pressed.connect(_on_new_button)
	bar.add_child(_new_button)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(200, 0)
	bar.add_child(balance)
	bar.visible = sandbox  # the run shows the summary with its own button
	return bar


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 24)
	return button


# --- Battle setup -------------------------------------------------------------

func _on_new_button() -> void:
	if sandbox:
		_new_battle()
	else:
		finished.emit(_battle)


func _new_battle() -> void:
	_playback_token += 1
	var seed_value := _take_url_seed()
	if seed_value < 0:
		seed_value = randi()
	_rng_streams = RngStreams.new(seed_value)
	var rng := _rng_streams.stream("debug_teams")
	var player_team := DebugTeams.random_player_team(_db, rng, rng.randi_range(3, 6))
	var query := str(JavaScriptBridge.eval("window.location.search", true)) if OS.has_feature("web") else ""
	var skin_page := query.get_slice("skins=", 1).to_int() if query.contains("skins=") else 0
	if skin_page >= 2:
		# Pack skin showcase: six rare/epic skins per page (skins=2, 3, 4),
		# the six PixelLab legendaries on skins=5.
		var pack_skins: Array = _db.meta["cosmetics"].filter(func(c: Dictionary) -> bool:
			return c["kind"] == "skin" and (FigureArt.PIXEL_SKIN_FX.has(String(c["id"])) if skin_page == 5
				else String(c.get("rarity", "")) in ["rare", "epic"]))
		if skin_page < 5:
			pack_skins = pack_skins.slice((skin_page - 2) * 6, (skin_page - 1) * 6)
		Cosmetics.skins = {}
		for entry in pack_skins:
			Cosmetics.skins[String(entry["figure"])] = String(entry["id"])
		player_team = pack_skins.map(func(c: Dictionary) -> Dictionary: return {"def": _db.figures[c["figure"]], "level": 3})
	elif skin_page == 1:
		# Skin showcase: the four legendary skins against a strong team.
		Cosmetics.skins = {"executioner": "skin_hell_executioner", "drowned_king": "skin_frost_king",
			"the_judge": "skin_star_judge", "king_midas": "skin_sun_midas"}
		player_team = ["king_midas", "the_judge", "drowned_king", "executioner"].map(
			func(id: String) -> Dictionary: return {"def": _db.figures[id], "level": 3})
	else:
		DebugTeams.add_fusions(_db, rng, player_team)
	var enemy_team := DebugTeams.random_enemy_team(_db, rng, rng.randi_range(3, 6))
	if OS.has_feature("web"):  # "?boss=boss_golden_wall": that boss with a full own row (layout check)
		var boss := RegEx.create_from_string("boss=(\\w+)").search(str(JavaScriptBridge.eval("window.location.search", true)))
		if boss != null and _db.enemies.has(boss.get_string(1)):
			enemy_team = [{"def": _db.enemies[boss.get_string(1)], "level": 1}]
			player_team = DebugTeams.random_player_team(_db, rng, 7)
			# Layout check of the rule line: an omen plus a long boss rule, as in a run.
			_arena_rule = tr("BOSS_PYRE_ABBOT_RULE") + "  ·  " + tr("BOSS_PYRE_ABBOT_RULE")
	_battle_gold = rng.randi_range(0, 30)
	var arena_options := {}
	if OS.has_feature("web") and str(JavaScriptBridge.eval("window.location.search", true)).contains("big=1"):
		# Layout check of the juice: strong own figures and two rule breakers.
		for entry in player_team:
			entry["bonus_attack"] = int(entry.get("bonus_attack", 0)) + 40
		arena_options["rules"] = ["second_lance", "reaper_scythe"]
	_options = arena_options
	_battle = BattleSimulator.simulate(player_team, enemy_team, _battle_gold, arena_options)
	_player_entries = player_team

	_seed_label.text = "v%s · %s" % [ProjectSettings.get_setting("application/config/version"), tr("UI_SEED") % seed_value]
	_set_gold(_battle_gold)
	_turn_label.text = ""
	if _turn_plate != null:
		_turn_plate.visible = false
	_banner.text = _arena_rule
	_banner.add_theme_color_override("font_color", Palette.PARCHMENT)
	_start_button.disabled = false
	_detail_panel.hide()
	_show_start_state(_battle["events"][0])
	if OS.has_feature("web") and str(JavaScriptBridge.eval("window.location.search", true)).contains("banner=1"):
		get_tree().create_timer(12.0).timeout.connect(func() -> void:  # layout check of the boss banner
			_announce_boss(tr("BOSS_LEVIATHAN"), tr("BOSS_LEVIATHAN_RULE")))


## Details of a tapped figure; own figures also show equipment, blessings and
## what else is affecting them.
func _on_unit_tapped(unit: FigureActor) -> void:
	if not _trial.is_empty() and unit.uid == _trial_enemy:  # Salven-Prototyp: life, pressure and rules
		var lines: Array = ["%s %d / %d" % [tr("UI_TRIAL_LIFE"), maxi(_trial_life[0], 0), _trial_life[1]]]
		for rule in _trial.get("rules", []):
			lines.append(tr("UI_BOSS_RULE") % tr("TRIAL_RULE_" + String(rule).to_upper()))
		var pressure := String(_trial.get("pressure", ""))
		if pressure != "":
			var big: bool = _trial.get("big", false)
			lines.append("%s: %s" % [tr("PRESSURE_" + pressure.to_upper()), tr("PRESSURE_" + pressure.to_upper() + ("_BIG_DESC" if big else "_DESC"))])
		_detail_panel.show_message(ContentDb.display_name(unit.definition), "\n".join(lines))
		return
	var extras := {}
	var index := unit.uid - 1
	if not unit.is_enemy and index >= 0 and index < _player_entries.size():
		var entry: Dictionary = _player_entries[index]
		if entry.has("figure"):
			extras = {"figure": entry["figure"], "db": _db, "sources": entry.get("sources", [])}
	_detail_panel.show_unit(unit.definition, unit.snapshot, unit.is_enemy, extras)


func _show_start_state(start_event: Dictionary) -> void:
	_skipping = false
	_set_paused(false)
	_pause_button.disabled = false
	_specials_shown.clear()
	_stage.setup(start_event, _db)
	_player_uid_list = start_event["player"].map(func(u: Dictionary) -> int: return int(u["uid"]))
	if is_instance_valid(_summary):
		_summary.queue_free()
	_stats.clear()
	_best_hit = {}
	_best_chain = 0
	_rule_counts.clear()
	_names.clear()
	_clash_pair = []
	_last_trigger = -1
	for entry in _stat_rows.values():
		(entry[0] as Control).queue_free()
	_stat_rows.clear()
	for box in _status_boxes.values():
		box.queue_free()
	_status_boxes.clear()
	for uid in _stage.uids():
		var unit := _stage.actor(uid)
		_names[uid] = [ContentDb.display_name(unit.definition), unit.is_enemy]
		_stats[uid] = {"dealt": 0, "taken": 0, "healed": 0, "blocked": 0}
		_refresh_status(uid)


## Web only: "?seed=123" in the address replays that battle (for bug reports).
## Used once, for the first battle after loading.
func _take_url_seed() -> int:
	if _url_seed_used or not OS.has_feature("web"):
		return -1
	_url_seed_used = true
	var query := str(JavaScriptBridge.eval("window.location.search", true))
	var match := RegEx.create_from_string("seed=(\\d+)").search(query)
	return int(match.get_string(1)) if match != null else -1


## Animations run a bit slower than the nominal speed so each step is readable.
const PACE := 1.35


func _set_speed(speed: float, save := false) -> void:
	_speed = speed / PACE
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(SPEEDS[i], speed))
	if save:
		saved_speed = speed
		var config := ConfigFile.new()
		config.load(SETTINGS_PATH)
		config.set_value("battle", "speed", speed)
		config.save(SETTINGS_PATH)


func _load_speed() -> float:
	if saved_speed <= 0.0:
		var config := ConfigFile.new()
		# 2x is the default pace; a chosen speed is remembered.
		saved_speed = float(config.get_value("battle", "speed", DEFAULT_SPEED)) if config.load(SETTINGS_PATH) == OK else DEFAULT_SPEED
	return saved_speed if saved_speed in SPEEDS else DEFAULT_SPEED


## Playback speed for the stage (skipping makes everything near-instant).
func _stage_speed() -> float:
	return 40.0 if _skipping else _speed


# --- Playback -----------------------------------------------------------------

func _start_battle() -> void:
	_start_button.disabled = true
	_detail_panel.hide()
	_playback_token += 1
	_play_events(_playback_token)


func _play_events(token: int) -> void:
	var events: Array = _battle["events"]
	var i := 1  # event 0 is the start state, already shown
	while i < events.size():
		if token != _playback_token:
			return
		var event: Dictionary = events[i]
		# Pause: wait here; a step plays on until the next turn begins.
		if _stepping and event["type"] == "turn":
			_stepping = false
		while _paused and not _stepping and not _skipping:
			if _step_requested:
				_step_requested = false
				_stepping = true
				break
			await get_tree().process_frame
			if token != _playback_token:
				return
		_count(event)
		var next_type: String = events[i + 1]["type"] if i + 1 < events.size() else ""
		match event["type"]:
			"turn":
				_combo = 0
				_turn_triggers = 0
				if i > 1:
					await _wait(0.3)  # breathing room between turns
				_turn_label.text = tr("UI_TURN") % event["turn"] if _trial.is_empty() \
					else tr("UI_SALVO_OF") % [int(event["turn"]), int(event.get("salvos", _trial_salvos))]
				for side_label in _salvo_labels.values():
					if is_instance_valid(side_label):
						create_tween().tween_property(side_label, "modulate:a", 0.0, 0.2)
				if is_instance_valid(_count_box):
					create_tween().tween_property(_count_box, "modulate:a", 0.35, 0.2)
				if _turn_plate != null:
					_turn_plate.visible = true
				_banner.text = ""
			"burn_tick":
				Sound.play("burn", -8.0)
				_float_on(event["uid"], tr("UI_BURN_TICK") % [event["from"], event["to"]], Emblem.COLORS["burn"])
				if not _skipping:  # the fire flares up on the burning figure
					_stage.play_anim(int(event["uid"]), "burn", "receive", _stage_speed())
			"blessing":
				await _show_trigger({"uid": event["uid"], "effect": "gain_shield", "targets": [event["uid"]], "passive": true})
			"trigger":
				if int(event.get("chain", 0)) > 0 and event.get("uid", 0) in _player_uids():
					_show_combo()
				await _show_trigger(event)
			"update":
				var unit := _stage.actor(event["unit"]["uid"])
				if unit != null:
					unit.apply_snapshot(event["unit"])
					_refresh_status(event["unit"]["uid"])
				if not _trial.is_empty() and int(event["unit"]["uid"]) == _trial_enemy:
					_set_trial_life(int(event["unit"]["health"]), int(event["unit"]["max_health"]))
			"clash":
				Sound.play("hit" if randf() < 0.6 else "punch", -3.0)
				await _animate_clash(event)
			"salvo":  # Salven-Prototyp: the row adds up, then the front figure fires
				var pair := [event]
				if next_type == "salvo":
					pair.append(events[i + 1])
					i += 1
					_count(events[i])
				await _animate_salvos(pair)
			"pressure":  # the trial's enemy presses before the salvo
				Sound.play("curse", -6.0)
				_float_on(int(event["uid"]), tr("PRESSURE_" + String(event["kind"]).to_upper()), Palette.DANGER, 26)
				for muted_uid in event.get("muted", []):
					var muted_actor := _stage.actor(int(muted_uid))
					if muted_actor != null:
						muted_actor.glow(Color(0.4, 0.4, 0.45), 0.6 / _stage_speed())
				await _wait(0.35)
			"family":  # family bonus (Kelche: less life, Schwerter: execution)
				_float_on(int(event["uid"]), tr("FAMILY_" + String(event["suit"]).to_upper()), Palette.GOLD, 28)
				await _wait(0.3)
			"class":  # a class tier acts (Ritter 2: the front figure's shield)
				_float_on(int(event["uid"]), "%s %d" % [tr("CLASS_" + String(event["class"]).to_upper()), int(event["tier"])], Palette.GOLD, 24)
			"grow":  # Grabräuber: it grows for the run
				_float_on(int(event["uid"]), "+%d %s" % [int(event["attack"]), tr("KW_ATTACK")], Palette.ATTACK, 26)
			"copy":  # Spiegelhändler
				_float_on(int(event["uid"]), tr("UI_SALVO_COPY"), Palette.GOLD, 24)
			"salvo_curse":  # Fluchschenkin: the next enemy salvo loses factor
				_float_number("−%s %s" % [NumberFormat.decimal(float(event["amount"])), tr("UI_SALVO_FAKTOR")],
					_salvo_anchor(int(event["side"])), Emblem.COLORS["curse"], 28)
			"shielded":
				Sound.play("shield", -6.0)
				_float_on(event["uid"], "-%d %s" % [event["amount"], tr("STATUS_SHIELD")], Emblem.COLORS["shield"], 32)
			"damage":
				_show_damage(event)
				if next_type not in ["damage", "update", "shielded"]:
					await _wait(0.25)
			"heal":
				Sound.play("heal", -8.0)
				_float_on(event["uid"], "+%d" % event["amount"], Palette.SUIT_COLORS["coins"], 40)
			"gold":
				Sound.play("coins", -6.0)
				_set_gold(event["gold"])
				_float_number("%+d Gold" % event["delta"], _turn_label.global_position + Vector2(_turn_label.size.x / 2 - 30, 70), Palette.GOLD, 30)
			"decay":
				_banner.text = tr("UI_DECAY") % event["amount"]
			"dying":
				var dying_actor := _stage.actor(event["uid"])
				Sound.play("death_player" if dying_actor != null and not dying_actor.is_enemy else "death_enemy", -2.0)
				await _animate_dying(event)
			"revive":
				Sound.play("revive")
				await _animate_revive(event)
			"phase":
				# Final boss: its second form.
				Sound.play("boom")
				var actor := _stage.actor(event["uid"])
				if actor != null:
					actor.set_art(String(actor.definition.get("id", "")) + "_p2")  # the broken form
				if actor != null and not _skipping:
					actor.shake(0.5 / _stage_speed())
					_show_special_banner(tr(String(event.get("name_key", ""))), tr("UI_PHASE_TWO"), Palette.DANGER)
				await _wait(1.0)
			"removed":
				await _animate_removed(event)
			"rule":  # a rule-breaker relic fires: its name pulses with a counter (owner 04.12.)
				var rule := String(event["rule"])
				if rule == "second_lance":
					_lance_uid = int(event.get("uid", -1))
				_rule_counts[rule] = int(_rule_counts.get(rule, 0)) + 1
				var rule_name := ItemText.relic_name(rule) if not rule in ["double_once", "return_pact"] else tr("TRIAL_RULE_" + rule.to_upper())
				var text := rule_name + ("  ×%d" % _rule_counts[rule] if _rule_counts[rule] > 1 else "")
				Sound.play("bell" if rule == "echo_bell" else "hit_heavy", -6.0)
				if event.has("uid"):
					_float_on(int(event["uid"]), text, Palette.GOLD, 22)
				else:
					_float_number(text, get_viewport_rect().size * Vector2(0.5, 0.42), Palette.GOLD, 26)
				await _wait(0.25)
			"echo":  # Ketten-Echo: the next fusion figure answers
				_float_on(int(event["uid"]), tr("UI_ECHO"), Palette.GOLD, 24)
			"swap":  # Gezeiten: front and rear figure trade places
				Sound.play("card_flip")
				_stage.swap(int(event["uids"][0]), int(event["uids"][1]), 0.5 / _stage_speed())
				await _wait(0.6)
			"end":
				_skipping = false
				_show_result(event)
				_show_summary(event)
		i += 1


## Sound of an ability by its emblem kind.
const TRIGGER_SOUNDS := {"burn": "burn", "bleed": "bleed", "curse": "curse", "shield": "shield", "heart": "heal",
	"coin": "coins", "skull": "hit_heavy", "sword": "hit_heavy", "soul": "magic", "star": "magic"}


func _show_trigger(event: Dictionary) -> void:
	var source := _stage.actor(event["uid"])
	if source == null:
		return
	var kind := Emblem.kind_for_effect(event["effect"])
	var color: Color = Emblem.COLORS.get(kind, Palette.GOLD)
	if not _skipping:
		# Abilities one after another in a turn sound higher and higher (owner 04.12.: juice).
		_turn_triggers += 1
		Sound.play(TRIGGER_SOUNDS.get(kind, "magic"), -6.0, minf(1.0 + 0.06 * (_turn_triggers - 1), 1.6))
	# Blessings, boss rules and burn jumps act through a figure; they are not
	# its special attack (that would use up its one special scene per battle).
	var special := _special_name(source, event["effect"]) if not event.get("passive", false) else ""
	if special != "" and not _skipping and not _specials_shown.has(event["uid"]):
		_specials_shown[event["uid"]] = true
		_show_special_banner(special, ContentDb.display_name(source.definition),
			Color(FigureArt.FX_COLORS[source.fx_theme][0]) if source.fx_theme != "" else Palette.GOLD)
		await _stage.special(event["uid"], _stage_speed())
	source.glow(color, 0.45 / _stage_speed())
	if _skipping:
		await _wait(0.5)
		return
	# Pixel projectiles fly to every other target; on itself it bursts around
	# the figure. The emblem rises above to name the effect.
	_stage.ability_fx(event["uid"], kind, event["targets"], _stage_speed(), String(event["effect"]))
	_rise_emblem(kind, _stage.screen_top(event["uid"]))
	await _wait(0.55)


## Name of a special attack: kings, aces, recipe figures and bosses have one,
## F3 fusions for their master ability. "" for everything else.
func _special_name(source: FigureActor, effect: String) -> String:
	var definition := source.definition
	# Legendary skins bring their own special scene.
	var skin := String(Cosmetics.skins.get(String(definition.get("id", "")), "")) if not source.is_enemy else ""
	if skin != "" and source.fx_theme != "":
		return tr("SPECIAL_" + skin.to_upper())
	var master: String = definition.get("fusion", {}).get("master", "")
	if master != "":
		for ability in Fusion.master_by_id(_db, master).get("abilities", []):
			if ability["effect"] == effect:
				return tr("MASTER_" + master.to_upper())
	var rank := String(definition.get("rank", ""))
	# Special scenes are kept for the big moments: bosses and legends (plus
	# master abilities and legendary skins above), not every king.
	if definition.get("boss", false) or rank == "legend":
		var key := "SPECIAL_" + String(definition.get("id", "")).to_upper()
		return tr(key) if tr(key) != key else ContentDb.display_name(definition)
	return ""


## The special attack's name in big letters over the stage.
func _show_special_banner(title: String, subtitle: String, color: Color = Palette.GOLD) -> void:
	if _special_title == null:
		_special_title = _make_label("", 54, Palette.GOLD)
		_special_sub = _make_label("", 24, Palette.PARCHMENT)
		for label in [_special_title, _special_sub]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.0))
			label.add_theme_constant_override("outline_size", 10)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_fx_layer.add_child(label)
	_special_title.text = title
	_special_title.add_theme_color_override("font_color", color)
	_special_sub.text = subtitle
	_special_title.size = Vector2(size.x, 70)
	_special_sub.size = Vector2(size.x, 30)
	_special_title.position = Vector2(0, size.y * 0.16)
	_special_sub.position = Vector2(0, size.y * 0.16 + 64)
	# Floating numbers keep clear of the special's name while it shows.
	var font := get_theme_default_font()
	var text_width := maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x,
		font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x) + 24.0
	var band := Rect2((size.x - text_width) / 2.0, size.y * 0.16, text_width, 98)
	_float_rects.append([band, Time.get_ticks_msec() + int(700.0 / _stage_speed())])
	for label in [_special_title, _special_sub]:
		label.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(label, "modulate:a", 1.0, 0.15 / _stage_speed())
		tween.tween_interval(0.75 / _stage_speed())
		tween.tween_property(label, "modulate:a", 0.0, 0.25 / _stage_speed())


func _rise_emblem(kind: String, at: Vector2) -> void:
	var emblem := Emblem.create(kind, 44)
	emblem.position = at - emblem.size / 2
	emblem.scale = Vector2(0.4, 0.4)
	_fx_layer.add_child(emblem)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(emblem, "scale", Vector2(1.2, 1.2), 0.2 / _speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(emblem, "position:y", emblem.position.y - 46, 0.5 / _speed)
	tween.tween_property(emblem, "modulate:a", 0.0, 0.25 / _speed).set_delay(0.35 / _speed)
	tween.chain().tween_callback(emblem.queue_free)


## Emblem flies on an arc from a point to a target card, then bursts on it.
func _fly_emblem(kind: String, from: Vector2, target_uid: int, flight := 0.3, arc := true) -> void:
	var emblem := Emblem.create(kind, 40)
	_fx_layer.add_child(emblem)
	var to := _stage.screen_center(target_uid)
	var lift := (-60.0 - absf(to.x - from.x) * 0.15) if arc else -12.0
	var place := func(t: float) -> void:
		var point := from.lerp(to, t) + Vector2(0, lift * 4.0 * t * (1.0 - t))
		emblem.position = point - emblem.size / 2
		emblem.rotation = (to - from).angle() * 0.2 * (1.0 - t)
	place.call(0.0)
	var tween := create_tween()
	tween.tween_method(place, 0.0, 1.0, flight / _speed).set_ease(Tween.EASE_IN_OUT)
	if kind != "sword":  # plain attacks already flash red on impact
		tween.tween_callback(func() -> void:
			var target := _stage.actor(target_uid)
			if target != null:
				target.glow(emblem.color, 0.3 / _stage_speed()))
	tween.tween_property(emblem, "scale", Vector2(1.6, 1.6), 0.12 / _speed)
	tween.parallel().tween_property(emblem, "modulate:a", 0.0, 0.12 / _speed)
	tween.tween_callback(emblem.queue_free)


## Salven-Prototyp: each side's figures step forward from the back to the
## front, the tally (Kraft × Faktor) counts up over the row with a rising
## tone, then both front figures fire at once and the damage follows.
func _animate_salvos(salvos: Array) -> void:
	if not _trial.is_empty():  # the core "Summe × Mult": count every step
		for salvo in salvos:
			await _animate_core_salvo(salvo)
		Sound.play("hit_heavy", -3.0)
		await _stage.strike(int(salvos[0]["shooter"]), _trial_enemy, _stage_speed())
		return
	for salvo in salvos:
		var side := int(salvo["side"])
		var label := _salvo_label(side)
		var enemy := side == 1
		var tone := 1.0
		for step in salvo["steps"]:
			var actor := _stage.actor(int(step["uid"]))
			if actor != null and not _skipping:
				actor.glow(Palette.GOLD if not enemy else Palette.DANGER, 0.3 / _stage_speed())
				actor.hit(0.12 / _stage_speed())  # a small nod: it steps forward
			label.text = _salvo_text(step)
			if not _skipping:
				Sound.play("coins" if not enemy else "hit", -10.0, tone)
				tone = minf(tone + 0.07, 1.8)
				_pop(label)
				await _wait(0.16 if not enemy else 0.08)
		label.text = "%s  =  %d" % [_salvo_text(salvo), int(salvo["damage"])]
		label.add_theme_font_size_override("font_size", 40 if int(salvo["damage"]) < BIG_HIT * 2 else 52)
		if not _skipping:
			_pop(label)
			await _wait(0.25)
	var shooters := {}
	for salvo in salvos:
		shooters[int(salvo["side"])] = int(salvo["shooter"])
	if shooters.size() == 2:
		Sound.play("hit_heavy", -3.0)
		await _stage.clash(shooters[0], shooters[1], _stage_speed())
	elif not _trial.is_empty() and shooters.has(0):  # the trial's enemy never strikes back
		Sound.play("hit_heavy", -3.0)
		await _stage.strike(shooters[0], _trial_enemy, _stage_speed())


## The core count: a blue Summe box and a red Mult box; every figure, family,
## relic and the hero's rule adds its part with a rising tone, then = damage.
func _animate_core_salvo(salvo: Dictionary) -> void:
	_ensure_count_box()
	_count_box.modulate.a = 1.0
	_set_count(0, 0.0)
	_count_result.text = ""
	var tone := 1.0
	var relics: Array = _options.get("salvo_mods", {}).get("relics", [])
	for step in salvo["steps"]:
		var source := String(step["source"])
		var summe := float(step["summe"])
		var mult := float(step["mult"])
		var xmult := float(step["xmult"])
		var parts: Array = []
		if summe != 0.0:
			parts.append(["%+d" % int(summe), COUNT_BLUE])
		if mult != 0.0:
			parts.append(["%s%s %s" % ["+" if mult > 0 else "", NumberFormat.decimal(mult), tr("UI_SALVO_FAKTOR")], COUNT_RED])
		if xmult != 1.0:
			parts.append(["×" + NumberFormat.decimal(xmult), COUNT_XMULT])
		var actor := _stage.actor(int(step["uid"])) if int(step["uid"]) >= 0 else null
		if source == "muted":
			if actor != null and not _skipping:
				actor.glow(Color(0.4, 0.4, 0.45), 0.3 / _stage_speed())
			continue
		var label := ""
		if source.begins_with("family_"):
			label = tr("FAMILY_" + source.trim_prefix("family_").to_upper())
		elif source.begins_with("relic_"):
			var index := int(source.trim_prefix("relic_"))
			label = ItemText.relic_name(String(relics[index])) if index < relics.size() else ""
		elif source == "hero":
			label = tr("UI_SUM_SOURCE_HERO")
		elif source.begins_with("rule_"):
			label = tr("TRIAL_RULE_" + source.trim_prefix("rule_").to_upper())
		_set_count(int(step["total_summe"]), float(step["total_mult"]))
		if _skipping:
			continue
		if actor != null:
			actor.glow(Palette.GOLD, 0.3 / _stage_speed())
			actor.hit(0.1 / _stage_speed())
		for k in parts.size():
			var text: String = parts[k][0]
			if actor == null and label != "":
				text = label + "  " + text
			var at := _stage.screen_top(actor.uid) - Vector2(0, 10 + 34 * k) if actor != null else _count_anchor(k)
			_float_number(text, at, parts[k][1], 52 if parts[k][1] == COUNT_XMULT else 40)
		if parts.is_empty() and label != "":
			_float_number(label, _count_anchor(0), Palette.GOLD, 26)
		Sound.play("coins" if summe != 0.0 else "magic", -9.0, tone)
		tone = minf(tone + 0.06, 1.9)
		if summe != 0.0:
			_pop(_count_summe)
		if mult != 0.0 or xmult != 1.0:
			_pop(_count_mult)
		await _wait(0.22)
	_count_result.text = "= %d" % int(salvo["damage"])
	_count_result.add_theme_font_size_override("font_size", 44 if int(salvo["damage"]) < 1000 else 56)
	if not _skipping:
		Sound.play("bell", -6.0)
		_pop(_count_result)
		await _wait(0.4)


const COUNT_BLUE := Color("4fa3ff")
const COUNT_RED := Color("ff6a5a")
const COUNT_XMULT := Color("ffb0a0")  # ×Mult: brighter and bigger than +Mult
var _count_box: Control
var _count_summe: Label
var _count_mult: Label
var _count_result: Label


func _set_count(summe: int, mult: float) -> void:
	_count_summe.text = str(summe)
	_count_mult.text = NumberFormat.decimal(snappedf(mult, 0.01))


## Where step texts without a figure (family, relic, hero) appear: beside the count.
func _count_anchor(row_index: int) -> Vector2:
	var box_rect := _count_box.get_global_rect()
	return Vector2(box_rect.get_center().x, box_rect.end.y + 70 + 36 * row_index)


func _ensure_count_box() -> void:
	if is_instance_valid(_count_box):
		return
	var view := get_viewport_rect().size
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var balance := Control.new()  # as wide as the result, so Summe × Mult sits in the middle
	balance.custom_minimum_size = Vector2(150, 0)
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(balance)
	_count_summe = _count_cell(row, COUNT_BLUE)
	var times := _make_label("×", 34, Color.WHITE)
	times.add_theme_color_override("font_outline_color", Color.BLACK)
	times.add_theme_constant_override("outline_size", 6)
	row.add_child(times)
	_count_mult = _count_cell(row, COUNT_RED)
	_count_result = _make_label("", 44, Palette.GOLD)
	_count_result.add_theme_color_override("font_outline_color", Color.BLACK)
	_count_result.add_theme_constant_override("outline_size", 8)
	_count_result.custom_minimum_size = Vector2(150, 0)
	row.add_child(_count_result)
	_count_box = row
	_fx_layer.add_child(row)
	row.reset_size()
	row.position = Vector2(view.x / 2.0 - row.size.x / 2.0, FLOAT_MIN_TOP + 46.0)
	_count_summe.pivot_offset = _count_summe.size / 2
	_float_rects.append([Rect2(row.position - Vector2(10, 4), row.size + Vector2(20, 8)), Time.get_ticks_msec() + 3600000])


## A coloured box with a number (Summe blue, Mult red).
func _count_cell(parent: HBoxContainer, color: Color) -> Label:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.55)
	style.border_color = color
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(120, 56)
	var label := _make_label("0", 34, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	panel.add_child(label)
	parent.add_child(panel)
	return label


## "Kraft 12 × Faktor 1,4" (and "× 1,5" when a ×factor joined in).
func _salvo_text(step: Dictionary) -> String:
	var text := "%d %s  ×  %s %s" % [int(step["kraft"]), tr("UI_SALVO_KRAFT"), NumberFormat.decimal(float(step["faktor"])), tr("UI_SALVO_FAKTOR")]
	if float(step.get("mult", 1.0)) > 1.001:
		text += "  ×  %s" % NumberFormat.decimal(float(step["mult"]))
	return text


var _salvo_labels := {}
var _salvo_shooters := {}  # side -> uid of the figure that fires this turn's salvo
var _salvo_shares := {}  # side -> {uid: Kraft it added}


## A salvo's damage counts for every figure by the Kraft it put in.
func _share_salvo_damage(shares: Dictionary, amount: int, target: int) -> void:
	var total := 0
	for uid in shares:
		total += int(shares[uid])
	if total <= 0:
		return
	var given := 0
	var uids := shares.keys()
	for k in uids.size():
		var uid: int = uids[k]
		var part := amount - given if k == uids.size() - 1 else int(floor(amount * float(shares[uid]) / total))
		given += part
		if uid != target:
			_add_stat(uid, "dealt", part)


var _trial := {}  # Salven-Prototyp: the trial (life, pressure, rules) of this battle
var _trial_enemy := -1
var _trial_salvos := 4
var _life_bar: Control
var _life_fill: ColorRect
var _life_label: Label


## A trial: one enemy with a big life bar under the salvo counter.
func _setup_trial(start: Dictionary) -> void:
	_trial = start.get("trial", {})
	if is_instance_valid(_life_bar):
		_life_bar.queue_free()
	if _trial.is_empty():
		return
	_trial_salvos = int(start.get("salvos", 4))
	_trial_enemy = int(start["enemy"][0]["uid"]) if not start["enemy"].is_empty() else -1
	var view := get_viewport_rect().size
	_life_bar = Control.new()
	_life_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life_bar.size = Vector2(minf(view.x * 0.4, 560.0), 30)
	_life_bar.position = Vector2((view.x - _life_bar.size.x) / 2.0, FLOAT_MIN_TOP + 4.0)
	var frame := ColorRect.new()  # a thin gold rim, so the bar reads on the dark stage
	frame.color = Palette.GOLD
	frame.position = Vector2(-2, -2)
	frame.size = _life_bar.size + Vector2(4, 4)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life_bar.add_child(frame)
	var back := ColorRect.new()
	back.color = Color(0.16, 0.06, 0.07)
	back.size = _life_bar.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life_bar.add_child(back)
	_life_fill = ColorRect.new()
	_life_fill.color = Palette.HEALTH
	_life_fill.position = Vector2(3, 3)
	_life_fill.size = _life_bar.size - Vector2(6, 6)
	_life_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life_bar.add_child(_life_fill)
	_life_label = _make_label("", 22, Color.WHITE)
	_life_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_life_label.size = _life_bar.size
	_life_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_life_label.add_theme_constant_override("outline_size", 6)
	_life_bar.add_child(_life_label)
	_fx_layer.add_child(_life_bar)
	var enemy: Dictionary = start["enemy"][0] if not start["enemy"].is_empty() else {}
	_set_trial_life(int(enemy.get("health", 0)), int(enemy.get("max_health", 1)))
	_float_rects.append([Rect2(_life_bar.position, _life_bar.size), Time.get_ticks_msec() + 3600000])


var _trial_life := [0, 1]


func _set_trial_life(health: int, max_health: int) -> void:
	_trial_life = [health, max_health]
	if not is_instance_valid(_life_bar):
		return
	var share := clampf(float(maxi(health, 0)) / maxf(max_health, 1.0), 0.0, 1.0)
	var full := _life_bar.size.x - 6.0
	create_tween().tween_property(_life_fill, "size:x", full * share, 0.25 / _speed)
	_life_label.text = "%s  %d / %d" % [tr("UI_TRIAL_LIFE"), maxi(health, 0), max_health]


## The tally over a side's row (made once, reused every turn).
func _salvo_label(side: int) -> Label:
	if _salvo_labels.has(side) and is_instance_valid(_salvo_labels[side]):
		var old: Label = _salvo_labels[side]
		old.add_theme_font_size_override("font_size", 34)
		old.modulate.a = 1.0
		_place_salvo_label(old, side)
		return old
	var label := _make_label("", 34, Palette.GOLD if side == 0 else Palette.DANGER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(label)
	_salvo_labels[side] = label
	_place_salvo_label(label, side)
	return label


func _place_salvo_label(label: Label, side: int) -> void:
	var view := get_viewport_rect().size
	label.size = Vector2(view.x * 0.42, 56)
	label.pivot_offset = label.size / 2
	var at := _salvo_anchor(side)
	label.position = Vector2(at.x - label.size.x / 2, at.y)
	# Floating numbers keep clear of the tally while it shows.
	_float_rects.append([Rect2(label.position, label.size), Time.get_ticks_msec() + 4000])


## Where a side's tally sits: over the middle of its row, under the turn plate.
func _salvo_anchor(side: int) -> Vector2:
	var view := get_viewport_rect().size
	var xs: Array = []
	for uid in _stage.uids():
		var actor := _stage.actor(uid)
		if actor != null and actor.is_enemy == (side == 1) and not actor.dead:
			xs.append(_stage.screen_center(uid).x)
	var x := view.x * (0.3 if side == 0 else 0.7)
	if not xs.is_empty():
		x = (float(xs.min()) + float(xs.max())) / 2.0
	var inset := float(SafeArea.current[0 if side == 0 else 2]) + 8.0
	x = clampf(x, inset + view.x * 0.21, view.x - inset - view.x * 0.21)
	return Vector2(x, FLOAT_MIN_TOP + (44.0 if not _trial.is_empty() else 8.0))


func _pop(control: Control) -> void:
	control.scale = Vector2(1.18, 1.18)
	create_tween().tween_property(control, "scale", Vector2.ONE, 0.12 / _speed)


func _animate_clash(event: Dictionary) -> void:
	await _stage.clash(event["player_uid"], event["enemy_uid"], _stage_speed())


func _show_damage(event: Dictionary) -> void:
	var unit := _stage.actor(event["uid"])
	if unit == null:
		return
	unit.hit(0.3 / _stage_speed())
	if _skipping:
		return
	var color: Color = Palette.DAMAGE_FLASH
	if event["source"] in ["burn", "bleed"]:
		color = Emblem.COLORS[event["source"]]
	var amount := int(event["amount"])
	var health_before := int(event.get("health_after", 0)) + amount
	if not (event["uid"] in _player_uids()) and amount > int(_best_hit.get("amount", 0)):
		var dealer := _last_trigger
		if _lance_uid >= 0:
			dealer = _lance_uid  # the second lance struck this one
		elif _clash_pair.size() == 2 and event["source"] in ["attack", "pierce"]:
			dealer = _clash_pair[0]
		_best_hit = {"amount": amount, "uid": dealer}
	_lance_uid = -1
	if amount >= BIG_HIT and amount * 2 >= health_before:
		# A big hit: the number counts up, grows, and the stage shakes.
		_float_count(amount, _stage.screen_center(event["uid"]), color, mini(56 + amount / 20, 96))
		_shake_screen(minf(3.0 + amount / 40.0, 12.0))
	else:
		_float_number("-%d" % amount, _stage.screen_center(event["uid"]), color, 50)
	# Overkill: the damage beyond the last health point, big and gold, the
	# screen shakes (harder the bigger it is).
	var overkill := int(event.get("overkill", 0))
	if overkill > 0:
		_float_number(tr("UI_LEDGER_OVERKILL") + " +%d" % overkill, _stage.screen_top(event["uid"]) - Vector2(0, 30),
			Palette.GOLD, mini(46 + overkill * 3, 96))
		_shake_screen(minf(4.0 + overkill * 0.8, 16.0))


var _combo := 0
var _turn_triggers := 0  # abilities fired this turn (their tone rises)
var _best_hit := {}  # {"amount", "uid"}: the biggest single hit of the player
var _best_chain := 0
var _player_uid_list: Array = []
var _shake_tween: Tween
var _stage_home := Vector2.ZERO


## Chain reactions count up in one turn: "Kette ×2", "×3" ... bigger each time.
func _show_combo() -> void:
	_combo += 1
	_best_chain = maxi(_best_chain, _combo)
	if _combo < 2 or _skipping:
		return
	Sound.play("magic", -4.0 + _combo)
	_float_number(tr("UI_CHAIN") % _combo, _turn_label.global_position + Vector2(_turn_label.size.x / 2 - 40, 120),
		Palette.GOLD, mini(34 + _combo * 8, 90))
	_shake_screen(minf(2.0 + _combo, 10.0))


## Hits at least this big (and taking half the target's health) count up.
const BIG_HIT := 20


## A damage number that counts up from zero, then rises like the others.
func _float_count(value: int, at: Vector2, color: Color, font_size: int) -> void:
	var label := _make_label("-0", font_size, color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(6, font_size / 5))
	_fx_layer.add_child(label)
	label.text = "-%d" % value
	label.reset_size()
	label.pivot_offset = label.size / 2
	var view := get_viewport_rect().size
	label.position = at - Vector2(label.size.x / 2, label.size.y)
	label.position.y = maxf(label.position.y, _float_low())
	label.position.x = clampf(label.position.x, 8.0 + float(SafeArea.current[0]), view.x - label.size.x - 8.0 - float(SafeArea.current[2]))  # clear of the notch
	_place_float(label)
	label.text = "-0"
	var count := create_tween()
	count.tween_method(func(v: float) -> void: label.text = "-%d" % int(v), 0.0, float(value), 0.35 / _speed)
	count.parallel().tween_property(label, "scale", Vector2(1.3, 1.3), 0.35 / _speed).from(Vector2(0.6, 0.6))
	count.tween_property(label, "scale", Vector2.ONE, 0.1 / _speed)
	count.tween_property(label, "position:y", label.position.y - 56, 0.7 / _speed)
	count.parallel().tween_property(label, "modulate:a", 0.0, 0.5 / _speed).set_delay(0.3 / _speed)
	count.tween_callback(label.queue_free)


func _shake_screen(strength: float) -> void:
	var node: Control = _stage
	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()  # a new shake restarts from the resting place
	else:
		_stage_home = node.position
	var origin := _stage_home
	var tween := create_tween()
	_shake_tween = tween
	for i in 4:
		tween.tween_property(node, "position", origin + Vector2(randf_range(-strength, strength), randf_range(-strength, strength)), 0.03)
	tween.tween_property(node, "position", origin, 0.04)


func _player_uids() -> Array:
	return _player_uid_list


func _animate_dying(event: Dictionary) -> void:
	var unit := _stage.actor(event["uid"])
	if unit == null:
		return
	unit.shake(0.16 / _stage_speed())
	await _wait(0.16)


func _animate_revive(event: Dictionary) -> void:
	var unit := _stage.actor(event["uid"])
	if unit == null:
		return
	unit.revive(0.4 / _stage_speed())
	if not _skipping:  # holy light on the risen figure
		_stage.play_anim(int(event["uid"]), "revive", "receive", _stage_speed(), 0.1 / _stage_speed())
	_float_on(event["uid"], tr("UI_REVIVED"), Palette.PARCHMENT)
	await _wait(0.3)


func _animate_removed(event: Dictionary) -> void:
	await _stage.remove(event["uid"], _stage_speed())


func _float_on(uid: int, text: String, color: Color, font_size := 28) -> void:
	if _stage.actor(uid) != null and not _skipping:
		# Several numbers on one figure at once stack upwards instead of overlapping.
		var now := Time.get_ticks_msec()
		var recent: Array = _float_times.get(uid, []).filter(func(t: int) -> bool: return now - t < 450)
		recent.append(now)
		_float_times[uid] = recent
		var lift := Vector2(0, -(recent.size() - 1) * (font_size + 6))
		_float_number(text, _stage.screen_top(uid) + lift, color, font_size)


var _float_times := {}  # uid -> msec of its recent floating numbers
var _float_rects: Array = []  # [Rect2, msec]: reserved bands floating texts avoid
var _arena_rule := ""
var _options: Dictionary = {}  # the run's battle options (stake VI note)
var _lance_uid := -1  # the second lance's striker until its hit shows
var _rule_counts := {}  # rule-breaker relic -> how often it fired this battle  # arena "?boss=": a long rule line for the layout check  # [Rect2, msec] of the recent floating numbers


## Moves a new floating text clear of every text still on screen (numbers and
## status words like "Brennen 2→1" alike): up above the one it hits, else
## sideways. All of them rise at the same pace, so clear now stays clear.
func _place_float(label: Label) -> void:
	var view := get_viewport_rect().size
	var low := _float_low()
	var left := 8.0 + float(SafeArea.current[0])
	var right := view.x - label.size.x - 8.0 - float(SafeArea.current[2])
	_float_labels = _float_labels.filter(func(l: Variant) -> bool: return is_instance_valid(l) and not (l as Label).is_queued_for_deletion())
	var home := label.position
	var tries: Array = [0.0, 1.0, -1.0, 2.0, -2.0]
	for side in tries:
		label.position = Vector2(clampf(home.x + float(side) * (label.size.x + 12.0), left, right), home.y)
		for attempt in 8:
			var hit: Variant = _float_hit(Rect2(label.position, label.size).grow(10.0))
			if hit == null:
				_float_labels.append(label)
				return
			label.position.y = hit.position.y - label.size.y - 22.0
			if label.position.y < low:
				break
	label.position = home  # crowded everywhere: the newest wins its own place
	_float_labels.append(label)


## The floating text whose (popped) area meets rect, or null.
func _float_hit(rect: Rect2) -> Variant:
	for other in _float_labels:
		var o := other as Label
		var area := Rect2(o.position, o.size).grow(10.0)
		if area.intersects(rect):
			return area
	var now := Time.get_ticks_msec()
	_float_rects = _float_rects.filter(func(r: Array) -> bool: return now - int(r[1]) < 450)
	for r in _float_rects:  # reserved bands (a special's name while it shows)
		if (r[0] as Rect2).intersects(rect):
			return r[0]
	return null


var _float_labels: Array = []  # the floating texts still on screen


## Where floating texts start at the highest: so high that, rising, they
## never reach the turn plate (nor the trial's life bar).
func _float_low() -> float:
	return FLOAT_MIN_TOP + 56.0 + (112.0 if not _trial.is_empty() else 0.0)  # trial: under the life bar and the count


## Lowest top edge a floating number may reach (below the turn plate).
const FLOAT_MIN_TOP := 64.0


## A number that pops up (grows, settles), rises and fades.
func _float_number(text: String, at: Vector2, color: Color, font_size := 28) -> void:
	var label := _make_label(text, font_size, color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(6, font_size / 5))
	_fx_layer.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2
	label.position = at - Vector2(label.size.x / 2, label.size.y)
	# It rises 56 px: start low enough that it never reaches the turn plate or
	# the top edge, and stay inside the screen sideways.
	var view := get_viewport_rect().size
	label.position.y = maxf(label.position.y, _float_low())
	label.position.x = clampf(label.position.x, 8.0 + float(SafeArea.current[0]), view.x - label.size.x - 8.0 - float(SafeArea.current[2]))  # clear of the notch
	_place_float(label)
	label.scale = Vector2(0.4, 0.4)
	var pop := create_tween()
	pop.tween_property(label, "scale", Vector2(1.2, 1.2), 0.12 / _speed)
	pop.tween_property(label, "scale", Vector2.ONE, 0.1 / _speed)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 56, 0.9 / _speed)
	tween.tween_property(label, "modulate:a", 0.0, 0.5 / _speed).set_delay(0.45 / _speed)
	tween.chain().tween_callback(label.queue_free)


func _set_gold(value: int) -> void:
	_gold_label.text = tr("UI_GOLD") % value


func _show_result(event: Dictionary) -> void:
	Sound.play("bell" if event["outcome"] != BattleSimulator.Outcome.LOSS else "boom")
	match event["outcome"]:
		BattleSimulator.Outcome.WIN:
			_banner.text = tr("UI_VICTORY")
			_banner.add_theme_color_override("font_color", Palette.GOLD)
		BattleSimulator.Outcome.LOSS:
			_banner.text = tr("UI_DEFEAT")
			_banner.add_theme_color_override("font_color", Palette.HEALTH)
		BattleSimulator.Outcome.DRAW:
			_banner.text = tr("UI_DRAW")
			_banner.add_theme_color_override("font_color", Palette.PARCHMENT)


func _wait(seconds: float) -> void:
	if _skipping:
		await get_tree().process_frame
		return
	await get_tree().create_timer(seconds / _speed).timeout



# --- Status icons -----------------------------------------------------------------

const STATUS_KINDS := ["shield", "burn", "bleed", "curse"]


## Rebuilds the status row of a figure from its latest snapshot.
func _refresh_status(uid: int) -> void:
	var unit := _stage.actor(uid)
	if unit == null:
		return
	var box: HBoxContainer = _status_boxes.get(uid)
	if box == null:
		box = HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_layer.add_child(box)
		_status_boxes[uid] = box
	for child in box.get_children():
		child.queue_free()
	var statuses: Dictionary = unit.snapshot.get("statuses", {})
	for kind in STATUS_KINDS:
		var amount := int(statuses.get(kind, 0))
		if amount <= 0:
			continue
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 1)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var emblem := Emblem.create(kind, 34)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(emblem)
		var number := _make_label(str(amount), 28, Color.WHITE)
		number.add_theme_color_override("font_outline_color", Color.BLACK)
		number.add_theme_constant_override("outline_size", 6)
		chip.add_child(number)
		box.add_child(chip)
	box.reset_size()


## Attack and health under a figure's feet in the game font.
func _stat_row(uid: int) -> Array:
	if _stat_rows.has(uid):
		return _stat_rows[uid]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := UiTheme.empty_box()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if plate != null:
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			plate.set_texture_margin(side, 8)
		plate.set_content_margin_all(4)
		plate.content_margin_left = 8
		plate.content_margin_right = 8
		panel.add_theme_stylebox_override("panel", plate)
	panel.add_child(row)
	row.add_theme_constant_override("separation", 6)
	var labels: Array = []
	for kind in ["attack", "life"]:
		if not labels.is_empty():
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(8, 0)
			row.add_child(gap)
		var icon := Emblem.create(kind, 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var label := _make_label("", 26, Color.WHITE)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_FILL
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 4)
		row.add_child(label)
		labels.append(label)
		if kind == "life":
			labels.append(icon)
	_status_layer.add_child(panel)
	_stat_rows[uid] = [panel, labels[0], labels[1], labels[2], row.get_child(2)]
	return _stat_rows[uid]


func _process(_delta: float) -> void:
	# Attack and health follow their figures.
	for uid in _stage.uids():
		var unit := _stage.actor(uid)
		var entry := _stat_row(uid)
		var panel: Control = entry[0]
		# Zoomed in (turn start): the feet can leave the stage picture; then the
		# plate would hang over the buttons below, so it hides until they are back.
		var shown := unit != null and not unit.dead and _stage.shows(_stage.screen_center(uid)) \
			and _stage.shows(_stage.screen_center(uid) * 2.0 - _stage.screen_top(uid) - Vector2(0, 2))
		panel.visible = shown
		if shown:
			var snap: Dictionary = unit.snapshot
			(entry[1] as Label).text = str(int(snap.get("effective_attack", 0)))
			(entry[2] as Label).text = str(maxi(int(snap.get("health", 0)), 0))
			# The core: figures show Summe (blue) and Mult (red), the enemy's life is the bar above.
			var kraft_only := bool(snap.get("kraft_only", false))
			if kraft_only:
				for big in [entry[1], entry[2]]:  # the core's key numbers: larger
					(big as Label).add_theme_font_size_override("font_size", 36)
				(entry[1] as Label).add_theme_color_override("font_color", COUNT_BLUE)
				(entry[2] as Label).add_theme_color_override("font_color", COUNT_RED)
				(entry[2] as Label).text = "+%d" % maxi(int(snap.get("health", 0)), 0)
				(entry[3] as Control).visible = false
				var stat_row := (entry[1] as Label).get_parent()
				stat_row.get_child(0).visible = false
			if not _trial.is_empty() and uid == _trial_enemy:
				panel.visible = false
				continue
			panel.reset_size()
			var feet := _stage.screen_center(uid) * 2.0 - _stage.screen_top(uid)
			# Close neighbours: the plate shrinks so plates never overlap.
			var room := INF
			for other in _stage.uids():
				var other_unit := _stage.actor(other)
				if other == uid or other_unit == null or other_unit.dead:
					continue
				room = minf(room, absf(_stage.screen_center(other).x - _stage.screen_center(uid).x))
			# The core's Summe/Mult plates are its key numbers: they stay readable.
			var fit := clampf((room - 6.0) / maxf(panel.size.x, 1.0), 0.85 if bool(unit.snapshot.get("kraft_only", false)) else 0.55, 1.0)
			panel.scale = Vector2(fit, fit)
			panel.position = feet + Vector2(-panel.size.x * fit / 2, 6)
			# Zoomed (specials): a plate whose bottom leaves the stage hides.
			panel.visible = _stage.shows(panel.position + Vector2(panel.size.x * fit / 2, panel.size.y * fit))
	# The status rows follow their figures (which run, jump and die).
	for uid in _status_boxes:
		var box: HBoxContainer = _status_boxes[uid]
		var unit := _stage.actor(uid)
		var shown := unit != null and not unit.dead and box.get_child_count() > 0 \
			and _stage.shows(_stage.screen_center(uid))  # zoomed out of the picture: hidden
		box.visible = shown
		if shown:
			box.reset_size()
			box.position = _stage.screen_top(uid) - Vector2(box.size.x / 2, box.size.y + 10)


# --- Summary ----------------------------------------------------------------------

## Collects who dealt, took, blocked and healed how much.
func _count(event: Dictionary) -> void:
	match String(event["type"]):
		"turn":
			_clash_pair = []
			_salvo_shooters = {}
			_last_trigger = -1
		"clash":
			_clash_pair = [event["player_uid"], event["enemy_uid"]]
		"salvo":
			_salvo_shooters[int(event["side"])] = int(event["shooter"])
			# Who put how much Kraft in: the salvo's damage is shared out by it.
			var shares := {}
			var before := 0
			for step in event["steps"]:
				if step.has("source"):  # the core: what a figure put into the Summe
					if String(step["source"]) == "figure":
						shares[int(step["uid"])] = int(shares.get(int(step["uid"]), 0)) + maxi(int(step["summe"]), 0)
					continue
				shares[int(step["uid"])] = maxi(int(step["kraft"]) - before, 0)
				before = int(step["kraft"])
			_salvo_shares[int(event["side"])] = shares
		"trigger":
			_last_trigger = int(event["uid"])
		"damage":
			var uid := int(event["uid"])
			_add_stat(uid, "taken", int(event["amount"]))
			var dealer := -1
			if event["source"] in ["attack", "pierce"] and not _salvo_shooters.is_empty():
				_share_salvo_damage(_salvo_shares.get(1 if uid in _player_uids() else 0, {}), int(event["amount"]), uid)
			elif event["source"] in ["attack", "pierce"] and _clash_pair.size() == 2:
				dealer = _clash_pair[1] if uid == _clash_pair[0] else _clash_pair[0]
			elif not event["source"] in ["burn", "bleed", "decay"]:
				dealer = _last_trigger
			if dealer >= 0 and dealer != uid:
				_add_stat(dealer, "dealt", int(event["amount"]))
		"shielded":
			_add_stat(int(event["uid"]), "blocked", int(event["amount"]))
		"heal":
			_add_stat(int(event["uid"]), "healed", int(event["amount"]))


func _add_stat(uid: int, key: String, amount: int) -> void:
	if _stats.has(uid):
		_stats[uid][key] += amount


## End of the battle: the result and a small table for your figures.
## "Größter Treffer 240 (Aschkönig) · Kette ×4 · Zweite Lanze ×3".
func _summary_moments() -> String:
	var parts: Array = []
	if int(_best_hit.get("amount", 0)) >= BIG_HIT:
		var who := _stage.actor(int(_best_hit.get("uid", -1)))
		parts.append(tr("UI_SUM_BEST_HIT") % int(_best_hit["amount"]) + (" (%s)" % ContentDb.display_name(who.definition) if who != null else ""))
	if _best_chain >= 2:
		parts.append(tr("UI_CHAIN") % _best_chain)
	for rule in _rule_counts:
		parts.append("%s ×%d" % [ItemText.relic_name(rule), int(_rule_counts[rule])])
	return "  ·  ".join(parts)


func _show_summary(event: Dictionary) -> void:
	if is_instance_valid(_summary):
		_summary.queue_free()
	_banner.text = ""  # the summary names the result
	for leftover in _fx_layer.get_children():  # floating numbers lie above the stage, not above the summary
		if leftover != _special_title and leftover != _special_sub:  # those two are reused
			leftover.queue_free()
	_pause_button.disabled = true
	_step_button.disabled = true
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	_summary = overlay
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.03, 0.06, 0.95)
	style.border_color = Color(Palette.GOLD, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var outcome: int = event["outcome"]
	var title_text := tr("UI_VICTORY") if outcome == BattleSimulator.Outcome.WIN else (tr("UI_DEFEAT_SHORT") if outcome == BattleSimulator.Outcome.LOSS else tr("UI_DRAW_SHORT"))
	var title := _make_label(title_text, 40, Palette.GOLD if outcome != BattleSimulator.Outcome.LOSS else Palette.HEALTH)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if outcome == BattleSimulator.Outcome.DRAW and _options.get("draw_loses", false):  # stake VI
		var lost := _make_label(tr("UI_STAKE_DRAW_LOST"), 18, Palette.HEALTH)
		lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(lost)
	var moments := _summary_moments()
	if moments != "":  # the big moments of the battle (why you won)
		var line := _make_label(moments, 18, Palette.GOLD)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)
	var grid := GridContainer.new()
	var trial := not _trial.is_empty()  # Salven-Prototyp: only the damage matters
	grid.columns = 2 if trial else 5
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	grid.add_child(_make_label("", 18, Palette.MUTED))
	for header in ([["sword", "UI_SUM_DEALT"]] if trial else [["sword", "UI_SUM_DEALT"], ["heart", "UI_SUM_TAKEN"], ["shield", "UI_SUM_BLOCKED"], ["heart", "UI_SUM_HEALED"]]):
		var head := _make_label(tr(header[1]), 18, Palette.MUTED)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	var best_uid := -1
	var uids := _stats.keys()
	uids.sort()
	for uid in uids:
		if _names[uid][1]:
			continue  # only your own figures
		if best_uid < 0 or _stats[uid]["dealt"] > _stats[best_uid]["dealt"]:
			best_uid = uid
	for uid in uids:
		if _names[uid][1]:
			continue
		var stats: Dictionary = _stats[uid]
		var name_label := _make_label(_names[uid][0], 20,
			Palette.GOLD if uid == best_uid else Palette.PARCHMENT)
		grid.add_child(name_label)
		for entry in ([["dealt", Palette.DAMAGE_FLASH]] if trial else [["dealt", Palette.DAMAGE_FLASH], ["taken", Palette.PARCHMENT], ["blocked", Emblem.COLORS["shield"]], ["healed", Palette.SUIT_COLORS["coins"]]]):
			var value := int(stats[entry[0]])
			var cell := _make_label(str(value) if value > 0 else "–", 22, entry[1] if value > 0 else Palette.MUTED)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(cell)
	var button := _make_button(tr("UI_CONTINUE") if not sandbox else tr("UI_NEW_BATTLE"), Vector2(260, 64))
	button.pressed.connect(_on_new_button)
	var button_center := CenterContainer.new()
	button_center.add_child(button)
	column.add_child(button_center)
