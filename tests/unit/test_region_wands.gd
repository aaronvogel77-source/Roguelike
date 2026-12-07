extends GutTest
## Second region (Glutmark / wands): region order per run, enemy pool by
## region, ability blessing, boss rules.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func test_regions_two_antes_each_in_random_order() -> void:
	var firsts := {}
	for seed_value in 30:
		var run := RunState.new_run(_db, seed_value)
		assert_eq(run.region_order.size(), RunState.ACTS)
		assert_eq(run.region_order[0], run.region)
		assert_eq(run.region_order[0], run.region_order[1], "two antes per region")
		assert_ne(run.region_order[1], run.region_order[2], "then another region")
		assert_ne(run.region_order[3], run.region_order[4], "and a third one")
		assert_eq(run.region_order.slice(0, 2), run.region_order.slice(6, 8), "A A B B C C A A")
		firsts[run.region] = true
	assert_eq(firsts.size(), 3, "every region can come first")


func test_guided_run_starts_in_the_coins() -> void:
	for seed_value in 10:
		var run := RunState.new_run(_db, seed_value, {"coins_first": true})
		assert_eq(run.region, "coins")


func test_enemy_bands_use_their_region_only() -> void:
	var rng := RandomNumberGenerator.new()
	for region in ["coins", "wands"]:
		for act in [1, 2]:
			for fight in 3:
				rng.seed = act * 10 + fight
				for option in EnemyGenerator.options(_db, region, act, fight, rng):
					for unit in option["team"]:
						assert_eq(_db.enemies[unit["def_id"]].get("region", "coins"), region, unit["def_id"])


func test_act_change_switches_the_region_and_survives_saving() -> void:
	var run := RunState.new_run(_db, 5)
	run.act = 2
	run._enter_act_region()
	assert_eq(run.region, run.region_order[1])
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.region_order, run.region_order)
	assert_eq(loaded.region, run.region)


func test_wands_blessing_burns_the_front_enemy() -> void:
	var run := RunState.new_run(_db, 3)
	run.region = "wands"
	run.row = [{"uid": 1, "def_id": "spark_bearer", "xp": 0}, {"uid": 2, "def_id": "coin_squire", "xp": 0}, null]
	var team := run.player_battle_team()
	var blessed: Array = team.filter(func(e: Dictionary) -> bool:
		return e["abilities"].any(func(a: Dictionary) -> bool: return a.get("blessing", false)))
	assert_eq(blessed.size(), 1, "only the wand figure")
	var enemy := [{"def": {"id": "dummy", "attack": 0, "health": 30}, "level": 1}]
	var result := BattleSimulator.simulate(team, enemy, 0, run.battle_options())
	var burned := false
	for event in result["events"]:
		if event["type"] == "update" and event["unit"]["uid"] > team.size() and int(event["unit"]["statuses"].get("burn", 0)) > 0:
			burned = true
	assert_true(burned, "the enemy burns at battle start")


func test_burning_floor_and_melting_shields() -> void:
	var player := [{"def": {"id": "p", "attack": 0, "health": 50}, "level": 1}]
	var enemy := [{"def": {"id": "e", "attack": 0, "health": 50}, "level": 1}]
	var floor_result := BattleSimulator.simulate(player, enemy, 0, {"burning_floor": true})
	var burns: Array = floor_result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and e["source"] == "burn")
	assert_true(burns.any(func(e: Dictionary) -> bool: return e["uid"] == 1), "player front burns")
	assert_true(burns.any(func(e: Dictionary) -> bool: return e["uid"] == 2), "enemy front burns")
	var shielded := [{"def": {"id": "p", "attack": 0, "health": 50}, "level": 1, "abilities": [
		{"trigger": "battle_start", "target": "self", "effect": "gain_shield", "values": [8, 8, 8]}]}]
	var melt := BattleSimulator.simulate(shielded, enemy, 0, {"melting_shields": true})
	var shields: Array = []
	for event in melt["events"]:
		if event["type"] == "update" and event["unit"]["uid"] == 1:
			shields.append(int(event["unit"]["statuses"].get("shield", 0)))
	assert_has(shields, 4, "8 shields halve to 4")
	assert_has(shields, 2, "then to 2")


func test_every_region_has_a_boss_for_each_ante() -> void:
	for region in _db.regions.keys():
		for ante in range(1, RunState.ACTS + 1):
			assert_false(_db.bosses_for(region, EnemyGenerator.boss_tier(ante)).is_empty(), "%s ante %d" % [region, ante])


