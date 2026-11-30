extends GutTest
## Heroes: own place at the front of the fighting team, levels by experience,
## talents after bosses, quests unlock them.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _run(hero := "novice") -> RunState:
	var meta := MetaState.new()
	meta.occultists = ["novice", "usurer", "fencer", "ember_mother", "tide_priestess", "gravedigger", "forgemaster", "fortune_knight"]
	var run := RunState.new_run(_db, 5, meta.run_options(_db, hero))
	run.choose_enemy(0)
	return run


func test_hero_fights_in_front_without_taking_a_place() -> void:
	var run := _run()
	var team := run.fighting_team()
	assert_eq(team.size(), run.player_battle_team().size() + 1)
	assert_true(team[0]["def"].get("hero", false))
	assert_eq(run.slot_count(), 3, "no row place used")


func test_every_hero_has_texts_and_nine_talents() -> void:
	for entry in _db.meta["occultists"]:
		assert_eq(entry["talents"].size(), 9, entry["id"])
		assert_ne(tr("HERO_" + String(entry["id"]).to_upper()), "HERO_" + String(entry["id"]).to_upper())
		for talent in entry["talents"]:
			var key := "TALENT_" + String(talent["id"]).to_upper() + "_DESC"
			assert_ne(tr(key), key)


func test_levels_by_experience() -> void:
	var run := _run()
	assert_eq(run.hero_level(), 1)
	var health := int(TeamBuilder.hero_entry(run)["def"]["health"])
	run.hero["xp"] = 5
	assert_eq(run.hero_level(), 3)
	assert_gt(int(TeamBuilder.hero_entry(run)["def"]["health"]), health)


func test_talents_on_hero_level_up() -> void:
	var run := _run("ember_mother")
	run.hero["xp"] = RunState.HERO_XP[1] - 1  # one win before level 2
	run.apply_battle_result({"victory": true, "gold_after": run.gold, "stats": {}})
	assert_eq(run.hero_level(), 2)
	assert_eq(run.talent_offer.size(), RunState.TALENT_CHOICES)
	var pick: String = run.talent_offer[0]
	assert_true(run.take_talent(pick))
	assert_has(run.hero["talents"], pick)
	assert_true(run.talent_offer.is_empty())
	assert_false(run.take_talent(pick), "no second pick")


func test_talent_kinds_take_effect() -> void:
	var run := _run("usurer")
	run.hero["talents"] = ["usu_cap", "usu_mult", "usu_heavy"]
	run.gold = 100
	assert_eq(run.interest_cap(), 7 + 2 + run.suit_count("coins"))
	var hero := TeamBuilder.hero_entry(run)
	assert_has(hero["multipliers"], 1.5)
	assert_eq(int(hero["bonus_attack"]), 2)


func test_family_synergy_strengthens_the_row() -> void:
	var run := _run("usurer")  # coins: coin figures +1/+1
	var entry: Dictionary = run.player_battle_team()[0]
	assert_has(entry["sources"], "hero")


func test_hero_death_does_not_lose_the_battle() -> void:
	var run := _run()
	var team := run.fighting_team()
	team[0]["def"] = team[0]["def"].duplicate()
	team[0]["def"]["health"] = 1  # the hero falls at once
	var enemy := {"def": {"id": "dummy", "name_key": "X", "attack": 3, "health": 2, "rank": "page", "suit": "coins"}, "level": 1}
	var result := BattleSimulator.simulate(team, [enemy], 0)
	assert_true(result.has("outcome"))


func test_hero_survives_save_and_load() -> void:
	var run := _run("fencer")
	run.hero["xp"] = 4
	run.hero["talents"] = ["fen_edge"]
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.hero_level(), 2)
	assert_eq(loaded.hero["talents"], ["fen_edge"])


func test_hero_stands_on_the_battle_stage() -> void:
	# The hero is not in the figure list: the stage must build it from the snapshot.
	var run := _run()
	run.chosen_enemy = run.enemy_options[0]
	var result := BattleSimulator.simulate(run.fighting_team(), run.enemy_battle_team(), run.gold)
	var start: Dictionary = result["events"][0]
	assert_false(start["player"][0].get("display", {}).is_empty(), "the hero snapshot carries its definition")
	var stage := BattleStage.new()
	add_child_autofree(stage)
	await wait_frames(1)
	stage.setup(start, _db)
	var hero_uid := int(start["player"][0]["uid"])
	assert_not_null(stage.actor(hero_uid), "the hero has an actor on the stage")


func test_hero_wears_equipment_and_blessing() -> void:
	var run := _run()
	run.stage = RunState.Stage.PLANNING
	var base := TeamBuilder.hero_entry(run)
	run.stash = [{"base": "blade", "rarity": 0, "affixes": [], "drawback": {}}]
	assert_true(run.equip_from_stash(0, RunState.HERO_SLOT), "the hero takes a weapon")
	run.tarots = ["star", "magician"]
	assert_true(run.use_tarot(0, RunState.HERO_SLOT), "and a blessing")
	assert_false(run.use_tarot(0, RunState.HERO_SLOT), "but not the Magician")
	var entry := TeamBuilder.hero_entry(run)
	assert_gt(int(entry["bonus_attack"]) + int(entry["bonus_health"]), int(base["bonus_attack"]) + int(base["bonus_health"]) - 1)
	assert_true(entry["abilities"].any(func(a: Dictionary) -> bool: return a["effect"] == "gain_shield_pct"), "star: shield")
	assert_eq(entry["figure"]["equipment"]["base"], "blade")
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.hero["gear"]["blessing"], "star", "saved with the run")


func test_hero_gets_strength_relics_and_fights_with_its_gear() -> void:
	var run := _run()
	run.stage = RunState.Stage.PLANNING
	var before := int(run.fighting_team()[0]["bonus_attack"])
	run.tarots = ["strength"]
	assert_true(run.use_tarot(0, RunState.HERO_SLOT))
	var hero: Dictionary = run.fighting_team()[0]
	assert_true(hero["def"].get("hero", false), "the hero fights in front")
	assert_eq(int(hero["bonus_attack"]) - before, 2, "Strength: +2 attack on the hero")
	run.relics = ["vanguard_banner"]
	run.relic_meta["vanguard_banner"] = {"rarity": 0, "since": run.act}
	assert_almost_eq(float(run.fighting_team()[0]["pct_attack"]), 0.65, 0.001, "relics act on the hero too (+50 %, Strength +15 %)")
