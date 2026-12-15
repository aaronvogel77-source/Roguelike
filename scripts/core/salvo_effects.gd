class_name SalvoEffects
extends RefCounted
## Abilities of the salvo prototype (owner 15.12., docs/REDESIGN_ANALYSE.md §8).
##
## In a salvo every living figure steps forward from the back to the front,
## adds its attack as "Kraft" and its "salvo" ability changes the running
## tally: +Kraft, +Faktor or ×Faktor (the tally is context["salvo"]).

## Effects this file handles (AbilityEffects hands them over).
const EFFECTS := ["salvo_kraft_per_shield", "salvo_faktor_per_suit", "salvo_gold_mult", "salvo_mult_per_burn",
	"salvo_kraft_per_bleed", "salvo_headsman", "grave_robber", "gold_if_burning", "heal_overflow_shield",
	"curse_salvo", "absorb_attack", "copy_behind", "gold_per_full_health"]

## Wucherer: gold counts at most this much (×(1 + 150 ÷ 50) = ×4 at level I).
const USURER_GOLD_CAP := 150
## Henker: at most this many stacked kills (×1,5⁴ ≈ ×5).
const HEADSMAN_STACKS_CAP := 4
## Funkenkrämer: gold per battle at most.
const PEDDLER_GOLD_CAP := 4
## Fluchschenkin: an enemy salvo keeps at least this factor.
const MIN_FAKTOR := 0.25


static func apply(battle: BattleSimulator, owner: BattleUnit, effect: String, value: float,
		targets: Array, context: Dictionary) -> bool:
	var tally: Dictionary = context.get("salvo", {})
	match effect:
		"salvo_kraft_per_shield":  # Münzknappe: +1 Kraft per N own shield points
			var gain := int(floor(owner.status(BattleUnit.STATUS_SHIELD) / maxf(value, 1.0)))
			return _add(tally, "kraft", gain)
		"salvo_faktor_per_suit":  # Goldhexe: +value Faktor per coin figure
			var suit := String(context.get("ability", {}).get("suit", "coins"))
			var count := battle.living(owner.side).filter(func(u: BattleUnit) -> bool: return u.has_suit(suit)).size()
			return _add(tally, "faktor", value * count)
		"salvo_gold_mult":  # Wucherer: gold becomes a ×factor
			if owner.side != BattleSimulator.PLAYER:
				return false
			return _times(tally, 1.0 + mini(battle.gold, USURER_GOLD_CAP) / maxf(value, 1.0))
		"salvo_mult_per_burn":  # Glutweberin: ×(1 + value per burn on the front enemy)
			var front := _front_enemy(battle, owner)
			return front != null and _times(tally, 1.0 + value * front.status(BattleUnit.STATUS_BURN))
		"salvo_kraft_per_bleed":  # Klingenritter: +Kraft per bleed on the front enemy
			var front := _front_enemy(battle, owner)
			return front != null and _add(tally, "kraft", int(value) * front.status(BattleUnit.STATUS_BLEED))
		"salvo_headsman":  # Henker: every salvo kill this battle ×value on later salvos
			var stacks := int(owner.flags.get("headsman_stacks", 0))
			return stacks > 0 and _times(tally, pow(value, stacks))
		"grave_robber":  # Grabräuber: any death pays 1 gold and grows it for the run
			if not owner.is_alive():
				return false
			if owner.side == BattleSimulator.PLAYER:
				battle.change_gold(1)
			owner.attack += int(value)
			owner.flags["grown_attack"] = int(owner.flags.get("grown_attack", 0)) + int(value)
			battle.events.append({"type": "grow", "uid": owner.uid, "run_uid": int(owner.flags.get("run_uid", -1)),
				"attack": int(value)})
			battle.emit_update(owner)
			return true
		"gold_if_burning":  # Funkenkrämer: a burning enemy dies → gold
			var dying: BattleUnit = context.get("dying_unit")
			var paid := int(owner.flags.get("peddler_gold", 0))
			if owner.side != BattleSimulator.PLAYER or dying == null or dying.status(BattleUnit.STATUS_BURN) <= 0 \
					or paid >= PEDDLER_GOLD_CAP:
				return false
			var amount := mini(int(value), PEDDLER_GOLD_CAP - paid)
			owner.flags["peddler_gold"] = paid + amount
			battle.change_gold(amount)
			return true
		"heal_overflow_shield":  # Kelchwächter: heal, what overflows becomes shield
			var changed := false
			for t: BattleUnit in targets:
				var missing := t.max_health - t.health
				var healed := mini(int(value), maxi(missing, 0))
				if healed > 0:
					changed = battle.heal(t, healed) or changed
				var rest := int(value) - healed
				if rest > 0:
					t.add_status(BattleUnit.STATUS_SHIELD, rest)
					battle.emit_update(t)
					changed = true
			return changed
		"curse_salvo":  # Fluchschenkin: the next enemy salvo loses Faktor
			battle.salvo_penalty[1 - owner.side] += value
			battle.events.append({"type": "salvo_curse", "uid": owner.uid, "side": 1 - owner.side, "amount": value})
			return true
		"absorb_attack":  # Ertrunkene Braut: a fallen ally's attack (share) for this battle
			var dying: BattleUnit = context.get("dying_unit")
			if dying == null or not owner.is_alive():
				return false
			var gain := int(floor(dying.attack * value))
			if gain <= 0:
				return false
			owner.attack += gain
			battle.emit_update(owner)
			return true
		"copy_behind":  # Spiegelhändler: the abilities of the figure right behind it
			return _copy_behind(battle, owner, context)
		"gold_per_full_health":  # Weinhändler: after a win, gold per unhurt figure
			if owner.side != BattleSimulator.PLAYER:
				return false
			var full := battle.living(owner.side).filter(func(u: BattleUnit) -> bool: return u.health >= u.max_health).size()
			return full > 0 and battle.change_gold(int(value) * full) > 0
	return false


static func _add(tally: Dictionary, key: String, amount: float) -> bool:
	if tally.is_empty() or amount <= 0.0:
		return false
	tally[key] = float(tally[key]) + amount
	return true


static func _times(tally: Dictionary, factor: float) -> bool:
	if tally.is_empty() or factor <= 1.0:
		return false
	tally["mult"] = float(tally["mult"]) * factor
	return true


static func _front_enemy(battle: BattleSimulator, owner: BattleUnit) -> BattleUnit:
	var enemies := battle.living(1 - owner.side)
	return enemies[0] if not enemies.is_empty() else null


## Copies every ability of the figure right behind (not its own copy ability);
## battle-start abilities among them fire at once, the rest wait for their moment.
static func _copy_behind(battle: BattleSimulator, owner: BattleUnit, context: Dictionary) -> bool:
	if context.get("echo", false) or owner.flags.get("copied", false):
		return false
	var allies := battle.living(owner.side)
	var index := allies.find(owner)
	if index < 0 or index + 1 >= allies.size():
		return false
	var source: BattleUnit = allies[index + 1]
	var copies: Array = []
	for ability in source.abilities:
		if String(ability.get("effect", "")) == "copy_behind" or ability.get("gear", false):
			continue
		var copy: Dictionary = ability.duplicate(true)
		copy["copied"] = true
		copies.append(copy)
	if copies.is_empty():
		return false
	owner.flags["copied"] = true
	owner.flags["copied_from"] = source.def_id
	owner.abilities.append_array(copies)
	battle.events.append({"type": "copy", "uid": owner.uid, "from": source.uid})
	for copy in copies:
		if copy["trigger"] == "battle_start":
			battle.execute(owner, copy, {"trigger": "battle_start"})
	return true
