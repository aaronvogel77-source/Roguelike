extends GutTest
## Salven-Prototyp round 3 (owner 15.12., docs/REDESIGN_ANALYSE.md §9): one
## enemy with a life total, 4 salvos, pressure, boss rules, the 16 figures,
## the classes and the run mode.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(id: String, level := 1) -> Dictionary:
	return {"def": _db.figures[id], "level": level}


func _plain(id: String, kraft: int) -> Dictionary:
	return {"def": {"id": id, "attack": kraft, "health": 1, "suit": "coins"}, "level": 1}


func _trial(hp: int, extra := {}) -> Dictionary:
	var trial := {"hp": hp, "pressure": "", "rules": [], "seed": 1}
	trial.merge(extra, true)
	return {"trial": trial, "salvo": true}


func _enemy() -> Array:
	return [{"def": _db.enemies["beggar_ghost"], "level": 1}]


func _salvos(result: Dictionary) -> Array:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "salvo")


func test_a_salvo_adds_up_the_row() -> void:
	var result := BattleSimulator.simulate([_plain("a", 3), _plain("b", 2), _plain("c", 1)], _enemy(), 0, _trial(1000))
	var first: Dictionary = _salvos(result)[0]
	assert_eq(first["kraft"], 6)
	assert_eq(first["damage"], 6)
	assert_eq(first["steps"].size(), 3)


func test_four_salvos_then_lost() -> void:
	var result := BattleSimulator.simulate([_plain("a", 3)], _enemy(), 0, _trial(1000))
	assert_eq(_salvos(result).size(), 4)
	assert_false(result["victory"])


func test_win_pays_unused_salvos() -> void:
	var result := BattleSimulator.simulate([_plain("a", 50)], _enemy(), 10, _trial(40))
	assert_true(result["victory"])
	assert_eq(result["salvos_left"], 3)
	assert_eq(result["gold_after"], 13, "3 unused salvos → +3 gold")


func test_hp_curve_grows_like_balatro() -> void:
	assert_eq(TrialSimulator.hp_for(1, 0), 10)
	assert_eq(TrialSimulator.hp_for(1, 2), 25)
	assert_gt(TrialSimulator.hp_for(8, 0), 3000)
	assert_gte(TrialSimulator.hp_for(2, 0), TrialSimulator.hp_for(1, 2))


func test_pressure_weak_lowers_factor() -> void:
	var result := BattleSimulator.simulate([_plain("a", 10)], _enemy(), 0, _trial(1000, {"pressure": "weak"}))
	assert_almost_eq(float(_salvos(result)[0]["faktor"]), 0.5, 0.001)


func test_pressure_lame_mutes_a_figure() -> void:
	var result := BattleSimulator.simulate([_plain("a", 10), _plain("b", 10)], _enemy(), 0, _trial(1000, {"pressure": "lame"}))
	assert_eq(_salvos(result)[0]["kraft"], 10)


func test_pressure_heal_and_thief() -> void:
	var healed := BattleSimulator.simulate([_plain("a", 10)], _enemy(), 0, _trial(100, {"pressure": "heal"}))
	assert_gt(healed["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "heal").size(), 0)
	var robbed := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 10, _trial(1000, {"pressure": "thief"}))
	assert_eq(robbed["gold_after"], 7, "at most 3 gold per trial")


func test_boss_rules() -> void:
	var half := BattleSimulator.simulate([_plain("a", 10)], _enemy(), 0, _trial(1000, {"rules": ["half_faktor"]}))
	assert_almost_eq(float(_salvos(half)[0]["faktor"]), 0.5, 0.001)
	var three := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _trial(1000, {"rules": ["three_salvos"]}))
	assert_eq(_salvos(three).size(), 3)
	var void_first := BattleSimulator.simulate([_plain("a", 10)], _enemy(), 0, _trial(1000, {"rules": ["first_void"]}))
	assert_eq(_salvos(void_first)[0]["damage"], 0)
	var capped := BattleSimulator.simulate([_plain("a", 900)], _enemy(), 0, _trial(1000, {"rules": ["cap_quarter"]}))
	assert_eq(_salvos(capped)[0]["damage"], 250)
	var wand := _plain("b", 5)
	wand["def"]["suit"] = "wands"
	var muted := BattleSimulator.simulate([_fig("sv_coin_squire"), wand], _enemy(), 0, _trial(1000, {"rules": ["mute_coins"]}))
	assert_eq(_salvos(muted)[0]["kraft"], 5, "the coin squire adds nothing")


