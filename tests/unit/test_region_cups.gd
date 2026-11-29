extends GutTest
## The Sunken Abbey (cups region): blessing, tides and depths.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _unit(attack: int, health: int, id: String = "u") -> Dictionary:
	return {"id": id, "attack": attack, "health": health}


func test_region_exists_with_enemies_and_two_bosses() -> void:
	assert_true(_db.regions.has("cups"))
	assert_gte(_db.regular_enemies(1, "cups").size(), 6, "enough act-1 enemies for variety")
	var ids: Array = []
	for boss in JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json"))["bosses"]:
		if boss["region"] == "cups":
			ids.append(boss["id"])
	assert_eq(ids, ["drowned_abbess", "leviathan"])


func test_tides_swap_front_and_rear_every_third_turn() -> void:
	var team := [_unit(0, 50, "front"), _unit(0, 50, "middle"), _unit(0, 50, "rear")]
	var result := BattleSimulator.simulate(team, [_unit(1, 200)], 0, {"tides": true})
	var swaps: Array = result["events"].filter(func(e): return e["type"] == "swap")
	assert_gt(swaps.size(), 0, "the tide swaps")
	assert_eq(swaps[0]["uids"], [1, 3], "front and rear")


func test_depths_bring_every_enemy_back_once() -> void:
	var result := BattleSimulator.simulate([_unit(20, 200)], [_unit(1, 10, "a")], 0, {"depths": true})
	var revives: Array = result["events"].filter(func(e): return e["type"] == "revive")
	assert_eq(revives.size(), 1, "comes back exactly once")
	assert_eq(int(revives[0]["health"]), 3, "back with a third of its health (10 / 3)")
