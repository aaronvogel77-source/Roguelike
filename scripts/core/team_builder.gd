class_name TeamBuilder
extends RefCounted
## Turns the run's row into battle entries: base figure + level, plus
## equipment, tarot boons and blessings of each figure and the global relics.


## Battle entries ({"def", "level", "bonus_attack", "bonus_health",
## "multipliers", "abilities", "suit"}), front first.
static func player_team(run: RunState, with_hero := false) -> Array:
	var team: Array = []
	for figure in run.row:
		if figure != null:
			team.append(_figure_entry(run, figure))
	_apply_ritual_circle(run, team)
	_apply_suit_bonus(team)
	# The hero fights like a figure: region blessing, relics and pacts act on it too.
	if with_hero:
		var hero := hero_entry(run)
		if not hero.is_empty():
			team.push_front(hero)
	_apply_region_blessing(run, team)
	_apply_relics(run, team)
	_apply_pacts(run, team)
	_apply_hero_to_row(run, team)
	_apply_ante_blessings(run, team)
	_apply_fusion_bond(team)
	return team


## Fusionsbund: every further fusion figure in the team gives all fusion
## figures +10 % attack and health (owner 29.11.).
static func _apply_fusion_bond(team: Array) -> void:
	var fused := team.filter(func(e: Dictionary) -> bool: return e["def"].get("recipe", false))
	if fused.size() < 2:
		return
	var share := FUSION_BOND * (fused.size() - 1)
	for entry in fused:
		entry["bonus_attack"] += int(ceil((int(entry["def"]["attack"]) + int(entry["bonus_attack"])) * share))
		entry["bonus_health"] += int(ceil((int(entry["def"]["health"]) + int(entry["bonus_health"])) * share))
		entry["sources"].append("fusion_bond")


const FUSION_BOND := 0.1


## Endless blessings on every fighter (they stack): +25 % health, x1.2 attack,
## battle start +6 shield.
static func _apply_ante_blessings(run: RunState, team: Array) -> void:
	var vigor := run.ante_blessings.count("vigor")
	var fury := run.ante_blessings.count("fury")
	var bulwark := run.ante_blessings.count("bulwark")
	if vigor + fury + bulwark == 0:
		return
	for entry in team:
		var health := int(entry["def"]["health"]) + int(entry["bonus_health"])
		entry["bonus_health"] += int(ceil(health * 0.25 * vigor))
		for i in fury:
			entry["multipliers"].append(1.2)
		if bulwark > 0:
			entry["abilities"].append({"trigger": "battle_start", "target": "self", "effect": "gain_shield",
				"values": [6 * bulwark, 6 * bulwark, 6 * bulwark], "blessing": true})
		entry["sources"].append("ante_blessing")


## Hero synergy and talents that strengthen the row's figures.
static func _apply_hero_to_row(run: RunState, team: Array) -> void:
	if run.hero.is_empty():
		return
	var effects: Array = [run.occultist.get("synergy", {})]
	effects.append_array(run.hero_talents())
	for effect in effects:
		for entry in team:
			var hit := false
			match String(effect.get("type", "")):
				"all_stats":
					hit = true
				"suit_stats", "team_ability":
					hit = String(effect.get("suit", "")) == "" or effect["suit"] in entry["suits"]
				"fusion_stats":
					hit = entry["figure"].has("fusion")
			if not hit or entry["def"].get("hero", false):  # the hero's own talents are in hero_entry
				continue
			if effect["type"] == "team_ability":
				entry["abilities"].append(effect["ability"].duplicate(true))
			else:
				entry["bonus_attack"] += int(effect.get("attack", 0))
				entry["bonus_health"] += int(effect.get("health", 0))
			if not "hero" in entry["sources"]:
				entry["sources"].append("hero")


