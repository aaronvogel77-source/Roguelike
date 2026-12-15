extends SceneTree
## Quick look at the salvo prototype: plays a few random salvo battles and
## prints how long they last and how big the salvos get.
func _init() -> void:
	var db := ContentDb.load_default()
	var ids: Array = db.figures.values().filter(func(f: Dictionary) -> bool: return f.get("salvo", false)).map(func(f: Dictionary) -> String: return f["id"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var turns := 0
	var wins := 0
	var biggest := 0
	var n := 200
	for i in n:
		var team: Array = []
		for k in 4:
			team.append({"def": db.figures[ids[rng.randi_range(0, ids.size() - 1)]], "level": 1})
		var enemy := DebugTeams.random_enemy_team(db, rng, 4, 1)
		var result := BattleSimulator.simulate(team, enemy, 20, {"salvo": true})
		turns += int(result["turns"])
		if result["victory"]:
			wins += 1
		for e in result["events"]:
			if e["type"] == "salvo" and e["side"] == 0:
				biggest = maxi(biggest, int(e["damage"]))
	print("battles %d  avg turns %.1f  wins %d  biggest salvo %d" % [n, float(turns) / n, wins, biggest])
	quit()
