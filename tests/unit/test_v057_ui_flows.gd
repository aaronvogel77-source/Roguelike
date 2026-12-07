extends GutTest
## v0.57.0 UI flows, driven through the real screens: worn objects open their
## info, merging a higher figure onto a lower one asks first, selling needs no
## confirmation (worn equipment goes to the stash), and the blood moon fusion
## screen marks shared figures and says when a free fusion lapses.

var _db: ContentDb
var _hints_on := true


func before_all() -> void:
	_db = ContentDb.load_default()


func before_each() -> void:
	_hints_on = Hints.enabled
	Hints.enabled = false


func after_each() -> void:
	Hints.enabled = _hints_on


func _planning_view() -> Node:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	add_child_autofree(holder)
	var view: Control = load("res://scenes/run.tscn").instantiate()
	holder.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view._new_run()
	await wait_frames(3)
	view._on_choose_enemy(0)
	await wait_frames(3)
	assert_eq(view._run.stage, RunState.Stage.PLANNING)
	return view


func _visible_nodes(root: Node, type: String) -> Array:
	return root.find_children("*", type, true, false).filter(func(n: Control) -> bool:
		return n.is_visible_in_tree() and not n.is_queued_for_deletion())


func _labels_with(root: Node, text: String) -> Array:
	return _visible_nodes(root, "Label").filter(func(l: Label) -> bool: return l.text == text)


func _buttons_with(root: Node, text: String) -> Array:
	return _visible_nodes(root, "Button").filter(func(b: Button) -> bool: return b.text == text)


