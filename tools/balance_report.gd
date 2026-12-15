extends SceneTree
## Balancing report: every bot strategy plays many runs; prints win rates,
## where runs end, and which figures, relics, pacts, masters and bosses stand out.
## Every rate comes with its 95 % interval; --compare shows the change
## against an earlier report (* = the change is very likely real).
## Usage: godot --headless -s tools/balance_report.gd -- [runs per bot] [--out=new.json] [--compare=old.json]

var _old: Dictionary = {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := 120
	var out_path := ""
	var endless := false
	var salvo := false
	var stake := 0
	var only: Array = []  # --bots=Supertester,Stratege
	for arg in args:
		if arg.begins_with("--bots="):
			only = Array(arg.substr(7).split(","))
		if arg.begins_with("--early="):  # --early=1,1.08,1.18: test the early enemy strength
			EnemyGenerator.EARLY_STRENGTH = Array(arg.substr(8).split(",")).map(func(v: String) -> float: return float(v))
		if arg.begins_with("--bonus="):  # --bonus=0,3,5: test the gold bonus per difficulty
			EnemyGenerator.DIFFICULTY_BONUS = Array(arg.substr(8).split(",")).map(func(v: String) -> int: return int(v))
		if arg == "--salvo":  # Salven-Prototyp runs
			salvo = true
		if arg.begins_with("--trial_base="):  # --trial_base=20: the first trial's life
			TrialSimulator.HP_BASE = float(arg.substr(13))
		if arg.begins_with("--trial_growth="):  # --trial_growth=2.5: the trials' life per ante
			TrialSimulator.HP_GROWTH = float(arg.substr(15))
		if arg == "--endless":
			endless = true
		elif arg.begins_with("--stake="):
			stake = int(arg.substr(8))
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
		elif arg.begins_with("--compare="):
			var text := FileAccess.get_file_as_string(arg.substr(10))
			var parsed: Variant = JSON.parse_string(text)
			_old = parsed if parsed is Dictionary else {}
		elif arg.is_valid_int():
			runs = int(arg)
	var db := ContentDb.load_default()
	var report := {"stake": stake, "runs_per_bot": runs, "bots": {}, "figures": {}, "relics": {}, "pacts": {}, "masters": {}, "deaths": {}, "bosses": {},
		"equipment": {}, "endless_end": {}}
	for strategy in BalanceBot.STRATEGIES:
		if not only.is_empty() and not strategy in only:
			continue
		var stats := {"wins": 0, "battles": 0, "acts": {}, "fusions": 0, "rerolls": 0, "sold": 0, "packs": 0,
			"tarots": 0, "gold_end": 0, "power_end": 0.0}
		for seed_value in range(1, runs + 1):
			var bot := BalanceBot.create(strategy, seed_value)
			var run := bot.play(db, seed_value, {"endless": endless, "stake": stake, "salvo": salvo})
			var won := run.stage == RunState.Stage.WON or run.endless
			if run.endless:  # the ante where the endless run ended
				var ends: Array = report["endless_end"].get(strategy, [])
				ends.append(run.act)
				report["endless_end"][strategy] = ends
			stats["wins"] += 1 if won else 0
			stats["battles"] += run.battles_won
			var where := "Sieg" if won else "Akt %d %s" % [run.act, ["klein", "groß", "Boss"][run.fight]]
			stats["acts"][where] = stats["acts"].get(where, 0) + 1
			for key in ["fusions", "rerolls", "sold", "packs", "tarots"]:
				stats[key] += bot.log[key]
			stats["gold_end"] += run.gold
			for b in bot.log["battles"]:
				var st: Dictionary = report.get("stations", {})
				if not st.has(b["station"]):
					st[b["station"]] = {"n": 0, "won": 0, "mine": 0.0, "theirs": 0.0, "filled": 0, "diff": [0, 0, 0], "diff_won": [0, 0, 0]}
				var e: Dictionary = st[b["station"]]
				e["n"] += 1
				e["won"] += 1 if b["won"] else 0
				e["mine"] += b["mine"]
				e["theirs"] += b["theirs"]
				e["filled"] += b["filled"]
				e["diff"][clampi(b["difficulty"], 0, 2)] += 1
				e["diff_won"][clampi(b["difficulty"], 0, 2)] += 1 if b["won"] else 0
				report["stations"] = st
				# The same station split by region (e.g. "A1 K3 wands").
				var rk := "%s %s" % [b["station"], b.get("region", "coins")]
				var rs: Dictionary = report.get("region_stations", {})
				var r: Dictionary = rs.get(rk, {"n": 0, "won": 0})
				r["n"] += 1
				r["won"] += 1 if b["won"] else 0
				rs[rk] = r
				report["region_stations"] = rs
			if not won:
				report["deaths"][where] = report["deaths"].get(where, 0) + 1
				var boss := String(run.chosen_enemy.get("boss_id", ""))
				if boss != "":
					report["bosses"][boss] = report["bosses"].get(boss, 0) + 1
			for figure in run.row:
				if figure == null:
					continue
				var ids: Array = figure["fusion"]["parts"] if figure.has("fusion") else [figure["def_id"]]
				for id in ids:
					_count(report["figures"], id, won)
				if figure.has("fusion"):
					var master := String(Fusion.definition(db, figure)["fusion"]["master"])
					if master != "":
						_count(report["masters"], master, won)
			for figure in run.row:  # equipment worn at the end: base and rarity
				if figure != null and figure.has("equipment"):
					var gear: Dictionary = figure["equipment"]
					_count(report["equipment"], "%s/%s" % [gear["base"], db.items["rarities"][int(gear["rarity"])]], won)
					for affix in gear["affixes"]:
						_count(report["equipment"], "+" + String(affix["id"]), won)
			for id in run.relics:
				_count(report["relics"], id, won)
			for id in run.pacts:
				_count(report["pacts"], id, won)
		report["bots"][strategy] = stats
	_print(report, runs)
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "  "))
	quit()


