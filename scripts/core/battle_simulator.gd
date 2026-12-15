class_name BattleSimulator
extends RefCounted
## Deterministic auto-battle.
##
## Turn order:
##   battle start: "battle_start" abilities (player front→back, then enemies,
##                 then abilities flagged "late")
##   every turn:   burn + bleed tick → "turn_start" abilities → front units clash
##                 (simultaneous) → "on_hit" / "on_attack" abilities →
##                 curse countdown → decay (from turn 15)
##   after every damage step: deaths, death abilities, revives.
##
## The simulator never touches the UI. It returns a list of events that the
## battle view replays step by step, and that tests and balancing tools read.

const PLAYER := 0
const ENEMY := 1

## From this turn on, "the darkness devours" every unit (anti-stalemate).
const DECAY_START_TURN := 15
## Hard safety limit; decay guarantees an end long before this.
const MAX_TURNS := 100

enum Outcome { WIN, LOSS, DRAW }

var rows: Array = [[], []]
var events: Array = []
## Gold as abilities see it (0 under the Tax Collector's rule).
var gold := 0
## The player's real gold; thefts always take from this.
var real_gold := 0
var _gold_hidden := false
## Extra stacks for statuses the player applies, e.g. {"burn": {"all": 1}, "bleed": {"swords": 1}}.
var status_bonus: Dictionary = {}
## Pact hooks (see RunState.battle_options): gold factor, burn ×2 and spread,
## bleed ×2, weaker player healing, team-wide revives.
var gold_factor := 1.0
## Gold effects see at most this much gold (owner 06.12.: hoarding past it
## brings nothing in battle; interest is not affected).
const GOLD_SEEN_CAP := 150
var burn_factor_vs_enemy := 1.0
var burn_spread := false
var bleed_factor := 1
var player_heal_factor := 1.0
var team_revives_left := 0
var turn := 0
## The run's interest cap (Ass der Münzen counts interest up to it).
var interest_cap := 5
var _next_uid := 1
## What the player's team did this battle (growing relics count it):
## burn / bleed applied to enemies, health healed, enemies defeated.
var stats := {"burn": 0, "bleed": 0, "heal": 0, "kills": 0, "overkill": 0, "chain": 0, "deaths": 0}
## Chain reactions: abilities triggered by other abilities ("an ally applies
## burn", "an ally is healed") nest at most this deep, so loops end.
const MAX_CHAIN := 4
var _chain_depth := 0

# --- Salven-Prototyp (owner 15.12., docs/REDESIGN_ANALYSE.md §8) ---------------
## Salvo mode: every turn each side fires one salvo (Kraft × Faktor) instead
## of the front units clashing.
var salvo := false
## Player classes: distinct figures per class ("warden", "witch", "undead", "merchant").
var classes := {}
## Faktor a side's next salvo gains (+, Ritter 4) or loses (−, Fluchschenkin).
var salvo_penalty := [0.0, 0.0]
var _salvo_bonus := [0.0, 0.0]
## Fallen figures per side (Untote 4: every one ×1,25 on later salvos).
var _fallen := [0, 0]
var _undead_revive_used := false
const CLASS_IDS := ["warden", "witch", "undead", "merchant"]
## Health factor in salvo battles (the whole row hits at once).
static var SALVO_HEALTH := 2.5
## Enemies tougher (bots 15.12.: Supertester 67 % at 2.5, 50 % at 3.2, 27 % at 3.8).
static var SALVO_ENEMY_HEALTH := 3.8


