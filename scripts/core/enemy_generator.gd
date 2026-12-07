class_name EnemyGenerator
extends RefCounted
## Builds enemy teams from a strength budget.
##
## Every team gets a theme of its region (e.g. "vault" = shields). Units of
## that theme are three times as likely to be picked, so teams have a clear
## plan. Teams are ordered by role: front units first, back units last.
## The boss fight of an act adds a rule boss from the region's pool.

## Budget per fight in act 1: small, big, boss.
## The boss budget pays only for the retinue; the boss figure comes on top.
## (static vars, not consts: tools/auto_tune.gd tries other values.)
static var FIGHT_BUDGET := [2.8, 5.6, 2.0]
## Budget grows exponentially per act.
static var ACT_GROWTH := 4.8
## Extra factor for the small fight from act 2 on (act 1 small fights stay as they are).
static var LATE_SMALL_FACTOR := 1.1
## Retinue budget of the boss fight per act (act 1 kept small: the boss itself is strong).
static var BOSS_RETINUE := [2.0, 22.0]
## Easy / medium / hard options in the enemy choice.
static var DIFFICULTY_FACTOR := [0.75, 1.0, 1.35]
## Extra gold for winning against easy / medium / hard (and bosses).
static var DIFFICULTY_BONUS := [0, 2, 4]  # owner 06.12.: less gold (was 0 / 3 / 5)
const BOSS_BONUS := 4
## Enemy row capacity in card widths (a boss figure takes 2-3 of them).
const MAX_TEAM := 6
const THEME_WEIGHT := 3
const ROLE_ORDER := {"front": 0, "any": 1, "back": 2}
## Each harder option is at least this much stronger than the one before.
const MIN_STEP := 1.3
## Act 1 is gentler: the hard band is only 1.2 × the medium one (later acts 1.3).
static var ACT1_HARD_FACTOR := 1.15
const ACT1_MIN_STEP := 1.2
## The hard option always has at least this many enemies (one dragon alone was too easy).
const HARD_MIN_UNITS := 2
## Act 1 bands are small: at most this many enemies (normal fights).
const ACT1_MAX_TEAM := 3
## Act 1 budgets a little lower, so the smaller bands do not become all levels.
static var ACT1_FACTOR := 1.0
## From act 2 on: budgets a little lower since the boss reward screens
## (treasury, crown, free fusion, wheel) are gone.
static var LATER_FACTOR := 0.62


## Antes 3+: the budget only grows a little (a full row of elites is the
## ceiling); the strength comes from a stat factor per ante instead.
static var LATE_BUDGET_STEP := 0.2
static var LATE_BUDGET_MAX := 1.8
static var ANTE_ATTACK := 1.24
static var ANTE_HEALTH := 1.34
## Act-1 boss types return "awakened" in later antes (odd antes from 3).
static var AWAKENED := Vector2(1.1, 1.3)
## Extra growth per ante from ante 4 on (owner 06.12., Supertester: good
## teams rolled through antes 4-8; was from ante 6 with 1.04 / 1.08).
const LATE_FROM := 3
static var LATE_GROWTH := Vector2(1.07, 1.08)
## Bosses from ante 4 on are this much stronger (unit only; owner 06.12.).
static var LATE_BOSS := Vector2(1.1, 1.15)
## The bosses of antes 7 and 8 instead get this (owner 06.12.: last walls).
static var FINAL_BOSSES := Vector2(1.2, 1.3)
## Stat factor of the bosses (unit only) in antes 1 and 2 (the rising funnel:
## the first bosses are no wall any more).
static var EARLY_BOSS := [Vector2(1.0, 0.95), Vector2(0.6, 0.45)]


