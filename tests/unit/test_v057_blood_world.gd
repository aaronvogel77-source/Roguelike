extends GutTest
## Owner reports 06.12.: the blood moon allowed only one of its two fusions,
## and the tarot card "Die Welt" did not work on the hero.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(def_id: String) -> Dictionary:
	return {"uid": randi(), "def_id": def_id, "xp": 0}


## A real blood moon event (seed 11) with the given row, its option taken.
func _blood_moon_run(row: Array) -> RunState:
	var run := RunState.new_run(_db, 11)
	run.choose_enemy(0)
	run.row = row
	run.start_event("blood_moon")
	assert_true(run.resolve_event("blood_fuse"))
	return run


# --- Blood moon ------------------------------------------------------------------------

func test_blood_moon_fuses_two_separate_pairs() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), _fig("clear_blade"), _fig("the_judge"), null])
	assert_true(run.fuse(0, 1), "first fusion")
	assert_false(run.fusion_offer.is_empty(), "the second fusion is still open")
	assert_eq(run.fusion_cost(Fusion.preview(run, 2, 3)), 0, "the second one is free too")
	assert_true(run.fuse(2, 3), "second fusion")
	assert_eq(run.row[0]["def_id"], "spark_fury")
	assert_eq(run.row[2]["def_id"], "verdict_knight")
	assert_true(run.fusion_offer.is_empty(), "nothing left to fuse: the offer ends")
	assert_eq(run.event["result"], "fused")


func test_blood_moon_fuses_a_path_in_two_steps() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), _fig("mistress_of_embers"), null, null])
	assert_true(run.fuse(0, 1))
	assert_true(run.fuse(0, 2), "intermediate + third figure, free")
	assert_eq(run.row[0]["def_id"], "inferno_mistress")


func _fuse_buttons(view: Node) -> Array:
	return view.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
		return not b.is_queued_for_deletion() and b.get_parent() is HBoxContainer \
			and b.get_parent().get_parent() is PanelContainer)


## The fusion screen after the first blood moon fusion still offers the second.
func test_blood_moon_screen_offers_the_second_fusion() -> void:
	var run := _blood_moon_run([_fig("spark_bearer"), _fig("enraged_one"), _fig("clear_blade"), _fig("the_judge"), null])
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	add_child_autofree(holder)
	var detail := DetailPanel.new()
	holder.add_child(detail)
	var view := FusionView.create(run, _db, detail)
	holder.add_child(view)
	await wait_process_frames(2)
	var buttons := _fuse_buttons(view)
	assert_eq(buttons.size(), 2, "two fusions offered")
	buttons[0].pressed.emit()
	assert_false(run.fusion_offer.is_empty())
	var second := FusionView.create(run, _db, detail)  # run_view rebuilds the screen like this
	holder.add_child(second)
	await wait_process_frames(2)
	var left := _fuse_buttons(second)
	assert_eq(left.size(), 1, "the other pair is still offered")
	assert_false(left[0].disabled, "and can be fused")


# --- The World on the hero -------------------------------------------------------------

func _hero_run() -> RunState:
	var run := RunState.new_run(_db, 11, MetaState.new().run_options(_db, "usurer"))
	run.choose_enemy(0)
	run.stage = RunState.Stage.PLANNING
	assert_false(run.hero.is_empty())
	return run


func test_the_world_gives_the_hero_one_more_place() -> void:
	var run := _hero_run()
	var gear: Dictionary = run.object_holder(RunState.HERO_SLOT)
	var places := RunState.slots_for(gear)
	run.add_tarot("world")
	assert_true(run.use_tarot(run.tarots.find("world"), RunState.HERO_SLOT), "the World works on the hero")
	assert_eq(RunState.slots_for(run.hero["gear"]), places + 1)
	assert_false("world" in run.tarots, "used up")
	run.add_tarot("world")
	assert_false(run.use_tarot(run.tarots.find("world"), RunState.HERO_SLOT), "once per hero, like per figure")


func test_the_hero_uses_the_world_place_for_a_second_strength() -> void:
	var run := _hero_run()
	for i in 2:
		run.add_tarot("strength")
	assert_true(run.use_tarot(0, RunState.HERO_SLOT))
	assert_false(run.use_tarot(0, RunState.HERO_SLOT), "one card place without the World")
	run.add_tarot("world")
	assert_true(run.use_tarot(run.tarots.find("world"), RunState.HERO_SLOT))
	assert_true(run.use_tarot(run.tarots.find("strength"), RunState.HERO_SLOT), "the World's place takes it")
