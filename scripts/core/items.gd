class_name Items
extends RefCounted
## Objects of a run: equipment (rolled with random affixes), relics, tarot
## cards and the packs they come in. Pure data helpers, no UI.
##
## An equipment instance: {"base": "blade", "rarity": 0-3,
##   "affixes": [{"id", "value"}], "drawback": {"id", "value"} or {}}

const RARITY_COMMON := 0
const RARITY_MAGIC := 1
const RARITY_RARE := 2
const RARITY_CURSED := 3
## Only from the cursed well (10 gold, small chance): 2 affixes + 1 unique effect.
const RARITY_UNIQUE := 4
## Endless antes only (from ante 9): 3 affixes and half again the power.
const RARITY_MYTHIC := 5
const AFFIX_COUNT := [0, 1, 2, 2, 2, 3]
const MYTHIC_FROM_ANTE := 9
## Equipment factors by rarity (common, magic, rare, cursed, unique, mythic), owner 30.11.:
## affix "×" values, the core factor of the base and the family focus.
const FACTOR_TIERS := [1.0, 1.15, 1.25, 1.3, 1.3, 1.5]
const CORE_TIERS := [1.0, 1.1, 1.2, 1.3, 1.3, 1.5]
const FOCUS_TIERS := [1.3, 1.4, 1.5, 1.6, 1.6, 2.0]
## "Damage taken ×" by rarity; never below GUARD_FLOOR.
const GUARD_TIERS := [1.0, 0.9, 0.85, 0.8, 0.8, 0.75]
const GUARD_FLOOR := 0.6
## Extra ability firings per battle of a family echo item by rarity.
const ECHO_TIERS := [1, 1, 2, 2, 2, 3]
## Endless: factors found there grow per ante beyond the final (mythic twice).
const ENDLESS_FACTOR_STEP := 0.05
const ENDLESS_GUARD_STEP := 0.02
## All equipment factors of one figure together stay at most this big.
const FACTOR_CAP := 3.0
## Equipment rarity odds by act (common, magic, rare, cursed) - good items are rare.
const RARITY_ODDS := [[1, [85, 13, 2, 0]], [2, [75, 19, 5, 1]], [3, [65, 24, 8, 3]]]


# --- Equipment --------------------------------------------------------------------

## forced_rarity >= 0 skips the rarity roll (events that promise a rarity).
## Every item follows AFFIX_COUNT for its rarity; affixes never repeat and
## never duplicate the base effect (a torch gets no extra "burning hits").
static func roll_equipment(db: ContentDb, act: int, rng: RandomNumberGenerator, rarity_bonus: int = 0,
		forced_rarity: int = -1) -> Dictionary:
	var bases: Array = db.items["equipment"]
	# Family items (one focus and one echo per suit) come with their own chance.
	if db.items.has("family_equipment") and rng.randf() < float(db.items.get("family_chance", 0.0)):
		bases = db.items["family_equipment"]
	var base: Dictionary = bases[rng.randi_range(0, bases.size() - 1)]
	var rarity := forced_rarity if forced_rarity >= 0 else mini(_roll_rarity(act, rng) + rarity_bonus, RARITY_CURSED)
	# Endless: mythic equipment (15 % at ante 9, +5 % per further ante, at most 50 %).
	if forced_rarity < 0 and act >= MYTHIC_FROM_ANTE and rng.randf() < minf(0.15 + 0.05 * (act - MYTHIC_FROM_ANTE), 0.5):
		rarity = RARITY_MYTHIC
	var power := power_of(act) * (1.5 if rarity == RARITY_MYTHIC else 1.0)
	var item := {"base": base["id"], "rarity": rarity, "affixes": [], "drawback": {}, "power": power,
		"growth": endless_growth(act, rarity)}
	var pool: Array = db.items["affixes"].filter(func(a: Dictionary) -> bool:
		return rarity >= int(a.get("min_rarity", 0)) and not _same_effect(a, base["base"]))
	for i in AFFIX_COUNT[rarity]:
		if pool.is_empty():
			break
		var index := rng.randi_range(0, pool.size() - 1)
		var affix: Dictionary = pool[index]
		pool.remove_at(index)
		var value: Variant = tier_value(String(affix["tier"]), rarity, item["growth"]) if affix.has("tier") else _roll_value(affix, rng)
		item["affixes"].append({"id": affix["id"], "value": value})
	if rarity == RARITY_CURSED:
		var drawbacks: Array = db.items["drawbacks"]
		var drawback: Dictionary = drawbacks[rng.randi_range(0, drawbacks.size() - 1)]
		item["drawback"] = {"id": drawback["id"], "value": _roll_value(drawback, rng)}
	if rarity == RARITY_UNIQUE:
		var uniques: Array = db.items["uniques"]
		item["unique"] = uniques[rng.randi_range(0, uniques.size() - 1)]["id"]
	return item