func _count(table: Dictionary, id: String, won: bool) -> void:
	if not table.has(id):
		table[id] = {"seen": 0, "wins": 0}
	table[id]["seen"] += 1
	table[id]["wins"] += 1 if won else 0


func _print(report: Dictionary, runs: int) -> void:
	print("=== Bots (%d Runs je Bot) ===" % runs)
	for strategy in report["bots"]:
		var s: Dictionary = report["bots"][strategy]
		var change := ""
		if _old.get("bots", {}).has(strategy):
			var o: Dictionary = _old["bots"][strategy]
			change = "  " + BalanceLab.delta(int(o["wins"]), int(_old["runs_per_bot"]), int(s["wins"]), runs)
		print("%-15s Siege %s%s  Kämpfe Ø %.1f  Fusionen Ø %.2f  Packs Ø %.1f  Verkauft Ø %.1f  Neu gewürfelt Ø %.1f  Gold am Ende Ø %.0f" % [
			strategy, BalanceLab.rate(int(s["wins"]), runs), change, float(s["battles"]) / runs, float(s["fusions"]) / runs,
			float(s["packs"]) / runs, float(s["sold"]) / runs, float(s["rerolls"]) / runs, float(s["gold_end"]) / runs])
		var keys: Array = s["acts"].keys()
		keys.sort()
		var parts: Array = keys.map(func(k: String) -> String: return "%s %d" % [k, s["acts"][k]])
		print("                ", ", ".join(parts))
	if not report.get("endless_end", {}).is_empty():
		print("=== Endlos: Ende-Ante der Runs, die das Finale gewannen (Median / 90 %) ===")
		for strategy in report["endless_end"]:
			var ends: Array = report["endless_end"][strategy].duplicate()
			ends.sort()
			print("  %-16s %3d Runs   Median Ante %d   beste 10 %%: Ante %d   max %d" % [strategy, ends.size(),
				ends[ends.size() / 2], ends[mini(int(ends.size() * 0.9), ends.size() - 1)], ends[-1]])
	for table in ["figures", "relics", "pacts", "masters", "equipment"]:
		if not report.has(table):
			continue
		print("=== %s (gesehen am Run-Ende / Siegquote) ===" % table)
		var rows: Array = report[table].keys()
		rows.sort_custom(func(a: String, b: String) -> bool: return report[table][a]["seen"] > report[table][b]["seen"])
		for id in rows:
			var e: Dictionary = report[table][id]
			print("  %-22s %5d   %5.1f %%" % [id, e["seen"], 100.0 * e["wins"] / maxi(1, e["seen"])])
	print("=== Stationen (alle Bots): Kämpfe, Siegquote, Ø eigene Stärke, Ø Gegnerstärke, Ø Figuren, Wahl leicht/mittel/schwer ===")
	var st: Dictionary = report.get("stations", {})
	var names: Array = st.keys()
	names.sort()
	for k in names:
		var e: Dictionary = st[k]
		var change := ""
		if _old.get("stations", {}).has(k):
			var o: Dictionary = _old["stations"][k]
			change = "  " + BalanceLab.delta(int(o["won"]), int(o["n"]), int(e["won"]), int(e["n"]))
		print("  %-7s %5d  %s%s  %7.0f  %7.0f  %.1f  %s" % [k, e["n"], BalanceLab.rate(int(e["won"]), int(e["n"])), change,
			e["mine"] / e["n"], e["theirs"] / e["n"], float(e["filled"]) / e["n"], str(e["diff"])])
		# Win rate per chosen difficulty (only where it was chosen).
		var parts: Array = []
		for d in 3:
			var n := int(e["diff"][d])
			if n > 0 and not k.ends_with("K3"):
				parts.append("%s %s" % [["leicht", "mittel", "schwer"][d], BalanceLab.rate(int(e["diff_won"][d]), n)])
		if not parts.is_empty():
			print("            ", "  ·  ".join(parts))
	print("=== Stationen je Gebiet ===")
	var rs: Dictionary = report.get("region_stations", {})
	var rnames: Array = rs.keys()
	rnames.sort()
	for k in rnames:
		var change := ""
		if _old.get("region_stations", {}).has(k):
			var o: Dictionary = _old["region_stations"][k]
			change = "  " + BalanceLab.delta(int(o["won"]), int(o["n"]), int(rs[k]["won"]), int(rs[k]["n"]))
		print("  %-14s %5d  %s%s" % [k, rs[k]["n"], BalanceLab.rate(int(rs[k]["won"]), int(rs[k]["n"])), change])
	print("=== Niederlagen nach Ort ===")
	for k in report["deaths"]:
		print("  %-16s %d" % [k, report["deaths"][k]])
	print("=== Niederlagen gegen Bosse ===")
	for k in report["bosses"]:
		print("  %-16s %d" % [k, report["bosses"][k]])
