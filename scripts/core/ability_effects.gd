class_name AbilityEffects
extends RefCounted
## The effect library of the ability building kit.
## An ability in the content files is: trigger + target + effect + values.
## Each effect below is one building block; special figures get their own
## small effect (e.g. "midas"), which is the agreed "kit + special scripts".
##
## apply() returns true when something actually happened, so the battle view
## only highlights abilities that had a visible result.

const STEAL_CAP_PER_BATTLE := 3
## Lifesteal heals at most this share of max health per turn (all sources together).
const LIFESTEAL_TURN_CAP := 0.2
## Effects that append an attack factor: echoes never repeat them (a factor
## twice would square it and break its cap - audit 30.11.).
const FACTOR_EFFECTS := ["midas", "midas_scales", "scales_gold", "mult_attack", "spread_burn_and_mult"]
## Caps of the gold factors and of the Ash King line's stacks.
const MIDAS_SCALES_CAP := 2.5
const SCALES_GOLD_CAP := 2.0
const ASH_STACKS_CAP := 5
## Abilities that read the player's gold: the Spiegelmünze does not copy them.
const GOLD_EFFECTS := ["midas", "shield_from_interest", "shield_per_gold", "health_per_gold", "scales_gold",
	"midas_scales", "attack_per_ten_gold", "shield_per_five_gold", "gold_capped", "steal_gold", "gain_gold"]
## Abilities limited per battle or per turn: a family echo does not repeat them
## at once, it lifts their limit by one when it is reached (owner 07.12.).
const ECHO_LIMITED := ["revive", "revive_half", "revive_third", "revive_full", "eternal_spring",
	"gold_capped", "shield_once_per_turn"]
## Abilities a second firing would undo or stack wrongly: never echoed.
const NO_REPEAT := ["warden_shield", "swap_stats", "lose_health_pct", "copy_ability"]
## An echo on a factor ability grows its bonus part by half (a second factor would square it).
const FACTOR_ECHO_BOOST := 1.5
## Auras a family echo strengthens (BattleUnit.AURA_ECHO_BOOST) for the whole battle.
const ECHO_AURAS := ["burn_mult", "glow_strike", "ember_heal", "bloodletting", "overflow", "fortress_gold"]