## The definition of an equipment base (plain or family item).
static func base_def(db: ContentDb, id: String) -> Dictionary:
	for list_key in ["equipment", "family_equipment"]:
		for entry in db.items.get(list_key, []):
			if entry["id"] == id:
				return entry
	push_error("Unknown equipment base: " + id)
	return {}


## Endless growth of the factors of an item found at this ante (0 up to ante 8).
static func endless_growth(ante: int, rarity: int) -> float:
	var steps := maxi(ante - 8, 0)
	return steps * ENDLESS_FACTOR_STEP * (2.0 if rarity == RARITY_MYTHIC else 1.0)


## A factor by rarity: "factor" (×attack, ×health, ×ability), "core", "focus", "guard".
static func tier_value(tier: String, rarity: int, growth: float = 0.0) -> float:
	var r := clampi(rarity, 0, RARITY_MYTHIC)
	match tier:
		"guard":
			var steps := growth / ENDLESS_FACTOR_STEP / (2.0 if rarity == RARITY_MYTHIC else 1.0)
			return snappedf(maxf(GUARD_TIERS[r] - steps * ENDLESS_GUARD_STEP, GUARD_FLOOR), 0.01)
		"core":
			return snappedf(CORE_TIERS[r] + (growth if r > 0 else 0.0), 0.01)
		"focus":
			return snappedf(FOCUS_TIERS[r] + growth, 0.01)
	return snappedf(FACTOR_TIERS[r] + growth, 0.01)


## Whether an affix does the same as an equipment base (same stat or same effect).
static func _same_effect(affix: Dictionary, base: Dictionary) -> bool:
	if affix.has("stat") and base.get("stat", "") == affix["stat"]:
		return true
	if affix.has("ability") and base.has("ability"):
		return String(affix["ability"]).split("|")[2] == base["ability"]["effect"]
	return false


static func equipment_price(db: ContentDb, item: Dictionary) -> int:
	var prices: Array = db.items["equipment_prices"]
	return int(prices[mini(int(item["rarity"]), prices.size() - 1)])


