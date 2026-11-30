extends GutTest
## Paket B: growing relics count what the team does in battle (burn, kills,
## sold figures, ...) and get stronger step by step; multiplier relics let
## builds escalate.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _run() -> RunState:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	return run


func test_simulator_counts_player_burn_and_kills() -> void:
	var spark: Dictionary = _db.figures["spark_bearer"]
	var enemy := {"id": "dummy", "name_key": "X", "attack": 1, "health": 2, "rank": "page", "suit": "coins"}
	var result := BattleSimulator.simulate([{"def": spark, "level": 1}], [{"def": enemy, "level": 1}], 0)
	assert_true(result.has("stats"))
	assert_gt(int(result["stats"]["kills"]), 0, "the enemy was defeated")


func test_growth_steps_follow_the_counter() -> void:
	var run := _run()
	run.relics = ["bone_counter"]
	run._grow("kills", 7)
	assert_eq(run.growth_steps("bone_counter"), 1, "4 kills per step")
	run._grow("kills", 1)
	assert_eq(run.growth_steps("bone_counter"), 2)
	assert_eq(run.growth_steps("war_chest"), 0)


func test_only_owned_relics_grow() -> void:
	var run := _run()
	run.relics = []
	run._grow("kills", 40)
	assert_eq(run.relic_growth, {})


func test_battle_result_feeds_growth_and_reports_it() -> void:
	var run := _run()
	run.relics = ["ember_collector"]
	run.apply_battle_result({"victory": true, "gold_after": run.gold, "stats": {"burn": 25, "kills": 2}})
	assert_eq(run.growth_steps("ember_collector"), 2)
	assert_eq(run.last_income.get("grown", {}), {"ember_collector": 2})


func test_selling_grows_the_book_of_the_dead() -> void:
	var run := _run()
	run.relics = ["book_of_dead"]
	run.row[1] = {"uid": 77, "def_id": "coin_squire", "xp": 0}
	assert_true(run.sell(1))
	assert_eq(run.growth_steps("book_of_dead"), 1)
	var team := run.player_battle_team()
	assert_gt(int(team[0]["bonus_attack"]), 0, "every figure gets +1 attack")


func test_growth_survives_save_and_load() -> void:
	var run := _run()
	run.relics = ["wellspring"]
	run._grow("heal", 23)
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.growth_steps("wellspring"), 2)


func test_fools_mask_doubles_front_damage_and_halves_health() -> void:
	var run := _run()
	var before: Dictionary = run.player_battle_team()[0]
	run.relics = ["fools_mask"]
	run.relic_meta["fools_mask"] = {"rarity": 0, "since": run.act}
	var after: Dictionary = run.player_battle_team()[0]
	assert_almost_eq(float(after["pct_attack"]), 1.0, 0.001, "+100 % attack (×2)")
	var full := int(before["def"]["health"]) + int(before["bonus_health"])
	assert_eq(int(after["def"]["health"]) + int(after["bonus_health"]), full - full / 2)


func test_crown_jewel_scales_with_relic_count() -> void:
	var run := _run()
	run.relics = ["crown_jewel", "war_chest", "beggars_bowl"]
	run.relic_meta["crown_jewel"] = {"rarity": 0, "since": run.act}
	var entry: Dictionary = run.player_battle_team()[0]
	assert_gte(float(entry["pct_attack"]), TeamBuilder.CROWN_JEWEL_STEP * 3 - 0.001)


func test_sold_relic_loses_its_growth() -> void:
	var run := _run()
	run.relics = ["misers_purse"]
	run._grow("interest", 8)
	assert_true(run.sell_relic(0))
	assert_false(run.relic_growth.has("misers_purse"))