static func apply(battle: BattleSimulator, owner: BattleUnit, effect: String, value: float,
		targets: Array, context: Dictionary) -> bool:
	if effect in SalvoEffects.EFFECTS:
		return SalvoEffects.apply(battle, owner, effect, value, targets, context)
	match effect:
		"gain_shield":
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, int(value))
		"apply_burn":
			return _add_status(battle, owner, targets, BattleUnit.STATUS_BURN, int(value))
		"apply_bleed":
			return _add_status(battle, owner, targets, BattleUnit.STATUS_BLEED, int(value))
		"apply_curse":
			return _add_status(battle, owner, targets, BattleUnit.STATUS_CURSE, int(value))
		"gain_attack":
			for t: BattleUnit in targets:
				t.attack += int(value)
				battle.emit_update(t)
			return not targets.is_empty()
		"gain_stats":
			for t: BattleUnit in targets:
				t.attack += int(value)
				t.health += int(value)
				t.max_health += int(value)
				battle.emit_update(t)
			return not targets.is_empty()
		"mult_attack":
			# (Ability × already grew the value; an echo grows its bonus part.)
			var mult := 1.0 + (value - 1.0) * float(context.get("factor_boost", 1.0))
			return _put_factor(battle, owner, targets, effect, mult, context)
		# Shares of health or attack (tarot and relics, owner 30.11.): value in percent.
		"gain_shield_pct":
			var changed := false
			for t: BattleUnit in targets:
				var shield := maxi(int(ceil(t.max_health * value / 100.0)), int(context.get("ability", {}).get("min", 1)))
				if _add_status(battle, owner, [t], BattleUnit.STATUS_SHIELD, shield):
					changed = true
			return changed
		"heal_pct":
			var healed_pct := false
			for t: BattleUnit in targets:
				if battle.heal(t, maxi(int(ceil(t.max_health * value / 100.0)), 1)):
					healed_pct = true
			return healed_pct
		"gain_attack_pct":
			# Shares of the attack the unit started with (not compounding), at most
			# +100 % per battle (audit 30.11.: Fuse Cord and Death Bell exploded).
			var grew := false
			for t: BattleUnit in targets:
				var base := int(t.flags.get("start_attack", t.attack))
				var room := maxi(base - int(t.flags.get("pct_grown", 0)), 0)
				var gain := mini(maxi(int(ceil(base * value / 100.0)), 1), room)
				if gain <= 0:
					continue
				t.flags["pct_grown"] = int(t.flags.get("pct_grown", 0)) + gain
				t.attack += gain
				battle.emit_update(t)
				grew = true
			return grew
		"damage_pct":
			for t: BattleUnit in targets:
				battle.deal_damage(t, maxi(int(ceil(t.max_health * value / 100.0)), 1), "ability")
			return not targets.is_empty()
		"heal":
			var healed := false
			for t: BattleUnit in targets:
				if battle.heal(t, int(value)):
					healed = true
			return healed
		"damage":
			for t: BattleUnit in targets:
				battle.deal_damage(t, int(value), "ability")
			return not targets.is_empty()
		"health_per_gold":
			return _health_per_gold(battle, owner, int(value))
		"shield_per_gold":
			# Gold-Armored: +1 shield per N gold owned, at most 30 / 45 / 60 (owner 06.12.).
			var shield := battle.gold / maxi(int(value), 1)
			var shield_caps: Array = context.get("ability", {}).get("caps", [])
			if not shield_caps.is_empty():
				shield = mini(shield, int(shield_caps[clampi(owner.level - 1, 0, shield_caps.size() - 1)]))
			shield = _grown(owner, context, shield)
			if shield <= 0:
				return false
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, shield)
		"midas":
			return _midas(battle, owner, value, targets, context)
		"spread_burn_and_mult":
			return _spread_burn_and_mult(battle, owner, value, context)
		"lifesteal":
			return _lifesteal(battle, owner, value, context)
		"revive":
			return _revive(battle, owner, int(value), targets, context)
		"absorb":
			return _absorb(battle, owner, value, context)
		"execute":
			return _execute(battle, int(value), targets)
		"shields_to_bleed":
			return _shields_to_bleed(battle, owner, int(value), targets, context)
		"detonate_bleed":
			return _detonate_bleed(battle, value, targets)
		"steal_gold":
			return _steal_gold(battle, owner, int(value))
		"gold_capped":
			# Leichenpfänder: gold when an ally dies, at most 3 times per battle.
			var times := int(owner.flags.get("gold_capped", 0))
			if owner.side != BattleSimulator.PLAYER or (times >= 3 and not _echo_extra(battle, owner, context)):
				return false
			owner.flags["gold_capped"] = times + 1
			return battle.change_gold(int(value)) > 0
		"shield_once_per_turn":
			# Glutschmied: shield when an ally sets burn, once per turn.
			if int(owner.flags.get("shield_turn", -1)) == battle.turn and not _echo_extra(battle, owner, context):
				return false  # an echo lets it fire once more this turn
			owner.flags["shield_turn"] = battle.turn
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, int(value))
		"curse_capped":
			# Brunnenhexe: curse, but a target never carries more than the cap.
			var cap_list: Array = context.get("ability", {}).get("caps", [])
			var curse_cap := _grown(owner, context, int(cap_list[clampi(owner.level - 1, 0, cap_list.size() - 1)])) if not cap_list.is_empty() else 999
			var cursed := false
			for t: BattleUnit in targets:
				var room := curse_cap - t.status(BattleUnit.STATUS_CURSE)
				if room > 0 and _add_status(battle, owner, [t], BattleUnit.STATUS_CURSE, mini(int(value), room)):
					cursed = true
				elif room <= 0 and t.is_alive() and not context.get("family_echo", false):
					t.curse_turns_left = BattleUnit.CURSE_DURATION  # at the cap: the curse stays fresh
					cursed = true
			return cursed
		"attack_per_ten_gold":
			# Debt Collector: +value attack for every full 10 gold the player owns.
			# The Usurer hero: every 20 gold, at most 10 / 20 / 30 (owner 06.12.).
			var per := int(context.get("ability", {}).get("per", 10))
			var bonus := battle.gold / maxi(per, 1) * int(value)
			var bonus_caps: Array = context.get("ability", {}).get("caps", [])
			if not bonus_caps.is_empty():
				bonus = mini(bonus, int(bonus_caps[clampi(owner.level - 1, 0, bonus_caps.size() - 1)]))
			bonus = _grown(owner, context, bonus)
			if bonus <= 0:
				return false
			owner.attack += bonus
			battle.emit_update(owner)
			return true
		"swap_stats":
			for t: BattleUnit in targets:
				var old_attack := t.attack
				t.attack = t.health
				t.health = old_attack
				t.max_health = t.health
				battle.emit_update(t)
			return not targets.is_empty()
		"eat_shield":
			return _eat_shield(battle, owner, targets)
		"lose_health_pct":
			# Blood pact: lose a share of max health (at least 1).
			var loss := maxi(int(floor(owner.max_health * value / 100.0)), 1)
			owner.health = maxi(owner.health - loss, 1)
			battle.emit_update(owner)
			return true
		"gather_shields":
			# Vanguard pact: the front figure takes every ally's shield.
			var gathered := 0
			for ally: BattleUnit in battle.living(owner.side):
				if ally != owner and ally.status(BattleUnit.STATUS_SHIELD) > 0:
					gathered += ally.status(BattleUnit.STATUS_SHIELD)
					ally.statuses.erase(BattleUnit.STATUS_SHIELD)
					battle.emit_update(ally)
			if gathered <= 0:
				return false
			owner.add_status(BattleUnit.STATUS_SHIELD, gathered)
			battle.emit_update(owner)
			return true
		"gain_gold":
			return battle.change_gold(int(value)) != 0
		"shield_from_interest":
			# Ace of Coins: shield = this run's interest (1 per 5 gold, up to its cap) × value.
			var shield := mini(battle.gold / 5, battle.interest_cap) * int(value)  # (value grown by ability ×)
			if shield <= 0:
				return false
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, shield)
		"revive_half":
			return _revive_half(battle, owner, int(value), targets, context)
		"revive_third":  # Leviathan's depths: back once with a third of its health
			return _revive_half(battle, owner, int(value), targets, context, 3)
		# --- Fusion master abilities and secret recipes -------------------------
		"fire_leap":
			# Feuerspringen: a burning enemy's burn jumps doubled to the next one.
			var dying: BattleUnit = context.get("dying_unit")
			return dying != null and battle.spread_burn(dying, int(value))
		"shield_per_five_gold":
			# Goldene Festung: shield 1 per 5 gold (max = value) on every target.
			var amount := _grown(owner, context, mini(battle.gold / 5, int(value)))
			if amount <= 0:
				return false
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, amount)
		"eternal_spring":
			# Ewige Quelle: the first two fallen allies return at full health,
			# the second one with +2/+2.
			if targets.is_empty() or targets[0].is_alive():
				return false
			if owner.flags.get("full_revives", 0) >= int(value) and not _echo_extra(battle, owner, context):
				return false
			var risen: BattleUnit = targets[0]
			owner.flags["full_revives"] = owner.flags.get("full_revives", 0) + 1
			if owner.flags["full_revives"] >= 2:
				var plus := _grown(owner, context, 2)
				risen.attack += plus
				risen.max_health += plus
			risen.health = risen.max_health
			risen.statuses.clear()
			battle.events.append({"type": "revive", "uid": risen.uid, "health": risen.health})
			battle.emit_update(risen)
			return true
		"execute_below":
			# Hinrichtung: an attacked enemy below the threshold share of its life dies.
			for t: BattleUnit in targets:
				if t.is_alive() and t.health < t.max_health * value:
					battle.deal_damage(t, t.health + t.status(BattleUnit.STATUS_SHIELD), "execute")
					return true
			return false
		"revive_full":
			# Tränenmeer: the first fallen ally per battle returns at full health.
			if targets.is_empty() or targets[0].is_alive():
				return false
			if owner.flags.get("full_revives", 0) >= int(value) and not _echo_extra(battle, owner, context):
				return false
			var unit: BattleUnit = targets[0]
			owner.flags["full_revives"] = owner.flags.get("full_revives", 0) + 1
			unit.health = unit.max_health
			unit.statuses.clear()
			battle.events.append({"type": "revive", "uid": unit.uid, "health": unit.health})
			battle.emit_update(unit)
			return true
		"burn_per_ten_gold":
			# Goldglut: burn 1 per 10 gold on every target (max = value).
			var stacks := _grown(owner, context, mini(battle.gold / 10, int(value)))
			if stacks <= 0:
				return false
			return _add_status(battle, owner, targets, BattleUnit.STATUS_BURN, stacks)
		"attack_per_five_gold":
			# Bezahlte Klinge: +1 attack per 5 gold (max = value).
			var bonus := _grown(owner, context, mini(battle.gold / 5, int(value)))
			if bonus <= 0:
				return false
			owner.attack += bonus
			battle.emit_update(owner)
			return true
		"shield_per_suit":
			# Goldene Waage: shield per ally (itself included) of a suit.
			var count := 0
			var counted_suit := String(context.get("ability", {}).get("suit", "coins"))
			for ally: BattleUnit in battle.living(owner.side):
				if ally.has_suit(counted_suit):
					count += 1
			if count <= 0:
				return false
			return _add_status(battle, owner, targets, BattleUnit.STATUS_SHIELD, int(value) * count)
		"scales_gold":
			# Goldene Waage: rearmost ally × (1 + value per full 5 gold).
			# Ability × and an echo grow the bonus part (and with it the cap).
			var steps := battle.gold / 5
			if steps <= 0:
				return false
			var scales := 1.0 + minf(value * steps, SCALES_GOLD_CAP - 1.0) * _factor_growth(owner, context)
			return _put_factor(battle, owner, targets, effect, scales, context)
		"midas_scales":
			# Waage des Midas: all allies' attack × (value + 0.1 per 10 gold).
			var factor := minf(value + 0.1 * (battle.gold / 10), MIDAS_SCALES_CAP)
			factor = 1.0 + (factor - 1.0) * _factor_growth(owner, context)
			return _put_factor(battle, owner, targets, effect, factor, context)
		"wind_up":
			# Uhrwerk-Wächter: +value attack per turn, at most the cap in total.
			var ability: Dictionary = context.get("ability", {})
			var caps: Array = ability.get("caps", [])
			var cap := _grown(owner, context, int(caps[clampi(owner.level - 1, 0, caps.size() - 1)])) if not caps.is_empty() else 999
			var grown := int(owner.flags.get("wound_up", 0))
			var gain := mini(int(value), cap - grown)
			if gain <= 0:
				return false
			owner.flags["wound_up"] = grown + gain
			owner.attack += gain
			battle.emit_update(owner)
			return true
		"break_shields":
			# Schildbrecher: every shield of the targets shatters.
			var broke := false
			for t: BattleUnit in targets:
				if t.status(BattleUnit.STATUS_SHIELD) > 0:
					t.add_status(BattleUnit.STATUS_SHIELD, -t.status(BattleUnit.STATUS_SHIELD))
					battle.emit_update(t)
					broke = true
			return broke
		"cleanse_bleed":
			# Wundversiegler: removes up to value bleed from each target.
			var cleaned := false
			for t: BattleUnit in targets:
				var bleed := mini(t.status(BattleUnit.STATUS_BLEED), int(value))
				if bleed > 0:
					t.add_status(BattleUnit.STATUS_BLEED, -bleed)
					battle.emit_update(t)
					cleaned = true
			return cleaned
		"overflow", "glow_strike", "bloodletting", "fortress_gold", "ember_heal", "burn_immune", "heal_block":
			return false  # auras, read directly by the simulator
		"harvest_soul":
			# Only the owner's own kills count; the run rolls the chance.
			var dying: BattleUnit = context.get("dying_unit")
			if dying == null or dying.flags.get("killed_by", -1) != owner.uid:
				return false
			battle.events.append({"type": "harvest", "uid": owner.uid, "chance": float(value)})
			return true
		"double_bleed":
			# Ace of Swords: the bleed doubles (with ability ×1.5 it grows by 150 %).
			for t: BattleUnit in targets:
				var bleed := t.status(BattleUnit.STATUS_BLEED)
				if bleed > 0 and t.is_alive():
					return _add_status(battle, owner, [t], BattleUnit.STATUS_BLEED, _grown(owner, context, bleed))
			return false
		"pawn_gold":
			# Tax Collector boss: steals 1 real gold and grows (max 3x per battle).
			if not _steal_gold(battle, owner, 1):
				return false
			owner.attack += int(value)
			battle.emit_update(owner)
			return true
		"warden_shield":
			# Vault Warden: shield at battle start, plus +1 shield whenever hit.
			owner.add_status(BattleUnit.STATUS_SHIELD, int(value))
			owner.abilities.append({"trigger": "on_hit", "target": "self", "effect": "gain_shield", "values": [1, 1, 1]})
			battle.emit_update(owner)
			return true
		"copy_ability":
			return _copy_ability(battle, owner, targets, context)
		"burn_mult":
			return false  # aura, read directly by the simulator when burn ticks
	push_error("Unknown ability effect: " + effect)
	return false