func test_figure_rules() -> void:
	var witch := BattleSimulator.simulate([_fig("sv_gold_witch"), _fig("sv_coin_squire")], _enemy(), 0, _trial(1000))
	assert_almost_eq(float(_salvos(witch)[0]["faktor"]), 1.6, 0.001, "two coin figures × 0,3")
	var usurer := BattleSimulator.simulate([_fig("sv_usurer"), _plain("b", 10)], _enemy(), 40, _trial(1000))
	assert_almost_eq(float(_salvos(usurer)[0]["mult"]), 2.0, 0.001)
	var ghost := BattleSimulator.simulate([_fig("sv_ash_ghost")], _enemy(), 0, _trial(1000))
	assert_eq(_salvos(ghost)[1]["kraft"], 2 + 6, "salvo 2: +3 × 2")
	var headsman := BattleSimulator.simulate([_fig("sv_headsman")], _enemy(), 0, _trial(1000))
	assert_almost_eq(float(_salvos(headsman)[2]["mult"]), 1.5, 0.001)
	var back := BattleSimulator.simulate([_plain("a", 1), _fig("sv_blade_knight")], _enemy(), 0, _trial(1000))
	assert_eq(_salvos(back)[0]["kraft"], 1 + 4 + 5)
	var warden := BattleSimulator.simulate([_fig("sv_cup_warden"), _plain("b", 10)], _enemy(), 0, _trial(1000))
	assert_eq(_salvos(warden)[0]["kraft"], 10 + 2 + 5, "+half of the 10 behind")


func test_burn_and_weaver() -> void:
	var result := BattleSimulator.simulate([_fig("sv_torch_knight"), _fig("sv_ember_weaver")], _enemy(), 0, _trial(5000))
	assert_gt(int(result["stats"]["burn"]), 0)
	assert_gt(float(_salvos(result)[1]["mult"]), 1.0, "the weaver multiplies by the burn")


func test_mirror_copies_the_rule_behind() -> void:
	var result := BattleSimulator.simulate([_fig("sv_mirror_merchant"), _fig("sv_gold_witch")], _enemy(), 0, _trial(1000))
	assert_almost_eq(float(_salvos(result)[0]["faktor"]), 1.6, 0.001, "two witch rules, one coin figure each... both coins")


func test_classes() -> void:
	var wardens := _db.salvo_figures().filter(func(f: Dictionary) -> bool: return f["class"] == "warden").map(func(f: Dictionary) -> Dictionary: return {"def": f, "level": 1})
	var r4 := BattleSimulator.simulate(wardens, _enemy(), 0, _trial(100000))
	assert_gt(int(_salvos(r4)[0]["kraft"]), 2 * (3 + 3 + 2 + 4), "knights ×2 plus the front +5")
	var undead := _db.salvo_figures().filter(func(f: Dictionary) -> bool: return f["class"] == "undead").map(func(f: Dictionary) -> Dictionary: return {"def": f, "level": 1})
	var u := BattleSimulator.simulate(undead, _enemy(), 0, _trial(100000))
	assert_gt(float(_salvos(u)[1]["faktor"]), 1.9, "undead 2: from salvo 2 +1")
	var merchants := _db.salvo_figures().filter(func(f: Dictionary) -> bool: return f["class"] == "merchant").map(func(f: Dictionary) -> Dictionary: return {"def": f, "level": 1})
	var m := BattleSimulator.simulate(merchants, _enemy(), 30, _trial(100000))
	assert_gt(float(_salvos(m)[0]["faktor"]), 3.9, "merchant 4: 30 gold → +3")


