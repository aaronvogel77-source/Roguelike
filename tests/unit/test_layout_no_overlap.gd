extends GutTest
## Layout rule: on the main screens no button overlaps another button or a
## card, and every card stays on screen.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _view() -> Node:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	add_child_autofree(holder)
	var view: Control = load("res://scenes/run.tscn").instantiate()
	holder.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _check(view: Node, screen: String) -> void:
	var controls: Array = []
	# A full-screen overlay (wheel, fusion) covers the screen: only its own content counts.
	var root: Node = view
	for node in view.get_tree().get_nodes_in_group("modal"):
		if node is Control and view.is_ancestor_of(node) and (node as Control).is_visible_in_tree() \
				and (node as Control).size.x >= 1200 and not node is DetailPanel:
			root = node
	for node in root.find_children("*", "Control", true, false):
		var c := node as Control
		if c.is_visible_in_tree() and not c.is_queued_for_deletion() and (c is Button or c is UnitCard):
			controls.append(c)
	for i in controls.size():
		var a: Control = controls[i]
		var ra := a.get_global_rect().grow(-2)
		assert_true(Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(2).encloses(a.get_global_rect()),
			"%s: %s on screen (%s)" % [screen, a.name, a.get_global_rect()])
		for j in range(i + 1, controls.size()):
			var b: Control = controls[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			if a is UnitCard and b is UnitCard:
				continue  # card rows are checked by their containers
			var overlap := ra.intersection(b.get_global_rect().grow(-2)).get_area()
			assert_eq(overlap, 0.0, "%s: '%s' overlaps '%s'" % [screen, _label(a), _label(b)])


func _label(c: Control) -> String:
	return (c as Button).text if c is Button else String(c.name)


func test_planning_and_enemy_choice_have_no_overlaps() -> void:
	var hints_on := Hints.enabled
	Hints.enabled = false
	var view := _view()
	view._new_run()
	await wait_frames(4)
	for b in view.find_children("*", "Button", true, false):
		if (b as Button).text == tr("UI_ENTER_REGION") and b.is_visible_in_tree():
			(b as Button).pressed.emit()  # past the region intro
	await wait_frames(4)
	_check(view, "enemy choice")
	view._on_choose_enemy(0)
	await wait_frames(4)
	_check(view, "planning")
	Hints.enabled = hints_on


func _planning_view() -> Node:
	var view := _view()
	view._new_run()
	await wait_frames(4)
	for b in view.find_children("*", "Button", true, false):
		if (b as Button).text == tr("UI_ENTER_REGION") and b.is_visible_in_tree():
			(b as Button).pressed.emit()
	await wait_frames(4)
	view._on_choose_enemy(0)
	await wait_frames(4)
	return view


func test_event_fusion_and_wheel_have_no_overlaps() -> void:
	var hints_on := Hints.enabled
	Hints.enabled = false
	var view: Node = await _planning_view()
	view._debug_event()
	await wait_frames(4)
	_check(view, "event")
	view = await _planning_view()
	view._debug_fusion()
	await wait_frames(4)
	_check(view, "fusion")
	view = await _planning_view()
	view._debug_wheel()
	await wait_frames(4)
	_check(view, "wheel")
	Hints.enabled = hints_on


func test_battle_screen_has_no_overlaps() -> void:
	var hints_on := Hints.enabled
	Hints.enabled = false
	var view: Node = await _planning_view()
	view._start_fight()
	await wait_frames(10)
	_check(view, "battle")
	Hints.enabled = hints_on


func test_info_panel_shows_weapon_blessing_and_extra_places() -> void:
	var db := ContentDb.load_default()
	var panel := DetailPanel.new()
	add_child_autofree(panel)
	var figure := {"uid": 1, "def_id": "coin_squire", "xp": 0}
	panel._fill_items_row(figure, [])
	await wait_frames(1)
	assert_eq(_sockets(panel), 2, "a new figure: weapon + blessing place")
	figure["xp"] = RunState.XP_FOR_LEVEL[2]
	panel._fill_items_row(figure, [])
	await wait_frames(1)
	assert_eq(_sockets(panel), 3, "level III: one extra place")
	var fused := {"uid": 2, "def_id": "coin_squire", "xp": RunState.XP_FOR_LEVEL[2],
		"fusion": {"parts": ["coin_squire", "spark_bearer"], "suits": ["coins", "wands"], "abilities": [], "attack": 3, "health": 3}}
	panel._fill_items_row(fused, [])
	await wait_frames(1)
	assert_eq(_sockets(panel), 4, "level III + fusion stage: two extra places")
	assert_not_null(db)


func _sockets(panel: DetailPanel) -> int:
	var count := 0
	for child in panel._items_row.get_children():
		if child is Panel and not child.is_queued_for_deletion():
			count += 1
	return count
