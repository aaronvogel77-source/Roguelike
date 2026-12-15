class_name TrialSimulator
extends RefCounted
## Salven-Prototyp, round 3 (owner 15.12., docs/REDESIGN_ANALYSE.md §9):
## one enemy with a life total, the player has a few salvos to bring it
## down. Every turn the enemy presses (a pressure effect), then the row
## fires: from the back to the front every figure adds its Kraft and its
## rule changes Kraft, Faktor or the ×factor; damage = Kraft × Faktor × mult.
## Figures never die. When the salvos are spent and the enemy still stands,
## the run is lost.
##
## The events have the BattleSimulator's shape, so the battle view replays
## them: start, turn, pressure, salvo, damage, update, end.

const PLAYER := BattleSimulator.PLAYER
const ENEMY := BattleSimulator.ENEMY
const SALVOS := 4
## Gold counts for figures at most this much (Wucherer, Händler 4).
const GOLD_SEEN_CAP := 150
const SPARK_GOLD_CAP := 3
const THIEF_CAP := 3
const VULN_CAP := 1.0  # Fluchschenkin: at most ×2 damage taken
const MIN_FAKTOR := 0.5

## Pressure effects of normal enemies (big enemies press harder).
const PRESSURES := ["lame", "weak", "armor", "heal", "thief"]
## Boss rules (owner 15.12.: all kinds and more); the final boss has two.
const BOSS_RULES := ["mute_coins", "mute_wands", "mute_cups", "mute_swords", "half_faktor", "front_mute",
	"three_salvos", "cap_quarter", "no_place", "back_mute", "kraft_half", "heal_ten", "double_once",
	"first_void", "half_mult", "gold_zero"]

var events: Array = []
var stats := {"burn": 0, "bleed": 0, "heal": 0, "kills": 0, "overkill": 0, "chain": 0, "deaths": 0}
var gold := 0
var real_gold := 0
var turn := 0
var classes := {}
var rules: Array = []
var pressure := ""
var big := false
var mods := {}  # team-wide salvo modifiers from relics and pacts (TeamBuilder.salvo_mods)
var _rng := RandomNumberGenerator.new()
var _row: Array = []  # [{unit: BattleUnit, def, level, kraft, rule}] back of the row = last
var _enemy: BattleUnit
var _vuln := 0.0
var _spark_gold := 0
var _thief_gold := 0
var _doubled := false
var _salvos := SALVOS
var _families := {}

## Family bonuses (owner 15.12.), growing with the figures of a family.
const COIN_GOLD_PER_KRAFT := 10.0  # Münzen: +1 Kraft per 10 gold per coin figure
const WAND_MULT := 0.15  # Stäbe: ×(1 + 0,15 per wand figure)
const CUP_CUT := 0.06  # Kelche: −6 % enemy life per cup figure ...
const CUP_CUT_MAX := 0.3  # ... at most −30 %
const SWORD_EXECUTE := 0.04  # Schwerter: dies below 4 % life per sword figure ...
const SWORD_EXECUTE_MAX := 0.2  # ... at most 20 %


## Figures per family in a row (a figure of two families counts for both).
static func family_counts(units: Array) -> Dictionary:
	var counts := {}
	for unit in units:
		for suit in ["coins", "wands", "cups", "swords"]:
			if (unit as BattleUnit).has_suit(suit):
				counts[suit] = int(counts.get(suit, 0)) + 1
	return counts


static func simulate(player_team: Array, enemy_team: Array, player_gold: int, options: Dictionary) -> Dictionary:
	var sim := TrialSimulator.new()
	return sim._run(player_team, enemy_team, player_gold, options)