func _click(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	control.gui_input.emit(event)


const GEAR := {"base": "blade", "rarity": 1, "affixes": [{"id": "plus_health", "value": 3}], "drawback": {}}


# --- 1. Worn objects open their info ----------------------------------------------------

## The clickable object sockets in the detail panel's object row.
func _sockets(panel: DetailPanel) -> Array:
	return panel._items_row.get_children().filter(func(c: Node) -> bool:
		return c is Panel and not c.is_queued_for_deletion() and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP)


func test_worn_equipment_and_blessing_open_their_info() -> void:
	var view: Node = await _planning_view()
	view._run.row[0]["equipment"] = GEAR.duplicate(true)
	view._run.row[0]["blessing"] = "sun"
	view._show_stage()
	await wait_frames(2)
	view._on_slot_tapped(view._slot_for("row", 0))
	await wait_frames(2)
	var panel: DetailPanel = view._detail_panel
	var figure_title: String = panel._title.text
	var sockets := _sockets(panel)
	assert_eq(sockets.size(), 2, "weapon and blessing sockets are tappable")
	if sockets.size() < 2:
		return
	_click(sockets[0])
	await wait_frames(2)
	var gear_card := ObjectCard.create(_db, {"kind": "equipment", "item": view._run.row[0]["equipment"]})
	assert_eq(panel._title.text, gear_card.title, "the equipment's own info")
	assert_ne(panel._title.text, figure_title)
	assert_true(panel.visible, "the info window is open")
	var shown := panel._visual.find_children("*", "ObjectCard", true, false).filter(func(n: Node) -> bool:
		return not n.is_queued_for_deletion())
	assert_eq(shown.size(), 1, "the object card is shown as the picture")
	gear_card.free()
	# The blessing socket (rebuilt figure view first).
	view._on_slot_tapped(view._slot_for("row", 0))
	await wait_frames(2)
	sockets = _sockets(panel)
	assert_eq(sockets.size(), 2)
	_click(sockets[1])
	await wait_frames(2)
	assert_eq(panel._title.text, ItemText.tarot_name("sun"), "the blessing's own info")


func test_empty_sockets_are_not_clickable() -> void:
	var view: Node = await _planning_view()
	view._run.row[0].erase("equipment")
	view._run.row[0].erase("blessing")
	view._show_stage()
	await wait_frames(2)
	view._on_slot_tapped(view._slot_for("row", 0))
	await wait_frames(2)
	assert_eq(_sockets(view._detail_panel).size(), 0, "nothing worn: no tappable socket")


# --- 2. Merge down asks first -----------------------------------------------------------

func test_merging_a_higher_figure_onto_a_lower_one_asks_first() -> void:
	var view: Node = await _planning_view()
	var def_id: String = view._run.row[0]["def_id"]
	view._run.row[0]["xp"] = RunState.XP_FOR_LEVEL[1]  # level II
	view._run.row[1] = {"uid": 9901, "def_id": def_id, "xp": 0}  # level I
	view._show_stage()
	await wait_frames(2)
	view._move(0, 1)
	await wait_frames(2)
	assert_eq(_labels_with(view, tr("UI_MERGE_DOWN_TITLE")).size(), 1, "the merge-down question is open")
	assert_not_null(view._run.row[0], "not merged before the answer")
	assert_eq(int(view._run.row[1]["xp"]), 0)
	var ok := _buttons_with(view, tr("UI_MERGE_DOWN_OK"))
	assert_eq(ok.size(), 1)
	if ok.is_empty():
		return
	ok[0].pressed.emit()
	await wait_frames(3)
	assert_null(view._run.row[0], "confirmed: merged")
	assert_eq(int(view._run.row[1]["xp"]), RunState.XP_FOR_LEVEL[1] + RunState.XP_PER_DUPLICATE)
	assert_eq(_labels_with(view, tr("UI_MERGE_DOWN_TITLE")).size(), 0, "the question is closed")


func test_merge_down_back_keeps_both_figures() -> void:
	var view: Node = await _planning_view()
	var def_id: String = view._run.row[0]["def_id"]
	view._run.row[0]["xp"] = RunState.XP_FOR_LEVEL[1]
	view._run.row[1] = {"uid": 9902, "def_id": def_id, "xp": 0}
	view._show_stage()
	await wait_frames(2)
	view._move(0, 1)
	await wait_frames(2)
	var back := _buttons_with(view, tr("UI_BACK"))
	assert_gt(back.size(), 0)
	if back.is_empty():
		return
	back[-1].pressed.emit()
	await wait_frames(3)
	assert_not_null(view._run.row[0], "declined: nothing merged")
	assert_eq(int(view._run.row[0]["xp"]), RunState.XP_FOR_LEVEL[1])
	assert_eq(int(view._run.row[1]["xp"]), 0)


func test_merging_up_or_equal_does_not_ask() -> void:
	var view: Node = await _planning_view()
	var def_id: String = view._run.row[0]["def_id"]
	view._run.row[0]["xp"] = 0
	view._run.row[1] = {"uid": 9903, "def_id": def_id, "xp": RunState.XP_FOR_LEVEL[1]}
	view._show_stage()
	await wait_frames(2)
	view._move(0, 1)  # level I onto level II
	await wait_frames(3)
	assert_eq(_labels_with(view, tr("UI_MERGE_DOWN_TITLE")).size(), 0, "no question upwards")
	assert_null(view._run.row[0], "merged right away")
	assert_eq(int(view._run.row[1]["xp"]), RunState.XP_FOR_LEVEL[1] + RunState.XP_PER_DUPLICATE)


# --- 3. Selling -------------------------------------------------------------------------

func test_sell_is_immediate_and_worn_equipment_goes_to_the_stash() -> void:
	var view: Node = await _planning_view()
	view._run.row[0]["xp"] = RunState.XP_FOR_LEVEL[1]  # a levelled figure sells without asking too
	view._run.row[0]["equipment"] = GEAR.duplicate(true)
	view._run.stash.clear()
	view._show_stage()
	await wait_frames(2)
	view._select("row", 0)
	await wait_frames(1)
	var price: int = view._run.sell_price(0)
	var bare: Dictionary = view._run.row[0].duplicate()
	bare.erase("equipment")
	assert_eq(price, view._run.sell_value(bare), "the price leaves out the equipment that goes to the stash")
	assert_eq(view._sell_zone._label.text, tr("UI_SELL_FOR") % price, "sell zone shows sell_price")
	var back_buttons := _buttons_with(view, tr("UI_BACK")).size()
	var gold_before: int = view._run.gold
	view._request_sell(0)
	await wait_frames(3)
	assert_null(view._run.row[0], "sold at once")
	assert_eq(view._run.gold, gold_before + price, "paid exactly the shown price")
	assert_eq(view._run.stash.size(), 1, "worn equipment went to the stash")
	assert_eq(view._run.stash[0]["base"], "blade")
	assert_eq(_buttons_with(view, tr("UI_BACK")).size(), back_buttons, "no confirm dialog opened")


func test_sell_price_includes_equipment_when_the_stash_is_full() -> void:
	var run := RunState.new_run(_db, 4242)
	run.choose_enemy(0)
	run.row[0]["equipment"] = GEAR.duplicate(true)
	for i in RunState.MAX_STASH:
		run.stash.append({"base": "amulet", "rarity": 0, "affixes": [], "drawback": {}})
	var price := run.sell_price(0)
	assert_eq(price, run.sell_value(run.row[0]), "full stash: the equipment is sold with the figure")
	var gold := run.gold
	assert_true(run.sell(0))
	assert_eq(run.gold, gold + price)
	assert_eq(run.stash.size(), RunState.MAX_STASH)


# --- 4. Blood moon fusion screen --------------------------------------------------------

func _fig(def_id: String) -> Dictionary:
	return {"uid": randi(), "def_id": def_id, "xp": 0}


func _blood_moon_run(row: Array) -> RunState:
	var run := RunState.new_run(_db, 11)
	run.choose_enemy(0)
	run.row = row
	run.start_event("blood_moon")
	assert_true(run.resolve_event("blood_fuse"))
	assert_eq(int(run.fusion_offer.get("left", 0)), 2, "blood moon: two free fusions")
	return run


func _fusion_view(run: RunState) -> FusionView:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	add_child_autofree(holder)
	var detail := DetailPanel.new()
	holder.add_child(detail)
	var view := FusionView.create(run, _db, detail)
	holder.add_child(view)
	return view


func test_fusion_screen_marks_pairs_that_share_a_figure() -> void:
	# Ash King fuses with the Mistress of Embers and with the Drowned King.
	var run := _blood_moon_run([_fig("mistress_of_embers"), _fig("ash_king"), _fig("drowned_king"), null, null])
	var view := _fusion_view(run)
	await wait_process_frames(2)
	var shared_text := tr("UI_FUSION_SHARED") % tr(ContentDb.name_key(_db.figures["ash_king"]))
	assert_eq(_labels_with(view, shared_text).size(), 2, "both pairs carry the shared-figure note")


func test_fusion_screen_has_no_shared_note_for_separate_pairs() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), _fig("clear_blade"), _fig("the_judge"), null])
	var view := _fusion_view(run)
	await wait_process_frames(2)
	var marked := _visible_nodes(view, "Label").filter(func(l: Label) -> bool:
		return l.text.begins_with(tr("UI_FUSION_SHARED").split("%s")[0]))
	assert_eq(marked.size(), 0, "separate pairs: no note")