func test_late_antes_scale_enemy_stats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var early: Array = EnemyGenerator.options(_db, "coins", 2, 1, rng)
	rng.seed = 4
	var late: Array = EnemyGenerator.options(_db, "coins", 6, 1, rng)
	assert_false(early[0]["team"][0].has("scale"), "ante 2: no factor")
	var scale: Array = late[0]["team"][0]["scale"]
	assert_almost_eq(float(scale[1]), pow(EnemyGenerator.ANTE_HEALTH, 4) * pow(EnemyGenerator.LATE_GROWTH.y, 6 - EnemyGenerator.LATE_FROM), 0.001, "ante 6: late steps from ante 4")
	var unit: Dictionary = late[0]["team"][0]
	var definition: Dictionary = EnemyGenerator.unit_def(_db, unit)
	assert_gt(int(definition["health"]), int(_db.enemies[unit["def_id"]]["health"]))
	rng.seed = 9
	var boss: Dictionary = EnemyGenerator.options(_db, "wands", 3, 2, rng)[0]
	assert_eq(boss["boss_id"], "pyre_abbot", "ante 3: act-1 type again")
	var boss_unit: Dictionary = boss["team"][0]
	assert_almost_eq(float(boss_unit["scale"][1]), EnemyGenerator.ANTE_HEALTH * EnemyGenerator.AWAKENED.y, 0.001, "awakened")


func test_level_three_does_not_merge_and_crown_choice() -> void:
	var run := RunState.new_run(_db, 2)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": RunState.XP_FOR_LEVEL[2]}, null, null]
	assert_false(run.can_merge_into(run.row[0], "coin_squire"), "level III: no more merging (no wasted copies)")
	run.row.resize(RunState.MAX_SLOTS)
	run.crown_offer = true
	assert_true(run.take_crown("relic"))
	assert_eq(run.relic_slots, RunState.CROWN_MAX_RELICS)
	run.crown_offer = true
	assert_false(run.take_crown("relic"), "relic places capped")
	assert_true(run.take_crown("slot"))
	assert_eq(run.slot_count(), RunState.CROWN_MAX_SLOTS)
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.relic_slots, RunState.CROWN_MAX_RELICS)


func test_glut_cap_grows_with_the_ante() -> void:
	assert_eq(MetaState.glut_cap(3), 12)
	assert_eq(MetaState.glut_cap(8), 22)
	assert_eq(MetaState.glut_cap(20), 30)


func test_final_ante_brings_the_tower_with_two_phases() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var option: Dictionary = EnemyGenerator.options(_db, "coins", EnemyGenerator.FINAL_ANTE, 2, rng)[0]
	assert_eq(option["boss_id"], "the_tower")
	assert_false(option["team"][0].has("scale"), "the final boss keeps its own values")
	var tower: Dictionary = _db.enemies["boss_the_tower"].duplicate(true)
	tower["health"] = 5  # phase 1 falls fast
	var hitter := {"def": {"id": "h", "attack": 30, "health": 400}, "level": 1}
	var result := BattleSimulator.simulate([hitter], [{"def": tower, "level": 1}], 0)
	var phases: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "phase")
	assert_eq(phases.size(), 1, "the tower rises once in its second form")
	var collapse: Array = result["events"].filter(func(e: Dictionary) -> bool:
		return e["type"] == "damage" and e["uid"] == 1 and int(e["amount"]) == 10)
	assert_false(collapse.is_empty(), "the collapse hits the player")


func test_endless_mode_after_the_final() -> void:
	var run := RunState.new_run(_db, 8)
	run.act = RunState.ACTS + 1
	run.stage = RunState.Stage.WON
	assert_true(run.continue_endless())
	assert_true(run.endless)
	assert_has(RunState.OMENS, run.omen)
	assert_eq(run.stage, RunState.Stage.REWARD)
	assert_ne(run.region, "", "a region for the endless ante")
	var options := run.battle_options()
	assert_true(options.get(run.omen, false), "the omen holds")
	assert_lt(int(options["decay_start"]), BattleSimulator.DECAY_START_TURN, "the darkness comes earlier")
	assert_gt(EnemyGenerator.ante_scale(10).y, EnemyGenerator.ante_scale(8).y * 2.0, "endless antes climb steeply")
	assert_true(EnemyGenerator.is_final_ante(12), "the tower returns every 4 antes")
	var meta := MetaState.new()
	run.souls = 40
	run.act = 11
	var first := meta.finish_endless(run)
	assert_eq(meta.best_ante, 11)
	assert_lte(int(first["glut"]), MetaState.glut_cap(11) + MetaState.WIN_GLUT + MetaState.ENDLESS_GLUT_PER_ANTE * (11 - RunState.ACTS))