func _run(player_team: Array, enemy_team: Array, player_gold: int, options: Dictionary) -> Dictionary:
	var trial: Dictionary = options.get("trial", {})
	real_gold = player_gold
	rules = trial.get("rules", []).duplicate()
	pressure = String(trial.get("pressure", ""))
	big = bool(trial.get("big", false))
	mods = options.get("salvo_mods", {})
	_rng.seed = int(trial.get("seed", 1)) + player_gold * 31
	_salvos = SALVOS - (1 if "three_salvos" in rules else 0) + int(mods.get("extra_salvos", 0))
	gold = _seen()
	var uid := 1
	for entry in player_team:
		var definition: Dictionary = entry.get("def", entry)
		var level := int(entry.get("level", 1))
		var unit := BattleUnit.from_definition(definition, PLAYER, uid, level)
		uid += 1
		var kraft := kraft_of(entry, definition, level)
		unit.attack = kraft
		unit.health = 1
		unit.max_health = 1
		unit.multipliers.clear()
		if entry.has("figure"):
			unit.flags["run_uid"] = int(entry["figure"].get("uid", -1))
		_row.append({"unit": unit, "def": definition, "level": level, "kraft": kraft,
			"rule": definition.get("ability", {}) if definition.get("salvo", false) else {},
			"extra": _converted(entry), "echo": int(entry.get("echo", 0)),
			"rule_mult": float(entry.get("ability_mult", 1.0)) * float(mods.get("rule_mult", 1.0)),
			"gear": entry.get("abilities", []).filter(func(a: Dictionary) -> bool:
				return a.get("gear", false) and String(a.get("effect", "")) in ["apply_burn", "apply_bleed"])})
	classes = BattleSimulator.count_classes(_row.map(func(r: Dictionary) -> Dictionary: return r["def"]))
	var face: Dictionary = enemy_team[0].get("def", enemy_team[0]) if not enemy_team.is_empty() else {"id": "beggar_ghost", "attack": 0, "health": 1}
	_enemy = BattleUnit.from_definition(face, ENEMY, 100, 1)
	_enemy.health = maxi(int(trial.get("hp", 30)), 1)
	_enemy.max_health = _enemy.health
	_enemy.attack = 0
	_families = family_counts(_row.map(func(r: Dictionary) -> BattleUnit: return r["unit"]))
	if mods.get("twilight", false):  # Zwielichtsiegel: twin families count together
		var merged := _families.duplicate()
		for suit in SalvoItems.TWINS:
			merged[suit] = int(_families.get(suit, 0)) + int(_families.get(SalvoItems.TWINS[suit], 0))
		_families = merged
	events.append({"type": "start", "gold": real_gold, "trial": trial.duplicate(true), "salvos": _salvos,
		"player": _row.map(func(r: Dictionary) -> Dictionary: return _snap(r["unit"])),
		"enemy": [_snap(_enemy)]})
	if float(mods.get("enemy_life", 0.0)) > 0.0:  # Narrenmaske: the enemy is tougher
		_enemy.max_health = int(round(_enemy.max_health * (1.0 + float(mods["enemy_life"]))))
		_enemy.health = _enemy.max_health
		_emit(_enemy)
	# Kelche: the enemy starts with less life (6 % per cup figure, at most 30 %).
	var cut := minf(CUP_CUT * int(_families.get("cups", 0)), CUP_CUT_MAX) + float(mods.get("enemy_cut", 0.0))
	if cut > 0.0:
		var lost := int(floor(_enemy.max_health * cut))
		_enemy.health -= lost
		events.append({"type": "family", "suit": "cups", "uid": _enemy.uid, "amount": lost})
		events.append({"type": "damage", "uid": _enemy.uid, "amount": lost, "health_after": _enemy.health, "source": "cups"})
		_emit(_enemy)
	for r in _row:  # battle start: the copies take their rules
		if String(r["rule"].get("effect", "")) == "copy_behind":
			var i := _row.find(r)
			if i + 1 < _row.size() and not _row[i + 1]["rule"].is_empty():
				r["rule"] = _row[i + 1]["rule"].duplicate(true)
				events.append({"type": "copy", "uid": r["unit"].uid, "from": _row[i + 1]["unit"].uid})
	while turn < _salvos and _enemy.health > 0:
		turn += 1
		events.append({"type": "turn", "turn": turn, "salvos": _salvos})
		_tick_statuses()
		if _enemy.health <= 0:
			break
		var muted := _press()
		_salvo(muted)
		_after_salvo()
	var rescue := float(mods.get("rescue", 0.0))  # Rückkehr-Pakt: almost is enough
	if _enemy.health > 0 and rescue > 0.0 and _enemy.health <= int(floor(_enemy.max_health * rescue)):
		events.append({"type": "rule", "rule": "return_pact", "uid": _enemy.uid})
		_hit(_enemy.health, "execute")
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


