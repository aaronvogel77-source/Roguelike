extends GutTest
## Owner 07.12.: "ability ×" and the family echo work on every figure ability,
## not only on the plain amounts (shield, burn, damage ...).
## Each test runs the same battle three times: plain, with ability ×1.5 and
## with one echo charge, and checks that the boosted runs measurably differ.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


# --- Helpers ---------------------------------------------------------------------

func _entry(def_id: String, extra := {}) -> Dictionary:
	return ({"def": _db.figures[def_id], "level": 1} as Dictionary).merged(extra)


## A dummy enemy with exact values (and optional abilities).
func _dummy(attack: int, health: int, abilities := []) -> Dictionary:
	return {"def": {"id": "dummy", "attack": attack, "health": health}, "level": 1, "abilities": abilities}


func _sim(team: Array, enemies: Array, gold := 0) -> Dictionary:
	return BattleSimulator.simulate(team, enemies, gold)


## The three runs: plain, ability ×1.5, one echo, for the figure at `index`.
func _three(team: Array, enemies: Array, gold := 0, index := 0) -> Array:
	var out := []
	for extra in [{}, {"ability_mult": 1.5}, {"echo": 1}]:
		var boosted := team.duplicate(true)
		boosted[index] = (boosted[index] as Dictionary).merged(extra, true)
		out.append(_sim(boosted, enemies.duplicate(true), gold))
	return out


func _events(result: Dictionary, type: String) -> Array:
	return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == type)


## The highest value a snapshot field (or a status) reached for a unit.
func _max_of(result: Dictionary, uid: int, field: String, until_turn := 999) -> float:
	var best := 0.0
	var turn := 0
	for e: Dictionary in result["events"]:
		if e["type"] == "turn":
			turn = int(e["turn"])
			if turn > until_turn:
				break
		if e["type"] != "update" or int(e["unit"]["uid"]) != uid:
			continue
		var unit: Dictionary = e["unit"]
		var value: float = float(unit[field]) if unit.has(field) else float(unit["statuses"].get(field, 0))
		best = maxf(best, value)
	return best


func _first_damage(result: Dictionary, source: String) -> int:
	for e: Dictionary in result["events"]:
		if e["type"] == "damage" and e["source"] == source:
			return int(e["amount"])
	return 0


func _revives(result: Dictionary) -> Array:
	return _events(result, "revive")


func _triggers(result: Dictionary, effect: String) -> int:
	return result["events"].filter(func(e: Dictionary) -> bool:
		return e["type"] == "trigger" and e["effect"] == effect).size()


# --- Coins ---------------------------------------------------------------------

func test_gold_armored_shield_per_gold() -> void:
	var runs := _three([_entry("gold_armored")], [_dummy(1, 200)], 40)
	var plain := _max_of(runs[0], 1, "shield", 0)
	assert_eq(plain, 10.0, "40 gold / 4 = 10 shield")
	assert_eq(_max_of(runs[1], 1, "shield", 0), 15.0, "ability ×1.5: 15")
	assert_eq(_max_of(runs[2], 1, "shield", 0), 20.0, "echo: twice")


func test_golden_scales_factor_and_suit_shield() -> void:
	var team := [_entry("golden_scales"), _entry("coin_squire")]
	var runs := _three(team, [_dummy(1, 200)], 40)
	# scales_gold on the back ally: 40 gold = 8 steps × 0.05 = ×1.4.
	assert_almost_eq(_max_of(runs[0], 2, "multiplier", 0), 1.4, 0.001)
	assert_almost_eq(_max_of(runs[1], 2, "multiplier", 0), 1.6, 0.001, "bonus part ×1.5")
	assert_gt(_max_of(runs[1], 1, "shield", 0), _max_of(runs[0], 1, "shield", 0), "suit shield grows too")
	# Two echo charges: the shield repeats, then the factor grows (no second factor).
	var echoed := _sim([_entry("golden_scales", {"echo": 2}), _entry("coin_squire")], [_dummy(1, 200)], 40)
	assert_almost_eq(_max_of(echoed, 2, "multiplier", 0), 1.6, 0.001, "echo: bonus part +50 %")