func test_grave_robber_grows_after_a_win() -> void:
	var robber := _fig("sv_grave_robber")
	robber["figure"] = {"uid": 5}
	var result := BattleSimulator.simulate([robber], _enemy(), 0, _trial(1))
	var grows: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "grow")
	assert_eq(grows.size(), 1)
	assert_eq(grows[0]["run_uid"], 5)


func test_sixteen_salvo_figures_four_per_class() -> void:
	var salvo_figures: Array = _db.salvo_figures()
	assert_eq(salvo_figures.size(), 16)
	var classes := BattleSimulator.count_classes(salvo_figures)
	for klass in BattleSimulator.CLASS_IDS:
		assert_eq(classes.get(klass, 0), 4, klass)
	for f in salvo_figures:
		assert_eq(String(f["ability"]["trigger"]), "salvo")
		assert_ne(tr("ABIL_" + String(f["id"]).to_upper()), "ABIL_" + String(f["id"]).to_upper(), "text of " + f["id"])
		assert_true(ResourceLoader.exists("res://assets/sprites_test/%s.png" % f["art"]), "art of " + f["id"])


func test_salvo_run_offers_one_trial() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	assert_eq(run.enemy_options.size(), 1)
	assert_true(run.enemy_options[0].get("trial", false))
	assert_eq(run.enemy_options[0]["hp"], TrialSimulator.hp_for(1, 0))
	assert_eq(run.enemy_options[0]["team"].size(), 1, "one enemy, no horde")
	assert_true(run.choose_enemy(0))
	var options := run.battle_options()
	assert_true(options.has("trial"))
	var result := BattleSimulator.simulate(run.fighting_team(), run.enemy_battle_team(), run.gold, options)
	assert_true(result.has("salvos_left"))


func test_boss_trial_has_a_rule() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var boss := TrialSimulator.option(_db, "coins", 1, 2, rng)
	assert_eq(boss["kind"], "boss")
	assert_eq(boss["rules"].size(), 1)
	assert_eq(boss["hp"], TrialSimulator.hp_for(1, 2))
	var final := TrialSimulator.option(_db, "coins", 8, 2, rng)
	assert_eq(final["rules"].size(), 2, "the final boss has two rules")


func test_salvo_run_shop_has_only_salvo_figures() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	for i in 5:
		run.gold = 99
		run.stage = RunState.Stage.PLANNING
		run.reroll()
		for id in run.shop:
			assert_true(_db.figures[id].get("salvo", false), id)
	var normal := RunState.new_run(_db, 11)
	assert_false(normal.salvo)
	assert_gt(normal.enemy_options.size(), 0)
	assert_false(normal.enemy_options[0].get("trial", false))


func test_salvo_mode_survives_save() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	assert_true(RunState.from_dict(_db, run.to_dict()).salvo)


func test_merging_keeps_growth() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 70, "def_id": "sv_grave_robber", "xp": 0, "grown_attack": 2}
	run.row[1] = {"uid": 71, "def_id": "sv_grave_robber", "xp": 0, "grown_attack": 3}
	run.stage = RunState.Stage.PLANNING
	assert_true(run.move(1, 0))
	assert_eq(run.row[0]["grown_attack"], 5)


func test_merchant_two_pays_after_a_win() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	var before := TeamBuilder.gold_after_win(run)
	run.row[0] = {"uid": 90, "def_id": "sv_spark_peddler", "xp": 0}
	run.row[1] = {"uid": 91, "def_id": "sv_wine_merchant", "xp": 0}
	assert_eq(TeamBuilder.gold_after_win(run), before + 2)


func _suited(suit: String, kraft := 10) -> Dictionary:
	var entry := _plain("s_" + suit + str(randi()), kraft)
	entry["def"]["suit"] = suit
	return entry


func test_family_wands_multiply() -> void:
	var result := BattleSimulator.simulate([_suited("wands"), _suited("wands")], _enemy(), 0, _trial(10000))
	assert_almost_eq(float(_salvos(result)[0]["mult"]), 1.3, 0.001)


