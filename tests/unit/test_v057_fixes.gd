extends GutTest
## Supervisor findings 07.12.: Golden Oath +10, Blood Rite once per bleed and
## per rite (mirror copy), Void Ward not echoed, Empty Throne hint capped.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _run(relics: Array) -> RunState:
	var run := RunState.new_run(_db, 8)
	run.row = [{"uid": 1, "def_id": "coin_squire", "xp": 0}, {"uid": 2, "def_id": "spark_bearer", "xp": 0}, null, null, null]
	run.relics = relics
	for r in relics:
		run.relic_meta[r] = {"rarity": 0, "since": run.act}
	return run


func _rites(entry: Dictionary) -> Array:
	return entry["abilities"].filter(func(a: Dictionary) -> bool: return a.get("effect") == "damage_pct" and a.get("trigger") == "on_ally_bleed")


func test_golden_oath_adds_ten_interest() -> void:
	var run := _run([])
	var before := run.interest_cap()
	run.pacts.append("golden_oath")
	assert_eq(run.interest_cap(), before + 10)


func test_blood_rite_once_per_event_and_mirror_counts_again() -> void:
	var single := _run(["blood_rite"]).player_battle_team()
	var keys := {}
	for entry in single:
		for rite in _rites(entry):
			keys[rite["once_per_event"]] = true
	assert_eq(keys.size(), 1, "one rite: one key shared by every figure (fires once per bleed)")
	var mirrored := _run(["blood_rite", "mirror_relic"]).player_battle_team()
	keys.clear()
	for rite in _rites(mirrored[0]):
		keys[rite["once_per_event"]] = true
	assert_eq(keys.size(), 2, "the mirror copy has its own key: it fires once more")


func test_void_ward_is_not_echoed() -> void:
	var run := _run(["void_ward"])
	run.endless = true
	run.act = RunState.ACTS + 4
	var wards: Array = run.player_battle_team()[0]["abilities"].filter(func(a: Dictionary) -> bool: return a.get("effect") == "gain_shield_pct")
	assert_eq(wards.size(), 1)
	assert_true(wards[0].get("no_echo", false))


func test_empty_throne_hint_stops_at_three() -> void:
	var run := _run([])
	assert_eq(TeamBuilder.relic_fit(run, "empty_throne"), 3)


func test_magician_gives_whole_copies_only() -> void:
	for value in RunState.TAROT_VALUES["magician"]:
		assert_eq(int(value) % RunState.XP_PER_DUPLICATE, 0, "whole copies (owner 07.12.)")
	assert_string_contains(ItemText.tarot_text_value("magician", 6.0), "2")
