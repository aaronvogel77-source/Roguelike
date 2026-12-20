extends GutTest
## The new core "Summe × Mult" (owner 20.12., docs/REDESIGN_ANALYSE.md §10):
## salvo counting, the 20 figures, families, relics, heroes, bosses, run flow.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(id: String, level := 1) -> Dictionary:
	return {"def": _db.figures[id], "level": level}


func _plain(id: String, summe: int, suit := "none") -> Dictionary:
	return {"def": {"id": id, "attack": summe, "health": 1, "suit": suit}, "level": 1}


func _opts(hp: int, extra := {}, mods := {}) -> Dictionary:
	var trial := {"hp": hp, "rules": [], "seed": 1}
	trial.merge(extra, true)
	return {"trial": trial, "salvo": true, "salvo_mods": mods}


func _enemy() -> Array:
	return [{"def": _db.enemies["beggar_ghost"], "level": 1}]


func _salvos(result: Dictionary) -> Array:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "salvo")


func _first(team: Array, gold := 0, mods := {}, extra := {}) -> Dictionary:
	return _salvos(BattleSimulator.simulate(team, _enemy(), gold, _opts(1000000, extra, mods)))[0]


func test_summe_times_mult() -> void:
	var s := _first([_plain("a", 3), _plain("b", 2)])
	assert_eq(s["summe"], 5)
	assert_eq(float(s["mult"]), 1.0)
	assert_eq(s["damage"], 5)


func test_steps_count_every_figure() -> void:
	var s := _first([_fig("k_spark_bearer"), _fig("k_altar_server")])
	var figures: Array = s["steps"].filter(func(st: Dictionary) -> bool: return st["source"] == "figure")
	assert_eq(figures.size(), 2)
	assert_eq(figures[0]["summe"], 8.0, "the altar server (back) first")


func test_four_salvos_then_lost_and_unused_salvos_pay() -> void:
	var lost := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _opts(1000))
	assert_eq(_salvos(lost).size(), 4)
	assert_false(lost["victory"])
	var won := BattleSimulator.simulate([_plain("a", 50)], _enemy(), 10, _opts(40))
	assert_true(won["victory"])
	assert_eq(won["gold_after"], 13, "3 unused salvos: +3 gold")


func test_figure_rules() -> void:
	assert_almost_eq(float(_first([_fig("k_gold_scales")])["mult"]), 3.0, 0.001, "+2 Mult")
	assert_eq(_first([_fig("k_coin_squire")], 20)["summe"], 4 + 4 + 2, "+1 per 5 gold, family +1 per 10 gold")
	assert_almost_eq(float(_first([_fig("k_usurer"), _plain("b", 10)], 50)["mult"]), 2.0, 0.001)
	assert_almost_eq(float(_first([_fig("k_torch_knight"), _plain("b", 1)])["mult"]), 1.0 + 4 + 1, 0.001, "front +4, wand family +1")
	assert_almost_eq(float(_first([_fig("k_blade_apprentice")])["mult"]), 1.1 * 1.05, 0.01, "×1,1 and sword family ×1,05")
	assert_eq(_first([_plain("a", 1), _fig("k_blade_knight")])["summe"], 1 + 6 + 6)
	assert_eq(_first([_fig("k_cup_warden"), _plain("b", 10)])["summe"], 10 + 3 + 10 + 4, "+1× the 10 behind, cup family +4")
	assert_eq(_first([_fig("k_grail"), _plain("a", 5)])["summe"], 5 * 2 + 4, "grail doubles the sum so far, family +4")


func test_ramping_figures() -> void:
	var ghost := _salvos(BattleSimulator.simulate([_fig("k_ash_ghost")], _enemy(), 0, _opts(1000000)))
	assert_almost_eq(float(ghost[1]["mult"]), 1.0 + 4.0 + 1.0, 0.001, "salvo 2: +2 × 2, family +1")
	var headsman := _salvos(BattleSimulator.simulate([_fig("k_headsman")], _enemy(), 0, _opts(1000000)))
	assert_almost_eq(float(headsman[2]["mult"]), 1.5 * 1.05, 0.01)
	var phoenix := _salvos(BattleSimulator.simulate([_fig("k_phoenix")], _enemy(), 0, _opts(1000000)))
	assert_almost_eq(float(phoenix[0]["mult"]), 1.5 + 1.0, 0.001, "×1,5, wand family +1")
	assert_almost_eq(float(phoenix[3]["mult"]), 3.0 + 1.0, 0.001, "double in the last salvo")