func test_enemy_abilities_grow_with_the_ante() -> void:
	assert_eq(EnemyGenerator.ability_scale(2), 1.0)
	assert_almost_eq(EnemyGenerator.ability_scale(5), 1.3, 0.001)
	assert_gt(EnemyGenerator.ability_scale(10), EnemyGenerator.ability_scale(8) * 1.5, "endless: +25 % per ante")
	var unit := {"def_id": "pyre_preacher", "level": 1, "scale": [1.0, 1.0, 2.0]}
	var base: Dictionary = _db.enemies["pyre_preacher"]
	var scaled := EnemyGenerator.unit_def(_db, unit)
	if String(base["ability"]["effect"]) in EnemyGenerator.SCALING_EFFECTS:
		assert_gt(int(scaled["ability"]["values"][0]), int(base["ability"]["values"][0]), "burn doubles")
	assert_eq(int(base["ability"]["values"][0]), int(_db.enemies["pyre_preacher"]["ability"]["values"][0]), "the database stays untouched")


func test_endless_unlocks_levels_four_and_five() -> void:
	var run := RunState.new_run(_db, 2)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": RunState.XP_FOR_LEVEL[2]}, null, null]
	assert_false(run.can_merge_into(run.row[0], "coin_squire"), "normal run: III is the top")
	run.endless = true
	assert_true(run.can_merge_into(run.row[0], "coin_squire"), "endless: III goes on to IV")
	assert_eq(RunState.level_for_xp(RunState.XP_FOR_LEVEL[3]), 4)
	assert_eq(RunState.level_for_xp(RunState.XP_FOR_LEVEL[4] + 50), 5)
	var def: Dictionary = _db.figures["coin_squire"]
	var three := BattleUnit.from_definition(def, BattleSimulator.PLAYER, 1, 3)
	var five := BattleUnit.from_definition(def, BattleSimulator.PLAYER, 2, 5)
	assert_gt(five.max_health, three.max_health + 2, "level V: clearly more than +2")
	var ability: Dictionary = def["ability"]
	assert_gt(five.level_value(ability), three.level_value(ability), "the ability keeps growing")


func test_endless_boss_offers_lasting_blessings() -> void:
	var run := RunState.new_run(_db, 6)
	run.endless = true
	run._roll_ante_blessings()
	assert_eq(run.blessing_offer.size(), 3)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, null, null]
	var before: Dictionary = run.player_battle_team()[0]
	var health_before := int(before["bonus_health"])
	run.blessing_offer = ["vigor", "fury", "tithe"]
	assert_true(run.take_ante_blessing("vigor"))
	assert_true(run.blessing_offer.is_empty())
	var after: Dictionary = run.player_battle_team()[0]
	assert_gt(int(after["bonus_health"]), health_before, "vigor: more health")
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.ante_blessings, ["vigor"], "saved with the run")


func test_endless_shop_offers_growing_relics() -> void:
	var run := RunState.new_run(_db, 8)
	run.endless = true
	run.act = RunState.ACTS + 3
	run._roll_shop()
	assert_eq(run.packs[run.packs.size() - 1]["type"], "endless_relic")
	var rng := RandomNumberGenerator.new()
	var contents := Items.pack_contents(_db, run.packs[run.packs.size() - 1], run.act, rng, run.relics)
	assert_eq(contents.size(), 3)
	assert_has(["abyss_crown", "eternal_engine", "void_ward", "abyss_maw", "abyss_veil", "abyss_choir",
		"abyss_pyre", "abyss_moon", "abyss_spring", "abyss_hoard", "abyss_reaper"], contents[0]["id"])
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, null, null]
	run.relics.append("abyss_crown")
	run.relic_meta["abyss_crown"] = {"rarity": 0, "since": run.act}
	assert_almost_eq(float(run.player_battle_team()[0]["pct_attack"]), 0.18, 0.001, "+6 % per endless ante (3 antes)")
	var normal := RunState.new_run(_db, 8)
	normal._roll_shop()
	assert_false(normal.packs.any(func(p: Dictionary) -> bool: return p["type"] == "endless_relic"), "not in a normal run")
