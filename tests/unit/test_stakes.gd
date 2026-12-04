extends GutTest
## Stakes (Einsätze), owner 04.12.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func test_stake_rules_add_up() -> void:
	var plain := RunState.new_run(_db, 4, {"stake": 0})
	var high := RunState.new_run(_db, 4, {"stake": 8})
	assert_eq(high.stake, 8)
	assert_eq(high.relic_slots, plain.relic_slots - 1, "VIII: one relic place less")
	assert_eq(high.price_of("coin_squire"), plain.price_of("coin_squire") + 1, "VII: figures cost +1")
	assert_eq(high.interest_cap(), plain.interest_cap() - 1, "III: interest cap -1")
	plain.choose_enemy(0)
	high.choose_enemy(0)
	var entry: Dictionary = high.enemy_battle_team()[0]
	assert_eq(entry.get("health_multipliers", []), [RunState.STAKE_ENEMY_HEALTH], "II: enemies +10 % health")


func test_draw_loses_from_stake_six() -> void:
	var run := RunState.new_run(_db, 4, {"stake": 6})
	run.choose_enemy(0)
	run.apply_battle_result({"victory": true, "outcome": BattleSimulator.Outcome.DRAW, "gold_after": run.gold})
	assert_eq(run.stage, RunState.Stage.LOST)


func test_win_unlocks_the_next_stake_and_survives_saving() -> void:
	var meta := MetaState.new()
	var run := RunState.new_run(_db, 4, meta.run_options(_db, "novice"))
	run.stage = RunState.Stage.WON
	var result := meta.finish_run(run)
	assert_eq(meta.stake_unlocked, 1)
	assert_eq(int(result["new_stake"]), 1)
	assert_eq(int(meta.stake_wins["novice"]), 0)
	var loaded := MetaState.from_dict(meta.to_dict())
	assert_eq(loaded.stake_unlocked, 1)
	assert_eq(int(loaded.run_options(_db, "novice")["stake"]), 1)