## An amount grown by the owner's "ability ×" (rounded up); equipment abilities stay.
static func _grown(owner: BattleUnit, context: Dictionary, amount: int) -> int:
	var k := owner.ability_factor(context.get("ability", {}))
	return int(ceil(amount * k)) if k > 1.0 and amount > 0 else amount


## How much the bonus part of a factor grows: ability × times an echo's boost.
static func _factor_growth(owner: BattleUnit, context: Dictionary) -> float:
	return owner.ability_factor(context.get("ability", {})) * float(context.get("factor_boost", 1.0))


## A family echo lifts a per-battle or per-turn limit by one: it uses up one
## echo charge (shown as an echo) and returns true. Equipment never echoes.
static func _echo_extra(battle: BattleSimulator, owner: BattleUnit, context: Dictionary) -> bool:
	if owner.echo_left <= 0 or context.get("ability", {}).get("gear", false):
		return false
	owner.echo_left -= 1
	battle.events.append({"type": "echo", "from": owner.uid, "uid": owner.uid})
	return true


## Sets an attack factor on the targets. An echo (context "factor_boost") does
## not add a second factor - it raises the one this owner set before.
static func _put_factor(battle: BattleSimulator, owner: BattleUnit, targets: Array, effect: String, factor: float,
		context: Dictionary) -> bool:
	var key := "factor_%s_%d" % [effect, owner.uid]
	var changed := false
	for t: BattleUnit in targets:
		if context.has("factor_boost"):
			var old := float(t.flags.get(key, 0.0))
			var index := t.multipliers.rfind(old)
			if index < 0 or factor <= old + 0.0001:
				continue
			t.multipliers[index] = factor
		else:
			t.multipliers.append(factor)
		t.flags[key] = factor
		battle.emit_update(t)
		changed = true
	return changed


