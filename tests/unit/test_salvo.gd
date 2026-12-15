extends GutTest
## Salven-Prototyp (owner 15.12.): salvo tally, overflow, classes, the 16 figures,
## and the run mode (shop pool, growth, merchant gold).

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _plain(id: String, attack: int, health: int, extra := {}) -> Dictionary:
	var definition := {"id": id, "attack": attack, "health": health}
	definition.merge(extra)
	return {"def": definition, "level": 1}


func _fig(id: String, level := 1) -> Dictionary:
	return {"def": _db.figures[id], "level": level}


func _salvos(result: Dictionary, side: int) -> Array:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "salvo" and e["side"] == side)


func test_salvo_adds_up_the_whole_row() -> void:
	# 3 + 2 + 1 = 6 Kraft × 1 hits the front enemy (health 100 × 2,5).
	var result := BattleSimulator.simulate([_plain("a", 3, 10), _plain("b", 2, 10), _plain("c", 1, 10)],
		[_plain("e", 0, 100)], 0, {"salvo": true})
	var first: Dictionary = _salvos(result, 0)[0]
	assert_eq(first["kraft"], 6)
	assert_eq(first["damage"], 6)
	assert_eq(first["steps"].size(), 3, "every figure steps forward once")


func test_overflow_hits_the_next_enemy() -> void:
	# Kraft 20 against a front enemy with 5 health (×3,8 → 19): 1 flies on to the next.
	var result := BattleSimulator.simulate([_plain("a", 20, 50)], [_plain("e1", 0, 5), _plain("e2", 0, 40)], 0, {"salvo": true})
	var damage: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "damage")
	assert_eq(damage[0]["amount"], 20)
	assert_eq(damage[1]["amount"], 1, "the rest of the salvo hits the second enemy")


func test_enemies_fire_salvos_too() -> void:
	var result := BattleSimulator.simulate([_plain("a", 1, 100)], [_plain("e1", 2, 100), _plain("e2", 3, 100)], 0, {"salvo": true})
	assert_eq(_salvos(result, 1)[0]["kraft"], 5)


func test_normal_battles_have_no_salvo() -> void:
	var result := BattleSimulator.simulate([_plain("a", 3, 10)], [_plain("e", 1, 10)], 0)
	assert_eq(_salvos(result, 0).size(), 0)


func test_salvo_battles_last_a_few_turns() -> void:
	var result := BattleSimulator.simulate([_fig("sv_coin_squire"), _fig("sv_blade_knight"), _fig("sv_gold_witch")],
		[_plain("e1", 3, 8), _plain("e2", 3, 8), _plain("e3", 3, 8)], 0, {"salvo": true})
	assert_between(int(result["turns"]), 2, 12)


func test_gold_witch_adds_factor_per_coin_figure() -> void:
	# Two coin figures: +0,2 × 2 = Faktor 1,4.
	var result := BattleSimulator.simulate([_fig("sv_gold_witch"), _fig("sv_wine_merchant")],
		[_plain("e", 0, 200)], 0, {"salvo": true})
	assert_almost_eq(float(_salvos(result, 0)[0]["faktor"]), 1.2, 0.001, "wine merchant is cups, only the witch counts")
	var two := BattleSimulator.simulate([_fig("sv_gold_witch"), _fig("sv_coin_squire")], [_plain("e", 0, 200)], 0, {"salvo": true})
	assert_almost_eq(float(_salvos(two, 0)[0]["faktor"]), 1.4, 0.001)


func test_usurer_turns_gold_into_a_multiplier() -> void:
	var result := BattleSimulator.simulate([_fig("sv_usurer")], [_plain("e", 0, 500)], 50, {"salvo": true})
	assert_almost_eq(float(_salvos(result, 0)[0]["mult"]), 2.0, 0.001, "×(1 + 50 ÷ 50)")


func test_ember_weaver_multiplies_by_burn() -> void:
	var burning := _plain("e", 0, 500)
	burning["def"]["ability"] = {"trigger": "battle_start", "target": "self", "effect": "apply_burn", "values": [10, 10, 10]}
	var result := BattleSimulator.simulate([_fig("sv_ember_weaver")], [burning], 0, {"salvo": true})
	assert_gt(float(_salvos(result, 0)[0]["mult"]), 1.2)


