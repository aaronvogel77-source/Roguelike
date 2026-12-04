extends GutTest
## M6: fusion stages, stats, ability choice, master abilities, secret recipes
## and the fusion occasions (altar, boss, candle, blood moon).

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _fig(def_id: String, xp := 0) -> Dictionary:
	return {"uid": randi(), "def_id": def_id, "xp": xp}


func _run_with(row: Array, source := "boss") -> RunState:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.row = row
	run.fusion_offer = {"source": source, "left": 1, "total": 1}
	return run


func _events(result: Dictionary, type: String) -> Array:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == type)


# --- Rules ---------------------------------------------------------------------------

func test_two_figures_of_a_path_become_the_intermediate_form() -> void:
	var run := _run_with([_fig("spark_bearer", 6), _fig("enraged_one"), null])
	var preview := Fusion.preview(run, 0, 1)
	assert_eq(preview["recipe"], "spark_fury")
	assert_eq(preview["stage"], 1)
	assert_eq(preview["chain"], "inferno_mistress")
	assert_true(run.fuse(0, 1))
	var fused: Dictionary = run.row[0]
	assert_eq(fused["def_id"], "spark_fury")
	assert_null(run.row[1])
	assert_eq(int(fused["xp"]), 6, "keeps the higher level of its parts")
	assert_true(run.fusion_offer.is_empty(), "offer used up")


func test_the_third_figure_makes_the_final_form() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), _fig("mistress_of_embers")], "blood_moon")
	run.fusion_offer = {"source": "blood_moon", "left": 2, "total": 2}
	assert_true(run.fuse(0, 1))
	var preview := Fusion.preview(run, 0, 2)
	assert_eq(preview["recipe"], "inferno_mistress")
	assert_eq(preview["stage"], 2)
	assert_true(run.fuse(0, 2))
	assert_eq(run.row[0]["def_id"], "inferno_mistress")
	assert_eq(run.row[0]["recipe_parts"], ["spark_bearer", "enraged_one", "mistress_of_embers"])
	assert_eq(int(run.run_stats.get("fusion_f3", 0)), 1, "a final form counts for the forge quest")


func test_only_fixed_paths_fuse() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("executioner"), _fig("coin_squire")])
	assert_eq(run.fusion_block(0, 1), "no_path")
	assert_false(run.fuse(0, 1))
	assert_false(run.any_fusion_possible())


func test_final_forms_fuse_no_further() -> void:
	var run := _run_with([_fig("inferno_mistress"), _fig("spark_bearer"), null])
	assert_eq(run.fusion_block(0, 1), "final")


func test_every_path_is_complete() -> void:
	var chains := Fusion.chains(_db)
	assert_eq(chains.size(), 8, "2 per family")
	for chain in chains:
		assert_eq(chain["steps"].size(), 3, chain["end"] + ": intermediate, final, ascended")
		assert_eq(chain["steps"][2][0], chain["end"], "the third step starts from the final form")
		assert_true(String(chain["steps"][2][1]).begins_with("ace_of_"), "with the ace of its suit")
		assert_true(_db.figures[chain["steps"][2][2]].get("ascended", false))
		assert_true(_db.figures[chain["end"]].get("final", false), chain["end"])
		assert_eq(chain["steps"][1][0], chain["steps"][0][2], "the second step starts from the intermediate")
		for id in chain["steps"][0].slice(0, 2) + [chain["steps"][1][1]]:
			assert_false(_db.figures[id].get("recipe", false), "path parts are shop figures: " + id)


func test_altar_costs_souls_by_stage() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), null], "altar")
	run.souls = 1
	assert_eq(run.fusion_block(0, 1), "souls")
	run.souls = 5
	assert_true(run.fuse(0, 1))
	assert_eq(run.souls, 3, "the intermediate costs 2")