static func _add_status(battle: BattleSimulator, owner: BattleUnit, targets: Array, status: String, amount: int) -> bool:
	# Shields are protection; relic bonuses only add to damaging statuses.
	if status != BattleUnit.STATUS_SHIELD:
		amount += battle.bonus_stacks(owner, status)
		var share := battle.bonus_share(owner, status)
		if share > 0.0 and amount > 0:
			amount = int(ceil(amount * (1.0 + share)))
	if status == BattleUnit.STATUS_BLEED and owner.side == BattleSimulator.PLAYER:
		amount *= battle.bleed_factor
	var changed := false
	for t: BattleUnit in targets:
		var before := t.status(status)
		t.add_status(status, amount)
		if t.status(status) != before:  # e.g. the Salt Golem shrugs burn off
			changed = true
			battle.emit_update(t)
			if owner.side == BattleSimulator.PLAYER and t.side != owner.side and status in [BattleUnit.STATUS_BURN, BattleUnit.STATUS_BLEED]:
				battle.count(status, t.status(status) - before)
	if changed and amount > 0 and status in [BattleUnit.STATUS_BURN, BattleUnit.STATUS_BLEED]:
		battle.chain_trigger(owner, "on_ally_" + status)  # e.g. "on_ally_burn"
	return changed and amount > 0


