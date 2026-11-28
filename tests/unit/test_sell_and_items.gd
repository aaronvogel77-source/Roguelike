extends GutTest
## Feedback v0.41: sell value grows with level, fusion stage and objects;
## equipment can be taken off and sold; tarot cards can be sold; copies of a
## fusion's main figure level the fusion.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _run() -> RunState:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	return run


func _equipment(run: RunState) -> Dictionary:
	var item: Dictionary = {"base": "blade", "rarity": 2, "affixes": [], "drawback": {}}
	return item


func test_sell_value_counts_objects() -> void:
	var run := _run()
	var plain := {"uid": 1, "def_id": "the_judge", "xp": 0}
	var base := run.sell_value(plain)
	var dressed := plain.duplicate(true)
	dressed["blessing"] = "star"
	dressed["strength"] = 1
	assert_eq(run.sell_value(dressed), base + 2 * RunState.TAROT_VALUE / 2)
	dressed["equipment"] = _equipment(run)
	assert_eq(run.sell_value(dressed), base + 4 + Items.equipment_price(_db, dressed["equipment"]) / 2)


func test_unequip_and_sell_equipment() -> void:
	var run := _run()
	run.stash = []
	run.row[0]["equipment"] = _equipment(run)
	assert_true(run.unequip(0))
	assert_false(run.row[0].has("equipment"))
	assert_eq(run.stash.size(), 1)
	assert_true(run.equip_from_stash(0, 0))
	var before := run.gold
	assert_true(run.sell_equipment(0))
	assert_false(run.row[0].has("equipment"))
	assert_eq(run.gold, before + Items.equipment_price(_db, _equipment(run)) / 2)


func test_three_tarots_and_selling() -> void:
	var run := _run()
	assert_eq(RunState.MAX_TAROTS, 3)
	run.tarots = ["star", "sun", "strength"]
	var before := run.gold
	assert_true(run.sell_tarot(1))
	assert_eq(run.tarots, ["star", "strength"])
	assert_eq(run.gold, before + RunState.TAROT_VALUE / 2)


func test_copy_levels_a_fusion() -> void:
	var run := _run()
	run.row = [{"uid": 1, "def_id": "king_midas", "xp": 0}, {"uid": 2, "def_id": "golden_scales", "xp": 0}, null]
	run.fusion_offer = {"source": "boss", "left": 1, "total": 1}
	assert_true(run.fuse(0, 1))
	assert_eq(run.row[0]["def_id"], "midas_scales")
	assert_true(run.can_merge_into(run.row[0], "king_midas"), "copies of a part level the fusion")
	assert_false(run.can_merge_into(run.row[0], "executioner"))
	run.gold = 50
	run.shop[0] = "king_midas"
	assert_true(run.buy(0, 0))
	assert_eq(run.row[0]["def_id"], "midas_scales")
	assert_gt(int(run.row[0]["xp"]), 0)