func test_headsman_grows_after_a_kill() -> void:
	var result := BattleSimulator.simulate([_fig("sv_headsman"), _plain("b", 5, 50)], [_plain("e1", 0, 1), _plain("e2", 0, 500)], 0, {"salvo": true})
	var salvos := _salvos(result, 0)
	assert_eq(float(salvos[0]["mult"]), 1.0)
	assert_almost_eq(float(salvos[1]["mult"]), 1.5, 0.001)


func test_torch_knight_burns_only_from_the_front() -> void:
	var front := BattleSimulator.simulate([_fig("sv_torch_knight"), _plain("b", 1, 50)], [_plain("e", 0, 500)], 0, {"salvo": true})
	var back := BattleSimulator.simulate([_plain("b", 1, 50), _fig("sv_torch_knight")], [_plain("e", 0, 500)], 0, {"salvo": true})
	assert_gt(int(front["stats"]["burn"]), 0)
	assert_eq(int(back["stats"]["burn"]), 0)


func test_mirror_merchant_copies_the_figure_behind() -> void:
	var result := BattleSimulator.simulate([_fig("sv_mirror_merchant"), _fig("sv_gold_witch")], [_plain("e", 0, 500)], 0, {"salvo": true})
	# Witch +0,2 (one coin figure: herself) twice → 1,4.
	assert_almost_eq(float(_salvos(result, 0)[0]["faktor"]), 1.4, 0.001)


func test_curse_maid_weakens_the_next_enemy_salvo() -> void:
	var result := BattleSimulator.simulate([_fig("sv_curse_maid")], [_plain("e", 4, 500)], 0, {"salvo": true})
	var enemy := _salvos(result, 1)
	assert_eq(float(enemy[0]["faktor"]), 1.0)
	assert_almost_eq(float(enemy[1]["faktor"]), 0.5, 0.001)


func test_warden_two_shields_the_front() -> void:
	var result := BattleSimulator.simulate([_fig("sv_cup_warden"), _fig("sv_blade_knight")], [_plain("e", 0, 500)], 0, {"salvo": true})
	var shown: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "class" and e["class"] == "warden")
	assert_eq(shown.size(), 1)


func test_undead_two_raises_the_first_fallen() -> void:
	var team := [_fig("sv_grave_robber"), _fig("sv_drowned_bride")]
	var result := BattleSimulator.simulate(team, [_plain("e", 60, 500)], 0, {"salvo": true})
	var revives: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "revive" and e.get("class", "") == "undead")
	assert_eq(revives.size(), 1)


func test_witch_two_adds_a_stack() -> void:
	var alone := BattleSimulator.simulate([_fig("sv_blood_reader")], [_plain("e", 0, 500)], 0, {"salvo": true})
	var pair := BattleSimulator.simulate([_fig("sv_blood_reader"), _fig("sv_gold_witch")], [_plain("e", 0, 500)], 0, {"salvo": true})
	assert_gt(int(pair["stats"]["bleed"]), int(alone["stats"]["bleed"]))


func test_count_classes_counts_distinct_figures() -> void:
	var defs := [_db.figures["sv_coin_squire"], _db.figures["sv_coin_squire"], _db.figures["sv_cup_warden"], _db.figures["sv_gold_witch"]]
	var classes := BattleSimulator.count_classes(defs)
	assert_eq(classes["warden"], 2)
	assert_eq(classes["witch"], 1)


func test_sixteen_salvo_figures_four_per_class() -> void:
	var salvo_figures: Array = _db.figures.values().filter(func(f: Dictionary) -> bool: return f.get("salvo", false))
	assert_eq(salvo_figures.size(), 16)
	var classes := BattleSimulator.count_classes(salvo_figures)
	for klass in BattleSimulator.CLASS_IDS:
		assert_eq(classes.get(klass, 0), 4, klass)
	for f in salvo_figures:
		assert_ne(tr("FIG_" + String(f["id"]).to_upper()), "FIG_" + String(f["id"]).to_upper(), "name of " + f["id"])
		assert_ne(tr("ABIL_" + String(f["id"]).to_upper()), "ABIL_" + String(f["id"]).to_upper(), "text of " + f["id"])
		assert_true(ResourceLoader.exists("res://assets/sprites_test/%s.png" % f["art"]), "art of " + f["id"])