## The hero as a battle entry: its level's values, its ability and the talents
## that act on itself. {} when the run has no hero.
static func hero_entry(run: RunState) -> Dictionary:
	if run.hero.is_empty():
		return {}
	var data: Dictionary = run.occultist["hero"]
	var level := run.hero_level()
	var grow: Array = data.get("grow", [1, 2])
	var suit := String(run.occultist.get("suit", ""))
	var definition := {
		"id": "hero_" + String(run.hero["id"]),
		"name_key": "HERO_" + String(run.hero["id"]).to_upper(),
		"rank": "hero", "suit": suit if suit != "" else "coins", "hero": true,
		"attack": int(data["attack"]) + int(grow[0]) * (level - 1),
		"health": int(data["health"]) + int(grow[1]) * (level - 1),
		"ability": data["ability"],
	}
	var entry := {"def": definition, "level": mini(level, 3), "bonus_attack": 0, "bonus_health": 0,
		"multipliers": [], "abilities": [], "suit": definition["suit"], "suits": [definition["suit"]] if suit != "" else [],
		"sources": ["hero"], "figure": run.hero.get("gear", {"xp": 0, "hero": true})}
	for talent in run.hero_talents():
		match String(talent["type"]):
			"stats":
				entry["bonus_attack"] += int(talent.get("attack", 0))
				entry["bonus_health"] += int(talent.get("health", 0))
			"ability":
				entry["abilities"].append(talent["ability"].duplicate(true))
			"mult":
				entry["multipliers"].append(float(talent["value"]))
	if run.hero.has("gear"):
		var gear: Dictionary = run.hero["gear"]
		entry["bonus_attack"] += int(gear.get("bonus_attack", 0))  # Strength cards
		entry["bonus_health"] += int(gear.get("bonus_health", 0))
		_apply_objects(run, entry, gear)  # the hero's weapon, blessing, Strength
	return entry


## Ritual circle: two figures of the same family side by side in the row
## (no empty place between them) each get RITUAL_BONUS attack and health per
## such neighbour. Fusions share a family if any of their suits matches.
const RITUAL_BONUS := 1


static func ritual_links(run: RunState) -> Array:
	var links: Array = []  # row index pairs [i, i + 1]
	for i in run.row.size() - 1:
		var a: Variant = run.row[i]
		var b: Variant = run.row[i + 1]
		if a == null or b == null:
			continue
		var shared := false
		for suit in run.figure_suits(a):
			if suit in run.figure_suits(b):
				shared = true
		if shared:
			links.append([i, i + 1])
	return links


static func _apply_ritual_circle(run: RunState, team: Array) -> void:
	# team holds the row's figures in row order without the empty places.
	var team_index := {}
	var k := 0
	for i in run.row.size():
		if run.row[i] != null:
			team_index[i] = k
			k += 1
	for link in ritual_links(run):
		for i in link:
			var entry: Dictionary = team[team_index[i]]
			entry["bonus_attack"] += RITUAL_BONUS
			entry["bonus_health"] += RITUAL_BONUS
			if not "ritual" in entry["sources"]:
				entry["sources"].append("ritual")


## Cups health and swords bleed per suit figure.
const SUIT_CUP_HEALTH := 2
const SUIT_SWORDS_PER_BLEED := 2


## Suit bonuses of the whole row (coins raise the interest cap in RunState):
## cups +2 health per cup figure on each cup figure; swords 1 bleed on every
## enemy per 2 sword figures; wands 1 burn on the front enemy per wand figure.
## A fusion counts once for each suit it contains (like RunState.suit_count),
## not once per fused part: Klingenlehrling + Henker is one sword figure.
static func suit_counts(team: Array) -> Dictionary:
	var counts := {"coins": 0, "cups": 0, "swords": 0, "wands": 0}
	for entry in team:
		var seen: Array = []
		for suit in entry.get("suits", [entry.get("suit", "")]):
			if counts.has(suit) and not suit in seen:
				seen.append(suit)
				counts[suit] += 1
	return counts


