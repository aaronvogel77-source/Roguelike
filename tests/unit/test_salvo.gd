extends GutTest
## The new core "Summe × Mult" (owner 20.12., docs/REDESIGN_ANALYSE.md §10):
## salvo counting, the 20 figures, families, relics, heroes, bosses, run flow.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(id: String, level := 1) -> Dictionary:
	return {"def": _db.figures[id], "level": level}


func _plain(id: String, summe: int, suit := "none", mult := 1) -> Dictionary:
	return {"def": {"id": id, "attack": summe, "mult": mult, "health": 1, "suit": suit, "salvo": true}, "level": 1}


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
	# The owner's example: 4/+1 and 6/+2 → 10 × 3 = 30.
	var s := _first([_plain("a", 4, "none", 1), _plain("b", 6, "none", 2)])
	assert_eq(s["summe"], 10)
	assert_eq(float(s["mult"]), 3.0)
	assert_eq(s["damage"], 30)


func test_steps_count_every_figure() -> void:
	var s := _first([_fig("k_spark_bearer"), _fig("k_altar_server")])
	var figures: Array = s["steps"].filter(func(st: Dictionary) -> bool: return st["source"] == "figure")
	assert_eq(figures.size(), 2)
	assert_eq(figures[0]["summe"], 7.0, "the altar server (back) first")
	assert_eq(figures[0]["mult"], 1.0)


func test_four_salvos_then_lost_and_unused_salvos_pay() -> void:
	var lost := BattleSimulator.simulate([_plain("a", 1)], _enemy(), 0, _opts(1000))
	assert_eq(_salvos(lost).size(), 4)
	assert_false(lost["victory"])
	var won := BattleSimulator.simulate([_plain("a", 50)], _enemy(), 10, _opts(40))
	assert_true(won["victory"])
	assert_eq(won["gold_after"], 13, "3 unused salvos: +3 gold")


func test_every_card_is_summe_and_mult() -> void:
	for f in _db.salvo_figures():
		assert_gt(int(f["attack"]), 0, f["id"])
		assert_gt(int(f.get("mult", 0)), 0, f["id"])
		assert_eq(String(f["ability"]["effect"]), "none", f["id"] + ": no special ability yet")
	var squire := _first([_fig("k_coin_squire")])
	assert_eq(squire["summe"], 5)
	assert_almost_eq(float(squire["mult"]), 1.0, 0.001)


func test_levels_raise_summe_and_mult() -> void:
	var two := _first([_fig("k_coin_squire", 2)])
	assert_eq(two["summe"], 7, "+50 % Summe")
	assert_almost_eq(float(two["mult"]), 2.0, 0.001, "+1 Mult")


func test_family_line_matches_salvo() -> void:
	var s := _first([_plain("a", 2, "wands"), _plain("b", 2, "wands")])
	assert_almost_eq(float(s["mult"]), 2.0 + 2.0, 0.001, "two wand cards +1 each, family +2")


func test_families_and_levels() -> void:
	var leveled := _first([_plain("a", 1, "wands"), _plain("b", 1, "wands")], 0, {"family_levels": {"wands": 1}})
	assert_almost_eq(float(leveled["mult"]), 2.0 + 4.0, 0.001, "level 1: +2 per wand figure")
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
	assert_almost_eq(float(_first([_plain("a", 10, "none", 2)], 0, {}, {"rules": ["half_mult"]})["mult"]), 1.0, 0.001)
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
		assert_true(ResourceLoader.exists("res://assets/sprites_test/%s.png" % f["art"]), f["id"])
	ItemText.salvo = true
	for relic in TrialSimulator.RELICS:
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


func test_card_preview_shows_summe_and_mult() -> void:
	var unit := BattleSimulator.preview_unit(_fig("k_spark_bearer", 2), BattleSimulator.PLAYER)
	assert_eq(unit.attack, 4, "Summe 3 +50 %")
	assert_eq(unit.health, 3, "Mult 2 +1 (shown as the Mult)")


func test_heroes_start_rules() -> void:
	var sammlerin := RunState.new_run(_db, 11, {"salvo": true, "occultist": "usurer"})
	assert_eq(sammlerin.interest_cap(), 10)
	var asket := RunState.new_run(_db, 11, {"salvo": true, "occultist": "gravedigger"})
	assert_eq(asket.core_max_slots(), 3)
	var normal := RunState.new_run(_db, 11)
	assert_false(normal.salvo)
	assert_false(normal.enemy_options[0].get("trial", false))


func test_muted_family_gives_no_bonus() -> void:
	var s := _first([_plain("a", 1, "wands"), _plain("b", 1, "wands"), _plain("c", 1, "none")], 0, {}, {"rules": ["mute_wands"]})
	assert_almost_eq(float(s["mult"]), 1.0, 0.001, "only the third card counts")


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


func test_forgemaster_and_banner_add_up() -> void:
	var s := _first([_plain("a", 10)], 0, {"hero": "forgemaster", "relics": ["vanguard_banner"]})
	assert_eq(s["summe"], 30, "front figure counts three times")
	var book := _first([_plain("a", 1, "coins"), _plain("b", 1)], 0, {"relics": ["book_of_dead"]}, {"rules": ["mute_coins"]})
	assert_eq(book["summe"], 1 + 3, "muted figures give no +3")


func test_gravedigger_keeps_three_places() -> void:
	var run := RunState.new_run(_db, 11, {"salvo": true, "occultist": "gravedigger"})
	run.row.resize(3)
	run._gain_core_relic("halo")
	assert_eq(run.row.size(), 3, "the halo opens no fourth place")