## Battle modifiers of an equipment: {"attack", "health", "abilities", "multipliers", "run_gold"}.
## suits: the bearer's suits (family items only work on their suit; empty = show all).
static func equipment_modifiers(db: ContentDb, item: Dictionary, suits: Array = []) -> Dictionary:
	var mods := {"attack": 0, "health": 0, "abilities": [], "multipliers": [], "run_gold": 0,
		"health_multipliers": [], "damage_taken": 1.0, "ability_mult": 1.0, "echo": 0}
	var definition := base_def(db, item["base"])
	var base: Dictionary = definition["base"]
	var power := float(item.get("power", 1.0))
	var rarity := int(item.get("rarity", 0))
	var growth := float(item.get("growth", 0.0))
	var core := tier_value("core", rarity, growth)
	if definition.has("suit"):  # family item: only for figures of its suit
		if suits.is_empty() or definition["suit"] in suits:
			if base.get("focus", false):
				mods["ability_mult"] *= tier_value("focus", rarity, growth)
			if base.get("echo", false):
				mods["echo"] += ECHO_TIERS[clampi(rarity, 0, RARITY_MYTHIC)]
	elif base.has("ability"):  # the base ability with its values grown by the item's power
		var ability: Dictionary = base["ability"].duplicate(true)
		var grow := core if definition.get("core", "") == "ability" else 1.0
		ability["values"] = ability["values"].map(func(v): return _grown(scaled_value(base, v, power), grow))
		ability["gear"] = true  # levels IV and V leave it as it is
		mods["abilities"].append(ability)
	else:
		_apply_part(mods, base, scaled_value(base, base.get("value", 0), power))
	if core > 1.0:  # core factor by rarity on the base's own field
		match String(definition.get("core", "")):
			"attack":
				mods["multipliers"].append(core)
			"health":
				mods["health_multipliers"].append(core)
			"guard":
				mods["damage_taken"] *= maxf(2.0 - core, GUARD_FLOOR)
	for affix in item["affixes"]:
		var part := _find(db.items["affixes"], affix["id"])
		_apply_part(mods, part, scaled_value(part, affix["value"], power))
	if not item.get("drawback", {}).is_empty():
		var drawback: Dictionary = item["drawback"]
		_apply_part(mods, _find(db.items["drawbacks"], drawback["id"]), drawback["value"])
	if item.has("unique"):
		var unique := _find(db.items["uniques"], item["unique"])
		_apply_part(mods, unique, unique.get("value", 0))
	for ability in mods["abilities"]:
		ability["gear"] = true
	# Equipment factors together stay at most FACTOR_CAP (stacking with relics stays sane).
	for key in ["multipliers", "health_multipliers"]:
		var product := 1.0
		for f in mods[key]:
			product *= float(f)
		if product > FACTOR_CAP:
			mods[key] = [FACTOR_CAP]
	mods["ability_mult"] = minf(mods["ability_mult"], FACTOR_CAP)
	mods["damage_taken"] = maxf(mods["damage_taken"], GUARD_FLOOR)
	return mods


## A whole amount grown by a factor (rounded up); fractions stay.
static func _grown(value: Variant, factor: float) -> Variant:
	if factor <= 1.0 or not (value is int or is_equal_approx(float(value), roundf(float(value)))):
		return value
	return int(ceil(float(value) * factor))


## Equipment grows with the ante it drops in (owner 29.11.): ante 1 x1,
## each further ante +20 % (ante 8 x2.4, endless keeps growing).
static func power_of(ante: int) -> float:
	if ante > 8:  # endless: grows like the enemies (+25 % per ante)
		return (1.0 + POWER_STEP * 7) * pow(ENDLESS_POWER, ante - 8)
	return 1.0 + POWER_STEP * maxf(ante - 1, 0)


const ENDLESS_POWER := 1.25


## An equipment value with the item's power: amounts grow (stats, burn, bleed,
## shields ...), factors and counts stay (multipliers, gold per ten ...).
static func scaled_value(part: Dictionary, value: Variant, power: float) -> Variant:
	# (JSON numbers arrive as floats: whole numbers are amounts, fractions are factors.)
	var fraction: bool = value is float and not is_equal_approx(float(value), floorf(float(value)))
	if power <= 1.0 or fraction or part.has("tier") or part.get("mult", false) or part.has("run_gold"):
		return value
	if part.has("ability"):
		var ability: Variant = part["ability"]
		var effect: String = ability.split("|")[2] if ability is String else String(ability.get("effect", ""))
		if not effect in SCALING_EFFECTS:
			return value
	return maxi(int(ceil(float(value) * power)), int(value))


const POWER_STEP := 0.2
const SCALING_EFFECTS := ["gain_shield", "apply_burn", "apply_bleed", "apply_curse", "heal", "damage", "gain_attack", "gain_stats"]


