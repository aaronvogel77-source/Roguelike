class_name TrialSimulator
extends RefCounted
## The new core "Summe × Mult" (owner 20.12., docs/REDESIGN_ANALYSE.md §10).
##
## One enemy with a life total, a few salvos. In every salvo the row adds up
## from the back to the front: each figure lays its Summe down, then its rule
## adds Summe, adds Mult or multiplies the Mult. After the figures come the
## family bonuses, the relics (left to right) and the hero's start rule.
## Damage = Summe × Mult. Figures never die; when the salvos are spent and the
## enemy still stands, the run is lost.
##
## Every change is one step ({source, summe, mult, xmult, total_summe,
## total_mult}), so the battle view can count it up like a card game.

const PLAYER := BattleSimulator.PLAYER
const ENEMY := BattleSimulator.ENEMY
const SALVOS := 4
## Gold counts for figures at most this much.
const GOLD_SEEN_CAP := 150  # the same as the gold box says
const SUITS := ["coins", "wands", "cups", "swords"]
## Boss rules (§10.6).
const BOSS_RULES := ["mute_coins", "mute_wands", "mute_cups", "mute_swords", "half_mult", "front_mute",
	"three_salvos", "cap_quarter", "heal_ten", "summe_half"]

## Relics of the core (§10.3), in the existing relic ids (icons and names).
const RELICS := ["war_chest", "book_of_dead", "empty_throne", "eternal_ember", "crown_jewel", "royal_court",
	"fools_mask", "echo_bell", "blood_seal", "mirror_relic", "bone_counter", "soul_lantern", "pages_banner",
	"beggars_bowl", "misers_purse", "second_lance", "vanguard_banner", "twilight_seal", "dusk_clock", "halo"]
## Relics that only act outside the battle (gold, places).
const QUIET_RELICS := ["beggars_bowl", "misers_purse", "halo", "dusk_clock", "fools_mask", "second_lance",
	"vanguard_banner", "twilight_seal"]
const TWINS := {"wands": "swords", "swords": "wands", "coins": "cups", "cups": "coins"}

var events: Array = []
var stats := {"kills": 0, "overkill": 0}
var gold := 0
var real_gold := 0
var turn := 0
var rules: Array = []
var mods := {}
var _rng := RandomNumberGenerator.new()
var _row: Array = []  # [{unit, def, level, summe, rule, grown}] index 0 = front
var _enemy: BattleUnit
var _families := {}
var _real_families := {}  # without the Zwielicht merging (Reinheit, Richter)
var _salvos := SALVOS


static func simulate(player_team: Array, enemy_team: Array, player_gold: int, options: Dictionary) -> Dictionary:
	var sim := TrialSimulator.new()
	return sim._run(player_team, enemy_team, player_gold, options)