static func _health_per_gold(battle: BattleSimulator, owner: BattleUnit, gold_per_health: int) -> bool:
	var bonus := battle.gold / maxi(gold_per_health, 1)
	if bonus <= 0:
		return false
	owner.health += bonus
	owner.max_health += bonus
	battle.emit_update(owner)
	return true


## King Midas: attack × (1 + gold / divisor). Ability × and an echo grow the
## bonus part (gold / divisor) and the cap's bonus part alike.
static func _midas(battle: BattleSimulator, owner: BattleUnit, divisor: float, targets: Array, context: Dictionary) -> bool:
	if battle.gold <= 0:
		return false
	# At most ×3 / ×4 / ×5 (caps per level), however much gold there is.
	var cap_list: Array = context.get("ability", {}).get("caps", [])
	var cap := float(cap_list[clampi(owner.level - 1, 0, cap_list.size() - 1)]) if not cap_list.is_empty() else INF
	var factor := 1.0 + minf(battle.gold / divisor, cap - 1.0) * _factor_growth(owner, context)
	return _put_factor(battle, owner, targets if not targets.is_empty() else [owner], "midas", factor, context)


## Ash King: a dying enemy's burn jumps to the next enemy; the king gains a multiplier.
static func _spread_burn_and_mult(battle: BattleSimulator, owner: BattleUnit, factor: float, context: Dictionary) -> bool:
	if context.has("factor_boost"):  # an echo: this stack grows by half its bonus (the burn has already jumped)
		return _put_factor(battle, owner, [owner], "spread_burn_and_mult",
			1.0 + (factor - 1.0) * float(context["factor_boost"]), context)
	battle.spread_burn(context["dying_unit"])
	# At most five stacks per battle (Leviathan's depths returned too many).
	if int(owner.flags.get("ash_stacks", 0)) < ASH_STACKS_CAP:
		owner.flags["ash_stacks"] = int(owner.flags.get("ash_stacks", 0)) + 1
		owner.multipliers.append(factor)
		owner.flags["factor_spread_burn_and_mult_%d" % owner.uid] = factor
	battle.emit_update(owner)
	return true