## Stat factor of enemies in an ante (x attack, y health); 1 up to ante 2.
static func ante_scale(ante: int) -> Vector2:
	if ante <= 2:
		return Vector2.ONE
	var base := Vector2(pow(ANTE_ATTACK, mini(ante, FINAL_ANTE) - 2), pow(ANTE_HEALTH, mini(ante, FINAL_ANTE) - 2))
	if ante > LATE_FROM:  # late antes climb faster: strong teams must stay challenged
		var late := mini(ante, FINAL_ANTE) - LATE_FROM
		base = Vector2(base.x * pow(LATE_GROWTH.x, late), base.y * pow(LATE_GROWTH.y, late))
	if ante > FINAL_ANTE:  # endless: a steep climb that ends every run
		base = Vector2(base.x * pow(ENDLESS_ATTACK, ante - FINAL_ANTE), base.y * pow(ENDLESS_HEALTH, ante - FINAL_ANTE))
	return base


## Whether an ante's boss is the final boss (ante 8, then every 4th ante).
static func is_final_ante(ante: int) -> bool:
	return ante == FINAL_ANTE or (ante > FINAL_ANTE and ante % 4 == 0)


## An enemy entry's definition with its ante factor applied ({"def_id",
## "level", optional "scale": [attack, health]}).
static func unit_def(db: ContentDb, unit: Dictionary) -> Dictionary:
	var definition: Dictionary = db.enemies[unit["def_id"]]
	var scale: Array = unit.get("scale", [])
	if scale.is_empty():
		return definition
	var scaled := definition.duplicate(true)
	scaled["attack"] = maxi(int(round(int(definition["attack"]) * float(scale[0]))), int(definition["attack"]))
	scaled["health"] = maxi(int(round(int(definition["health"]) * float(scale[1]))), 1)
	scaled["scaled"] = true
	# Abilities grow too (burn, bleed, shields, healing ... - never counts like revives).
	var ability_factor := float(scale[2]) if scale.size() > 2 else 1.0
	if ability_factor > 1.0:
		for key in ["ability", "extra_abilities"]:
			if not scaled.has(key):
				continue
			var list: Array = scaled[key] if scaled[key] is Array else [scaled[key]]
			for ability in list:
				_scale_ability(ability, ability_factor)
	return scaled


## Effects whose values are amounts (scaled with the ante), not counts.
const SCALING_EFFECTS := ["apply_bleed", "apply_burn", "apply_curse", "damage", "gain_attack", "gain_shield",
	"gain_stats", "heal", "warden_shield", "ember_heal", "break_shields", "eat_shield"]


static func _scale_ability(ability: Dictionary, factor: float) -> void:
	if not String(ability.get("effect", "")) in SCALING_EFFECTS:
		return
	ability["values"] = ability["values"].map(func(v): return maxi(int(ceil(float(v) * factor)), int(v)))


## Ability factor of an ante: +10 % per ante from ante 3, +25 % per endless ante.
static func ability_scale(ante: int) -> float:
	if ante <= 2:
		return 1.0
	var factor := 1.0 + ABILITY_STEP * (mini(ante, FINAL_ANTE) - 2)
	if ante > FINAL_ANTE:
		factor *= pow(ENDLESS_ABILITY, ante - FINAL_ANTE)
	return factor


## The last ante's boss is the final boss (bosses of region "final").
const FINAL_ANTE := 8
## Endless antes: extra factor per ante beyond the final one.
static var ENDLESS_ATTACK := 1.25
static var ENDLESS_HEALTH := 1.5
## Enemy abilities: +10 % per ante from ante 3, then +25 % per endless ante.
static var ABILITY_STEP := 0.1
static var ENDLESS_ABILITY := 1.25


## Boss type of an ante: act-1 types in odd antes, act-2 types in even ones.
static func boss_tier(ante: int) -> int:
	return 1 if ante % 2 == 1 else 2


static func budget(act: int, fight: int, difficulty: int) -> int:
	if act > 2:
		var late := minf(1.0 + LATE_BUDGET_STEP * (act - 2), LATE_BUDGET_MAX)
		return maxi(int(round(budget(2, fight, difficulty) * late)), 1)
	var value: float = FIGHT_BUDGET[fight] * pow(ACT_GROWTH, act - 1)
	if fight == 0 and act >= 2:
		value *= LATE_SMALL_FACTOR
	if fight == 2:
		value = BOSS_RETINUE[act - 1] if act <= BOSS_RETINUE.size() else BOSS_RETINUE[-1] * pow(ACT_GROWTH, act - BOSS_RETINUE.size())
	if fight < 2:
		value *= ACT1_HARD_FACTOR if act == 1 and difficulty == 2 else DIFFICULTY_FACTOR[difficulty]
		if act == 1:
			value *= ACT1_FACTOR
	if act >= 2:
		value *= LATER_FACTOR
	return maxi(int(round(value)), 1)


