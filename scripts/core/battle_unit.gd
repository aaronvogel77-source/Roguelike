class_name BattleUnit
extends RefCounted
## A figure or enemy as it exists during one battle.
## Battles work on copies, so the run state is never changed by a fight.

const STATUS_SHIELD := "shield"
const STATUS_BURN := "burn"
const STATUS_CURSE := "curse"
const STATUS_BLEED := "bleed"
## A curse wears off after this many turns (refreshed when re-applied).
const CURSE_DURATION := 3

var uid: int
var def_id: String
var suit: String
## All suits the unit counts as (fusions count for every contained suit).
var suits: Array = []
## The definition shown for this unit (fusions: their built definition).
var display: Dictionary = {}
var side: int  # BattleSimulator.PLAYER or BattleSimulator.ENEMY
var level: int = 1
var attack: int
var health: int
var max_health: int
## Attack multipliers, applied after additive changes: (attack - curse) × product.
var multipliers: Array[float] = []
## Equipment (owner 30.11.): damage taken × (never below Items.GUARD_FLOOR),
## own ability values ×, and extra firings left from a family echo item.
var damage_taken := 1.0
var ability_mult := 1.0
var echo_left := 0
## Status stacks, e.g. {"shield": 3, "burn": 2}.
var statuses: Dictionary = {}
var curse_turns_left := 0
var abilities: Array = []
## Attacks ignore shields (Ace of Swords).
var pierce := false
## Per-battle bookkeeping for abilities (charges, counters).
var flags: Dictionary = {}


static func from_definition(definition: Dictionary, unit_side: int, unit_uid: int, unit_level: int = 1) -> BattleUnit:
	var unit := BattleUnit.new()
	unit.uid = unit_uid
	unit.def_id = definition["id"]
	unit.suit = definition.get("suit", definition.get("region", ""))
	unit.side = unit_side
	unit.level = clampi(unit_level, 1, 5)
	# Each level above 1 grants +1/+1; the endless levels IV and V add half the
	# base values each on top (+50 % / +100 %).
	unit.attack = int(definition["attack"]) + unit.level - 1
	unit.health = int(definition["health"]) + unit.level - 1
	if unit.level > 3:
		unit.attack += int(ceil(int(definition["attack"]) * 0.5 * (unit.level - 3)))
		unit.health += int(ceil(int(definition["health"]) * 0.5 * (unit.level - 3)))
	unit.max_health = unit.health
	if definition.get("recipe", false):
		unit.flags["fusion"] = true  # Ketten-Echo: fusion figures set each other off
	if definition.has("ability"):
		unit.abilities.append(definition["ability"])
	unit.abilities.append_array(definition.get("extra_abilities", []))
	if definition.has("phase2"):  # a second life with other values (final boss)
		unit.flags["phase2"] = definition["phase2"]
	unit.suits = (definition.get("fusion", {}).get("suits", [unit.suit]) as Array).duplicate()
	if definition.has("fusion") or definition.get("hero", false):  # not in the figure list
		unit.display = definition
	return unit


func has_suit(name: String) -> bool:
	return name == suit or name in suits


## The first ability with this effect, or {} (auras are read this way).
func aura(effect: String) -> Dictionary:
	for ability in abilities:
		if ability["effect"] == effect:
			return ability
	return {}


func is_alive() -> bool:
	return health > 0


func status(name: String) -> int:
	return statuses.get(name, 0)


func add_status(name: String, amount: int) -> void:
	# Salzgolem: burn never sticks to it.
	if name == STATUS_BURN and amount > 0 and not aura("burn_immune").is_empty():
		return
	statuses[name] = maxi(status(name) + amount, 0)
	if statuses[name] == 0:
		statuses.erase(name)
	if name == STATUS_CURSE and amount > 0:
		curse_turns_left = CURSE_DURATION


## All attack factors of a unit together stay at most this big (audit 30.11.:
## pacts, blessings, talents and battle factors multiplied without a ceiling).
const TOTAL_MULTIPLIER_CAP := 12.0


func total_multiplier() -> float:
	var product := 1.0
	for factor in multipliers:
		product *= factor
	return minf(product, TOTAL_MULTIPLIER_CAP)


## Damage dealt by a normal attack: (attack - curse) × multipliers, rounded down.
func effective_attack() -> int:
	return int(floor(maxi(attack - status(STATUS_CURSE), 0) * total_multiplier()))