func _run(player_team: Array, enemy_team: Array, player_gold: int, options: Dictionary) -> Dictionary:
	var trial: Dictionary = options.get("trial", {})
	real_gold = player_gold
	rules = trial.get("rules", []).duplicate()
	mods = options.get("salvo_mods", {})
	_rng.seed = int(trial.get("seed", 1)) + player_gold * 31
	var relics: Array = mods.get("relics", [])
	_salvos = SALVOS - (1 if "three_salvos" in rules else 0) + relics.count("dusk_clock") - relics.count("fools_mask") \
		+ int(mods.get("hero_salvos", 0))
	_salvos = maxi(_salvos, 1)
	gold = _seen()
	var uid := 1
	for entry in player_team:
		var definition: Dictionary = entry.get("def", entry)
		if definition.get("hero", false):
			continue  # the hero is a start rule, not a figure
		var level := int(entry.get("level", 1))
		var unit := BattleUnit.from_definition(definition, PLAYER, uid, level)
		uid += 1
		var summe := summe_of(entry, definition, level)
		unit.attack = summe
		unit.health = mult_of(definition, level)  # shown as the Mult under the figure
		unit.max_health = unit.health
		unit.multipliers.clear()
		if entry.has("figure"):
			unit.flags["run_uid"] = int(entry["figure"].get("uid", -1))
		_row.append({"unit": unit, "def": definition, "level": level, "summe": summe, "mult": mult_of(definition, level),
			"rule": definition.get("ability", {}) if definition.get("salvo", false) else {},
			"grown": float(entry.get("figure", {}).get("grown_mult", 0.0))})
	# Families of the figures that take part (a muted family does not count, boss 15.12.).
	var muted_now := _muted()
	var active: Array = []
	for i in _row.size():
		if not i in muted_now:
			active.append(_row[i]["unit"])
	_real_families = family_counts(active)
	_families = _real_families.duplicate()
	if "twilight_seal" in relics:  # Zwielicht: twin families count together for the family bonus
		var merged := {}
		for suit in SUITS:
			merged[suit] = int(_real_families.get(suit, 0)) + int(_real_families.get(TWINS[suit], 0))
		_families = merged
	var face: Dictionary = enemy_team[0].get("def", enemy_team[0]) if not enemy_team.is_empty() else {"id": "beggar_ghost", "attack": 0, "health": 1}
	_enemy = BattleUnit.from_definition(face, ENEMY, 100, 1)
	_enemy.health = maxi(int(round(int(trial.get("hp", 30)) * (1.0 + float(mods.get("enemy_life", 0.0))))), 1)
	_enemy.max_health = _enemy.health
	_enemy.attack = 0
	events.append({"type": "start", "gold": real_gold, "trial": trial.duplicate(true), "salvos": _salvos,
		"player": _row.map(func(r: Dictionary) -> Dictionary: return _snap(r["unit"])),
		"enemy": [_snap(_enemy)]})
	while turn < _salvos and _enemy.health > 0:
		turn += 1
		events.append({"type": "turn", "turn": turn, "salvos": _salvos})
		_salvo()
	var won := _enemy.health <= 0
	if won:
		events.append({"type": "dying", "uid": _enemy.uid})
		events.append({"type": "removed", "uid": _enemy.uid, "side": ENEMY})
		stats["kills"] = 1
		stats["overkill"] = maxi(-_enemy.health, 0)
		_win_effects()
	var outcome := BattleSimulator.Outcome.WIN if won else BattleSimulator.Outcome.LOSS
	events.append({"type": "end", "outcome": outcome, "turn": turn})
	return {"outcome": outcome, "victory": won, "turns": turn, "gold_after": real_gold, "fortress_gold": 0,
		"stats": stats.duplicate(), "events": events, "salvos_left": _salvos - turn if won else 0}


## A figure's Summe: its base value (+50 % per level above I) plus bonuses.
static func summe_of(entry: Dictionary, definition: Dictionary, level: int) -> int:
	var base := float(definition.get("attack", 0)) * (1.0 + 0.5 * (level - 1))
	return int(floor(base)) + int(entry.get("bonus_attack", 0))


## A figure's Mult: its base value, +1 per level above I.
static func mult_of(definition: Dictionary, level: int) -> int:
	return int(definition.get("mult", 0)) + (level - 1) if definition.has("mult") else 0


## Figures per family in a row.
static func family_counts(units: Array) -> Dictionary:
	var counts := {}
	for unit in units:
		for suit in SUITS:
			if (unit as BattleUnit).has_suit(suit):
				counts[suit] = int(counts.get(suit, 0)) + 1
	return counts


func _seen() -> int:
	return mini(real_gold, GOLD_SEEN_CAP)


func _snap(unit: BattleUnit) -> Dictionary:
	var s := unit.snapshot()
	s["kraft_only"] = unit.side == PLAYER
	return s


func _value(r: Dictionary) -> float:
	var values: Array = r["rule"].get("values", [0])
	return float(values[clampi(int(r["level"]) - 1, 0, values.size() - 1)])


# --- One salvo ----------------------------------------------------------------------

var _t := {}  # the running salvo: summe, mult, steps


func _step(source: String, uid: int, summe: float, mult: float, xmult: float) -> void:
	if summe == 0.0 and mult == 0.0 and xmult == 1.0 and source != "figure":
		return
	_t["summe"] = float(_t["summe"]) + summe
	_t["mult"] = (float(_t["mult"]) + mult) * xmult
	_t["steps"].append({"source": source, "uid": uid, "summe": snappedf(summe, 0.01), "mult": snappedf(mult, 0.01),
		"xmult": snappedf(xmult, 0.01), "total_summe": int(floor(float(_t["summe"]))), "total_mult": snappedf(float(_t["mult"]), 0.01)})