func test_judge_counts_families() -> void:
	var s := _first([_fig("k_judge"), _fig("k_spark_bearer"), _fig("k_altar_server"), _fig("k_coin_squire")])
	assert_gt(float(s["mult"]), 4.0)


func test_families_and_levels() -> void:
	var wands := _first([_plain("a", 1, "wands"), _plain("b", 1, "wands")])
	assert_almost_eq(float(wands["mult"]), 3.0, 0.001, "+1 Mult per wand figure")
	var leveled := _first([_plain("a", 1, "wands"), _plain("b", 1, "wands")], 0, {"family_levels": {"wands": 1}})
	assert_almost_eq(float(leveled["mult"]), 5.0, 0.001, "level 1: +2 per figure")
	assert_eq(_first([_plain("a", 0, "cups")])["summe"], 4)


func test_relics_in_order() -> void:
	var s := _first([_plain("a", 10)], 0, {"relics": ["war_chest", "eternal_ember", "fools_mask"]})
	assert_eq(s["summe"], 30)
	assert_almost_eq(float(s["mult"]), (1.0 + 4.0) * 2.0, 0.001)
	var mirror := _first([_plain("a", 10)], 0, {"relics": ["eternal_ember", "mirror_relic"]})
	assert_almost_eq(float(mirror["mult"]), 9.0, 0.001, "the mirror copies +4")
	var lance := _first([_plain("a", 1), _plain("b", 5)], 0, {"relics": ["second_lance"]})
	assert_eq(lance["summe"], 11)
	var clock := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _opts(1000000, {}, {"relics": ["dusk_clock"]}))
	assert_eq(_salvos(clock).size(), 5)


func test_heroes() -> void:
	assert_almost_eq(float(_first([_plain("a", 1)], 0, {"hero": "novice"})["mult"]), 2.0, 0.001)
	var fencer := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _opts(1000000, {}, {"hero": "fencer", "hero_salvos": -1}))
	assert_eq(_salvos(fencer).size(), 3)
	assert_almost_eq(float(_salvos(fencer)[0]["mult"]), 2.0, 0.001)


func test_boss_rules() -> void:
	assert_almost_eq(float(_first([_plain("a", 10)], 0, {}, {"rules": ["half_mult"]})["mult"]), 0.5, 0.001)
	assert_eq(_first([_plain("a", 10)], 0, {}, {"rules": ["summe_half"]})["summe"], 5)
	assert_eq(_first([_plain("a", 10), _plain("b", 3)], 0, {}, {"rules": ["front_mute"]})["summe"], 3)
	var three := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _opts(1000000, {"rules": ["three_salvos"]}))
	assert_eq(_salvos(three).size(), 3)
	var capped := _salvos(BattleSimulator.simulate([_plain("a", 900)], _enemy(), 0, _opts(1000, {"rules": ["cap_quarter"]})))
	assert_eq(capped[0]["damage"], 250)


func test_hp_curve_grows() -> void:
	assert_gt(TrialSimulator.hp_for(2, 0), TrialSimulator.hp_for(1, 0))
	assert_gt(TrialSimulator.hp_for(1, 2), TrialSimulator.hp_for(1, 0))
	assert_gt(TrialSimulator.hp_for(8, 2), 1000)


func test_twenty_core_figures() -> void:
	var figures := _db.salvo_figures()
	assert_eq(figures.size(), 20)
	for f in figures:
		assert_eq(String(f["ability"]["trigger"]), "salvo")
		assert_ne(tr("ABIL_" + String(f["id"]).to_upper()), "ABIL_" + String(f["id"]).to_upper(), f["id"])
		assert_true(ResourceLoader.exists("res://assets/sprites_test/%s.png" % f["art"]), f["id"])
	for relic in TrialSimulator.RELICS:
		ItemText.salvo = true
		assert_true(ItemText.desc_key("RELIC_" + relic.to_upper()).ends_with("_SALVO_DESC"), relic)
	for card in SalvoItems.ARKANA:
		assert_true(ItemText.desc_key("TAROT_" + card.to_upper()).ends_with("_SALVO_DESC"), card)
	ItemText.salvo = false