## What a figure brings beyond its Kraft (owner: everything on Kraft / Faktor):
## health shares (tarot, equipment) become Faktor, damage reduction too,
## the relics' and pacts' share comes from SalvoItems.
func _converted(entry: Dictionary) -> Dictionary:
	var extra: Dictionary = entry.get("salvo_extra", {}).duplicate()
	var faktor := float(extra.get("faktor", 0.0))
	faktor += float(entry.get("pct_health", 0.0))  # +30 % Leben → +0,3 Faktor
	for factor in entry.get("health_multipliers", []):
		faktor += float(factor) - 1.0
	faktor += 1.0 - float(entry.get("damage_taken", 1.0))  # −20 % Schaden → +0,2 Faktor
	for ability in entry.get("abilities", []):  # the Star's shield blessing
		if String(ability.get("effect", "")) == "gain_shield_pct" and ability.has("values"):
			faktor += float(ability["values"][0]) / 100.0
	extra["faktor"] = faktor
	return extra


## A figure's Kraft: its attack with all run bonuses (equipment, tarot,
## relics), +2 per level above I instead of +1 (owner design §9.4).
static func kraft_of(entry: Dictionary, definition: Dictionary, level: int) -> int:
	var base := int(definition.get("attack", 0)) + 2 * (level - 1)
	base += int(entry.get("bonus_attack", 0))
	var pct := clampf(float(entry.get("pct_attack", 0.0)), -0.5, BattleSimulator.PCT_ATTACK_CAP)
	var kraft := float(base) * (1.0 + pct)
	for factor in entry.get("multipliers", []):
		kraft *= float(factor)
	return maxi(int(floor(kraft)), 0)


## Gold as figures see it (Goldener Eid ×1,5, Steuereintreiber-Regel 0).
func _seen() -> int:
	return 0 if "gold_zero" in rules else int(mini(real_gold, GOLD_SEEN_CAP) * float(mods.get("gold_factor", 1.0)))


func _snap(unit: BattleUnit) -> Dictionary:
	var s := unit.snapshot()
	s["kraft_only"] = unit.side == PLAYER
	return s


func _emit(unit: BattleUnit) -> void:
	events.append({"type": "update", "unit": _snap(unit)})


func _value(r: Dictionary) -> float:
	var values: Array = r["rule"].get("values", [0])
	var v := float(values[clampi(int(r["level"]) - 1, 0, values.size() - 1)])
	var effect := String(r["rule"].get("effect", ""))
	if effect in ["mult_gold"]:  # a divisor: a stronger rule divides by less
		return v / float(r.get("rule_mult", 1.0))
	return v * float(r.get("rule_mult", 1.0))


# --- Turn steps -------------------------------------------------------------------

## Burn and bleed on the enemy deal their stacks; burn then fades by one.
func _tick_statuses() -> void:
	for status in [BattleUnit.STATUS_BURN, BattleUnit.STATUS_BLEED]:
		var stacks := _enemy.status(status)
		if stacks <= 0:
			continue
		var factor := float(mods.get("burn_factor" if status == BattleUnit.STATUS_BURN else "bleed_factor", 1.0))
		_hit(int(floor(stacks * factor)), status)
		if status == BattleUnit.STATUS_BURN and not mods.get("no_burn_decay", false):
			events.append({"type": "burn_tick", "uid": _enemy.uid, "from": stacks, "to": stacks - 1})
			_enemy.add_status(status, -1)
			_emit(_enemy)