## Enemy options for a fight: three difficulties for normal fights, one boss.
static func options(db: ContentDb, region: String, act: int, fight: int, rng: RandomNumberGenerator) -> Array:
	if fight == 2:
		var boss := _pick_boss(db, region, boss_tier(act), rng)
		if is_final_ante(act) and not db.bosses_for("final", FINAL_ANTE).is_empty():
			boss = _pick_boss(db, "final", FINAL_ANTE, rng)
		var capacity := 7 if boss.get("rule", "") == "seven_slots" else MAX_TEAM
		var theme := _pick_theme(db, region, rng)
		var team: Array = []
		if boss.has("unit"):
			capacity -= int(boss["unit"].get("width", 1))
			team.append({"def_id": boss["unit"]["id"], "level": 1})
		team.append_array(generate(db, budget(act, fight, 2), rng, theme, capacity, [], false, act, region))
		_apply_ante_scale(team, act, boss.get("unit", {}).get("id", ""), boss_tier(act) == 1 and act >= 3)
		if boss.get("no_scale", false) and not team.is_empty():
			team[0].erase("scale")  # the final boss has its own fixed values
			if act > FINAL_ANTE:  # ... but grows in the endless antes
				var f := ante_scale(act) / ante_scale(FINAL_ANTE)
				team[0]["scale"] = [f.x, f.y, ability_scale(act) / ability_scale(FINAL_ANTE)]
		return [{"kind": "boss", "difficulty": 2, "bonus": BOSS_BONUS, "theme": theme,
			"boss_id": boss.get("id", ""), "rule": boss.get("rule", ""), "team": team}]
	var teams: Array = []
	var used: Array = []  # enemy ids of earlier options: avoided where possible
	for difficulty in 3:
		var theme := _pick_theme(db, region, rng)
		# Hard teams prefer the stronger (more expensive) enemies.
		var size_cap := ACT1_MAX_TEAM if act == 1 else MAX_TEAM
		var team := generate(db, budget(act, fight, difficulty), rng, theme, size_cap, used, difficulty == 2, act, region)
		for unit in team:
			used.append(unit["def_id"])
		teams.append({"theme": theme, "team": team, "power": power(db, team)})
	# The labels follow the real strength: the weakest team is "easy".
	teams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["power"] < b["power"])
	# Fixed steps: medium >= 1.3 × easy, hard >= 1.3 × medium and at least 2 enemies.
	for difficulty in [1, 2]:
		var team: Array = teams[difficulty]["team"]
		var step := ACT1_MIN_STEP if act == 1 else MIN_STEP
		var target: float = teams[difficulty - 1]["power"] * step
		var min_units := HARD_MIN_UNITS if difficulty == 2 else 1
		_strengthen(db, team, rng, teams[difficulty]["theme"], target, min_units, ACT1_MAX_TEAM if act == 1 else MAX_TEAM, region)
		teams[difficulty]["power"] = power(db, team)
	# A full row cannot grow further (late acts): then the easier options step down.
	for difficulty in [1, 0]:
		var team: Array = teams[difficulty]["team"]
		var limit: float = teams[difficulty + 1]["power"] / (ACT1_MIN_STEP if act == 1 else MIN_STEP)
		_weaken(db, team, limit)
		teams[difficulty]["power"] = power(db, team)
	var result: Array = []
	for difficulty in 3:
		_apply_ante_scale(teams[difficulty]["team"], act)
		_apply_early_strength(teams[difficulty]["team"], act, difficulty)
		result.append({"kind": "normal", "difficulty": difficulty, "theme": teams[difficulty]["theme"],
			"bonus": DIFFICULTY_BONUS[difficulty], "team": teams[difficulty]["team"]})
	return result