## Value of an ability for this unit's level (values hold one entry per level).
## A fused ability carries the level its figure had ("level"), the unit's own otherwise.
## "Ability ×" (owner 07.12.: it works on every ability) grows the value by the
## kind of number it is (see ability_factor); gold ratios, revive health and
## caps are grown inside the effect itself (AbilityEffects).
func level_value(ability: Dictionary) -> float:
	var value := _raw_level_value(ability)
	var k := ability_factor(ability)
	if k <= 1.0:
		return value
	var effect := String(ability.get("effect", ""))
	if effect in AMOUNT_EFFECTS:
		# Whole amounts (shield, burn, damage, health threshold ...), rounded up.
		if value >= 1.0 and is_equal_approx(value, floorf(value)):
			return ceilf(value * k)
	elif SHARE_CAPS.has(effect):
		# Shares and percents (lifesteal, absorb, execute below ...), capped.
		return maxf(value, minf(value * k, float(SHARE_CAPS[effect])))
	elif effect in BONUS_FACTOR_EFFECTS:
		# Factors: only the bonus part grows (×2 burn → ×2.5 with ability ×1.5).
		return maxf(value, minf(1.0 + (value - 1.0) * k, BONUS_FACTOR_CAP))
	return value


## Whole amounts that "ability ×" grows directly.
const AMOUNT_EFFECTS := ["gain_shield", "apply_burn", "apply_bleed", "apply_curse", "heal", "damage",
	"gain_attack", "gain_stats", "execute", "revive", "gold_capped", "shield_once_per_turn", "curse_capped",
	"shield_from_interest", "shield_per_suit", "shields_to_bleed", "fire_leap", "ember_heal", "fortress_gold",
	"steal_gold", "wind_up", "cleanse_bleed", "pawn_gold", "warden_shield", "gain_gold"]
## Shares and percents that "ability ×" grows, with their upper limit.
const SHARE_CAPS := {"gain_shield_pct": 100.0, "heal_pct": 100.0, "gain_attack_pct": 100.0, "damage_pct": 100.0,
	"detonate_bleed": 20.0, "lifesteal": 1.5, "absorb": 1.0, "execute_below": 0.5, "harvest_soul": 0.5}
## Factors whose bonus part "ability ×" grows (auras and attack factors).
const BONUS_FACTOR_EFFECTS := ["burn_mult", "glow_strike", "mult_attack", "spread_burn_and_mult"]
const BONUS_FACTOR_CAP := 4.0
## A family echo on an aura (it never fires twice) makes it half again as strong.
const AURA_ECHO_BOOST := 1.5


## How much "ability ×" (and an echo on an aura) grows this ability: 1.0 = not at all.
## Equipment abilities keep their own values (their power already grew them).
func ability_factor(ability: Dictionary) -> float:
	if ability.is_empty() or ability.get("gear", false):
		return 1.0
	var k := ability_mult if ability_mult > 1.0 else 1.0
	if String(ability.get("trigger", "")) == "aura" and flags.get("aura_echo", false):
		k *= AURA_ECHO_BOOST
	return k


func _raw_level_value(ability: Dictionary) -> float:
	var values: Array = ability["values"]
	if ability.get("gear", false):  # equipment keeps its own value on every level
		return float(values[clampi(level, 1, values.size()) - 1])
	var at := maxi(level, int(ability.get("level", 1)))
	if at <= values.size():
		return float(values[at - 1])
	# Levels IV and V (endless): the values keep growing by the last step, at
	# least by half the level-III value for whole amounts.
	var last := float(values[values.size() - 1])
	var step := last - float(values[values.size() - 2]) if values.size() > 1 else 0.0
	# Whole amounts only when every value is whole (lifesteal 0.5/0.75/1.0 is a share).
	var whole := last >= 1.0 and values.all(func(v) -> bool: return is_equal_approx(float(v), floorf(float(v))))
	if whole:
		step = maxf(step, ceilf(last * 0.5))
	elif last <= 1.0 and String(ability.get("effect", "")) == "lifesteal":
		return last  # shares (lifesteal) stop at level III: never more than 100 %
	return last + step * (at - values.size())


func snapshot() -> Dictionary:
	return {
		"uid": uid, "def_id": def_id, "side": side, "level": level, "suit": suit,
		"attack": attack, "effective_attack": effective_attack(),
		"health": health, "max_health": max_health,
		"multiplier": total_multiplier(), "statuses": statuses.duplicate(),
		"abilities": abilities.duplicate(true), "display": display,
	}