static func _lifesteal(battle: BattleSimulator, owner: BattleUnit, share: float, context: Dictionary) -> bool:
	var amount := int(floor(int(context.get("damage_dealt", 0)) * share))
	if amount <= 0 or owner.health >= owner.max_health:
		return false
	# All lifesteal of a unit heals at most a quarter of its health per turn
	# (owner 30.11.: huge attack + lifesteal made a team unkillable).
	if int(owner.flags.get("lifesteal_turn", -1)) != battle.turn:
		owner.flags["lifesteal_turn"] = battle.turn
		owner.flags["lifesteal_healed"] = 0
	# Ability × lifts the turn limit too (at most twice as high).
	var turn_cap := LIFESTEAL_TURN_CAP * minf(owner.ability_factor(context.get("ability", {})), 2.0)
	var room := maxi(int(ceil(owner.max_health * turn_cap)) - int(owner.flags["lifesteal_healed"]), 0)
	amount = mini(mini(amount, room), owner.max_health - owner.health)  # only what is missing
	if amount <= 0:
		return false
	owner.flags["lifesteal_healed"] = int(owner.flags["lifesteal_healed"]) + amount
	return battle.heal(owner, amount, true)  # right after its own hit, before deaths are resolved


## Chalice of Return: once per battle, a fallen ally comes back.
## An echo brings one more ally back (health grown by ability ×, at most full).
static func _revive(battle: BattleSimulator, owner: BattleUnit, health: int, targets: Array, context: Dictionary) -> bool:
	if targets.is_empty() or targets[0].is_alive():
		return false
	if owner.flags.get("revive_used", false) and not _echo_extra(battle, owner, context):
		return false
	var unit: BattleUnit = targets[0]
	owner.flags["revive_used"] = true
	unit.health = mini(health, unit.max_health)
	unit.statuses.clear()
	battle.events.append({"type": "revive", "uid": unit.uid, "health": unit.health})
	battle.emit_update(unit)
	return true


## Ace of Cups: a fallen ally returns with half its health (charges per battle).
## Ability × grows the health it returns with (at most full), an echo is one more charge.
static func _revive_half(battle: BattleSimulator, owner: BattleUnit, charges: int, targets: Array, context: Dictionary,
		divisor := 2) -> bool:
	if targets.is_empty() or targets[0].is_alive():
		return false
	var used: int = owner.flags.get("revives_used", 0)
	if used >= charges and not _echo_extra(battle, owner, context):
		return false
	var unit: BattleUnit = targets[0]
	owner.flags["revives_used"] = used + 1
	unit.health = clampi(_grown(owner, context, unit.max_health / divisor), 1, unit.max_health)
	unit.statuses.clear()
	battle.events.append({"type": "revive", "uid": unit.uid, "health": unit.health})
	battle.emit_update(unit)
	return true