## Stores the ante's stat factor on every unit (and the awakened boost on
## the boss of a returning act-1 type).
static func _apply_ante_scale(team: Array, ante: int, boss_id: String = "", awakened := false) -> void:
	var factor := ante_scale(ante)
	for unit in team:
		var f := factor
		if awakened and unit["def_id"] == boss_id:
			f = Vector2(f.x * AWAKENED.x, f.y * AWAKENED.y)
		if ante >= 4 and boss_id != "" and unit["def_id"] == boss_id:
			var late_boss := FINAL_BOSSES if ante >= 7 else LATE_BOSS
			f = Vector2(f.x * late_boss.x, f.y * late_boss.y)
		if ante <= 2 and boss_id != "" and unit["def_id"] == boss_id:
			f = Vector2(f.x * EARLY_BOSS[ante - 1].x, f.y * EARLY_BOSS[ante - 1].y)
		var ability := ability_scale(ante)
		if f != Vector2.ONE or ability > 1.0:
			unit["scale"] = [f.x, f.y, ability]


## Antes 1-3 (owner 06.12.: the start was too easy even on "hard"): medium
## and hard bands get extra attack and health; easy stays as it is.
static var EARLY_STRENGTH := [1.0, 1.08, 1.18]
const EARLY_UNTIL := 3


static func _apply_early_strength(team: Array, ante: int, difficulty: int) -> void:
	if ante > EARLY_UNTIL or float(EARLY_STRENGTH[difficulty]) == 1.0:
		return
	var factor := float(EARLY_STRENGTH[difficulty])
	for unit in team:
		var scale: Array = unit.get("scale", [1.0, 1.0, ability_scale(ante)])
		unit["scale"] = [float(scale[0]) * factor, float(scale[1]) * factor, float(scale[2])]


## Rough fighting strength of a team: sum of attack × health (with levels).
static func power(db: ContentDb, team: Array) -> float:
	var total := 0.0
	for unit in team:
		var definition: Dictionary = unit_def(db, unit)
		var level := int(unit["level"])
		total += (int(definition["attack"]) + level - 1) * (int(definition["health"]) + level - 1)
	return total


## Spends the budget on enemies (cost = their "cost"), then on level-ups.
## Returns entries {"def_id": String, "level": int}, front first.
static func generate(db: ContentDb, team_budget: int, rng: RandomNumberGenerator,
		theme: String = "", max_team: int = MAX_TEAM, avoid: Array = [], prefer_strong := false, act: int = 1,
		region: String = "") -> Array:
	var pool: Array = db.regular_enemies(act, region)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
	var team: Array = []
	var remaining := team_budget
	while team.size() < max_team:
		# Elites (from act 2) appear at most once per kind in a band.
		var affordable := pool.filter(func(e: Dictionary) -> bool:
			return int(e["cost"]) <= remaining and not (_is_elite(e) and team.any(func(u: Dictionary) -> bool: return u["def_id"] == e["id"])))
		if affordable.is_empty():
			break
		# Prefer enemies the other options do not use, so the choices differ.
		var fresh := affordable.filter(func(e: Dictionary) -> bool: return not e["id"] in avoid)
		if not fresh.is_empty():
			affordable = fresh
		var pick := _weighted_pick(affordable, theme, rng, prefer_strong)
		team.append({"def_id": pick["id"], "level": 1})
		remaining -= int(pick["cost"])
	# Leftover budget (full team) buys level-ups at the unit's cost.
	var guard := 0
	while remaining > 0 and guard < 50:
		guard += 1
		var upgradable := team.filter(func(u: Dictionary) -> bool:
			return u["level"] < 3 and int(db.enemies[u["def_id"]]["cost"]) <= remaining)
		if upgradable.is_empty():
			break
		var unit: Dictionary = upgradable[rng.randi_range(0, upgradable.size() - 1)]
		unit["level"] += 1
		remaining -= int(db.enemies[unit["def_id"]]["cost"])
	_order_by_role(db, team)
	return team