static func _apply_suit_bonus(team: Array) -> void:
	var counts := suit_counts(team)
	var bleed: int = counts["swords"] / SUIT_SWORDS_PER_BLEED
	var burn: int = counts["wands"]
	for entry in team:
		var suits: Array = entry.get("suits", [entry.get("suit", "")])
		if "cups" in suits:
			entry["bonus_health"] += SUIT_CUP_HEALTH * counts["cups"]
			entry["sources"].append("suit_cups")
		if bleed > 0 and "swords" in suits:
			var bleed_ability := _ability("battle_start", "all_enemies", "apply_bleed", bleed)
			bleed_ability["suit_bonus"] = true
			entry["abilities"].append(bleed_ability)
			entry["sources"].append("suit_swords")
			bleed = 0
		if burn > 0 and "wands" in suits:
			var burn_ability := _ability("battle_start", "front_enemy", "apply_burn", burn)
			burn_ability["suit_bonus"] = true
			entry["abilities"].append(burn_ability)
			entry["sources"].append("suit_wands")
			burn = 0


## Per-figure pact effects (economy and battle-wide pact effects live in
## RunState and the battle options).
static func _apply_pacts(run: RunState, team: Array) -> void:
	for pact in run.pacts:
		for i in team.size():
			var entry: Dictionary = team[i]
			var affected := true
			match pact:
				"blood_pact":
					entry["multipliers"].append(1.5)
					entry["abilities"].append(_ability("battle_start", "self", "lose_health_pct", 10))
				"ash_pact":
					affected = i == 0
					if affected:
						entry["abilities"].append(_ability("battle_start", "self", "apply_burn", 1))
				"death_pact":
					entry["abilities"].append(_ability("on_ally_death", "self", "mult_attack", 1.1))
				"vanguard_pact":
					if i == 0:
						entry["multipliers"].append(1.5)
						var gather := _ability("battle_start", "self", "gather_shields", 1)
						gather["late"] = true
						entry["abilities"].append(gather)
					elif i == team.size() - 1:
						entry["bonus_attack"] -= 1
					else:
						affected = false
				"soul_hunger":
					entry["abilities"].append(_ability("on_enemy_death", "self", "gain_stats", 1))
				_:
					affected = false
			if affected:
				entry["sources"].append(pact)


static func _figure_entry(run: RunState, figure: Dictionary) -> Dictionary:
	var fused := figure.has("fusion")
	var entry := {
		"def": Fusion.definition(run.db, figure) if fused else run.db.figures[figure["def_id"]],
		"level": run.figure_level(figure),
		"bonus_attack": int(figure.get("bonus_attack", 0)),
		"bonus_health": int(figure.get("bonus_health", 0)),
		"multipliers": [],
		"abilities": [],
		"suit": run.figure_suit(figure),
		"suits": run.figure_suits(figure),
		# What is modifying this figure (shown as marks on its card).
		"sources": [],
		# The run figure itself (equipment, blessing ... for the detail panel).
		"figure": figure,
	}
	if fused:
		entry["abilities"].append_array(Fusion.abilities(run.db, figure))
		entry["pierce"] = Fusion.pierces(run.db, figure)
	_apply_objects(run, entry, figure)
	return entry


## Equipment, Strength cards, blessing and curses of a figure (or the hero's gear).
static func _apply_objects(run: RunState, entry: Dictionary, figure: Dictionary) -> void:
	if int(figure.get("bonus_attack", 0)) != 0 or int(figure.get("bonus_health", 0)) != 0:
		entry["sources"].append("tarot_strength")
	if figure.has("equipment"):
		var mods := Items.equipment_modifiers(run.db, figure["equipment"], entry.get("suits", [entry.get("suit", "")]))
		entry["bonus_attack"] += mods["attack"]
		entry["bonus_health"] += mods["health"]
		entry["multipliers"].append_array(mods["multipliers"])
		entry["abilities"].append_array(mods["abilities"])
		# Equipment factors (owner 30.11.): health ×, damage taken ×, ability ×, family echo.
		entry["health_multipliers"] = entry.get("health_multipliers", []) + mods["health_multipliers"]
		entry["damage_taken"] = float(entry.get("damage_taken", 1.0)) * mods["damage_taken"]
		entry["ability_mult"] = float(entry.get("ability_mult", 1.0)) * mods["ability_mult"]
		entry["echo"] = int(entry.get("echo", 0)) + mods["echo"]
	if figure.get("cursed", false):  # cursed well: +3/+3, but cursed every battle
		entry["abilities"].append(_ability("battle_start", "self", "apply_curse", 2))
	# Negative events: plague (-2 health until the act ends), curse fog (next battle).
	if int(figure.get("sick_act", 0)) == run.act:
		entry["bonus_health"] -= RunState.PLAGUE_HEALTH
		entry["sources"].append("plague")
	if run.flags.get("curse_fog", false):
		entry["abilities"].append(_ability("battle_start", "self", "apply_curse", RunState.FOG_CURSE))
		entry["sources"].append("curse_fog")
	for place in ["blessing", "blessing2"]:  # blessing2: the Heiligenschein's second place
		match figure.get(place, ""):
			"star":
				entry["abilities"].append(_ability("battle_start", "self", "gain_shield", 3))
			"sun":
				entry["multipliers"].append(1.25)