## The enemy presses before the salvo. Returns the muted row indices.
func _press() -> Array:
	var muted: Array = []
	var kinds: Array = [pressure] if pressure != "" else []
	for kind in kinds:
		match kind:
			"lame":  # one (big: two) random figures add nothing this salvo
				var pool := range(_row.size())
				for k in (2 if big else 1):
					if pool.is_empty():
						break
					var pick: int = pool[_rng.randi_range(0, pool.size() - 1)]
					pool.erase(pick)
					muted.append(pick)
			"heal":
				var amount := int(ceil(_enemy.max_health * (0.08 if big else 0.05)))
				var healed := mini(amount, _enemy.max_health - _enemy.health)
				if healed > 0:
					_enemy.health += healed
					events.append({"type": "heal", "uid": _enemy.uid, "amount": healed})
					_emit(_enemy)
			"thief":
				var take := mini(2 if big else 1, THIEF_CAP - _thief_gold)
				if take > 0 and real_gold > 0:
					take = mini(take, real_gold)
					_thief_gold += take
					_change_gold(-take)
		events.append({"type": "pressure", "kind": kind, "big": big, "uid": _enemy.uid,
			"muted": muted.map(func(i: int) -> int: return _row[i]["unit"].uid)})
	# Boss rules that act on the row.
	if "front_mute" in rules and not _row.is_empty():
		muted.append(0)
	if ("back_mute" in rules or mods.get("back_mute", false)) and not _row.is_empty():
		muted.append(_row.size() - 1)
	for suit in ["coins", "wands", "cups", "swords"]:
		if "mute_" + suit in rules:
			for i in _row.size():
				if (_row[i]["unit"] as BattleUnit).has_suit(suit):
					muted.append(i)
	return muted