func test_finished_text_says_the_free_fusion_lapsed() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), null, null, null])
	var view := _fusion_view(run)
	await wait_process_frames(2)
	watch_signals(view)
	var fuse := _visible_nodes(view, "Button").filter(func(b: Button) -> bool:
		return b.text == tr("UI_FUSE_FREE"))
	assert_eq(fuse.size(), 1)
	if fuse.is_empty():
		return
	fuse[0].pressed.emit()
	assert_true(run.fusion_offer.is_empty(), "nothing left to fuse: the offer ended")
	assert_signal_emitted(view, "finished")
	var params: Array = get_signal_parameters(view, "finished")
	assert_string_contains(String(params[1]), tr("UI_FUSION_FREE_LAPSED") % 1)


func test_finished_text_has_no_lapse_hint_when_the_offer_stays_open() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), _fig("clear_blade"), _fig("the_judge"), null])
	var view := _fusion_view(run)
	await wait_process_frames(2)
	watch_signals(view)
	var fuse := _visible_nodes(view, "Button").filter(func(b: Button) -> bool:
		return b.text == tr("UI_FUSE_FREE"))
	assert_eq(fuse.size(), 2)
	if fuse.is_empty():
		return
	fuse[0].pressed.emit()
	assert_false(run.fusion_offer.is_empty(), "the second fusion is still open")
	var params: Array = get_signal_parameters(view, "finished")
	var lapsed_start := tr("UI_FUSION_FREE_LAPSED").split("%d")[1].strip_edges()
	assert_false(String(params[1]).contains(lapsed_start), "no lapse hint while fusions remain")