## Lowers levels (then drops the weakest enemy) until the team is at most
## the given strength; at least one enemy stays.
static func _weaken(db: ContentDb, team: Array, limit: float) -> void:
	var guard := 0
	while power(db, team) > limit and guard < 40:
		guard += 1
		var levelled := team.filter(func(u: Dictionary) -> bool: return u["level"] > 1)
		if not levelled.is_empty():
			levelled.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["level"] > b["level"])
			levelled[0]["level"] -= 1
			continue
		if team.size() <= 1:
			break
		var weakest := 0
		for i in team.size():
			var d: Dictionary = db.enemies[team[i]["def_id"]]
			var w: Dictionary = db.enemies[team[weakest]["def_id"]]
			if int(d["attack"]) * int(d["health"]) < int(w["attack"]) * int(w["health"]):
				weakest = i
		team.remove_at(weakest)


## Adds enemies (cheap ones first) or levels until the team reaches the
## target strength and size.
## Elites (from act 2) and enemies marked "unique" appear once per band.
static func _is_elite(definition: Dictionary) -> bool:
	return int(definition.get("min_act", 1)) >= 2 or definition.get("unique", false)


static func _strengthen(db: ContentDb, team: Array, rng: RandomNumberGenerator, theme: String,
		target: float, min_units: int, max_team: int = MAX_TEAM, region: String = "") -> void:
	var pool: Array = db.regular_enemies(99, region)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
	var cheap := pool.filter(func(e: Dictionary) -> bool: return int(e["cost"]) <= 2 and not _is_elite(e))
	var guard := 0
	while (power(db, team) < target or team.size() < min_units) and guard < 30:
		guard += 1
		if team.size() < max_team and (team.size() < min_units or rng.randf() < 0.5):
			var pick := _weighted_pick(cheap, theme, rng)
			team.append({"def_id": pick["id"], "level": 1})
			continue
		var upgradable := team.filter(func(u: Dictionary) -> bool: return u["level"] < 3)
		if upgradable.is_empty():
			if team.size() >= max_team:
				break
			team.append({"def_id": _weighted_pick(cheap, theme, rng)["id"], "level": 1})
			continue
		upgradable[rng.randi_range(0, upgradable.size() - 1)]["level"] += 1
	_order_by_role(db, team)


static func _weighted_pick(candidates: Array, theme: String, rng: RandomNumberGenerator, prefer_strong := false) -> Dictionary:
	var weights: Array = candidates.map(func(e: Dictionary) -> int:
		var w := THEME_WEIGHT if theme in e.get("themes", []) else 1
		return w * int(e["cost"]) * int(e["cost"]) if prefer_strong else w)
	var total := 0
	for w in weights:
		total += w
	var roll := rng.randi_range(1, total)
	for i in candidates.size():
		roll -= weights[i]
		if roll <= 0:
			return candidates[i]
	return candidates[-1]


## Front units first, back units last; ties: more health in front. Stable.
static func _order_by_role(db: ContentDb, team: Array) -> void:
	var indexed: Array = []
	for i in team.size():
		indexed.append([team[i], i])
	indexed.sort_custom(func(a: Array, b: Array) -> bool:
		var da: Dictionary = db.enemies[a[0]["def_id"]]
		var dbb: Dictionary = db.enemies[b[0]["def_id"]]
		var ra: int = ROLE_ORDER.get(da.get("role", "any"), 1)
		var rb: int = ROLE_ORDER.get(dbb.get("role", "any"), 1)
		if ra != rb:
			return ra < rb
		if int(da["health"]) != int(dbb["health"]):
			return int(da["health"]) > int(dbb["health"])
		return a[1] < b[1])
	for i in indexed.size():
		team[i] = indexed[i][0]


static func _pick_theme(db: ContentDb, region: String, rng: RandomNumberGenerator) -> String:
	var themes: Array = db.regions.get(region, {}).get("themes", [])
	if themes.is_empty():
		return ""
	return themes[rng.randi_range(0, themes.size() - 1)]


static func _pick_boss(db: ContentDb, region: String, act: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool := db.bosses_for(region, act)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]