func _salvo() -> void:
	_t = {"summe": 0.0, "mult": 0.0, "steps": []}  # owner 20.12.: Summe × the sum of the Mults
	var relics: Array = mods.get("relics", [])
	var muted := _muted()
	# The figures, from the back to the front.
	for i in range(_row.size() - 1, -1, -1):
		var r: Dictionary = _row[i]
		var unit: BattleUnit = r["unit"]
		if i in muted:
			_t["steps"].append({"source": "muted", "uid": unit.uid, "summe": 0, "mult": 0, "xmult": 1,
				"total_summe": int(floor(float(_t["summe"]))), "total_mult": snappedf(float(_t["mult"]), 0.01)})
			continue
		var times := 1
		if i == 1 and "second_lance" in relics:
			times = 2  # Zweite Lanze: the 2nd figure counts twice
		if i == 0:  # Vorhut-Banner and the Schmiedemeister each add one more count
			times += int("vanguard_banner" in relics) + int(mods.get("hero", "") == "forgemaster")
		for repeat in times:
			_figure(r, i)
	_families_step()
	for k in relics.size():
		var id: String = relics[k]
		if id == "mirror_relic" and k > 0:  # the Spiegel copies the relic on its left
			id = relics[k - 1]
		_relic(id, k)
	_hero_step()
	# Boss rules on the sum.
	if "half_mult" in rules:
		_step("rule_half_mult", -1, 0.0, 0.0, 0.5)
	if "summe_half" in rules:
		_step("rule_summe_half", -1, -float(_t["summe"]) / 2.0, 0.0, 1.0)
	var damage := floorf(maxf(float(_t["summe"]), 0.0) * maxf(float(_t["mult"]), 0.0))
	if "cap_quarter" in rules:
		damage = minf(damage, ceil(_enemy.max_health * 0.25))
	var total := int(damage)
	var shooter: BattleUnit = _row[0]["unit"] if not _row.is_empty() else null
	events.append({"type": "salvo", "side": PLAYER, "steps": _t["steps"], "summe": int(floor(float(_t["summe"]))),
		"mult": snappedf(float(_t["mult"]), 0.01), "kraft": int(floor(float(_t["summe"]))), "faktor": snappedf(float(_t["mult"]), 0.01),
		"damage": total, "shooter": shooter.uid if shooter != null else 0, "salvo": turn, "salvos": _salvos})
	if total > 0:
		_hit(total)
	if "heal_ten" in rules and _enemy.health > 0:
		var healed := mini(int(ceil(_enemy.max_health * 0.1)), _enemy.max_health - _enemy.health)
		if healed > 0:
			_enemy.health += healed
			events.append({"type": "heal", "uid": _enemy.uid, "amount": healed})
			_emit(_enemy)


func _muted() -> Array:
	var muted: Array = []
	if "front_mute" in rules and not _row.is_empty():
		muted.append(0)
	for suit in SUITS:
		if "mute_" + suit in rules:
			for i in _row.size():
				if (_row[i]["unit"] as BattleUnit).has_suit(suit):
					muted.append(i)
	return muted


## How many different figures are muted (a figure can be muted twice).
func _muted_count() -> int:
	var seen := {}
	for i in _muted():
		seen[i] = true
	return seen.size()