## Kronjuwel: damage factor per owned relic.
const CROWN_JEWEL_STEP := 0.15


static func _apply_relics(run: RunState, team: Array) -> void:
	var royals := team.filter(func(e: Dictionary) -> bool: return e["def"]["rank"] in ["queen", "king", "legend"]).size()
	var pages := team.filter(func(e: Dictionary) -> bool: return e["def"]["rank"] == "page").size()
	for relic in run.relics:
		for i in team.size():
			var entry: Dictionary = team[i]
			var affected := true
			match relic:
				"abyss_crown":  # endless: +1/+1 per endless ante
					entry["bonus_attack"] += maxi(run.act - RunState.ACTS, 0)
					entry["bonus_health"] += maxi(run.act - RunState.ACTS, 0)
				"eternal_engine":  # endless: attack x(1 + 0.08 per endless ante)
					if run.act > RunState.ACTS:
						entry["multipliers"].append(1.0 + 0.08 * (run.act - RunState.ACTS))
				"void_ward":  # endless: battle start +3 shield per endless ante
					var shield := 3 * maxi(run.act - RunState.ACTS, 0)
					if shield > 0:
						entry["abilities"].append({"trigger": "battle_start", "target": "self", "effect": "gain_shield",
							"values": [shield, shield, shield]})
				"war_chest":
					affected = "coins" in entry["suits"]
					if affected:
						entry["bonus_attack"] += 1
						entry["bonus_health"] += 1
				"blood_chalice":
					affected = "cups" in entry["suits"]
					if affected:
						entry["abilities"].append(_ability("turn_start", "self", "heal", 1))
				"vanguard_banner":
					affected = i == 0
					if affected:
						entry["multipliers"].append(1.5)
				"death_bell":  # only the rearmost figure grows
					affected = i == team.size() - 1
					if affected:
						entry["abilities"].append(_ability("on_ally_death", "self", "gain_attack", 1))
				"royal_court":
					affected = royals > 0
					entry["bonus_health"] += royals
				"eternal_ember":
					affected = "wands" in entry["suits"] and _applies(entry, "apply_burn")
				"whetstone":
					affected = "swords" in entry["suits"] and _applies(entry, "apply_bleed")
				# Growing relics (their bonus is the number of growth steps).
				"ember_collector":
					affected = "wands" in entry["suits"] and run.growth_steps(relic) > 0
					entry["bonus_attack"] += run.growth_steps(relic) if affected else 0
				"bone_counter":
					affected = i == 0 and run.growth_steps(relic) > 0
					if affected:
						entry["bonus_attack"] += run.growth_steps(relic)
						entry["bonus_health"] += run.growth_steps(relic)
				"book_of_dead":
					affected = run.growth_steps(relic) > 0
					entry["bonus_attack"] += run.growth_steps(relic)
				"wellspring":
					affected = "cups" in entry["suits"] and run.growth_steps(relic) > 0
					entry["bonus_health"] += run.growth_steps(relic) if affected else 0
				"misers_purse":
					affected = run.growth_steps(relic) > 0
					entry["bonus_health"] += run.growth_steps(relic)
				"soul_lantern":  # fusions grow with every 2 souls spent (at most +5/+5)
					var steps := mini(run.growth_steps(relic), RunState.SOUL_LANTERN_CAP)
					affected = steps > 0 and Fusion.stage_of(entry.get("figure", {})) > 0
					if affected:
						entry["bonus_attack"] += steps
						entry["bonus_health"] += steps
				"pages_banner":  # pages +1 attack per page in the team
					affected = entry["def"]["rank"] == "page"
					if affected:
						entry["bonus_attack"] += pages
				"halo":
					affected = entry.get("figure", {}).has("blessing2")
				"blood_seal":
					affected = "swords" in entry["suits"] and _applies(entry, "apply_bleed")
				# Chain relics: abilities that answer other abilities.
				"fuse_cord":  # an ally applies burn: this figure +1 attack
					entry["abilities"].append(_ability("on_ally_burn", "self", "gain_attack", 1))
				"blood_rite":  # an ally applies bleed: 1 damage to the front enemy
					entry["abilities"].append(_ability("on_ally_bleed", "front_enemy", "damage", 1))
				"spring_choir":  # an ally is healed: this figure +1 shield
					entry["abilities"].append(_ability("on_ally_heal", "self", "gain_shield", 1))
				# Multipliers: builds escalate.
				"fools_mask":  # the front figure hits twice as hard, with half its health
					affected = i == 0
					if affected:
						entry["multipliers"].append(2.0)
						entry["bonus_health"] -= (int(entry["def"]["health"]) + int(entry["bonus_health"])) / 2
				"crown_jewel":  # x1.15 damage per relic owned (itself included)
					entry["multipliers"].append(1.0 + CROWN_JEWEL_STEP * run.relics.size())
				_:
					affected = false
			if affected:
				entry["sources"].append(relic)


