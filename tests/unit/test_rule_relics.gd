extends GutTest
## Rule-breaker relics (owner 04.12.).

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _sim(player: Array, enemies: Array, rules: Array) -> Dictionary:
	return BattleSimulator.simulate(player, enemies, 0, {"rules": rules})


func _count(result: Dictionary, rule: String) -> int:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "rule" and e["rule"] == rule).size()


func test_second_lance_lets_the_second_figure_strike() -> void:
	var team := [{"def": _db.figures["coin_squire"], "level": 1}, {"def": _db.figures["spark_bearer"], "level": 1}]
	var foes := [{"def": _db.enemies["vault_warden"], "level": 3}]
	assert_eq(_count(_sim(team, foes, []), "second_lance"), 0)
	assert_gt(_count(_sim(team, foes, ["second_lance"]), "second_lance"), 0, "the second figure strikes")


func test_reaper_scythe_carries_overkill_on() -> void:
	var strong := {"def": _db.figures["coin_squire"], "level": 1, "bonus_attack": 40}
	var foes := [{"def": _db.enemies["beggar_ghost"], "level": 1}, {"def": _db.enemies["beggar_ghost"], "level": 1}]
	var result := _sim([strong], foes, ["reaper_scythe"])
	assert_gt(_count(result, "reaper_scythe"), 0)
	assert_lte(int(result["turns"]), 1, "both enemies fall in the first exchange")


func test_echo_bell_repeats_battle_start() -> void:
	var team := [{"def": _db.figures["coin_squire"], "level": 1}]
	var foes := [{"def": _db.enemies["vault_warden"], "level": 3}]
	var shields := func(result: Dictionary) -> int:
		return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "trigger" and e["effect"] == "gain_shield").size()
	assert_eq(shields.call(_sim(team, foes, ["echo_bell"])), shields.call(_sim(team, foes, [])) + 1)


func test_undying_flame_keeps_burn() -> void:
	var sim := BattleSimulator.new()
	sim.rules = ["undying_flame"]
	var foe: BattleUnit = sim._make_unit({"def": _db.enemies["vault_warden"], "level": 3}, 1)
	foe.health = 999
	foe.max_health = 999
	sim.rows = [[], [foe]]
	foe.add_status(BattleUnit.STATUS_BURN, 8)
	sim._tick_damage_over_time()
	assert_eq(foe.status(BattleUnit.STATUS_BURN), 8, "up to the cap it never goes out")
	foe.add_status(BattleUnit.STATUS_BURN, 12)
	sim._tick_damage_over_time()
	assert_eq(foe.status(BattleUnit.STATUS_BURN), 19, "above the cap it fades as usual, never lowered")


func test_dusk_clock_delays_the_darkness_for_the_player() -> void:
	var team := [{"def": _db.figures["coin_squire"], "level": 1, "bonus_health": 500}]
	var foes := [{"def": _db.enemies["vault_warden"], "level": 3, "bonus_health": 500}]
	var first_decay_hit := func(result: Dictionary) -> int:
		for e in result["events"]:
			if e["type"] == "damage" and e.get("source", "") == "decay" and e["uid"] == 1:
				return int(e.get("turn", 0)) if e.has("turn") else result["events"].find(e)
		return -1
	var plain: int = first_decay_hit.call(_sim(team, foes, []))
	var delayed: int = first_decay_hit.call(_sim(team, foes, ["dusk_clock"]))
	assert_true(delayed == -1 or delayed > plain, "the darkness hits the player later")


func test_mirror_copies_the_left_relic_and_throne_counts_empty_places() -> void:
	var run := RunState.new_run(_db, 3)
	run.relics = ["vanguard_banner", "mirror_relic"]
	assert_eq(run.effective_relics(), ["vanguard_banner", "vanguard_banner"])
	run.relics = ["mirror_relic", "crown_jewel"]
	assert_eq(run.effective_relics(), ["crown_jewel"], "nothing to copy at the far left")
	run.relics = ["empty_throne", "mirror_relic"]
	assert_eq(run.effective_relics(), ["empty_throne"], "the throne is not copied")
	run.relics = ["empty_throne"]
	run.relic_meta["empty_throne"] = {"rarity": 0, "since": run.act}
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, null, null]
	assert_almost_eq(float(run.player_battle_team()[0]["pct_attack"]), 0.6, 0.001, "two empty places: +60 %")


func test_twilight_seal_joins_twin_families() -> void:
	var run := RunState.new_run(_db, 3)
	run.relics = ["twilight_seal"]
	run.row = [{"uid": 1, "def_id": "spark_bearer", "xp": 0}, null, null]
	var entry: Dictionary = run.player_battle_team()[0]
	assert_has(entry["suits"], "swords", "a wand figure counts as swords too")


func test_relic_fit_does_not_roll_rarity() -> void:
	var run := RunState.new_run(_db, 3)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, null, null]
	TeamBuilder.relic_fit(run, "war_chest")
	assert_false(run.relic_meta.has("war_chest"), "a hint leaves no trace")