## One salvo: from the back to the front each figure adds Kraft and its rule.
func _salvo(muted: Array) -> void:
	var t := {"kraft": 0.0, "faktor": 1.0 + float(mods.get("faktor", 0.0)), "mult": float(mods.get("mult", 1.0)), "steps": []}
	var order := range(_row.size())
	# Back to front: the last index first, the front figure (index 0) fires.
	for k in range(order.size() - 1, -1, -1):
		var i: int = order[k]
		var r: Dictionary = _row[i]
		var unit: BattleUnit = r["unit"]
		if i in muted:
			t["steps"].append({"uid": unit.uid, "kraft": int(t["kraft"]), "faktor": snappedf(t["faktor"], 0.01),
				"mult": snappedf(t["mult"], 0.01), "muted": true})
			continue
		var times := 1
		if float(r["extra"].get("double", 0.0)) > 0.0 or (int(r["echo"]) >= turn):
			times = 2  # Zweite Lanze, Wagen: this figure counts twice
		for repeat in times:
			var kraft := float(r["kraft"]) + float(r["extra"].get("kraft", 0))
			if not "no_place" in rules:
				kraft *= float(r["extra"].get("kraft_mult", 1.0))
			if int(classes.get("warden", 0)) >= 4 and String(r["def"].get("class", "")) == "warden":
				kraft *= 2.0  # Ritter 4: the knights' own Kraft doubles
			if i == 0 and int(classes.get("warden", 0)) >= 2 and not "no_place" in rules:
				kraft += 5.0  # Ritter 2: the front figure
			if "kraft_half" in rules:
				kraft = floorf(kraft / 2.0)
			t["kraft"] = float(t["kraft"]) + kraft
			t["faktor"] = float(t["faktor"]) + float(r["extra"].get("faktor", 0.0))
			t["mult"] = float(t["mult"]) * float(r["extra"].get("mult", 1.0))
			_rule(r, i, t)
		t["steps"].append({"uid": unit.uid, "kraft": int(t["kraft"]), "faktor": snappedf(t["faktor"], 0.01),
			"mult": snappedf(t["mult"], 0.01)})
	t["kraft"] = float(t["kraft"]) + int(mods.get("kraft_per_burn", 0)) * _enemy.status(BattleUnit.STATUS_BURN) \
		+ int(mods.get("kraft_per_bleed", 0)) * _enemy.status(BattleUnit.STATUS_BLEED)
	t["faktor"] = float(t["faktor"]) + float(mods.get("faktor_ramp", 0.0)) * (turn - 1)
	if mods.get("first_double", false) and turn == 1:
		t["mult"] = float(t["mult"]) * 2.0
	# Family bonuses: coins turn gold into Kraft, wands multiply.
	t["kraft"] = float(t["kraft"]) + floorf(gold / COIN_GOLD_PER_KRAFT) * int(_families.get("coins", 0))
	t["mult"] = float(t["mult"]) * (1.0 + WAND_MULT * int(_families.get("wands", 0)))
	# Class tiers on the whole salvo.
	if int(classes.get("witch", 0)) >= 4:
		t["faktor"] = float(t["faktor"]) + 0.1 * (_enemy.status(BattleUnit.STATUS_BURN) + _enemy.status(BattleUnit.STATUS_BLEED))
	if int(classes.get("undead", 0)) >= 2 and turn >= 2:
		t["faktor"] = float(t["faktor"]) + 1.0
	if int(classes.get("undead", 0)) >= 4:
		t["mult"] = float(t["mult"]) * pow(1.25, turn - 1)
	if int(classes.get("merchant", 0)) >= 4:
		t["faktor"] = float(t["faktor"]) + minf(floorf(gold / 10.0), 5.0)
	# Pressure and boss rules on the sum.
	if pressure == "weak":
		t["faktor"] = float(t["faktor"]) - (0.75 if big else 0.5)
	if "half_faktor" in rules:
		t["faktor"] = float(t["faktor"]) / 2.0
	if "half_mult" in rules and float(t["mult"]) > 1.0:
		t["mult"] = 1.0 + (float(t["mult"]) - 1.0) / 2.0
	t["faktor"] = maxf(float(t["faktor"]), MIN_FAKTOR)
	var damage := float(t["kraft"]) * float(t["faktor"]) * float(t["mult"]) * (1.0 + _vuln)
	if "first_void" in rules and turn == 1:
		damage = 0.0
	if pressure == "armor":
		damage = maxf(damage - ceil(_enemy.max_health * (0.15 if big else 0.10)), 0.0)
	if "cap_quarter" in rules:
		damage = minf(damage, ceil(_enemy.max_health * 0.25))
	var total := int(floor(damage))
	var shooter: BattleUnit = _row[0]["unit"] if not _row.is_empty() else null
	events.append({"type": "salvo", "side": PLAYER, "steps": t["steps"], "kraft": int(t["kraft"]),
		"faktor": snappedf(float(t["faktor"]), 0.01), "mult": snappedf(float(t["mult"]) * (1.0 + _vuln), 0.01),
		"damage": total, "shooter": shooter.uid if shooter != null else 0, "salvo": turn, "salvos": _salvos})
	if total > 0:
		_hit(total, "attack")
	# Boss growth rules after the hit.
	if "heal_ten" in rules and _enemy.health > 0:
		var healed := mini(int(ceil(_enemy.max_health * 0.1)), _enemy.max_health - _enemy.health)
		if healed > 0:
			_enemy.health += healed
			events.append({"type": "heal", "uid": _enemy.uid, "amount": healed})
			_emit(_enemy)
	if "double_once" in rules and not _doubled and _enemy.health > 0 and _enemy.health * 2 < _enemy.max_health:
		_doubled = true
		_enemy.health = mini(_enemy.health * 2, _enemy.max_health)
		events.append({"type": "rule", "rule": "double_once", "uid": _enemy.uid})
		_emit(_enemy)