func count(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


## player_team / enemy_team: arrays of entries, front first. An entry is either
## a content definition or {"def": definition, "level": 1..3}.
## Returns { "outcome", "victory", "turns", "gold_after", "events" }.
## options: {"blessing": {"suit", "status", "amount"}} gives the player's
## figures of that suit a status at battle start (region blessing);
## {"gold_zero": true} makes abilities see half the gold (thefts still hit real gold).
static func simulate(player_team: Array, enemy_team: Array, player_gold: int = 0, options: Dictionary = {}) -> Dictionary:
	var battle := BattleSimulator.new()
	return battle._run(player_team, enemy_team, player_gold, options)


## A unit as it would enter battle (for showing run modifiers on cards).
static func preview_unit(entry: Dictionary, side: int) -> BattleUnit:
	return BattleSimulator.new()._make_unit(entry, side)


## Decay damage on a given turn: 1, 2, 4, 8 ... starting at DECAY_START_TURN.
static func decay_damage(turn_number: int) -> int:
	if turn_number < DECAY_START_TURN:
		return 0
	return 1 << mini(turn_number - DECAY_START_TURN, 30)


## The battle options (boss rules read per turn).
var _options: Dictionary = {}
## Turn the darkness starts (earlier in the endless antes).
var _decay_start := DECAY_START_TURN
## Rule-breaker relics of the player (owner 04.12.) and the second lance's share.
var rules: Array = []
var _lance_share := 0.5
## The darkness reaches the player this many turns later (Totenuhr).
const DUSK_DELAY := 4
## Nimmerglut: burn on enemies never goes out, at most this many stacks.
const UNDYING_BURN_CAP := 12


func _run(player_team: Array, enemy_team: Array, player_gold: int, options: Dictionary = {}) -> Dictionary:
	_options = options
	_decay_start = int(options.get("decay_start", DECAY_START_TURN))
	rules = options.get("rules", [])
	_lance_share = float(options.get("lance_share", 0.5))
	real_gold = player_gold
	_gold_hidden = options.get("gold_zero", false)
	status_bonus = options.get("status_bonus", {})
	gold_factor = float(options.get("gold_factor", 1.0))
	interest_cap = int(options.get("interest_cap", 5))
	burn_factor_vs_enemy = float(options.get("burn_factor_vs_enemy", 1.0))
	burn_spread = bool(options.get("burn_spread", false))
	bleed_factor = int(options.get("bleed_factor", 1))
	player_heal_factor = float(options.get("player_heal_factor", 1.0))
	team_revives_left = int(options.get("team_revives", 0))
	gold = _seen_gold()
	salvo = bool(options.get("salvo", false))
	for entry in player_team:
		rows[PLAYER].append(_make_unit(entry, PLAYER))
	for entry in enemy_team:
		rows[ENEMY].append(_make_unit(entry, ENEMY))
	if salvo:
		classes = count_classes(rows[PLAYER])
	if options.get("depths", false):
		# Leviathan: every fallen enemy comes back once with a third of its health
		# (half was a run killer in act 2: 31 % wins, balance 29.11.).
		for unit: BattleUnit in rows[ENEMY]:
			unit.abilities.append({"trigger": "on_death", "target": "dying_unit", "effect": "revive_third", "values": [1, 1, 1]})

	events.append({
		"type": "start", "gold": real_gold,
		"player": rows[PLAYER].map(func(u: BattleUnit) -> Dictionary: return u.snapshot()),
		"enemy": rows[ENEMY].map(func(u: BattleUnit) -> Dictionary: return u.snapshot()),
	})

	if not _battle_over():
		_apply_blessing(options.get("blessing", {}))
		for rule in rules:  # team-wide rule breakers show once at the start
			if rule in ["empty_throne", "twilight_seal"]:
				events.append({"type": "rule", "rule": rule})
		for side in [PLAYER, ENEMY]:
			for unit: BattleUnit in rows[side]:
				_echo_aura(unit)
		_fire_trigger("battle_start", false)
		if "echo_bell" in rules:  # Echoglocke: the player's battle-start abilities a second time
			events.append({"type": "rule", "rule": "echo_bell"})
			for unit: BattleUnit in rows[PLAYER].duplicate():
				if unit.is_alive():
					_fire_unit_abilities(unit, "battle_start", {"echo": true,
						"skip_effects": AbilityEffects.FACTOR_EFFECTS + ["gather_shields"]})
		_fire_trigger("battle_start", true)
		if salvo:
			_salvo_battle_start()
		_process_deaths()

	while not _battle_over() and turn < MAX_TURNS:
		turn += 1
		events.append({"type": "turn", "turn": turn})
		_tick_damage_over_time()
		_process_deaths()
		if _battle_over():
			break
		_apply_turn_rules()
		_process_deaths()
		if _battle_over():
			break
		_fire_trigger("turn_start", false)
		_process_deaths()
		if _battle_over():
			break
		if salvo:
			_salvo_turn()
		else:
			_clash()
		_process_deaths()
		if salvo and not _battle_over():
			_fire_trigger("after_salvo", false)
			_process_deaths()
		_tick_curses()
		if turn >= _decay_start and not _battle_over():
			_apply_decay()
			_process_deaths()

	var outcome := _outcome()
	if salvo and outcome != Outcome.LOSS:
		_fire_trigger("battle_won", false)  # Weinhändler
	# "Goldene Festung" (master): remaining player shields turn into gold after a win.
	var fortress_gold := 0
	if outcome != Outcome.LOSS:
		for unit: BattleUnit in living(PLAYER):
			var fortress := unit.aura("fortress_gold")
			if not fortress.is_empty():
				var shields := 0
				for ally: BattleUnit in living(PLAYER):
					shields += ally.status(BattleUnit.STATUS_SHIELD)
				fortress_gold = mini(shields, int(unit.level_value(fortress)))
				break
	if fortress_gold > 0:
		events.append({"type": "fortress_gold", "amount": fortress_gold})
	events.append({"type": "end", "outcome": outcome, "turn": turn})
	return {
		"outcome": outcome,
		"victory": outcome != Outcome.LOSS,  # a draw counts as a victory
		"turns": turn,
		"gold_after": real_gold,
		"fortress_gold": fortress_gold,
		"stats": stats.duplicate(),
		"events": events,
	}


const PCT_ATTACK_CAP := 3.0
const PCT_HEALTH_CAP := 2.0


func _make_unit(entry: Dictionary, side: int) -> BattleUnit:
	var definition: Dictionary = entry.get("def", entry)
	var level := int(entry.get("level", 1))
	var unit := BattleUnit.from_definition(definition, side, _next_uid, level)
	_next_uid += 1
	# Run modifiers: equipment, tarot boons, relics, blessings, suit changes.
	unit.attack += int(entry.get("bonus_attack", 0))
	unit.health += int(entry.get("bonus_health", 0))
	# Tarot and relic shares add up, capped at ×4 attack and ×3 health (owner 30.11.).
	var pct_attack := clampf(float(entry.get("pct_attack", 0.0)), -0.5, PCT_ATTACK_CAP)
	var pct_health := clampf(float(entry.get("pct_health", 0.0)), -0.5, PCT_HEALTH_CAP)
	unit.attack = int(floor(unit.attack * (1.0 + pct_attack)))
	unit.health = int(floor(unit.health * (1.0 + pct_health)))
	for factor in entry.get("health_multipliers", []):  # equipment: health × after all plus
		unit.health = int(floor(unit.health * float(factor)))
	if salvo:  # a salvo hits with the whole row: everyone lives longer (3–8 turns)
		unit.health = int(ceil(unit.health * (SALVO_HEALTH if side == PLAYER else SALVO_ENEMY_HEALTH)))
	unit.health = maxi(unit.health, 1)
	unit.damage_taken = maxf(float(entry.get("damage_taken", 1.0)), Items.GUARD_FLOOR)
	unit.ability_mult = float(entry.get("ability_mult", 1.0))
	unit.echo_left = int(entry.get("echo", 0))
	unit.flags["start_attack"] = unit.attack  # base of the in-battle % growth
	unit.max_health = unit.health
	for factor in entry.get("multipliers", []):
		unit.multipliers.append(float(factor))
	unit.abilities.append_array(entry.get("abilities", []))
	if entry.has("suit"):
		unit.suit = entry["suit"]
		if unit.suits.is_empty() or not unit.display.has("fusion"):
			unit.suits = [unit.suit]
		else:
			unit.suits[0] = unit.suit
	unit.pierce = bool(definition.get("pierce", false)) or bool(entry.get("pierce", false))
	if definition.has("class"):
		unit.flags["class"] = definition["class"]
	if entry.has("figure"):  # the run figure (Grabräuber grows it for the run)
		unit.flags["run_uid"] = int(entry["figure"].get("uid", -1))
	return unit


## Boss rules that act every turn: "burning_floor" (Scheiterhaufen-Abt) sets
## burn 1 on the front unit of both sides, "melting_shields" (Ewige Esse)
## halves the player's shields (rounded down).
func _apply_turn_rules() -> void:
	if _options.get("burning_floor", false):
		for side in [PLAYER, ENEMY]:
			var front: Array = living(side)
			if not front.is_empty():
				var unit: BattleUnit = front[0]
				var before := unit.status(BattleUnit.STATUS_BURN)
				unit.add_status(BattleUnit.STATUS_BURN, 1)
				if unit.status(BattleUnit.STATUS_BURN) == before:
					continue  # burn-immune
				# "passive": the floor burns, not the unit (the view shows no special attack).
				events.append({"type": "trigger", "uid": unit.uid, "effect": "apply_burn", "targets": [unit.uid], "passive": true})
				_emit_update(unit)
	if _options.get("tides", false) and turn % 3 == 0:
		# Ertrunkene Äbtissin: every 3rd turn the player's front and rear figure swap places.
		var alive: Array = living(PLAYER)
		if alive.size() >= 2:
			var row: Array = rows[PLAYER]
			var a := row.find(alive[0])
			var b := row.find(alive[alive.size() - 1])
			row[a] = alive[alive.size() - 1]
			row[b] = alive[0]
			events.append({"type": "swap", "uids": [alive[0].uid, alive[alive.size() - 1].uid]})
	if _options.get("melting_shields", false):
		for unit: BattleUnit in living(PLAYER):
			var shield := unit.status(BattleUnit.STATUS_SHIELD)
			if shield > 0:
				unit.add_status(BattleUnit.STATUS_SHIELD, -(shield - shield / 2))
				_emit_update(unit)


## Region blessing: player figures of the region's suit get a status first.
func _apply_blessing(blessing: Dictionary) -> void:
	if blessing.is_empty():
		return
	for unit: BattleUnit in rows[PLAYER]:
		if unit.has_suit(blessing["suit"]):
			unit.add_status(blessing["status"], int(blessing["amount"]))
			events.append({"type": "blessing", "uid": unit.uid, "status": blessing["status"]})
			_emit_update(unit)


# --- Turn steps ---------------------------------------------------------------

func _clash() -> void:
	var player_front: BattleUnit = rows[PLAYER][0]
	var enemy_front: BattleUnit = rows[ENEMY][0]
	# Both hits are computed before either is applied: simultaneous strike.
	var damage_to_enemy := _attack_damage(player_front, enemy_front)
	var damage_to_player := _attack_damage(enemy_front, player_front)
	events.append({"type": "clash", "player_uid": player_front.uid, "enemy_uid": enemy_front.uid})
	var dealt_to_enemy := _deal_damage(enemy_front, damage_to_enemy, "pierce" if player_front.pierce else "attack")
	var dealt_to_player := _deal_damage(player_front, damage_to_player, "pierce" if enemy_front.pierce else "attack")
	# Who struck the killing blow (read by "Soul Harvest").
	if not enemy_front.is_alive():
		enemy_front.flags["killed_by"] = player_front.uid
	if not player_front.is_alive():
		player_front.flags["killed_by"] = enemy_front.uid

	# Reactions: the hit units first, then the attackers.
	# "on_hit" counts any attack that connects, even if a shield absorbed it,
	# and - the hits being simultaneous - also when the hit was deadly
	# (e.g. the Enraged One still burns its attacker).
	for pair in [[enemy_front, player_front, damage_to_enemy], [player_front, enemy_front, damage_to_player]]:
		var hit_unit: BattleUnit = pair[0]
		if pair[2] > 0:
			_fire_unit_abilities(hit_unit, "on_hit", {"attacker": pair[1]})
	# The hits are simultaneous: an attacker that falls in this exchange still
	# lands its "after attacking" effect (e.g. the Spark Bearer's burn).
	for pair in [[player_front, enemy_front, dealt_to_enemy], [enemy_front, player_front, dealt_to_player]]:
		var attacker: BattleUnit = pair[0]
		_fire_unit_abilities(attacker, "on_attack", {"attack_target": pair[1], "damage_dealt": pair[2]})
	# Schnittersense: the damage beyond the front enemy's last health hits the next one.
	if "reaper_scythe" in rules and not enemy_front.is_alive() and enemy_front.health < 0:
		var next := _first_living(ENEMY, enemy_front)
		if next != null:
			var overflow := mini(-enemy_front.health, damage_to_enemy)
			count("overkill", -overflow)  # the overflow is not paid as overkill gold as well
			events.append({"type": "rule", "rule": "reaper_scythe", "uid": next.uid})
			_deal_damage(next, overflow, "attack")
			if not next.is_alive():
				next.flags["killed_by"] = player_front.uid
	# Zweite Lanze: the second figure strikes too (half damage, no counter-strike).
	if "second_lance" in rules and rows[PLAYER].size() > 1:
		var second: BattleUnit = rows[PLAYER][1]
		var target := _first_living(ENEMY, null)
		if second.is_alive() and target != null:
			var damage := int(floor(_attack_damage(second, target) * _lance_share))
			if damage > 0:
				events.append({"type": "rule", "rule": "second_lance", "uid": second.uid, "target": target.uid})
				var dealt := _deal_damage(target, damage, "attack")
				if not target.is_alive():
					target.flags["killed_by"] = second.uid
				_fire_unit_abilities(second, "on_attack", {"attack_target": target, "damage_dealt": dealt})


## The first living unit of a side (skipping one unit), or null.
func _first_living(side: int, skip: BattleUnit) -> BattleUnit:
	for unit: BattleUnit in rows[side]:
		if unit != skip and unit.is_alive():
			return unit
	return null


## Normal attack damage; "Glühhieb" (master) hits burning targets harder.
func _attack_damage(attacker: BattleUnit, target: BattleUnit) -> int:
	var damage := attacker.effective_attack()
	var glow := attacker.aura("glow_strike")
	if not glow.is_empty() and target.status(BattleUnit.STATUS_BURN) > 0:
		damage = int(floor(damage * attacker.level_value(glow)))
	return damage


## Turn start, every unit wherever it stands in the row:
## burn deals its stacks (× burn auras) and loses one stack;
## bleed deals its stacks and keeps them.
func _tick_damage_over_time() -> void:
	for side in [PLAYER, ENEMY]:
		for unit: BattleUnit in rows[side].duplicate():
			var burn := unit.status(BattleUnit.STATUS_BURN)
			if burn > 0:
				var amount := int(floor(burn * _burn_multiplier_against(unit)))
				_deal_damage(unit, amount, "burn")
				# "Glutkern" (master): every burn tick on an opponent heals 1.
				for healer: BattleUnit in living(1 - unit.side):
					var ember := healer.aura("ember_heal")
					if amount > 0 and not ember.is_empty():
						_aura_heal(healer, "ember_heal", int(healer.level_value(ember)))
				# A unit the fire kills dies burning: it keeps the whole stack, which
				# the burn spreaders (Ash King, Ash Herald, ash pact) pass on.
				# Nimmerglut: burn on enemies up to the cap never goes out
				# (above the cap it fades as usual, it is never lowered).
				if unit.side == ENEMY and "undying_flame" in rules and burn <= UNDYING_BURN_CAP:
					if not unit.flags.get("undying_shown", false):
						unit.flags["undying_shown"] = true
						events.append({"type": "rule", "rule": "undying_flame", "uid": unit.uid})
				elif unit.is_alive():
					unit.add_status(BattleUnit.STATUS_BURN, -1)
					events.append({"type": "burn_tick", "uid": unit.uid, "from": burn, "to": burn - 1})
					_emit_update(unit)
			var bleed := unit.status(BattleUnit.STATUS_BLEED)
			if bleed > 0 and unit.is_alive():
				var dealt := _deal_damage(unit, bleed, "bleed")
				# "Aderlass" (master): opponents heal by the bleed damage dealt.
				for healer: BattleUnit in living(1 - unit.side):
					var bloodletting := healer.aura("bloodletting")
					if dealt > 0 and not bloodletting.is_empty():
						_aura_heal(healer, "bloodletting", int(ceil(dealt * healer.ability_factor(bloodletting))))


func _tick_curses() -> void:
	for side in [PLAYER, ENEMY]:
		for unit: BattleUnit in rows[side]:
			if unit.status(BattleUnit.STATUS_CURSE) <= 0:
				continue
			unit.curse_turns_left -= 1
			if unit.curse_turns_left <= 0:
				unit.statuses.erase(BattleUnit.STATUS_CURSE)
				_emit_update(unit)


func _apply_decay() -> void:
	var amount := decay_damage(turn - _decay_start + DECAY_START_TURN)
	events.append({"type": "decay", "turn": turn, "amount": amount})
	for side in [PLAYER, ENEMY]:
		var side_amount := amount
		if side == PLAYER and "dusk_clock" in rules:  # Totenuhr: it reaches you 4 turns later
			if turn < _decay_start + DUSK_DELAY:
				if turn == _decay_start:
					events.append({"type": "rule", "rule": "dusk_clock"})
				continue
			side_amount = decay_damage(turn - _decay_start - DUSK_DELAY + DECAY_START_TURN)
		for unit: BattleUnit in rows[side]:
			_deal_damage(unit, side_amount, "decay")


## Burn damage multiplier from "burn_mult" auras of the burning unit's opponents.
func _burn_multiplier_against(unit: BattleUnit) -> float:
	var factor := burn_factor_vs_enemy if unit.side == ENEMY else 1.0
	for owner: BattleUnit in rows[1 - unit.side]:
		for ability in owner.abilities:
			if ability["trigger"] == "aura" and ability["effect"] == "burn_mult":
				factor *= owner.level_value(ability)
	return factor


# --- Damage, healing, deaths -----------------------------------------------------

## Applies damage, shield first (decay ignores shields). Returns the health
## actually taken (overkill does not count, e.g. for lifesteal).
func _deal_damage(unit: BattleUnit, amount: int, source: String) -> int:
	if amount <= 0 or not unit.is_alive():
		return 0
	var remaining := amount
	# Equipment "damage taken ×" (the darkness always hits in full, so battles end).
	if unit.damage_taken < 1.0 and source != "decay":
		remaining = maxi(int(round(remaining * unit.damage_taken)), 1)
	var shield := unit.status(BattleUnit.STATUS_SHIELD)
	# The darkness and piercing attacks ignore shields.
	if shield > 0 and source != "decay" and source != "pierce":
		var absorbed := mini(shield, remaining)
		unit.add_status(BattleUnit.STATUS_SHIELD, -absorbed)
		remaining -= absorbed
		events.append({"type": "shielded", "uid": unit.uid, "amount": absorbed})
	var taken := 0
	if remaining > 0:
		taken = mini(remaining, unit.health)
		unit.health -= remaining
		var damage_event := {
			"type": "damage", "uid": unit.uid, "amount": remaining,
			"health_after": unit.health, "source": source,
		}
		# Overkill: damage beyond the last health point (shown big, pays gold).
		if unit.health < 0 and unit.side == ENEMY:
			damage_event["overkill"] = -unit.health
			count("overkill", -unit.health)
		events.append(damage_event)
	_emit_update(unit)
	return taken


## Returns true when the unit gained health or overflow shield.
func _heal(unit: BattleUnit, amount: int, same_exchange := false) -> bool:
	# Bannprior: while it lives, healing on the other side is halved (at least 1).
	if living(1 - unit.side).any(func(u: BattleUnit) -> bool: return not u.aura("heal_block").is_empty()):
		amount = maxi(amount / 2, 1) if amount > 0 else 0
	if unit.side == PLAYER and player_heal_factor < 1.0:
		amount = int(floor(amount * player_heal_factor))
	var healed := mini(amount, unit.max_health - unit.health)
	if not unit.is_alive() and not (same_exchange and not unit.flags.get("death_resolved", false)):
		return false
	# "Überfluss" (master): healing beyond full health becomes shield
	# for the bearer's whole team.
	var excess := amount - maxi(healed, 0)
	var overflowed := false
	var overflow_owner: BattleUnit = null
	for ally: BattleUnit in living(unit.side):
		if not ally.aura("overflow").is_empty():
			overflow_owner = ally
			break
	if excess > 0 and overflow_owner != null:
		unit.add_status(BattleUnit.STATUS_SHIELD, int(ceil(excess * overflow_owner.ability_factor(overflow_owner.aura("overflow")))))
		events.append({"type": "trigger", "uid": unit.uid, "effect": "overflow", "targets": [unit.uid]})
		_emit_update(unit)
		overflowed = true
	if healed <= 0:
		return overflowed
	unit.health += healed
	if unit.side == PLAYER:
		count("heal", healed)
	events.append({"type": "heal", "uid": unit.uid, "amount": healed})
	chain_trigger(unit, "on_ally_heal")
	_emit_update(unit)
	return true


## Healing from an aura (Ember Core, Bloodletting): its trigger is only shown
## when the heal did something, and before the heal itself.
func _aura_heal(healer: BattleUnit, effect: String, amount: int) -> void:
	var insert_at := events.size()
	if _heal(healer, amount):
		events.insert(insert_at, {"type": "trigger", "uid": healer.uid, "effect": effect, "targets": [healer.uid]})


## Resolves deaths until stable: death abilities may revive or change units.
func _process_deaths() -> void:
	while true:
		var dying: Array = []
		for side in [PLAYER, ENEMY]:
			for unit: BattleUnit in rows[side]:
				if not unit.is_alive() and not unit.flags.get("death_resolved", false):
					dying.append(unit)
		if dying.is_empty():
			return
		for unit: BattleUnit in dying:
			if unit.flags.has("phase2") and not unit.flags.get("phased", false):
				_enter_phase_two(unit)
				continue
			unit.flags["death_resolved"] = true
			events.append({"type": "dying", "uid": unit.uid})
			_fire_death_abilities(unit)  # (team revives of pacts happen in there, before absorbing)
			if unit.is_alive():  # revived by an ability
				unit.flags["death_resolved"] = false
				unit.flags.erase("killed_by")  # its next death has its own killer
			else:
				rows[unit.side].erase(unit)
				_fallen[unit.side] += 1
				if unit.side == ENEMY:
					count("kills", 1)
				else:
					count("deaths", 1)
				events.append({"type": "removed", "uid": unit.uid, "side": unit.side})


## Final boss: instead of dying it rises in its second form (new values and
## abilities, statuses gone) and fires its phase ability once.
func _enter_phase_two(unit: BattleUnit) -> void:
	var phase: Dictionary = unit.flags["phase2"]
	unit.flags["phased"] = true
	unit.statuses.clear()
	unit.attack = int(phase["attack"])
	unit.max_health = int(phase["health"])
	unit.health = unit.max_health
	unit.abilities = (phase.get("abilities", []) as Array).duplicate(true)
	unit.flags.erase("killed_by")
	events.append({"type": "phase", "uid": unit.uid, "name_key": phase.get("name_key", "")})
	_emit_update(unit)
	if phase.has("on_phase"):
		_execute(unit, phase["on_phase"], {})


## Pacts: burning enemies pass their burn on; team revives for the player.
func _pact_death_hooks(unit: BattleUnit) -> void:
	if burn_spread and unit.side == ENEMY and not unit.is_alive():
		spread_burn(unit)
	if salvo and unit.side == PLAYER and not unit.is_alive() and not _undead_revive_used \
			and int(classes.get("undead", 0)) >= 2:
		_undead_revive_used = true  # Untote 2: the first fallen figure stands up again
		unit.health = 1
		unit.statuses.clear()
		events.append({"type": "revive", "uid": unit.uid, "health": unit.health, "class": "undead"})
		_emit_update(unit)
	if unit.side == PLAYER and not unit.is_alive() and team_revives_left > 0:
		team_revives_left -= 1
		unit.health = maxi(unit.max_health / 2, 1)
		unit.statuses.clear()
		events.append({"type": "revive", "uid": unit.uid, "health": unit.health})
		_emit_update(unit)


## Fires a chain trigger ("on_ally_burn", "on_ally_bleed", "on_ally_heal") for
## the source's allies. Nested chains are limited (MAX_CHAIN) and counted.
func chain_trigger(source: BattleUnit, trigger: String) -> void:
	if _chain_depth >= MAX_CHAIN or not source.is_alive():
		return
	_chain_depth += 1
	var once := {}  # abilities marked "once_per_event" fire for one ally only
	for ally: BattleUnit in rows[source.side].duplicate():
		if ally != source and ally.is_alive():
			_fire_unit_abilities(ally, trigger, {"source": source, "once": once})
	_chain_depth -= 1


## Abilities that bring a fallen ally back: they act before anything that
## feeds on the death (absorbing, Death Bell ...), so a returning ally is not
## eaten first (audit 30.11.).
const REVIVE_EFFECTS := ["revive", "revive_half", "revive_third", "revive_full"]


func _fire_death_abilities(dying_unit: BattleUnit) -> void:
	# The unit's own "on death" abilities (e.g. equipment that pays gold).
	_fire_unit_abilities(dying_unit, "on_death", {"dying_unit": dying_unit})
	# First everything that revives it (allies' abilities, then the pact) ...
	for owner: BattleUnit in rows[dying_unit.side].duplicate():
		if owner != dying_unit and owner.is_alive() and not dying_unit.is_alive():
			_fire_unit_abilities(owner, "on_ally_death", {"dying_unit": dying_unit, "only_effects": REVIVE_EFFECTS})
	_pact_death_hooks(dying_unit)
	if dying_unit.is_alive():
		return  # it came back: nobody feeds on this death
	# ... then what feeds on a real death.
	for owner: BattleUnit in rows[dying_unit.side].duplicate():
		if owner != dying_unit and owner.is_alive():
			_fire_unit_abilities(owner, "on_ally_death", {"dying_unit": dying_unit, "skip_effects": REVIVE_EFFECTS})
	for owner: BattleUnit in rows[1 - dying_unit.side].duplicate():
		if owner.is_alive():
			_fire_unit_abilities(owner, "on_enemy_death", {"dying_unit": dying_unit})


# --- Abilities -------------------------------------------------------------------

## Fires a trigger for every living unit: player side first, front to back.
func _fire_trigger(trigger: String, late_only: bool) -> void:
	for side in [PLAYER, ENEMY]:
		for unit: BattleUnit in rows[side].duplicate():
			if unit.is_alive():
				_fire_unit_abilities(unit, trigger, {}, late_only)


func _fire_unit_abilities(unit: BattleUnit, trigger: String, context: Dictionary, late_only: bool = false) -> void:
	if trigger in ["battle_start", "turn_start"]:
		context = context.merged({"trigger": trigger})
	for ability in unit.abilities.duplicate():
		if ability["trigger"] != trigger:
			continue
		var effect := String(ability.get("effect", ""))
		if context.has("only_effects") and not effect in context["only_effects"]:
			continue
		if context.has("skip_effects") and effect in context["skip_effects"]:
			continue
		if context.get("echo", false) and ability.get("no_echo", false):  # e.g. Tiefenschlund
			continue
		if ability.has("once_per_event") and context.has("once"):
			if context["once"].has(ability["once_per_event"]):
				continue
			context["once"][ability["once_per_event"]] = true
		if trigger == "battle_start" and bool(ability.get("late", false)) != late_only:
			continue
		if ability.get("front_only", false) and _first_living(unit.side, null) != unit:
			continue  # e.g. Fackelritter: only while it stands in front
		# "every": N fires on turn 1, 1+N, 1+2N ... only.
		if trigger == "turn_start" and int(ability.get("every", 1)) > 1 and (turn - 1) % int(ability["every"]) != 0:
			continue
		_execute(unit, ability, context)


## Returns true when the ability did something.
func _execute(owner: BattleUnit, ability: Dictionary, context: Dictionary) -> bool:
	var value := owner.level_value(ability)
	var targets := _resolve_targets(owner, ability["target"], context)
	if targets.is_empty() and ability["target"] != "self":
		return false
	# The trigger event is inserted before the effect's own events, so the view
	# first highlights the source and then shows what the ability did.
	var insert_at := events.size()
	var changed := AbilityEffects.apply(self, owner, ability["effect"], value, targets, context.merged({"ability": ability}))
	if changed:
		var trigger_event := {
			"type": "trigger", "uid": owner.uid, "effect": ability["effect"],
			"targets": targets.map(func(t: BattleUnit) -> int: return t.uid),
		}
		if _chain_depth > 0:  # set off by another ability: part of a chain
			trigger_event["chain"] = _chain_depth
			if owner.side == PLAYER:
				count("chain", 1)
		events.insert(insert_at, trigger_event)
		_chain_echo(owner, context)
		_family_echo(owner, ability, context)
	return changed


## Family echo (item, Chariot tarot): the bearer's own ability fires once more
## (a few times per battle; owner 07.12.: on every ability). A charge is only
## used when the repeat did something. Factor abilities grow their factor
## instead of adding a second one, limited abilities (revives, once per turn)
## get one more use when their limit is reached (AbilityEffects._echo_extra),
## and a struck target that already fell passes the repeat to the next enemy.
func _family_echo(owner: BattleUnit, ability: Dictionary, context: Dictionary) -> void:
	var effect := String(ability.get("effect", ""))
	if owner.echo_left <= 0 or ability.get("gear", false) or context.get("echo", false) \
			or context.get("family_echo", false) or effect in AbilityEffects.ECHO_LIMITED \
			or effect in AbilityEffects.NO_REPEAT:
		return
	var echo_context := context.merged({"family_echo": true})
	if effect in AbilityEffects.FACTOR_EFFECTS:
		echo_context["factor_boost"] = AbilityEffects.FACTOR_ECHO_BOOST
	if String(ability["target"]) == "attack_target":
		var struck: BattleUnit = context.get("attack_target")
		if struck == null or not struck.is_alive():
			var next := _first_living(1 - owner.side, struck)
			if next == null:
				return
			echo_context["attack_target"] = next
	var at := events.size()
	events.append({"type": "echo", "from": owner.uid, "uid": owner.uid})
	if _execute(owner, ability, echo_context):
		owner.echo_left -= 1
	else:
		events.remove_at(at)  # nothing happened: the charge stays


## An aura never fires, so a family echo makes it half again as strong for the
## whole battle (one charge, used at battle start).
func _echo_aura(unit: BattleUnit) -> void:
	if unit.echo_left <= 0:
		return
	for ability in unit.abilities:
		if ability["trigger"] == "aura" and not ability.get("gear", false) \
				and String(ability["effect"]) in AbilityEffects.ECHO_AURAS:
			unit.echo_left -= 1
			unit.flags["aura_echo"] = true
			events.append({"type": "echo", "from": unit.uid, "uid": unit.uid})
			return


## Ketten-Echo: when a fusion figure's ability fires, the next fusion figure
## of the row fires its main ability too - once per turn each (owner 29.11.).
func _chain_echo(owner: BattleUnit, context: Dictionary) -> void:
	if not owner.flags.get("fusion", false) or context.get("echo", false) \
			or not String(context.get("trigger", "")) in ["battle_start", "turn_start"]:
		return
	var allies: Array = rows[owner.side].filter(func(u: BattleUnit) -> bool: return u.is_alive())
	var index := allies.find(owner)
	if index < 0:
		return  # the owner just died
	for i in range(index + 1, allies.size()):
		var next: BattleUnit = allies[i]
		if not next.flags.get("fusion", false):
			continue
		if int(next.flags.get("echo_turn", -1)) == turn:
			return
		next.flags["echo_turn"] = turn
		for ability in next.abilities:
			# Only abilities with the same kind of moment (battle start answers battle
			# start, turn answers turn) - a battle-start buff never repeats each turn.
			var trigger := String(ability.get("trigger", ""))
			var own_trigger := String(context.get("trigger", ""))
			if String(ability["target"]) in ["attack_target", "attacker", "dying_unit"] \
					or String(ability.get("effect", "")) in AbilityEffects.FACTOR_EFFECTS \
					or not trigger in ["battle_start", "turn_start"] or (own_trigger != "" and trigger != own_trigger):
				continue
			events.append({"type": "echo", "from": owner.uid, "uid": next.uid})
			_execute(next, ability, {"echo": true, "trigger": trigger})
			break
		return


func _resolve_targets(owner: BattleUnit, target: String, context: Dictionary) -> Array:
	var allies: Array = rows[owner.side].filter(func(u: BattleUnit) -> bool: return u.is_alive())
	var enemies: Array = rows[1 - owner.side].filter(func(u: BattleUnit) -> bool: return u.is_alive())
	match target:
		"self":
			return [owner]
		"attack_target":
			var t: BattleUnit = context.get("attack_target")
			return [t] if t != null else []
		"dying_unit":
			return [context["dying_unit"]]
		"attacker":
			var attacker: BattleUnit = context.get("attacker")
			return [attacker] if attacker != null and attacker.is_alive() else []
		"front_ally":
			return allies.slice(0, 1)
		"front_other_ally":  # the front ally, but never the owner itself
			return allies.slice(0, 1) if not allies.is_empty() and allies[0] != owner else []
		"back_ally":
			return allies.slice(allies.size() - 1) if not allies.is_empty() else []
		"ally_in_front":
			var index := allies.find(owner)
			return [allies[index - 1]] if index > 0 else []
		"front_enemy":
			return enemies.slice(0, 1)
		"back_enemy":
			return enemies.slice(enemies.size() - 1) if not enemies.is_empty() else []
		"all_enemies":
			return enemies
		"all_allies":
			return allies
	push_error("Unknown ability target: " + target)
	return []


# --- Helpers used by AbilityEffects ---------------------------------------------

## Extra stacks when a player unit applies a status (relics like Eternal Ember).
func bonus_stacks(owner: BattleUnit, status: String) -> int:
	var witch := 1 if salvo and owner.side == PLAYER and int(classes.get("witch", 0)) >= 2 \
		and status in [BattleUnit.STATUS_BURN, BattleUnit.STATUS_BLEED, BattleUnit.STATUS_CURSE] else 0
	if owner.side != PLAYER or not status_bonus.has(status):
		return witch
	var rule: Dictionary = status_bonus[status]
	var extra := 0
	for suit in owner.suits if not owner.suits.is_empty() else [owner.suit]:
		extra = maxi(extra, int(rule.get(suit, 0)))
	return int(rule.get("all", 0)) + extra + witch


## Share added to a status a player unit applies (Eternal Ember, Whetstone).
func bonus_share(owner: BattleUnit, status: String) -> float:
	if owner.side != PLAYER or not status_bonus.has(status):
		return 0.0
	var rule: Dictionary = status_bonus[status]
	var share := 0.0
	for suit in owner.suits if not owner.suits.is_empty() else [owner.suit]:
		share = maxf(share, float(rule.get(suit + "_pct", 0.0)))
	return share

func deal_damage(unit: BattleUnit, amount: int, source: String) -> int:
	return _deal_damage(unit, amount, source)


## same_exchange: healing that belongs to the attack that just happened (lifesteal).
## The strikes are simultaneous, so it still counts for a unit the counter-strike
## brought to 0 - deaths are only resolved after the exchange.
func heal(unit: BattleUnit, amount: int, same_exchange := false) -> bool:
	return _heal(unit, amount, same_exchange)


## Changes the player's real gold; returns the actual change.
func change_gold(delta: int) -> int:
	var before := real_gold
	real_gold = maxi(real_gold + delta, 0)
	gold = _seen_gold()
	if real_gold != before:
		events.append({"type": "gold", "gold": real_gold, "delta": real_gold - before})
	return real_gold - before


## A dying unit's burn (× factor) jumps to the front living unit of its side.
## The burn moves on, it is not copied: once passed on it is gone, so two
## spreaders (Ash King + ash pact) never double it. The jump is shown as a
## burn trigger from the dying unit to the receiver.
func spread_burn(dying: BattleUnit, factor := 1) -> bool:
	var burn := dying.status(BattleUnit.STATUS_BURN)
	var next_units := living(dying.side)
	if burn <= 0 or next_units.is_empty():
		return false
	var next_unit: BattleUnit = next_units[0]
	var before := next_unit.status(BattleUnit.STATUS_BURN)
	next_unit.add_status(BattleUnit.STATUS_BURN, burn * factor)
	if next_unit.status(BattleUnit.STATUS_BURN) == before:
		return false  # burn-immune receiver
	dying.statuses.erase(BattleUnit.STATUS_BURN)
	events.append({"type": "trigger", "uid": dying.uid, "effect": "apply_burn", "targets": [next_unit.uid], "passive": true})
	_emit_update(dying)
	_emit_update(next_unit)
	return true


func emit_update(unit: BattleUnit) -> void:
	_emit_update(unit)


func living(side: int) -> Array:
	return rows[side].filter(func(u: BattleUnit) -> bool: return u.is_alive())


func _emit_update(unit: BattleUnit) -> void:
	events.append({"type": "update", "unit": unit.snapshot()})


func _battle_over() -> bool:
	return rows[PLAYER].is_empty() or rows[ENEMY].is_empty()


func _outcome() -> Outcome:
	var player_alive: bool = not rows[PLAYER].is_empty()
	var enemy_alive: bool = not rows[ENEMY].is_empty()
	if player_alive and not enemy_alive:
		return Outcome.WIN
	if enemy_alive and not player_alive:
		return Outcome.LOSS
	# Both wiped out at once (or the safety limit hit): counts as a draw.
	return Outcome.DRAW


## The gold abilities see: real gold up to GOLD_SEEN_CAP, times the pact
## factor, halved by the Steuereintreiber.
func _seen_gold() -> int:
	var seen := float(mini(real_gold, GOLD_SEEN_CAP)) * gold_factor
	return int(seen / 2.0) if _gold_hidden else int(seen)


## Runs one ability for an owner (SalvoEffects: copied battle-start abilities).
func execute(owner: BattleUnit, ability: Dictionary, context: Dictionary) -> bool:
	return _execute(owner, ability, context)


# --- Salven-Prototyp ----------------------------------------------------------------

## Distinct figures per class in a row (a level-up copy counts once).
static func count_classes(units: Array) -> Dictionary:
	var seen := {}
	var result := {}
	for unit in units:
		var klass := String(unit.flags.get("class", "")) if unit is BattleUnit else String(unit.get("class", ""))
		var id := String(unit.def_id) if unit is BattleUnit else String(unit.get("id", ""))
		if klass == "" or seen.has(id):
			continue
		seen[id] = true
		result[klass] = int(result.get(klass, 0)) + 1
	return result


## Ritter 2: the front figure starts with a shield of a quarter of its health.
func _salvo_battle_start() -> void:
	if int(classes.get("warden", 0)) >= 2:
		var front := _first_living(PLAYER, null)
		if front != null:
			var shield := maxi(int(ceil(front.max_health * 0.25)), 1)
			front.add_status(BattleUnit.STATUS_SHIELD, shield)
			events.append({"type": "class", "class": "warden", "tier": 2, "uid": front.uid, "amount": shield})
			_emit_update(front)


## Both sides add up their salvo (back to front), then both fire at once.
func _salvo_turn() -> void:
	var tallies := [_salvo_tally(PLAYER), _salvo_tally(ENEMY)]
	for side in [PLAYER, ENEMY]:
		var t: Dictionary = tallies[side]
		if t.is_empty():
			continue
		events.append({"type": "salvo", "side": side, "steps": t["steps"], "kraft": int(t["kraft"]),
			"faktor": snappedf(float(t["faktor"]), 0.01), "mult": snappedf(float(t["mult"]), 0.01),
			"damage": int(t["damage"]), "shooter": (t["shooter"] as BattleUnit).uid})
	var hits := [[], []]
	var kills := [0, 0]
	for side in [PLAYER, ENEMY]:
		if not tallies[side].is_empty():
			var result := _salvo_fire(side, tallies[side])
			hits[side] = result[0]
			kills[side] = result[1]
	# Reactions: hit units first, then each shooter's "after attacking".
	for side in [PLAYER, ENEMY]:
		if tallies[side].is_empty():
			continue
		var shooter: BattleUnit = tallies[side]["shooter"]
		for hit: BattleUnit in hits[side]:
			_fire_unit_abilities(hit, "on_hit", {"attacker": shooter})
			# Ritter 4: every hit on a warden gives the next player salvo +0,5 Faktor.
			if hit.side == PLAYER and String(hit.flags.get("class", "")) == "warden" and int(classes.get("warden", 0)) >= 4:
				_salvo_bonus[PLAYER] += 0.5
		if not hits[side].is_empty():
			_fire_unit_abilities(shooter, "on_attack", {"attack_target": hits[side][0], "damage_dealt": int(tallies[side]["damage"])})
	# Henker: every salvo kill this battle grows its later salvos.
	if kills[PLAYER] > 0:
		for unit: BattleUnit in rows[PLAYER]:
			for ability in unit.abilities:
				if String(ability.get("effect", "")) == "salvo_headsman" and unit.is_alive():
					unit.flags["headsman_stacks"] = mini(int(unit.flags.get("headsman_stacks", 0)) + kills[PLAYER],
						SalvoEffects.HEADSMAN_STACKS_CAP)


## A side's salvo: Kraft adds up from the back to the front, the abilities
## change it on the way. Empty when the side has nobody left.
func _salvo_tally(side: int) -> Dictionary:
	var living_units := living(side)
	if living_units.is_empty():
		return {}
	var t := {"kraft": 0.0, "faktor": 1.0 + _salvo_bonus[side], "mult": 1.0, "steps": []}
	_salvo_bonus[side] = 0.0
	for i in range(living_units.size() - 1, -1, -1):
		var unit: BattleUnit = living_units[i]
		t["kraft"] = float(t["kraft"]) + unit.effective_attack()
		_fire_unit_abilities(unit, "salvo", {"salvo": t})
		t["steps"].append({"uid": unit.uid, "kraft": int(t["kraft"]), "faktor": snappedf(float(t["faktor"]), 0.01),
			"mult": snappedf(float(t["mult"]), 0.01)})
	if side == PLAYER:
		var enemies := living(ENEMY)
		if int(classes.get("witch", 0)) >= 4 and not enemies.is_empty():  # Hexe 4: status stacks → Faktor
			var front: BattleUnit = enemies[0]
			var stacks := front.status(BattleUnit.STATUS_BURN) + front.status(BattleUnit.STATUS_BLEED) + front.status(BattleUnit.STATUS_CURSE)
			t["faktor"] = float(t["faktor"]) + 0.1 * stacks
		if int(classes.get("merchant", 0)) >= 4:  # Händler 4: +1 Faktor per 10 gold (at most +5)
			t["faktor"] = float(t["faktor"]) + minf(floorf(gold / 10.0), 5.0)
		if int(classes.get("undead", 0)) >= 4 and _fallen[PLAYER] > 0:  # Untote 4: ×1,25 per fallen figure
			t["mult"] = float(t["mult"]) * pow(1.25, _fallen[PLAYER])
	t["faktor"] = maxf(float(t["faktor"]) - salvo_penalty[side], SalvoEffects.MIN_FAKTOR)
	salvo_penalty[side] = 0.0
	t["damage"] = int(floor(float(t["kraft"]) * float(t["faktor"]) * float(t["mult"])))
	t["shooter"] = living_units[0]
	return t


## Fires a salvo at the other side: the front enemy takes it, what is left
## after its last health point flies on to the next. Returns [hit units, kills].
func _salvo_fire(side: int, t: Dictionary) -> Array:
	var shooter: BattleUnit = t["shooter"]
	var remaining := int(t["damage"])
	var hits: Array = []
	var kills := 0
	for target: BattleUnit in living(1 - side):
		if remaining <= 0:
			break
		hits.append(target)
		_deal_damage(target, remaining, "pierce" if shooter.pierce else "attack")
		if target.is_alive():
			remaining = 0
			break
		target.flags["killed_by"] = shooter.uid
		kills += 1
		remaining = -target.health  # what went beyond its last health point
		var next := _first_living(1 - side, target)
		if next != null and remaining > 0 and target.side == ENEMY:
			count("overkill", -remaining)  # flies on: no overkill gold for it as well
	return [hits, kills]

