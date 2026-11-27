extends GutTest
## Paket C: chain triggers ("an ally applies burn / bleed", "an ally is
## healed"), their depth limit, and overkill.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _unit(id: String, attack: int, health: int, ability: Dictionary = {}) -> Dictionary:
	var def := {"id": id, "name_key": id, "attack": attack, "health": health, "rank": "page", "suit": "wands"}
	if not ability.is_empty():
		def["ability"] = ability
	return {"def": def, "level": 1}


func _ab(trigger: String, target: String, effect: String, value: int) -> Dictionary:
	return {"trigger": trigger, "target": target, "effect": effect, "values": [value, value, value]}


func test_ally_burn_sets_off_a_chain() -> void:
	var burner := _unit("burner", 1, 20, _ab("battle_start", "front_enemy", "apply_burn", 2))
	var listener := _unit("listener", 1, 20, _ab("on_ally_burn", "self", "gain_attack", 1))
	var dummy := _unit("dummy", 0, 50)
	var result := BattleSimulator.simulate([burner, listener], [dummy], 0)
	var chained: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "trigger" and int(e.get("chain", 0)) > 0)
	assert_gt(chained.size(), 0, "the listener answered the burn")
	assert_gt(int(result["stats"]["chain"]), 0)


func test_chains_cannot_loop_forever() -> void:
	# Two figures that burn whenever the other burns: would loop without the limit.
	var a := _unit("a", 1, 30, _ab("on_ally_burn", "front_enemy", "apply_burn", 1))
	var b := _unit("b", 1, 30, _ab("on_ally_burn", "front_enemy", "apply_burn", 1))
	var starter := _unit("starter", 1, 30, _ab("battle_start", "front_enemy", "apply_burn", 1))
	var result := BattleSimulator.simulate([starter, a, b], [_unit("dummy", 0, 200)], 0)
	assert_true(result.has("outcome"), "the battle still ends")


func test_overkill_is_counted_and_paid() -> void:
	var big := _unit("big", 20, 10)
	var small := _unit("small", 0, 3)
	var result := BattleSimulator.simulate([big], [small], 0)
	assert_gte(int(result["stats"]["overkill"]), 17)
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	var before := run.gold
	run.apply_battle_result({"victory": true, "gold_after": run.gold, "stats": {"overkill": 40}})
	assert_eq(int(run.last_income.get("overkill", 0)), RunState.OVERKILL_MAX, "capped")
	assert_gte(run.gold - before, RunState.OVERKILL_MAX)


func test_chain_relics_add_listeners() -> void:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.relics = ["fuse_cord", "blood_rite", "spring_choir"]
	var entry: Dictionary = run.player_battle_team()[0]
	var triggers: Array = entry["abilities"].map(func(a: Dictionary) -> String: return a["trigger"])
	for t in ["on_ally_burn", "on_ally_bleed", "on_ally_heal"]:
		assert_has(triggers, t)


func test_ritual_circle_links_same_family_neighbours() -> void:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, {"uid": 2, "def_id": "king_midas", "xp": 0},
		null, {"uid": 3, "def_id": "golden_scales", "xp": 0}]
	assert_eq(TeamBuilder.ritual_links(run), [[0, 1]], "the empty place breaks the circle")
	var team := run.player_battle_team()
	assert_has(team[0]["sources"], "ritual")
	assert_has(team[1]["sources"], "ritual")
	assert_false("ritual" in team[2]["sources"])


func test_wheel_offered_after_a_boss_and_pays_by_segment() -> void:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.fight = 2  # boss fight
	run.apply_battle_result({"victory": true, "gold_after": run.gold, "stats": {}})
	assert_true(run.wheel_offer)
	run.gold = 20
	var result := run.spin_wheel_gold(6)
	assert_false(result.is_empty())
	assert_false(run.wheel_offer, "one spin per boss")
	var factor := 0
	for entry in RunState.WHEEL_GOLD:
		if entry[0] == result["segment"]:
			factor = int(entry[2])
	assert_eq(run.gold, 20 - 6 + 6 * factor)


func test_wheel_with_a_figure() -> void:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.wheel_offer = true
	run.row[0] = {"uid": 90, "def_id": "coin_squire", "xp": 0}
	var result := run.spin_wheel_figure(0)
	match result["segment"]:
		"lose":
			assert_null(run.row[0])
		"level":
			assert_eq(run.figure_level(run.row[0]), 2)
		"legend":
			assert_eq(run.row[0]["def_id"], "ace_of_coins")


func test_wheel_refuses_bad_bets() -> void:
	var run := RunState.new_run(_db, 7)
	run.choose_enemy(0)
	run.wheel_offer = true
	run.gold = 2
	assert_true(run.spin_wheel_gold(3).is_empty(), "not enough gold")
	assert_true(run.spin_wheel_gold(5).is_empty(), "not an allowed bet")
	assert_true(run.wheel_offer)