func test_core_run_flow() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	assert_eq(run.relic_slots, RunState.CORE_RELIC_SLOTS)
	assert_true(run.packs.is_empty())
	assert_eq(run.offers.size(), RunState.OFFER_SLOTS)
	assert_eq(run.enemy_options.size(), 1)
	assert_true(run.choose_enemy(0))
	run.stage = RunState.Stage.PLANNING
	run.gold = 50
	assert_true(run.buy_offer(0))
	assert_true(run.offers[0].is_empty())
	var result := BattleSimulator.simulate(run.fighting_team(), run.enemy_battle_team(), run.gold, run.battle_options())
	assert_true(result.has("salvos_left"))
	assert_true(RunState.from_dict(_db, run.to_dict()).salvo)


func test_core_win_goes_on_and_boss_gives_relics() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.choose_enemy(0)
	run.apply_battle_result({"victory": true, "outcome": BattleSimulator.Outcome.WIN, "gold_after": run.gold, "events": []})
	assert_eq(run.stage, RunState.Stage.ENEMY_CHOICE, "no reward screen after a small trial")
	run.fight = 2
	run.chosen_enemy = {"kind": "boss", "bonus": 2}
	run.apply_battle_result({"victory": true, "outcome": BattleSimulator.Outcome.WIN, "gold_after": run.gold, "events": []})
	assert_eq(run.open_pack["items"].size(), 3)
	assert_true(run.take_pack_item(0))
	assert_eq(run.relics.size(), 1)
	assert_eq(run.stage, RunState.Stage.ENEMY_CHOICE)


func test_arkana() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.stage = RunState.Stage.PLANNING
	run.add_tarot("sun")
	assert_true(run.use_tarot(0, 0))
	assert_eq(run.flags["family_levels"]["wands"], 1)
	run.add_tarot("magician")
	assert_true(run.use_tarot(0, 0))
	assert_eq(run.figure_level(run.row[0]), 2)
	var places := run.row.size()
	run.add_tarot("world")
	assert_true(run.use_tarot(0, 0))
	assert_eq(run.row.size(), places + 1)


func test_merging_two_copies_is_level_two() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	assert_eq(RunState.level_for_xp(run.dup_xp()), 2)


func test_grave_robber_grows() -> void:
	var robber := _fig("k_grave_robber")
	robber["figure"] = {"uid": 5}
	var result := BattleSimulator.simulate([robber], _enemy(), 0, _opts(1))
	var grows: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "grow")
	assert_eq(grows[0]["run_uid"], 5)
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run.row[0] = {"uid": 5, "def_id": "k_grave_robber", "xp": 0}
	run._apply_growth(result)
	assert_eq(float(run.row[0]["grown_mult"]), 1.0)


func test_heroes_start_rules() -> void:
	var sammlerin := RunState.new_run(_db, 11, {"salvo": true, "occultist": "usurer"})
	assert_eq(sammlerin.interest_cap(), 10)
	var asket := RunState.new_run(_db, 11, {"salvo": true, "occultist": "gravedigger"})
	assert_eq(asket.core_max_slots(), 3)
	var normal := RunState.new_run(_db, 11)
	assert_false(normal.salvo)
	assert_false(normal.enemy_options[0].get("trial", false))


func test_muted_family_gives_no_bonus() -> void:
	var s := _first([_plain("a", 1, "wands"), _plain("b", 1, "wands")], 0, {}, {"rules": ["mute_wands"]})
	assert_almost_eq(float(s["mult"]), 1.0, 0.001)


func test_extra_places_stay_after_bosses() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true})
	run._gain_core_relic("halo")
	var places := run.row.size()
	for boss in 3:
		run.fight = 2
		run.chosen_enemy = {"kind": "boss", "bonus": 2}
		run.stage = RunState.Stage.PLANNING
		run.apply_battle_result({"victory": true, "outcome": BattleSimulator.Outcome.WIN, "gold_after": run.gold, "events": []})
		run.open_pack = {}
	assert_eq(run.row.size(), mini(places + 3, run.core_max_slots() + 1))


func test_core_ignores_old_hero_values() -> void:
	var lucky := RunState.new_run(_db, 11, {"salvo": true, "occultist": "fortune_knight"})
	assert_eq(lucky.gold, RunState.START_GOLD)
	assert_eq(lucky.row.size(), RunState.START_SLOTS)
	assert_false(lucky.can_skip_boss())