func test_family_coins_turn_gold_into_kraft() -> void:
	var result := BattleSimulator.simulate([_suited("coins"), _suited("coins")], _enemy(), 30, _trial(10000))
	assert_eq(_salvos(result)[0]["kraft"], 20 + 3 * 2)


func test_family_cups_cut_enemy_life() -> void:
	var cups: Array = []
	for i in 6:
		cups.append(_suited("cups", 0))
	var result := BattleSimulator.simulate(cups, _enemy(), 0, _trial(1000))
	var cut: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "family" and e["suit"] == "cups")
	assert_eq(cut[0]["amount"], 300, "at most −30 %")


func test_family_swords_execute() -> void:
	# Two sword figures: dies below 8 %. 1000 life, a salvo of 930 leaves 70.
	var result := BattleSimulator.simulate([_suited("swords", 465), _suited("swords", 465)], _enemy(), 0, _trial(1000))
	assert_true(result["victory"])
	assert_eq(result["turns"], 1)


func test_relics_and_pacts_act_on_the_salvo() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 60, "def_id": "sv_coin_squire", "xp": 0}
	run.relics = ["war_chest", "dusk_clock", "echo_bell"]
	run.pacts = ["blood_pact"]
	var team := TeamBuilder.player_team(run)
	assert_gte(int(team[0]["salvo_extra"]["kraft"]), 3, "war chest: coin figures +3 Kraft (×relic power)")
	var mods := TeamBuilder.salvo_mods(run)
	assert_eq(int(mods["extra_salvos"]), 1)
	assert_true(mods["first_double"])
	assert_almost_eq(float(mods["mult"]), 1.5, 0.001)
	var result := BattleSimulator.simulate(team, _enemy(), 0, {"trial": {"hp": 100000, "pressure": "", "rules": [], "seed": 1}, "salvo_mods": mods})
	assert_eq(_salvos(result).size(), 5, "the dusk clock gives a fifth salvo")
	assert_almost_eq(float(_salvos(result)[0]["mult"]), 3.0, 0.001, "first salvo ×2 × blood pact ×1,5")


func test_health_shares_become_faktor() -> void:
	var entry := _plain("a", 10)
	entry["pct_health"] = 0.3
	entry["damage_taken"] = 0.8
	var result := BattleSimulator.simulate([entry], _enemy(), 0, _trial(10000))
	assert_almost_eq(float(_salvos(result)[0]["faktor"]), 1.5, 0.001, "+0,3 health share +0,2 guard")


func test_salvo_texts_exist_for_every_relic_pact_and_tarot() -> void:
	ItemText.salvo = true
	for relic in _db.items["relics"] + _db.items["endless_relics"]:
		var id: String = relic["id"] if relic is Dictionary else relic
		if id in ["halo", "mirror_relic"]:
			continue
		assert_true(ItemText.desc_key("RELIC_" + id.to_upper()).ends_with("_SALVO_DESC"), id)
	for pact in _db.items["pacts"]:
		assert_true(ItemText.desc_key("PACT_" + String(pact).to_upper()).ends_with("_SALVO_DESC"), pact)
	ItemText.salvo = false


func test_boss_rules_no_place_and_half_kraft() -> void:
	var placed := BattleSimulator.simulate([_plain("a", 1), _fig("sv_blade_knight")], _enemy(), 0, _trial(1000, {"rules": ["no_place"]}))
	assert_eq(_salvos(placed)[0]["kraft"], 1 + 4, "the blade knight's back bonus is gone")
	var halved := BattleSimulator.simulate([_plain("a", 10), _plain("b", 7)], _enemy(), 0, _trial(1000, {"rules": ["kraft_half"]}))
	assert_eq(_salvos(halved)[0]["kraft"], 5 + 3)


func test_fortune_teller_clears_trial_rules() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.stage = RunState.Stage.ENEMY_CHOICE
	run.enemy_options = [{"kind": "boss", "trial": true, "rule": "half_faktor", "rules": ["half_faktor"], "hp": 10, "team": [{"def_id": "beggar_ghost", "level": 1}]}]
	run.flags["no_boss_rule"] = true
	assert_true(run.choose_enemy(0))
	assert_eq(run.chosen_enemy["rules"], [])
