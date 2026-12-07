extends GutTest
## Abyss relics (owner 06.12.: at least 10, 3 to choose) and the caps the texts promise.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _endless_run(relic: String, antes: int) -> RunState:
	var run := RunState.new_run(_db, 8)
	run.endless = true
	run.act = RunState.ACTS + antes
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, {"uid": 2, "def_id": "spark_bearer", "xp": 0},
		{"uid": 3, "def_id": "well_witch", "xp": 0}]
	run.relics = [relic]
	run.relic_meta[relic] = {"rarity": 0, "since": run.act}
	return run


func _abilities(entry: Dictionary, effect: String) -> Array:
	return entry["abilities"].filter(func(a: Dictionary) -> bool: return a.get("effect") == effect)


func test_at_least_ten_abyss_relics_and_three_choices() -> void:
	assert_gte(_db.items["endless_relics"].size(), 10)
	assert_eq(int(_db.items["packs"]["types"]["endless_relic"]["choices"]), 3)
	for relic in _db.items["endless_relics"]:
		var key := "RELIC_" + String(relic["id"]).to_upper()
		assert_ne(tr(key), key, key + " has a name")
		assert_ne(tr(key + "_DESC"), key + "_DESC", key + " has a text")


func test_crown_and_engine_are_capped() -> void:
	var crown := _endless_run("abyss_crown", 30)
	assert_almost_eq(float(crown.player_battle_team()[0]["pct_attack"]), 0.6, 0.001, "crown: at most +60 %")
	var engine := _endless_run("eternal_engine", 30)
	assert_almost_eq(float(engine.player_battle_team()[0]["pct_attack"]), 1.5, 0.001, "engine: at most ×2.5")


func test_maw_hits_every_enemy_once_and_is_not_echoed() -> void:
	var team := _endless_run("abyss_maw", 4).player_battle_team()
	var maws: Array = []
	for entry in team:
		maws.append_array(_abilities(entry, "damage_pct"))
	assert_eq(maws.size(), 1, "only one figure carries it")
	assert_eq(int(maws[0]["values"][0]), 12, "3 % per endless ante")
	assert_true(maws[0].get("no_echo", false))
	assert_eq(int(_abilities(_endless_run("abyss_maw", 40).player_battle_team()[0], "damage_pct")[0]["values"][0]), 30, "at most 30 %")


func test_veil_choir_spring_reaper() -> void:
	var veil := _endless_run("abyss_veil", 5).player_battle_team()
	assert_almost_eq(float(veil[0]["damage_taken"]), 0.85, 0.001)
	var choir := _endless_run("abyss_choir", 20).player_battle_team()
	assert_almost_eq(float(choir[0]["ability_mult"]), 1.5, 0.001, "at most ×1.5")
	var spring := _endless_run("abyss_spring", 3).player_battle_team()
	assert_eq(_abilities(spring[2], "heal_pct").size(), 1, "the cup figure heals")
	assert_eq(_abilities(spring[0], "heal_pct").size(), 0, "the coin figure does not")
	var reaper := _endless_run("abyss_reaper", 15).player_battle_team()
	assert_almost_eq(float(_abilities(reaper[0], "execute_below")[0]["values"][0]), 0.2, 0.001, "at most 20 %")


func test_pyre_moon_and_hoard_grow_per_ante() -> void:
	var pyre := TeamBuilder.status_bonus(_endless_run("abyss_pyre", 3))
	assert_eq(int(pyre["burn"]["wands"]), 3)
	var moon := TeamBuilder.status_bonus(_endless_run("abyss_moon", 20))
	assert_eq(int(moon["bleed"]["swords"]), 8, "at most 8 more")
	var plain := TeamBuilder.gold_after_win(_endless_run("abyss_crown", 2))
	assert_eq(TeamBuilder.gold_after_win(_endless_run("abyss_hoard", 2)), plain + 2)


func test_growing_relics_flat_bonus_stops_at_ten() -> void:
	var run := _endless_run("book_of_dead", 0)
	run.act = 3
	run.endless = false
	var base := int(run.player_battle_team()[0]["bonus_attack"])
	run.relic_growth["book_of_dead"] = int(RunState.GROWTH["book_of_dead"]["per"]) * 30
	assert_eq(run.growth_steps("book_of_dead"), 30)
	assert_eq(int(run.player_battle_team()[0]["bonus_attack"]), base + TeamBuilder.GROW_FLAT_CAP, "flat +1 per step stops at +10")