func test_main_keeps_objects_partner_loses_them() -> void:
	var main := _fig("spark_bearer")
	main["blessing"] = "sun"
	var partner := _fig("enraged_one")
	partner["equipment"] = {"base": "blade", "rarity": 0, "affixes": [], "drawback": {}}
	var run := _run_with([main, partner, null])
	assert_true(run.fuse(0, 1))
	assert_eq(run.row[0]["blessing"], "sun")
	assert_false(run.row[0].has("equipment"))


func test_sell_value_is_the_sum_of_parts() -> void:
	var run := _run_with([_fig("king_midas"), _fig("golden_scales"), null])
	assert_true(run.fuse(0, 1))
	var expected := run.price_of("king_midas") / 2 + run.price_of("golden_scales") / 2
	assert_eq(run.sell_value(run.row[0]), expected, "parts halved")


func test_secret_recipe_makes_a_final_figure() -> void:
	var run := _run_with([_fig("ash_king"), _fig("drowned_king"), _fig("coin_squire")])
	assert_eq(Fusion.preview(run, 0, 1)["recipe"], "ash_flood_king")
	assert_true(run.fuse(0, 1))
	run.fusion_offer = {"source": "boss", "left": 1, "total": 1}
	assert_eq(run.fusion_block(0, 2), "final")
	assert_false("midas_scales" in _db.legendary_figures().map(func(f: Dictionary) -> String: return f["id"]))


func test_master_ability_by_suit_combination() -> void:
	assert_eq(Fusion.master_for(_db, ["coins", "coins", "coins", "wands"])["id"], "golden_fortress", "3 of a suit = pure")
	assert_eq(Fusion.master_for(_db, ["coins", "coins", "wands", "wands"])["id"], "gold_ember")
	assert_eq(Fusion.master_for(_db, ["swords", "cups", "wands", "cups"])["id"], "bloodletting", "cups most, then swords first")
	assert_eq(Fusion.master_for(_db, ["wands", "swords", "swords", "wands"])["id"], "glow_strike")


# --- Master abilities in battle ----------------------------------------------------

func _fused(def_id: String, suits: Array) -> Dictionary:
	return {"uid": 1, "def_id": def_id, "xp": 0, "fusion": {"parts": [def_id, def_id, def_id, def_id],
		"suits": suits, "abilities": [], "attack": 4, "health": 10}}


func _entry(figure: Dictionary) -> Dictionary:
	return {"def": Fusion.definition(_db, figure), "level": 1, "abilities": Fusion.abilities(_db, figure),
		"pierce": Fusion.pierces(_db, figure), "suits": figure["fusion"]["suits"]}


func test_golden_fortress_shields_all_allies_and_pays_gold() -> void:
	var entry := _entry(_fused("coin_squire", ["coins", "coins", "coins", "coins"]))
	var result := BattleSimulator.simulate([entry, {"def": _db.figures["executioner"], "level": 1}],
		[{"def": _db.enemies["beggar_ghost"], "level": 1}], 45)
	var shielded := _events(result, "update").filter(func(e: Dictionary) -> bool:
		return e["unit"]["uid"] == 2 and e["unit"]["statuses"].get("shield", 0) == 8)
	assert_false(shielded.is_empty(), "45 gold -> shield 8 (max) for the ally too")
	assert_true(result["victory"])
	assert_eq(result["fortress_gold"], 3, "leftover shields pay up to 3 gold")


func test_execution_pierces_bleeds_and_executes() -> void:
	var entry := _entry(_fused("executioner", ["swords", "swords", "swords", "swords"]))
	var result := BattleSimulator.simulate([entry], [{"def": _db.enemies["vault_warden"], "level": 1}])
	var pierced := _events(result, "damage").filter(func(e: Dictionary) -> bool: return e["source"] == "pierce")
	assert_false(pierced.is_empty())
	var fused := _fused("executioner", ["swords", "swords", "swords", "swords"])
	fused["fusion"]["attack"] = 8
	var tank := {"id": "dummy", "attack": 0, "health": 10}  # 10 - 8 = 2 < 30 %
	var executed := BattleSimulator.simulate([_entry(fused)], [tank])
	assert_false(_events(executed, "damage").filter(func(e: Dictionary) -> bool: return e["source"] == "execute").is_empty(),
		"a hit leaving the enemy below 30 % executes it")