static func _apply_part(mods: Dictionary, part: Dictionary, value: Variant) -> void:
	if part.has("stat"):
		mods[part["stat"]] += int(value)
	elif part.has("ability"):
		var ability: Variant = part["ability"]
		if ability is String:  # "trigger|target|effect" shorthand in the affix pool
			var bits: PackedStringArray = ability.split("|")
			ability = {"trigger": bits[0], "target": bits[1], "effect": bits[2], "values": [value, value, value]}
		mods["abilities"].append(ability)
	elif part.get("mult", false):
		mods["multipliers"].append(float(value))
	elif part.get("health_mult", false):
		mods["health_multipliers"].append(float(value))
	elif part.get("damage_taken", false):
		mods["damage_taken"] *= float(value)
	elif part.get("ability_mult", false):
		mods["ability_mult"] *= float(value)
	elif part.has("run_gold"):
		mods["run_gold"] += int(part["run_gold"])


static func _roll_rarity(act: int, rng: RandomNumberGenerator) -> int:
	var odds: Array = RARITY_ODDS[0][1]
	for entry in RARITY_ODDS:
		if act >= entry[0]:
			odds = entry[1]
	return _weighted_index(odds, rng)


static func _roll_value(part: Dictionary, rng: RandomNumberGenerator) -> Variant:
	if part.has("run_gold"):
		return int(part["run_gold"])
	var low: Variant = part.get("min", 0)
	var high: Variant = part.get("max", low)
	var whole := is_equal_approx(float(low), roundf(float(low))) and is_equal_approx(float(high), roundf(float(high)))
	if (low is float or high is float) and not whole:  # (JSON: whole floats are amounts)
		if is_equal_approx(float(low), float(high)):
			return float(low)
		return snappedf(rng.randf_range(float(low), float(high)), 0.05)
	return rng.randi_range(roundi(float(low)), roundi(float(high)))


## Rarity of a found tarot card (rare ones are worth more; mythic in endless).
static func tarot_rarity(act: int, rng: RandomNumberGenerator) -> int:
	if act > 8 and rng.randf() < RunState.TAROT_MYTHIC_CHANCE:
		return 3
	return _weighted_index(RunState.TAROT_RARITY_ODDS, rng)


# --- Packs ------------------------------------------------------------------------

## A shop pack: {"type": "equipment|arcana|relic|court", "size": "normal|jumbo|mega"}.
static func roll_pack(db: ContentDb, rng: RandomNumberGenerator) -> Dictionary:
	var rules: Dictionary = db.items["packs"]
	return {"type": _weighted_key(rules["type_weights"], rng),
		"size": _weighted_key(_size_weights(rules), rng)}


static func pack_price(db: ContentDb, pack: Dictionary) -> int:
	var rules: Dictionary = db.items["packs"]
	return int(rules["types"][pack["type"]]["price"]) + int(rules["sizes"][pack["size"]]["extra_price"])


static func pack_picks(db: ContentDb, pack: Dictionary) -> int:
	if pack["type"] == "legend":
		return 1
	return int(db.items["packs"]["sizes"][pack["size"]]["picks"])


static func pack_choice_count(db: ContentDb, pack: Dictionary) -> int:
	var rules: Dictionary = db.items["packs"]
	if pack["type"] == "legend":
		return int(rules["legend_pack_choices"])
	var size: Dictionary = rules["sizes"][pack["size"]]
	if size.has("set_choices"):
		return int(size["set_choices"])
	return int(rules["types"][pack["type"]]["choices"]) + int(size.get("extra_choices", 0))