## A figure's own rule during the salvo (Kraft, Faktor or ×factor).
func _rule(r: Dictionary, i: int, t: Dictionary) -> void:
	var v := _value(r)
	match String(r["rule"].get("effect", "")):
		"kraft_per_gold":  # Münzknappe: +1 Kraft per 5 gold, up to v
			t["kraft"] = float(t["kraft"]) + minf(floorf(gold / 5.0), v)
		"faktor_per_suit":  # Goldhexe
			var suit := String(r["rule"].get("suit", "coins"))
			t["faktor"] = float(t["faktor"]) + v * _row.filter(func(o: Dictionary) -> bool: return (o["unit"] as BattleUnit).has_suit(suit)).size()
		"mult_gold":  # Wucherer: ×(1 + gold ÷ v)
			t["mult"] = float(t["mult"]) * (1.0 + gold / maxf(v, 1.0))
		"front_burn":  # Fackelritter
			if i == 0 and not "no_place" in rules:
				_status(BattleUnit.STATUS_BURN, int(v), r["unit"])
		"mult_per_burn":  # Glutweberin
			t["mult"] = float(t["mult"]) * (1.0 + v * _enemy.status(BattleUnit.STATUS_BURN))
		"ramp_kraft":  # Aschengeist: +v Kraft per salvo of this battle
			t["kraft"] = float(t["kraft"]) + v * turn
		"gold_if_burning":  # Funkenkrämer
			if _enemy.status(BattleUnit.STATUS_BURN) > 0 and _spark_gold < SPARK_GOLD_CAP:
				var amount := mini(int(v), SPARK_GOLD_CAP - _spark_gold)
				_spark_gold += amount
				_change_gold(amount)
		"half_behind":  # Kelchwächter: part of the Kraft of the figure behind it
			if i + 1 < _row.size() and not "no_place" in rules:
				t["kraft"] = float(t["kraft"]) + floorf(float(_row[i + 1]["kraft"]) * v)
		"vuln":  # Fluchschenkin: the enemy takes more damage each salvo (applied after)
			r["vuln_step"] = v
		"mult_per_sold":  # Ertrunkene Braut: ×(1 + v per figure sold this run)
			t["mult"] = float(t["mult"]) * (1.0 + v * float(mods.get("sold", 0)))
		"back_kraft":  # Klingenritter: at the very back
			if i == _row.size() - 1 and not "no_place" in rules:
				t["kraft"] = float(t["kraft"]) + v
		"after_bleed":  # Blutleserin (after the salvo)
			r["bleed_after"] = int(v)
		"ramp_mult":  # Henker: ×(1 + v per earlier salvo)
			t["mult"] = float(t["mult"]) * (1.0 + v * (turn - 1))


## After the salvo: curses grow, bleeding is set.
func _after_salvo() -> void:
	for r in _row:
		for gear in r["gear"]:  # equipment: torch and dagger hit the enemy after the salvo
			var amount := int(gear.get("values", [1])[0])
			_status(BattleUnit.STATUS_BURN if String(gear["effect"]) == "apply_burn" else BattleUnit.STATUS_BLEED, amount, r["unit"])
		if r.has("vuln_step"):
			_vuln = minf(_vuln + float(r["vuln_step"]), VULN_CAP)
			r.erase("vuln_step")
		if r.has("bleed_after"):
			_status(BattleUnit.STATUS_BLEED, int(r["bleed_after"]), r["unit"])
			r.erase("bleed_after")


func _status(status: String, amount: int, source: BattleUnit) -> void:
	if int(classes.get("witch", 0)) >= 2:
		amount += 1  # Hexe 2
	amount += int(mods.get(status, 0))  # relics such as the Eternal Ember
	if amount <= 0 or _enemy.health <= 0:
		return
	_enemy.add_status(status, amount)
	stats[status] = int(stats.get(status, 0)) + amount
	events.append({"type": "trigger", "uid": source.uid, "effect": "apply_" + status, "targets": [_enemy.uid]})
	_emit(_enemy)


