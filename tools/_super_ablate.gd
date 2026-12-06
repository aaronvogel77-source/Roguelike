extends SceneTree
## Supertester without one figure at a time (finals only, 20 seeds).
func _init() -> void:
	var db := ContentDb.load_default()
	for ban in ["", "gold_armored", "golden_scales", "king_midas", "drowned_king"]:
		var opts := {} if ban == "" else {"locked": {"banned_figures": [ban]}}
		var r := BalanceLab.batch(db, 20, ["Supertester"], opts)
		print("%-14s %s" % [ban if ban != "" else "Basis", BalanceLab.rate(r["wins"], r["runs"])])
	quit()