func test_ember_core_doubles_burn_and_heals() -> void:
	var figure := _fused("spark_bearer", ["wands", "wands", "wands", "cups"])
	figure["fusion"]["abilities"] = ["spark_bearer"]
	var result := BattleSimulator.simulate([_entry(figure)], [{"def": _db.enemies["greedy_dragon"], "level": 3}])
	var burns := _events(result, "damage").filter(func(e): return e["source"] == "burn")
	assert_gt(burns.size(), 0)
	assert_eq(burns[0]["amount"], 2, "burn 1 × 2")
	var heals := _events(result, "heal").filter(func(e: Dictionary) -> bool: return e["uid"] == 1)
	assert_false(heals.is_empty(), "burn ticks heal the fusion")


func test_glow_strike_hits_burning_targets_harder() -> void:
	var figure := _fused("spark_bearer", ["wands", "wands", "swords", "swords"])
	figure["fusion"]["abilities"] = ["spark_bearer"]
	var entry := _entry(figure)
	# Burn 2 per hit (Eternal Ember), so the target still burns at the next clash.
	var result := BattleSimulator.simulate([entry], [{"def": _db.enemies["greedy_dragon"], "level": 3}], 0,
		{"status_bonus": {"burn": {"all": 1}}})
	var hits := _events(result, "damage").filter(func(e: Dictionary) -> bool: return e["source"] == "attack" and e["uid"] == 2)
	assert_true(hits.size() >= 2)
	assert_eq(hits[1]["amount"], 6, "4 attack × 1.5 once the target burns")


func test_eternal_spring_revives_two_allies() -> void:
	var entry := _entry(_fused("altar_server", ["cups", "cups", "cups", "cups"]))
	var weak := {"def": _db.figures["blade_apprentice"], "level": 1}
	var weak2 := {"def": _db.figures["coin_squire"], "level": 1}
	var result := BattleSimulator.simulate([weak, weak2, entry], [{"def": _db.enemies["vault_warden"], "level": 3}])
	var revives := _events(result, "revive")
	assert_eq(revives.size(), 2)
	assert_eq(revives[0]["health"], 2, "first: full health")
	var max_health := {}
	for unit in _events(result, "start")[0]["player"]:
		max_health[unit["uid"]] = unit["max_health"]
	assert_eq(revives[1]["health"], max_health[revives[1]["uid"]] + 2, "second: +2/+2")


func test_steam_cloud_and_gold_ember() -> void:
	var steam := _entry(_fused("altar_server", ["wands", "cups", "wands", "cups"]))
	var result := BattleSimulator.simulate([steam], [{"def": _db.enemies["beggar_ghost"], "level": 3}])
	var cursed := _events(result, "update").filter(func(e: Dictionary) -> bool:
		return e["unit"]["side"] == BattleSimulator.ENEMY and e["unit"]["statuses"].get("curse", 0) > 0)
	assert_false(cursed.is_empty())
	var ember := _entry(_fused("coin_squire", ["coins", "wands", "coins", "wands"]))
	var burning := BattleSimulator.simulate([ember], [{"def": _db.enemies["beggar_ghost"], "level": 3}], 45)
	var burned := _events(burning, "update").filter(func(e: Dictionary) -> bool:
		return e["unit"]["side"] == BattleSimulator.ENEMY and e["unit"]["statuses"].get("burn", 0) == 3)
	assert_false(burned.is_empty(), "45 gold -> burn 3 (max)")


func test_overflow_turns_excess_healing_into_shield() -> void:
	# The altar server behind heals the full-health front fusion: excess -> shield.
	var figure := _fused("coin_squire", ["coins", "cups", "cups", "coins"])
	var healer := {"def": _db.figures["altar_server"], "level": 1}
	var result := BattleSimulator.simulate([_entry(figure), healer], [{"def": _db.enemies["beggar_ghost"], "level": 1}])
	var shielded := _events(result, "update").filter(func(e: Dictionary) -> bool:
		return e["unit"]["uid"] == 1 and e["unit"]["statuses"].get("shield", 0) > 0)
	assert_false(shielded.is_empty())