## Contents of an opened pack: entries {"kind": "equipment|tarot|relic|figure", ...}.
## force_legend: debug tool, the first card of an arcana pack is a legendary figure.
static func pack_contents(db: ContentDb, pack: Dictionary, act: int, rng: RandomNumberGenerator,
		owned_relics: Array = [], force_legend: bool = false) -> Array:
	var count := pack_choice_count(db, pack)
	var rarity_bonus := 0  # bigger packs give more choice, not better items
	var result: Array = []
	match pack["type"]:
		"equipment":
			for i in count:
				result.append({"kind": "equipment", "item": roll_equipment(db, act, rng, rarity_bonus)})
		"arcana":
			# Tarot cards without duplicates; each card has a tiny chance to be
			# a legendary figure instead (the only way to get aces).
			var chance: float = db.items["packs"]["legend_chance"][pack["size"]]
			var cards: Array = []
			# Very rarely one ritual candle per pack (2 %, owner 30.11.).
			var candle_at := rng.randi_range(0, count - 1) if rng.randf() < float(db.fusion.get("candle_chance", 0.0)) else -1
			for i in count:
				# The debug "Legende" button still finds aces that are locked.
				var legends := db.legendary_figures(force_legend and i == 0)
				if not legends.is_empty() and ((force_legend and i == 0) or rng.randf() < chance):
					result.append({"kind": "figure", "def_id": legends[rng.randi_range(0, legends.size() - 1)]["id"]})
					continue
				if i == candle_at:
					result.append({"kind": "tarot", "id": "ritual_candle"})
					continue
				if cards.is_empty():
					cards = db.items["tarot"].duplicate()
				var index := rng.randi_range(0, cards.size() - 1)
				result.append({"kind": "tarot", "id": cards[index], "rarity": tarot_rarity(act, rng)})
				cards.remove_at(index)
			# Relics are boss treasures now; arcana packs only rarely hold one.
			var relic_pool: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
				func(id: String) -> bool: return not id in owned_relics)
			if not relic_pool.is_empty() and rng.randf() < float(db.items["packs"].get("arcana_relic_chance", 0.0)):
				result.append({"kind": "relic", "id": relic_pool[rng.randi_range(0, relic_pool.size() - 1)]})
		"legend":
			# Boss treasury: different legendary figures, pick one.
			var legends: Array = db.legendary_figures(true).map(func(f: Dictionary) -> String: return f["id"])
			for i in mini(count, legends.size()):
				var index := rng.randi_range(0, legends.size() - 1)
				result.append({"kind": "figure", "def_id": legends[index]})
				legends.remove_at(index)
		"endless_relic":  # endless shop: relics that grow with every endless ante
			var endless_relics: Array = db.items.get("endless_relics", []).map(func(r: Dictionary) -> String: return r["id"]).filter(
				func(id: String) -> bool: return not id in owned_relics)
			for i in mini(count, endless_relics.size()):
				var index := rng.randi_range(0, endless_relics.size() - 1)
				result.append({"kind": "relic", "id": endless_relics[index]})
				endless_relics.remove_at(index)
		"relic":
			var relics: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
				func(id: String) -> bool: return not id in owned_relics)
			for i in mini(count, relics.size()):
				var index := rng.randi_range(0, relics.size() - 1)
				result.append({"kind": "relic", "id": relics[index]})
				relics.remove_at(index)
	return result


static func relic_price(db: ContentDb, relic_id: String) -> int:
	var relic := _find(db.items["relics"], relic_id)
	if relic.is_empty():
		relic = _find(db.items.get("endless_relics", []), relic_id)
	return int(relic.get("price", 10))


# --- Helpers ----------------------------------------------------------------------

static func _size_weights(rules: Dictionary) -> Dictionary:
	var weights := {}
	for size in rules["sizes"]:
		weights[size] = rules["sizes"][size]["weight"]
	return weights


static func _weighted_key(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys := weights.keys()
	keys.sort()
	var values: Array = keys.map(func(k: String) -> int: return int(weights[k]))
	return keys[_weighted_index(values, rng)]


static func _weighted_index(weights: Array, rng: RandomNumberGenerator) -> int:
	var total := 0
	for w in weights:
		total += int(w)
	var roll := rng.randi_range(1, total)
	for i in weights.size():
		roll -= int(weights[i])
		if roll <= 0:
			return i
	return weights.size() - 1


static func _find(list: Array, id: String) -> Dictionary:
	for entry in list:
		if entry["id"] == id:
			return entry
	push_error("Unknown item id: " + id)
	return {}