## One figure: its Summe, then its rule.
func _figure(r: Dictionary, i: int) -> void:
	var unit: BattleUnit = r["unit"]
	var v := _value(r)
	var summe := float(r["summe"])
	var mult := float(r["mult"])  # every card: its Summe and its Mult
	var xmult := 1.0
	match String(r["rule"].get("effect", "")):
		"summe_per_gold":  # Münzknecht: +v Summe per 5 gold
			summe += v * floorf(gold / 5.0)
		"mult":
			mult += v
		"mult_per_gold":  # Zinshexe: +v Mult per 10 gold
			mult += v * floorf(gold / 10.0)
		"grow_mult":  # Grabräuber: what it has grown this run
			mult += float(r["grown"])
		"xmult_gold":  # Wucherer: ×(1 + gold ÷ v)
			xmult *= 1.0 + gold / maxf(v, 1.0)
		"front_mult":  # Fackelritter
			if i == 0:
				mult += v
		"mult_per_suit":  # Glutweberin
			mult += v * _count_suit(String(r["rule"].get("suit", "wands")))
		"ramp_mult":  # Aschengeist: +v Mult per salvo of this battle
			mult += v * turn
		"phoenix":  # Phönix: ×v, in the last salvo ×2v
			xmult *= v * (2.0 if turn == _salvos else 1.0)
		"summe_behind":  # Kelchwächter: v × the Summe of the figure behind it
			if i + 1 < _row.size():
				summe += floorf(float(_row[i + 1]["summe"]) * v)
		"summe_per_suit":  # Quellnymphe
			summe += v * _count_suit(String(r["rule"].get("suit", "cups")))
		"grow_summe_sold":  # Ertrunkene Braut: +v Summe per figure sold this run
			summe += v * float(mods.get("sold", 0))
		"summe_double":  # Gral: the Summe so far × v
			summe += (float(_t["summe"]) + summe) * (v - 1.0)
		"xmult":
			xmult *= v
		"back_summe":  # Klingenritter: at the very back
			if i == _row.size() - 1:
				summe += v
		"xmult_per_suit":  # Blutleserin
			xmult *= 1.0 + v * _count_suit(String(r["rule"].get("suit", "swords")))
		"ramp_xmult":  # Henker: ×(1 + v per earlier salvo)
			xmult *= 1.0 + v * (turn - 1)
		"xmult_families":  # Richter: × the number of families in the row
			xmult *= maxf(float(_real_families.keys().filter(func(s: String) -> bool: return int(_real_families[s]) > 0).size()), 1.0)
	_step("figure", unit.uid, summe, mult, xmult)


func _count_suit(suit: String) -> int:
	return int(_families.get(suit, 0))


## The families: their bonus grows with their figures and their level (Arkana).
func _families_step() -> void:
	var levels: Dictionary = mods.get("family_levels", {})
	for suit in SUITS:
		var count := int(_families.get(suit, 0))
		if count <= 0:
			continue
		var level := int(levels.get(suit, 0))
		match suit:
			"coins":
				_step("family_coins", -1, floorf(gold / 10.0) * count + level * floorf(gold / 5.0), 0.0, 1.0)
			"wands":
				_step("family_wands", -1, 0.0, float(count) * (1 + level), 1.0)
			"cups":
				_step("family_cups", -1, float(count) * (4 + 3 * level), 0.0, 1.0)
			"swords":
				_step("family_swords", -1, 0.0, 0.0, 1.0 + 0.05 * count * (1 + level))


func _relic(id: String, index: int) -> void:
	var relics: Array = mods.get("relics", [])
	var source := "relic_%d" % index
	match id:
		"war_chest":
			_step(source, -1, 20.0, 0.0, 1.0)
		"book_of_dead":
			_step(source, -1, 3.0 * (_row.size() - _muted_count()), 0.0, 1.0)
		"empty_throne":
			_step(source, -1, 15.0 * int(mods.get("empty", 0)), 0.0, 1.0)
		"eternal_ember":
			_step(source, -1, 0.0, 4.0, 1.0)
		"crown_jewel":
			_step(source, -1, 0.0, 2.0 * relics.size(), 1.0)
		"royal_court":  # Reinheit: all figures one family
			var used := _real_families.keys().filter(func(s: String) -> bool: return int(_real_families[s]) > 0).size()
			if used == 1:
				_step(source, -1, 0.0, 6.0, 1.0)
		"fools_mask":
			_step(source, -1, 0.0, 0.0, 2.0)
		"echo_bell":
			if turn == 1:
				_step(source, -1, 0.0, 0.0, 3.0)
		"blood_seal":
			if _count_suit("swords") >= 3:
				_step(source, -1, 0.0, 0.0, 1.5)
		"bone_counter":
			_step(source, -1, 0.0, float(mods.get("bosses", 0)), 1.0)
		"soul_lantern":
			_step(source, -1, 0.0, 0.0, 1.0 + 0.1 * int(mods.get("wins", 0)))
		"pages_banner":
			var commons := _row.filter(func(r: Dictionary) -> bool: return String(r["def"].get("rank", "")) == "page").size()
			_step(source, -1, 4.0 * commons, 0.0, 1.0)