func test_king_midas_factor_grows_with_ability_and_echo() -> void:
	var runs := _three([_entry("king_midas")], [_dummy(1, 500)], 20)
	assert_almost_eq(_max_of(runs[0], 1, "multiplier", 0), 3.0, 0.001, "1 + 20/10, cap ×3")
	assert_almost_eq(_max_of(runs[1], 1, "multiplier", 0), 4.0, 0.001, "bonus ×1.5, cap grows")
	assert_almost_eq(_max_of(runs[2], 1, "multiplier", 0), 4.0, 0.001, "echo: bonus +50 %")
	assert_eq(_events(runs[2], "echo").size(), 1)


func test_midas_forms_echo_grows_the_factor() -> void:
	for id in ["midas_scales", "midas_throne"]:
		var runs := _three([_entry(id)], [_dummy(1, 500)], 30)
		var plain := _max_of(runs[0], 1, "multiplier", 0)
		assert_almost_eq(plain, 1.5, 0.001, id + ": 1.2 + 0.3")
		assert_almost_eq(_max_of(runs[1], 1, "multiplier", 0), 1.75, 0.001, id + ": ability ×")
		if id == "midas_scales":
			assert_almost_eq(_max_of(runs[2], 1, "multiplier", 0), 1.75, 0.001, id + ": echo")


func test_corpse_pawner_gold_amount_and_one_more_time() -> void:
	var team := [_entry("coin_squire"), _entry("coin_squire"), _entry("coin_squire"), _entry("coin_squire"),
		_entry("corpse_pawner", {"bonus_health": 200})]
	var runs := _three(team, [_dummy(50, 5000)], 0, 4)
	assert_eq(int(runs[0]["gold_after"]), 3, "1 gold, three times")
	assert_eq(int(runs[1]["gold_after"]), 6, "2 gold, three times")
	assert_eq(int(runs[2]["gold_after"]), 4, "echo: a fourth time")


func test_ace_of_coins_interest_shield() -> void:
	var runs := _three([_entry("ace_of_coins")], [_dummy(1, 200)], 25)
	assert_eq(_max_of(runs[0], 1, "shield", 0), 10.0)
	assert_eq(_max_of(runs[1], 1, "shield", 0), 15.0)
	assert_gt(_max_of(runs[2], 1, "shield", 0), 10.0)


func test_usurer_attack_per_gold() -> void:
	var usurer := {"def": {"id": "usurer_test", "attack": 3, "health": 20, "ability":
		{"trigger": "battle_start", "target": "self", "effect": "attack_per_ten_gold", "values": [2, 2, 3],
			"per": 20, "caps": [10, 20, 30]}}, "level": 1}
	var runs := _three([usurer], [_dummy(1, 500)], 150)
	assert_eq(int(_max_of(runs[0], 1, "attack", 0)), 13, "capped +10")
	assert_eq(int(_max_of(runs[1], 1, "attack", 0)), 18, "+15 with ability ×")
	assert_eq(int(_max_of(runs[2], 1, "attack", 0)), 23, "echo: again")


# --- Wands ---------------------------------------------------------------------

func test_burn_auras_grow_with_ability_and_echo() -> void:
	# Spark bearer III sets 3 burn; the aura figure stands behind it.
	for id in ["mistress_of_embers", "ash_throne", "phoenix_king"]:
		var team := [{"def": _db.figures["spark_bearer"], "level": 3, "bonus_health": 100}, _entry(id)]
		var runs := _three(team, [_dummy(1, 500)], 0, 1)
		var plain := _first_damage(runs[0], "burn")
		assert_eq(plain, 4, id + ": 3 × 1.5")
		assert_eq(_first_damage(runs[1], "burn"), 5, id + ": 3 × 1.75")
		assert_eq(_first_damage(runs[2], "burn"), 5, id + ": echo on the aura")