## Whether a figure (with its extra abilities) applies a status effect.
static func _applies(entry: Dictionary, effect: String) -> bool:
	var abilities: Array = entry["abilities"].duplicate()
	if entry["def"].has("ability"):
		abilities.append(entry["def"]["ability"])
	for ability in abilities:
		if ability["effect"] == effect:
			return true
	return false


## Relic bonuses on statuses the player applies (read by the simulator).
static func status_bonus(run: RunState) -> Dictionary:
	var bonus := {}
	if "eternal_ember" in run.relics:
		bonus["burn"] = {"wands": 1}
	if "whetstone" in run.relics:
		bonus["bleed"] = {"swords": 2}
	if "blood_seal" in run.relics and run.growth_steps("blood_seal") > 0:
		var rule: Dictionary = bonus.get("bleed", {})
		rule["swords"] = int(rule.get("swords", 0)) + run.growth_steps("blood_seal")
		bonus["bleed"] = rule
	return bonus


## Extra gold after a won battle: relics, pacts and equipment drawbacks.
static func gold_after_win(run: RunState) -> int:
	var extra := 2 if "beggars_bowl" in run.relics else 0
	extra += int(run.hero_talent_sum("win_gold", "amount"))
	if "death_pact" in run.pacts:
		extra -= 1
	for figure in run.row:
		if figure == null:
			continue
		if figure.has("equipment"):
			extra += Items.equipment_modifiers(run.db, figure["equipment"])["run_gold"]
		# Münzknecht: gold after every win (also when its ability lives on in a fusion).
		var sources: Array = figure["fusion"]["abilities"] if figure.has("fusion") else [figure["def_id"]]
		for id in sources:
			var win_gold: Array = run.db.figures[id].get("win_gold", [])
			if not win_gold.is_empty():
				extra += int(win_gold[mini(run.figure_level(figure), win_gold.size()) - 1])
	return extra


## Region blessings in ability form (e.g. Glutmark: wand figures set burn on
## the front enemy at battle start); status blessings run in the simulator.
static func _apply_region_blessing(run: RunState, team: Array) -> void:
	var blessing: Dictionary = run.db.regions.get(run.region, {}).get("blessing", {})
	if not blessing.has("ability"):
		return
	for entry in team:
		if blessing["suit"] in entry.get("suits", [entry.get("suit", "")]):
			var ability: Dictionary = blessing["ability"].duplicate(true)
			ability["blessing"] = true
			entry["abilities"].append(ability)
			entry["sources"].append("region_" + run.region)


static func _ability(trigger: String, target: String, effect: String, value: Variant) -> Dictionary:
	return {"trigger": trigger, "target": target, "effect": effect, "values": [value, value, value]}