## The hero's start rule (§10.5) where it acts in the salvo.
func _hero_step() -> void:
	match String(mods.get("hero", "")):
		"novice":
			_step("hero", -1, 0.0, 1.0, 1.0)
		"fencer":
			_step("hero", -1, 0.0, 0.0, 2.0)
		"gravedigger":
			_step("hero", -1, 0.0, 0.0, 1.5)
		"fortune_knight":
			_step("hero", -1, 0.0, 0.0, snappedf(1.0 + _rng.randf(), 0.05))


func _emit(unit: BattleUnit) -> void:
	events.append({"type": "update", "unit": _snap(unit)})


func _hit(amount: int) -> void:
	_enemy.health -= amount
	var event := {"type": "damage", "uid": _enemy.uid, "amount": amount, "health_after": _enemy.health, "source": "attack"}
	if _enemy.health < 0:
		event["overkill"] = -_enemy.health
	events.append(event)
	_emit(_enemy)


func _change_gold(delta: int) -> void:
	var before := real_gold
	real_gold = maxi(real_gold + delta, 0)
	gold = _seen()
	if real_gold != before:
		events.append({"type": "gold", "gold": real_gold, "delta": real_gold - before})


## A won trial: every unused salvo pays 1 gold, the Grabräuber grows.
func _win_effects() -> void:
	var left := _salvos - turn
	if left > 0:
		_change_gold(left)
	for r in _row:
		if String(r["rule"].get("effect", "")) == "grow_mult":
			var unit: BattleUnit = r["unit"]
			events.append({"type": "grow", "uid": unit.uid, "run_uid": int(unit.flags.get("run_uid", -1)), "mult": _value(r)})


# --- The trial an ante offers -----------------------------------------------------

## Life of the trial: HP_BASE × HP_GROWTH^(ante − 1), big ×1,5, boss ×2.
static var HP_BASE := 20.0  # bots 20.12.: Supertester 15 %, most runs end in ante 7–8
static var HP_GROWTH := 2.7
const SIZE_FACTOR := [1.0, 1.5, 2.0]


static func hp_for(ante: int, fight: int) -> int:
	var raw: float = HP_BASE * pow(HP_GROWTH, ante - 1) * float(SIZE_FACTOR[clampi(fight, 0, 2)])
	var step := 5.0 if raw < 200 else (10.0 if raw < 2000 else 100.0)
	return int(round(raw / step) * step)


## The single enemy of a fight: its face, life and (boss) rule.
static func option(db: ContentDb, region: String, ante: int, fight: int, rng: RandomNumberGenerator) -> Dictionary:
	var face := ""
	var boss_id := ""
	var rules: Array = []
	if fight == 2:
		var boss: Dictionary = {}
		var final := EnemyGenerator.is_final_ante(ante) and not db.bosses_for("final", EnemyGenerator.FINAL_ANTE).is_empty()
		var pool := db.bosses_for("final", EnemyGenerator.FINAL_ANTE) if final else db.bosses_for(region, EnemyGenerator.boss_tier(ante))
		if not pool.is_empty():
			boss = pool[rng.randi_range(0, pool.size() - 1)]
		face = String(boss.get("unit", {}).get("id", ""))
		boss_id = String(boss.get("id", ""))
		var rule_pool := BOSS_RULES.duplicate()
		for k in (2 if final else 1):
			var pick: String = rule_pool[rng.randi_range(0, rule_pool.size() - 1)]
			rule_pool.erase(pick)
			rules.append(pick)
	if face == "" or not db.enemies.has(face):
		var candidates: Array = db.enemies.values().filter(func(e: Dictionary) -> bool:
			return String(e.get("region", "")) == region and int(e.get("min_act", 1)) <= ante)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
		if candidates.is_empty():
			candidates = db.enemies.values()
		face = String(candidates[rng.randi_range(0, candidates.size() - 1)]["id"])
	var kind: String = ["small", "big", "boss"][clampi(fight, 0, 2)]
	return {"kind": "boss" if fight == 2 else kind, "trial": true, "difficulty": fight, "bonus": [0, 1, 2][clampi(fight, 0, 2)],
		"hp": hp_for(ante, fight), "pressure": "", "big": false, "rule": rules[0] if not rules.is_empty() else "",
		"rules": rules, "seed": rng.randi(), "boss_id": boss_id, "team": [{"def_id": face, "level": 1}]}