func test_ember_smith_shield_and_once_more_per_turn() -> void:
	# The fury burns twice per turn (on its hit and when hit): two chances.
	var team := [{"def": _db.figures["spark_fury"], "level": 1, "bonus_health": 100}, _entry("ember_smith")]
	var runs := _three(team, [_dummy(1, 500)], 0, 1)
	var plain := _max_of(runs[0], 2, "shield", 1)
	assert_eq(plain, 1.0, "once per turn")
	assert_eq(_max_of(runs[1], 2, "shield", 1), 2.0, "ability ×: 2 shield")
	assert_eq(_max_of(runs[2], 2, "shield", 1), 2.0, "echo: a second time this turn")


# --- Cups ----------------------------------------------------------------------

func test_blood_drinker_lifesteal() -> void:
	var team := [_entry("blood_drinker", {"bonus_attack": 20, "bonus_health": 40})]
	var runs := _three(team, [_dummy(8, 400)])
	var heal := func(r: Dictionary) -> int:
		var sum := 0
		for e in _events(r, "heal"):
			sum += int(e["amount"])
		return sum
	assert_gt(int(heal.call(runs[1])), int(heal.call(runs[0])), "share and turn cap grow")


func test_chalice_revive_health_and_one_more() -> void:
	var team := [_entry("coin_squire"), _entry("coin_squire"), _entry("chalice_of_return", {"bonus_health": 100})]
	var runs := _three(team, [_dummy(30, 5000)], 0, 2)
	assert_eq(_revives(runs[0]).size(), 1)
	assert_eq(int(_revives(runs[0])[0]["health"]), 2)
	assert_eq(int(_revives(runs[1])[0]["health"]), 3, "health ×1.5")
	assert_eq(_revives(runs[2]).size(), 2, "echo: one more ally")


func test_ace_of_cups_revive_health_and_one_more() -> void:
	var team := [_entry("coin_squire", {"bonus_health": 6}), _entry("coin_squire", {"bonus_health": 6}),
		_entry("ace_of_cups", {"bonus_health": 100})]
	var runs := _three(team, [_dummy(30, 5000)], 0, 2)
	assert_eq(_revives(runs[0]).size(), 1)
	assert_eq(int(_revives(runs[0])[0]["health"]), 5, "half of 10")
	assert_eq(int(_revives(runs[1])[0]["health"]), 8, "×1.5, at most full")
	assert_eq(_revives(runs[2]).size(), 2, "echo: one more ally")


func test_drowned_king_absorbs_more() -> void:
	var team := [_entry("coin_squire", {"bonus_attack": 7, "bonus_health": 4}), _entry("drowned_king", {"bonus_health": 100})]
	var runs := _three(team, [_dummy(20, 5000)], 0, 1)
	# 8 attack × 25 % = +2 (plain), × 37.5 % = +3.
	assert_eq(int(_max_of(runs[0], 2, "attack")), 6)
	assert_eq(int(_max_of(runs[1], 2, "attack")), 7)
	assert_gt(int(_max_of(runs[2], 2, "attack")), 6, "echo: absorbs once more")


func test_well_witch_curse_and_cap() -> void:
	var team := [_entry("well_witch", {"bonus_health": 200})]
	var runs := _three(team, [_dummy(1, 2000)])
	var enemy := 2
	assert_eq(int(_max_of(runs[0], enemy, "curse")), 4, "cap 4")
	assert_eq(int(_max_of(runs[1], enemy, "curse")), 6, "curse 2, cap 6")
	assert_eq(int(_max_of(runs[0], enemy, "curse", 1)), 1)
	assert_eq(int(_max_of(runs[2], enemy, "curse", 1)), 2, "echo: once more in turn 1")


# --- Swords --------------------------------------------------------------------