## Drowned King: takes a share of a fallen ally's attack and health.
static func _absorb(battle: BattleSimulator, owner: BattleUnit, share: float, context: Dictionary) -> bool:
	var dying: BattleUnit = context["dying_unit"]
	if dying.is_alive():
		return false  # it came back (revive): nothing to take from it
	# Attack and health are absorbed only partly (the share per level, e.g. 25 / 50 / 80 %).
	var gained_health := int(floor(dying.max_health * share))
	owner.attack += int(floor(dying.attack * share))
	owner.health += gained_health
	owner.max_health += gained_health
	battle.emit_update(owner)
	return true


static func _execute(battle: BattleSimulator, threshold: int, targets: Array) -> bool:
	for t: BattleUnit in targets:
		if t.is_alive() and t.health <= threshold:
			battle.deal_damage(t, t.health + t.status(BattleUnit.STATUS_SHIELD), "execute")
			return true
	return false


## Clear Blade: removes every enemy shield; each removed shield point adds bleed.
## An echo finds the shields gone: the removed shields bleed a second time instead.
static func _shields_to_bleed(battle: BattleSimulator, owner: BattleUnit, bleed_per_point: int, targets: Array,
		context: Dictionary = {}) -> bool:
	var any := false
	var key := "stripped_%d" % owner.uid
	for t: BattleUnit in targets:
		var shield := t.status(BattleUnit.STATUS_SHIELD)
		if shield <= 0 and context.get("family_echo", false) and int(t.flags.get(key, 0)) > 0:
			shield = int(t.flags[key])
			t.flags.erase(key)  # each removed shield bleeds again only once
		elif shield <= 0:
			continue
		else:
			t.statuses.erase(BattleUnit.STATUS_SHIELD)
			t.flags[key] = shield
			battle.emit_update(t)
		any = true
		# Through the normal bleed rule (Wetzstein, Blutsiegel, pacts, chains, counters).
		_add_status(battle, owner, [t], BattleUnit.STATUS_BLEED, shield * bleed_per_point)
	return any


## The Judge: the target's bleed bursts at once (bleed × factor), bleed stays.
static func _detonate_bleed(battle: BattleSimulator, factor: float, targets: Array) -> bool:
	for t: BattleUnit in targets:
		var bleed := t.status(BattleUnit.STATUS_BLEED)
		if bleed > 0 and t.is_alive():
			battle.deal_damage(t, int(ceil(bleed * factor)), "ability")
			return true
	return false


static func _steal_gold(battle: BattleSimulator, owner: BattleUnit, amount: int) -> bool:
	var stolen: int = owner.flags.get("gold_stolen", 0)
	var allowed := mini(amount, STEAL_CAP_PER_BATTLE - stolen)
	if allowed <= 0:
		return false
	var taken := -battle.change_gold(-allowed)
	owner.flags["gold_stolen"] = stolen + taken
	return taken > 0


static func _eat_shield(battle: BattleSimulator, owner: BattleUnit, targets: Array) -> bool:
	for t: BattleUnit in targets:
		var shield := t.status(BattleUnit.STATUS_SHIELD)
		if shield > 0:
			t.statuses.erase(BattleUnit.STATUS_SHIELD)
			battle.emit_update(t)
			owner.max_health = maxi(owner.max_health, owner.health + shield)
			battle.heal(owner, shield, true)  # part of its own attack, like lifesteal
			return true
	return false


## Mirror Coin: copies the ability of the opposing front unit.
static func _copy_ability(battle: BattleSimulator, owner: BattleUnit, targets: Array, context: Dictionary) -> bool:
	if targets.is_empty() or targets[0].abilities.is_empty():
		return false
	var copied: Dictionary = targets[0].abilities[0].duplicate(true)
	if copied["effect"] in GOLD_EFFECTS:
		return false  # gold abilities belong to the player's purse, not to a copy
	owner.abilities.append(copied)
	battle.emit_update(owner)
	battle.events.append({"type": "trigger", "uid": owner.uid, "effect": "copy_ability", "targets": [targets[0].uid]})
	# A copied battle-start ability fires right away.
	if copied["trigger"] == "battle_start" and copied["effect"] != "copy_ability":
		battle._execute(owner, copied, context)
	return false  # the trigger event was already emitted above