func test_salvo_run_shop_has_only_salvo_figures() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	assert_true(run.salvo)
	assert_true(_db.figures[run.row[0]["def_id"]].get("salvo", false), "start figure")
	for i in 5:
		run.gold = 99
		run.reroll()
		for id in run.shop:
			assert_true(_db.figures[id].get("salvo", false), id)
	assert_true(run.battle_options().get("salvo", false))
	var normal := RunState.new_run(_db, 11)
	assert_false(normal.salvo)
	assert_false(_db.figures[normal.row[0]["def_id"]].get("salvo", false))


func test_salvo_mode_survives_save() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	var copy := RunState.from_dict(_db, run.to_dict())
	assert_true(copy.salvo)


func test_grave_robber_grows_for_the_run() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 77, "def_id": "sv_grave_robber", "xp": 0}
	run._apply_growth({"events": [{"type": "grow", "run_uid": 77, "attack": 1}, {"type": "grow", "run_uid": 77, "attack": 1}]})
	assert_eq(run.row[0]["grown_attack"], 2)
	var entry: Dictionary = TeamBuilder.player_team(run)[0]
	assert_eq(entry["bonus_attack"], 2)


func test_grave_robber_emits_growth_in_battle() -> void:
	var robber := _fig("sv_grave_robber")
	robber["figure"] = {"uid": 5}
	var result := BattleSimulator.simulate([robber], [_plain("e1", 0, 1), _plain("e2", 0, 500)], 0, {"salvo": true})
	var grows: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "grow")
	assert_gt(grows.size(), 0)
	assert_eq(grows[0]["run_uid"], 5)


func test_merchant_two_pays_after_a_win() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	var before := TeamBuilder.gold_after_win(run)
	run.row[0] = {"uid": 90, "def_id": "sv_spark_peddler", "xp": 0}
	run.row[1] = {"uid": 91, "def_id": "sv_wine_merchant", "xp": 0}
	assert_eq(TeamBuilder.gold_after_win(run), before + 2)


func _class_team(klass: String) -> Array:
	return _db.salvo_figures().filter(func(f: Dictionary) -> bool: return f["class"] == klass) \
		.map(func(f: Dictionary) -> Dictionary: return {"def": f, "level": 1})


func test_warden_four_hits_give_factor() -> void:
	var result := BattleSimulator.simulate(_class_team("warden"), [_plain("e", 3, 900)], 0, {"salvo": true})
	var salvos := _salvos(result, 0)
	assert_eq(float(salvos[0]["faktor"]), 1.0)
	assert_almost_eq(float(salvos[1]["faktor"]), 1.5, 0.001, "the front knight was hit once")


func test_witch_four_status_stacks_give_factor() -> void:
	var burning := _plain("e", 0, 900)
	burning["def"]["ability"] = {"trigger": "battle_start", "target": "self", "effect": "apply_burn", "values": [10, 10, 10]}
	var result := BattleSimulator.simulate(_class_team("witch"), [burning], 0, {"salvo": true})
	assert_gt(float(_salvos(result, 0)[0]["faktor"]), 1.9, "10 burn → +1 Faktor (plus the gold witch)")


func test_undead_four_fallen_multiply() -> void:
	var team := _class_team("undead")
	team.append(_plain("weak", 0, 1))  # falls first
	var result := BattleSimulator.simulate(team, [_plain("e", 10, 900)], 0, {"salvo": true})
	var later: Array = _salvos(result, 0).filter(func(e: Dictionary) -> bool: return float(e["mult"]) >= 1.25)
	assert_gt(later.size(), 0, "after a figure fell the salvos grow")


func test_merchant_four_gold_gives_factor() -> void:
	var result := BattleSimulator.simulate(_class_team("merchant"), [_plain("e", 0, 900)], 30, {"salvo": true})
	assert_almost_eq(float(_salvos(result, 0)[0]["faktor"]), 4.0, 0.001, "30 gold → +3 Faktor")


func test_merging_keeps_growth() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 70, "def_id": "sv_grave_robber", "xp": 0, "grown_attack": 2}
	run.row[1] = {"uid": 71, "def_id": "sv_grave_robber", "xp": 0, "grown_attack": 3}
	run.stage = RunState.Stage.PLANNING
	assert_true(run.move(1, 0))
	assert_eq(run.row[0]["grown_attack"], 5)


func test_salvo_runs_have_no_family_bonus() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 80, "def_id": "sv_cup_warden", "xp": 0}
	var entry: Dictionary = TeamBuilder.player_team(run)[0]
	assert_eq(int(entry["bonus_health"]), 0)