func test_executioner_threshold_and_next_target() -> void:
	# Executioner attack 4: the front enemy is left with 4 health.
	var runs := _three([_entry("executioner", {"bonus_health": 50})], [_dummy(1, 8), _dummy(1, 3)])
	var executes := func(r: Dictionary) -> int:
		return r["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and e["source"] == "execute").size()
	assert_false(_events(runs[0], "damage").any(func(e: Dictionary) -> bool:
		return e["source"] == "execute" and int(e["uid"]) == 2), "4 health is above threshold 3")
	assert_true(_events(runs[1], "damage").any(func(e: Dictionary) -> bool:
		return e["source"] == "execute" and int(e["uid"]) == 2), "threshold 5 with ability ×")
	# Echo: front enemy left with 2 → executed; the repeat executes the next one (3 health).
	var echoed := _sim([_entry("executioner", {"bonus_health": 50, "echo": 1})], [_dummy(1, 6), _dummy(1, 3)])
	var plain := _sim([_entry("executioner", {"bonus_health": 50})], [_dummy(1, 6), _dummy(1, 3)])
	assert_eq(int(executes.call(echoed)), 2, "echo: the next enemy too")
	assert_eq(int(executes.call(plain)), 1, "without echo only the front one")
	assert_eq(_events(echoed, "echo").size(), 1)


func test_echo_is_kept_when_the_repeat_does_nothing() -> void:
	# A lone enemy: the execute repeat has no next target, the charge stays unused.
	var result := _sim([_entry("executioner", {"bonus_health": 50, "echo": 1})], [_dummy(1, 6)])
	assert_eq(_events(result, "echo").size(), 0, "no echo shown, no charge used")


func test_clear_blade_bleed_per_shield_and_echo() -> void:
	var shielded := [{"trigger": "battle_start", "target": "self", "effect": "gain_shield", "values": [4, 4, 4]}]
	var runs := _three([_entry("clear_blade", {"bonus_health": 50})], [_dummy(1, 500, shielded)])
	var enemy := 2
	assert_eq(int(_max_of(runs[0], enemy, "bleed", 0)), 4, "1 bleed per shield point")
	assert_eq(int(_max_of(runs[1], enemy, "bleed", 0)), 8, "2 per point with ability ×")
	assert_eq(int(_max_of(runs[2], enemy, "bleed", 0)), 8, "echo: the stripped shields bleed again")


func test_the_judge_detonation_factor() -> void:
	var team := [_entry("the_judge", {"bonus_health": 50}), _entry("cutthroat")]
	var runs := _three(team, [_dummy(1, 500)])
	assert_eq(_first_damage(runs[0], "ability"), 6, "3 bleed × 2")
	assert_eq(_first_damage(runs[1], "ability"), 9, "3 bleed × 3")
	assert_gt(_triggers(runs[2], "detonate_bleed"), _triggers(runs[0], "detonate_bleed"))


func test_ace_of_swords_bleed_growth() -> void:
	var team := [_entry("ace_of_swords", {"bonus_health": 50}), _entry("cutthroat")]
	var runs := _three(team, [_dummy(1, 500)])
	var enemy := 3
	assert_eq(int(_max_of(runs[0], enemy, "bleed", 1)), 6, "3 doubled")
	assert_eq(int(_max_of(runs[1], enemy, "bleed", 1)), 8, "+5 with ability ×")
	assert_eq(int(_max_of(runs[2], enemy, "bleed", 1)), 12, "echo: doubled again")


# --- Caps ----------------------------------------------------------------------

func test_shares_stay_capped() -> void:
	var unit := BattleUnit.from_definition(_db.figures["coin_squire"], 0, 1, 1)
	unit.ability_mult = 3.0
	assert_almost_eq(unit.level_value({"effect": "execute_below", "values": [0.3, 0.3, 0.3]}), 0.5, 0.001, "at most 50 %")
	assert_almost_eq(unit.level_value({"effect": "absorb", "values": [0.8, 0.8, 0.8]}), 1.0, 0.001, "at most all")
	assert_almost_eq(unit.level_value({"effect": "burn_mult", "values": [2.5, 2.5, 2.5], "trigger": "aura"}),
		BattleUnit.BONUS_FACTOR_CAP, 0.001, "aura factor capped")
	assert_eq(int(unit.level_value({"effect": "gain_shield", "values": [3, 3, 3], "gear": true})), 3, "equipment stays")
