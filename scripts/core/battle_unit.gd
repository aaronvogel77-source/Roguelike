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
func level_value(ability: Dictionary) -> float:
	var value := _raw_level_value(ability)
	# Equipment "ability ×": the figure's own whole amounts grow (shares stay).
	# Only real amounts (shield, burn, damage ...), never divisors or counts (Midas, revives).
	if ability_mult > 1.0 and not ability.get("gear", false) and value >= 1.0 \
			and String(ability.get("effect", "")) in Items.SCALING_EFFECTS and is_equal_approx(value, floorf(value)):
		value = ceilf(value * ability_mult)
	return value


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
