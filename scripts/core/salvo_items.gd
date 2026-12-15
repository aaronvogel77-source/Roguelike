class_name SalvoItems
extends RefCounted
## Salven-Prototyp (owner 15.12.: relics, tarot and pacts "gleich mit" on
## Kraft / Faktor / ×Faktor): what every relic and pact does in a trial.
## Per figure it fills entry["salvo_extra"] (kraft, faktor, mult, kraft_mult,
## double), for the whole team it returns the trial's mods (TrialSimulator).
## The texts are RELIC_<ID>_SALVO_DESC and PACT_<ID>_SALVO_DESC.

const TWINS := {"wands": "swords", "swords": "wands", "coins": "cups", "cups": "coins"}


static func _add(entry: Dictionary, key: String, amount: float) -> void:
	var extra: Dictionary = entry.get("salvo_extra", {})
	if key in ["mult", "kraft_mult"]:
		extra[key] = float(extra.get(key, 1.0)) * amount
	else:
		extra[key] = float(extra.get(key, 0.0)) + amount
	entry["salvo_extra"] = extra


## Per figure: the relics' and pacts' share. Returns nothing; team mods come from mods().
static func apply(run: RunState, team: Array) -> void:
	var relics: Array = run.effective_relics()
	var commons := team.filter(func(e: Dictionary) -> bool: return String(e["def"].get("rank", "")) == "page").size()
	var cups := team.filter(func(e: Dictionary) -> bool: return "cups" in e.get("suits", [])).size()
	var endless := maxi(run.act - RunState.ACTS, 0)
	for relic in relics:
		var p := run.relic_power(relic)
		var steps := run.growth_steps(relic)
		for i in team.size():
			var entry: Dictionary = team[i]
			var suits: Array = entry.get("suits", [entry.get("suit", "")])
			match relic:
				"war_chest":
					if "coins" in suits: _add(entry, "kraft", round(3 * p))
				"eternal_ember":
					if "wands" in suits: _add(entry, "kraft", round(2 * p))
				"blood_chalice":
					if "cups" in suits: _add(entry, "faktor", 0.2 * p)
				"whetstone":
					if "swords" in suits: _add(entry, "kraft", round(2 * p))
				"vanguard_banner":
					if i == 0: _add(entry, "kraft_mult", 1.0 + 0.5 * p)
				"death_bell":
					if i == team.size() - 1: _add(entry, "faktor", 0.5 * p)
				"ember_collector":
					if "wands" in suits: _add(entry, "kraft", steps)
				"bone_counter":
					if i == 0: _add(entry, "kraft", steps)
				"misers_purse":
					_add(entry, "kraft", steps)
				"soul_lantern":
					_add(entry, "kraft", mini(steps, 5))
				"wellspring", "spring_choir":
					if "cups" in suits: _add(entry, "kraft", (2 if relic == "wellspring" else cups) * p)
				"fools_mask":
					if i == 0: _add(entry, "kraft_mult", 2.0)
				"pages_banner":
					if String(entry["def"].get("rank", "")) == "page": _add(entry, "kraft", commons * p)
				"second_lance":
					if i == 1: _add(entry, "double", 1.0)
				"abyss_crown":
					_add(entry, "kraft_mult", 1.0 + minf(0.06 * endless * p, 0.6))
				"abyss_spring":
					if "cups" in suits: _add(entry, "kraft", minf(endless * p, 8))
	for pact in run.pacts:
		for i in team.size():
			match pact:
				"vanguard_pact":
					if i == 0: _add(team[i], "kraft_mult", 2.0)
				"soul_hunger":
					_add(team[i], "kraft", mini(run.battles_won, 10))


## For the whole team: Faktor, ×, status bonuses and rules of the trial.
static func mods(run: RunState) -> Dictionary:
	var m := {"faktor": 0.0, "mult": 1.0, "sold": int(run.run_stats.get("sold", 0))}
	var relics: Array = run.effective_relics()
	var row_figures := run.row.filter(func(f: Variant) -> bool: return f != null)
	var royals := row_figures.filter(func(f: Dictionary) -> bool: return String(run.db.figures.get(f["def_id"], {}).get("rank", "")) in ["queen", "king", "legend"]).size()
	var empty := mini(run.row.size() - row_figures.size(), 3)
	var endless := maxi(run.act - RunState.ACTS, 0)
	for relic in relics:
		var p := run.relic_power(relic)
		var steps := run.growth_steps(relic)
		match relic:
			"eternal_ember": m["burn"] = int(m.get("burn", 0)) + 1
			"whetstone": m["bleed"] = int(m.get("bleed", 0)) + 2
			"royal_court": m["faktor"] += 0.2 * royals * p
			"book_of_dead": m["faktor"] += 0.1 * steps
			"blood_seal": m["bleed"] = int(m.get("bleed", 0)) + steps
			"crown_jewel": m["faktor"] += 0.15 * relics.size() * p
			"fuse_cord": m["kraft_per_burn"] = 1
			"blood_rite": m["kraft_per_bleed"] = 1
			"fools_mask": m["enemy_life"] = float(m.get("enemy_life", 0.0)) + 0.1
			"reaper_scythe": m["overkill_gold"] = true
			"empty_throne": m["faktor"] += 0.5 * empty * p
			"echo_bell": m["first_double"] = true
			"twilight_seal": m["twilight"] = true
			"undying_flame": m["no_burn_decay"] = true
			"dusk_clock": m["extra_salvos"] = int(m.get("extra_salvos", 0)) + 1
			"eternal_engine": m["mult"] *= pow(1.08, endless)
			"void_ward", "abyss_veil": m["faktor"] += minf((0.05 if relic == "void_ward" else 0.03) * endless * p, 0.5)
			"abyss_maw": m["enemy_cut"] = float(m.get("enemy_cut", 0.0)) + minf(0.03 * endless * p, 0.3)
			"abyss_choir": m["rule_mult"] = float(m.get("rule_mult", 1.0)) * (1.0 + minf(0.05 * endless * p, 0.5))
			"abyss_pyre": m["burn"] = int(m.get("burn", 0)) + mini(endless, 8)
			"abyss_moon": m["bleed"] = int(m.get("bleed", 0)) + mini(endless, 8)
			"abyss_reaper": m["execute"] = float(m.get("execute", 0.0)) + minf(0.02 * endless * p, 0.2)
	for pact in run.pacts:
		match pact:
			"blood_pact":
				m["mult"] *= 1.5
				m["enemy_life"] = float(m.get("enemy_life", 0.0)) + 0.2  # its price: the enemy is tougher
			"golden_oath": m["gold_factor"] = 1.5
			"ash_pact":
				m["burn_factor"] = float(m.get("burn_factor", 1.0)) * 1.75
				m["bleed_factor"] = float(m.get("bleed_factor", 1.0)) * 0.5  # its price: bleed hits half
			"blade_oath":
				m["bleed_factor"] = float(m.get("bleed_factor", 1.0)) * 2.0
				m["burn_factor"] = float(m.get("burn_factor", 1.0)) * 0.5  # its price: burn hits half
			"death_pact": m["faktor_ramp"] = 0.25
			"return_pact": m["rescue"] = 0.1
			"vanguard_pact": m["back_mute"] = true  # its price: the rearmost figure is mute
	return m