func test_recipe_figures_fight() -> void:
	var result := BattleSimulator.simulate([{"def": _db.figures["midas_scales"], "level": 1}],
		[{"def": _db.enemies["beggar_ghost"], "level": 1}], 20)
	var start: Array = _events(result, "update").filter(func(e: Dictionary) -> bool: return e["unit"]["uid"] == 1)
	assert_almost_eq(float(start[0]["unit"]["multiplier"]), 1.4, 0.001, "1.2 + 0.1 × 2")


# --- Occasions ---------------------------------------------------------------------

func test_altar_event_and_candle() -> void:
	var run := RunState.new_run(_db, 4)
	run.row = [_fig("spark_bearer"), _fig("enraged_one"), null]
	run.souls = 4
	run.start_event("fusion_altar")
	assert_true(run.resolve_event("fuse"))
	assert_eq(run.fusion_offer["source"], "altar")
	assert_true(run.fuse(0, 1))
	assert_true(run.event["resolved"])
	var candle_run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), null], "")
	candle_run.fusion_offer = {}
	candle_run.tarots = ["ritual_candle"]
	assert_true(candle_run.start_candle_fusion())
	candle_run.decline_fusion()
	assert_eq(candle_run.tarots, ["ritual_candle"], "declining keeps the candle")
	assert_true(candle_run.start_candle_fusion())
	assert_true(candle_run.fuse(0, 1))
	assert_true(candle_run.tarots.is_empty())


func test_fusion_survives_serialization() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), null])
	run.fuse(0, 1)
	var copy := RunState.from_dict(_db, run.to_dict())
	assert_eq(copy.row[0]["def_id"], "spark_fury")
	assert_eq(copy.row[0]["recipe_parts"], ["spark_bearer", "enraged_one"])

func test_coin_thrower_throws_every_second_turn() -> void:
	var thrower: Dictionary = _db.enemies["coin_thrower"]
	assert_eq(int(thrower["ability"].get("every", 1)), 2)
	var big: Dictionary = _db.figures["coin_squire"].duplicate(true)
	big["health"] = 60
	var player := [{"def": big, "level": 1}, {"def": big, "level": 1}]
	var result := BattleSimulator.simulate(player, [{"def": {"id": "dummy_front", "attack": 0, "health": 60}, "level": 1}, {"def": thrower, "level": 1}], 0)
	var turns := []
	var turn := 0
	for event in result["events"]:
		if event["type"] == "turn":
			turn = event["turn"]
		elif event["type"] == "trigger" and event["effect"] == "damage":
			turns.append(turn)
	assert_true(turns.size() >= 2, "it throws more than once in a long battle")
	for t in turns:
		assert_eq((t - 1) % 2, 0, "only on turns 1, 3, 5 ...")


func test_candle_works_right_after_buying_it_at_the_black_market() -> void:
	var run := RunState.new_run(_db, 7)
	run.row = [_fig("spark_bearer"), _fig("enraged_one"), null]
	run.gold = 30
	run.flags["force_candle"] = true
	run.start_event("black_market")
	assert_true(run.resolve_event("buy_candle"))
	assert_eq(run.tarots, ["ritual_candle"])
	assert_true(run.start_candle_fusion(), "usable on the event screen")
	assert_true(run.fuse(0, 1))
	assert_true(run.tarots.is_empty(), "the candle is used up")
	assert_false(run.event.get("resolved", false), "the market stays open")
	run.tarots = ["ritual_candle"]
	run.open_pack = {"items": [{"kind": "tarot", "id": "fool"}]}
	assert_false(run.start_candle_fusion(), "not while a pack is open")


