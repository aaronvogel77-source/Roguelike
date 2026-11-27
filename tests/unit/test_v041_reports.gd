extends GutTest
## Player reports v0.41.0: the second step of a chained fusion (blood moon)
## could not be confirmed, and the status icons of the battle stage left their
## figures during special scenes (camera zoom), e.g. when the Ash King passes
## a burn stack on.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(def_id: String) -> Dictionary:
	return {"uid": randi(), "def_id": def_id, "xp": 0}


func _buttons(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return not b.is_queued_for_deletion() and not b.flat and not b.toggle_mode)


# --- Chained fusion ------------------------------------------------------------------

## Second blood moon step (fusion + figure, 3 abilities to choose from, long
## texts, text scale 1.3 / 1.5): "Fusionieren" and "Fertig" stay on a 720 px
## screen. Before, the centered column grew to 774 / 814 px and pushed both
## buttons below the screen edge; the first step (no choice) still fitted.
func test_second_chained_fusion_keeps_its_buttons_on_screen() -> void:
	var old_scale := UiText.scale
	Hints._load()
	var hints_on := Hints.enabled
	Hints.enabled = false  # the first-time note is not part of the layout
	for scale in [1.3, 1.5]:
		var run := RunState.new_run(_db, 7)
		run.choose_enemy(0)
		run.row = [_fig("ash_king"), _fig("golden_scales"), _fig("ace_of_cups"), _fig("clear_blade"), null]
		run.fusion_offer = {"source": "blood_moon", "left": 2, "total": 2}
		assert_true(run.fuse(0, 1), "first step")
		var holder := Control.new()
		holder.size = Vector2(1280, 720)
		add_child_autofree(holder)
		var detail := DetailPanel.new()
		holder.add_child(detail)
		var view := FusionView.create(run, _db, detail)
		holder.add_child(view)
		await wait_frames(1)
		view._on_card(0)
		await wait_frames(1)
		view._on_card(2)
		await wait_frames(1)
		UiText.scale = scale
		for node in view.find_children("*", "Control", true, false):
			UiText._apply(node)
		await wait_frames(3)
		var buttons := _buttons(view)
		assert_eq(buttons.size(), 2, "fuse + done")
		for button: Button in buttons:
			var rect := button.get_global_rect()
			assert_true(rect.position.y >= 0.0 and rect.end.y <= 720.0,
				"scale %.1f: '%s' on screen (%s)" % [scale, button.text, rect])
	UiText.scale = old_scale
	Hints.enabled = hints_on


# --- Status icons during special scenes ------------------------------------------------

func _start_event() -> Dictionary:
	var result := BattleSimulator.simulate([{"def": _db.figures["ash_king"], "level": 1}],
		[{"def": _db.enemies[_db.enemies.keys()[0]], "level": 1}], 0)
	return result["events"][0]


func test_stage_screen_points_follow_the_camera_zoom() -> void:
	var stage := BattleStage.new()
	stage.size = Vector2(1200, 520)
	add_child_autofree(stage)
	stage.setup(_start_event(), _db)
	await wait_frames(2)
	var uid: int = stage.uids()[1]
	var flat := stage.screen_top(uid)
	# Special scene: the camera closes in on the player's figure.
	var focus := stage.actor(stage.uids()[0]).center()
	stage._camera.zoom = Vector2(1.45, 1.45)
	stage._camera.position = focus
	var zoomed := stage.screen_top(uid)
	var scale := stage.pixel_scale()
	var offset := (stage._display.size - Vector2(BattleStage.VIEW) * scale) / 2.0
	var expected: Vector2 = stage._display.global_position + offset \
		+ ((stage.actor(uid).top() - focus) * 1.45 + Vector2(BattleStage.VIEW) / 2.0) * scale
	assert_almost_eq(zoomed.x, expected.x, 0.5, "x as the zoomed picture shows it")
	assert_almost_eq(zoomed.y, expected.y, 0.5, "y as the zoomed picture shows it")
	assert_gt(zoomed.distance_to(flat), 10.0, "the zoom moves the figure on screen")
	assert_false(stage.shows(stage._display.global_position + offset - Vector2(5, 5)), "outside the picture")


func test_status_icons_stay_above_their_figure_during_a_special_scene() -> void:
	var view: Control = load("res://scenes/battle.tscn").instantiate()
	view.sandbox = false
	add_child_autofree(view)
	await wait_frames(2)
	view._show_start_state(_start_event())
	var stage: BattleStage = view._stage
	var uid: int = stage.uids()[1]
	var snapshot: Dictionary = stage.actor(uid).snapshot.duplicate(true)
	snapshot["statuses"] = {"burn": 4, "bleed": 2}
	stage.actor(uid).apply_snapshot(snapshot)
	view._refresh_status(uid)
	stage._camera.zoom = Vector2(1.3, 1.3)
	stage._camera.position = stage.actor(stage.uids()[0]).center()
	await wait_frames(3)
	var box: Control = view._status_boxes[uid]
	if box.visible:
		var anchor: Vector2 = box.position + Vector2(box.size.x / 2, box.size.y + 10)
		assert_almost_eq(anchor.distance_to(stage.screen_top(uid)), 0.0, 1.0, "icons above the zoomed figure")
	else:
		assert_false(stage.shows(stage.screen_center(uid)), "only hidden when zoomed out of the picture")
	var shown := 0
	for chip in box.get_children():
		if not chip.is_queued_for_deletion():
			shown += 1
	assert_eq(shown, 2, "burn and bleed chips from the snapshot")