func _hit(amount: int, source: String) -> void:
	if amount <= 0 or _enemy.health <= 0:
		return
	_enemy.health -= amount
	var event := {"type": "damage", "uid": _enemy.uid, "amount": amount, "health_after": _enemy.health, "source": source}
	if _enemy.health < 0:
		event["overkill"] = -_enemy.health
	events.append(event)
	_emit(_enemy)
	# Schwerter: below the execute line the enemy falls at once.
	var line := minf(SWORD_EXECUTE * int(_families.get("swords", 0)), SWORD_EXECUTE_MAX) + float(mods.get("execute", 0.0))
	if _enemy.health > 0 and line > 0.0 and _enemy.health <= int(floor(_enemy.max_health * line)):
		var rest := _enemy.health
		_enemy.health = 0
		events.append({"type": "family", "suit": "swords", "uid": _enemy.uid, "amount": rest})
		events.append({"type": "damage", "uid": _enemy.uid, "amount": rest, "health_after": 0, "source": "execute"})
		_emit(_enemy)


func _change_gold(delta: int) -> void:
	var before := real_gold
	real_gold = maxi(real_gold + delta, 0)
	gold = _seen()
	if real_gold != before:
		events.append({"type": "gold", "gold": real_gold, "delta": real_gold - before})


## A won trial: unused salvos and the Weinhändler pay, the Grabräuber grows.
func _win_effects() -> void:
	var left := _salvos - turn
	if left > 0:
		_change_gold(left)  # every unused salvo: +1 gold
	if mods.get("overkill_gold", false) and _enemy.health < 0:  # Schnittersense: overkill pays
		_change_gold(mini(-_enemy.health * 5 / maxi(_enemy.max_health, 1), 5))
	for r in _row:
		var effect := String(r["rule"].get("effect", ""))
		if effect == "gold_per_unused" and left > 0:
			_change_gold(int(_value(r)) * left)
		elif effect == "grow_on_win":
			var unit: BattleUnit = r["unit"]
			events.append({"type": "grow", "uid": unit.uid, "run_uid": int(unit.flags.get("run_uid", -1)), "attack": int(_value(r))})


# --- The trial an ante offers -----------------------------------------------------

## Life of the trial: 12 × 2,25^(ante − 1), big ×1,5, boss ×2 (owner: strong like Balatro; bots 15.12.: 30 × 2,5 nobody won).
static var HP_BASE := 12.0
static var HP_GROWTH := 2.25
const SIZE_FACTOR := [1.0, 1.5, 2.0]


static func hp_for(ante: int, fight: int) -> int:
	var raw: float = HP_BASE * pow(HP_GROWTH, ante - 1) * float(SIZE_FACTOR[clampi(fight, 0, 2)])
	var step := 5.0 if raw < 200 else (10.0 if raw < 2000 else 100.0)
	return int(round(raw / step) * step)


## The single enemy option of a fight: its face, life, pressure and (boss) rules.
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
			return String(e.get("region", "")) == region and int(e.get("min_act", 1)) <= ante and not e.has("boss"))
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
		if fight == 1:  # big: the stronger half of the pool
			candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cost", 1)) > int(b.get("cost", 1)) or (int(a.get("cost", 1)) == int(b.get("cost", 1)) and a["id"] < b["id"]))
			candidates = candidates.slice(0, maxi(candidates.size() / 2, 1))
		if candidates.is_empty():
			candidates = db.enemies.values()
		face = String(candidates[rng.randi_range(0, candidates.size() - 1)]["id"])
	var kind: String = ["small", "big", "boss"][clampi(fight, 0, 2)]
	return {"kind": "boss" if fight == 2 else kind, "trial": true, "difficulty": fight, "bonus": [0, 2, 4][clampi(fight, 0, 2)],
		"hp": hp_for(ante, fight), "pressure": PRESSURES[rng.randi_range(0, PRESSURES.size() - 1)],
		"big": fight == 1, "rule": rules[0] if not rules.is_empty() else "", "rules": rules,
		"seed": rng.randi(), "boss_id": boss_id, "team": [{"def_id": face, "level": 1}]}