func test_fusions_chain_at_one_occasion() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), _fig("mistress_of_embers")])
	run.souls = 3
	assert_true(run.fuse(0, 1), "first step is free")
	assert_false(run.fusion_offer.is_empty(), "the next step of the path is possible: the occasion stays open")
	assert_true(run.fuse(0, 2), "second step costs souls")
	assert_eq(run.souls, 3 - RunState.CHAIN_SOULS)
	assert_true(run.fusion_offer.is_empty(), "nothing left to fuse: the occasion ends")


func test_altar_charges_every_chained_step() -> void:
	var run := _run_with([_fig("spark_bearer"), _fig("enraged_one"), _fig("mistress_of_embers")], "altar")
	run.souls = 10
	assert_true(run.fuse(0, 1))
	var costs: Array = _db.fusion["altar_costs"]
	assert_eq(run.souls, 10 - int(costs[1]))
	assert_true(run.fuse(0, 2))
	assert_eq(run.souls, 10 - int(costs[1]) - int(costs[2]))


func test_final_form_ascends_with_its_ace() -> void:
	var run := _run_with([_fig("inferno_mistress"), _fig("ace_of_wands"), null])
	run.fusion_offer = {"source": "altar", "left": 1}
	var preview := Fusion.preview(run, 0, 1)
	assert_eq(preview["reason"], "")
	assert_eq(preview["recipe"], "sun_inferno")
	assert_eq(int(preview["stage"]), 3)
	var ascended := _run_with([_fig("sun_inferno"), _fig("ace_of_wands"), null])
	ascended.fusion_offer = {"source": "altar", "left": 1}
	assert_eq(Fusion.preview(ascended, 0, 1)["reason"], "final", "the ascended form is the end")


func test_fusion_bond_and_chain_echo() -> void:
	var run := _run_with([_fig("inferno_mistress"), _fig("golden_bastion"), _fig("spark_bearer")])
	var team := run.player_battle_team()
	var mistress: Dictionary = team.filter(func(e): return e["def"]["id"] == "inferno_mistress")[0]
	assert_gt(int(mistress["bonus_health"]), 0, "Fusionsbund: two fusion figures strengthen each other")
	var spark: Dictionary = team.filter(func(e): return e["def"]["id"] == "spark_bearer")[0]
	assert_false(spark["sources"].has("fusion_bond"), "plain figures get nothing")
	var a := {"def": _db.figures["midas_apotheosis"], "level": 1}  # turn start: +attack
	var b := {"def": _db.figures["crimson_grail"], "level": 1}  # turn start: heals the one in front
	var result := BattleSimulator.simulate([a, b], [{"def": {"id": "dummy", "attack": 1, "health": 60}, "level": 1}], 0)
	var echoes: Array = result["events"].filter(func(e): return e["type"] == "echo")
	assert_false(echoes.is_empty(), "Ketten-Echo: the second fusion figure answers the first")


func test_chain_echo_does_not_stack_battle_start_buffs() -> void:
	var a := {"def": _db.figures["sun_inferno"], "level": 3}
	var b := {"def": _db.figures["midas_apotheosis"], "level": 3}
	var result := BattleSimulator.simulate([a, b], [{"def": {"id": "dummy", "attack": 1, "health": 3000}, "level": 1}], 30)
	var biggest := 0
	for e in result["events"]:
		if e["type"] == "damage" and int(e["uid"]) == 3:
			biggest = maxi(biggest, int(e["amount"]))
	assert_lt(biggest, 400, "no runaway multipliers from repeated echoes (was 1411)")


func test_lifesteal_share_grows_gently_on_endless_levels() -> void:
	var unit := BattleUnit.from_definition({"id": "t", "attack": 1, "health": 5}, BattleSimulator.PLAYER, 1, 5)
	assert_almost_eq(unit.level_value({"values": [0.5, 0.75, 1.0]}), 1.5, 0.001, "a share: +0.25 per level")
	assert_almost_eq(unit.level_value({"effect": "lifesteal", "values": [0.5, 0.75, 1.0]}), 1.0, 0.001, "lifesteal stops at 100 %")
	assert_eq(int(unit.level_value({"values": [1, 2, 3]})), 7, "an amount: grows by at least half per level")
