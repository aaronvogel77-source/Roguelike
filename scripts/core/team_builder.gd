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
	if "twilight_seal" in run.effective_relics():
		_apply_twilight(team)
	if not run.salvo:  # Salven-Prototyp: the classes take the place of the family bonuses
		_apply_suit_bonus(team)
	# The hero fights like a figure: region blessing, relics and pacts act on it too.
	if with_hero:
		var hero := hero_entry(run)
		if not hero.is_empty():
			team.push_front(hero)
	if run.salvo:  # Salven-Prototyp: relics and pacts act on Kraft and Faktor (SalvoItems)
		SalvoItems.apply(run, team)
		return team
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
## Growing relics: the flat +1 per step stops here (owner 07.12., as the texts say).
const GROW_FLAT_CAP := 10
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
	# Zwielichtsiegel: at most two more than the figures that really have the suit.
	if not team.is_empty() and team[0].has("twin_cap"):
		var real: Dictionary = team[0]["twin_cap"]
		for suit in counts:
			counts[suit] = mini(counts[suit], int(real.get(suit, 0)) + 2)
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
		"bonus_attack": int(figure.get("bonus_attack", 0)) + int(figure.get("grown_attack", 0)),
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
	# Tarot cards (owner 30.11.): shares of the figure's own stats.
	var mods: Dictionary = figure.get("tarot_mods", {})
	if not mods.is_empty():
		_add_pct(entry, float(mods.get("pct_attack", 0.0)), float(mods.get("pct_health", 0.0)))
		entry["ability_mult"] = float(entry.get("ability_mult", 1.0)) * (1.0 + float(mods.get("ability", 0.0)))
		entry["damage_taken"] = maxf(float(entry.get("damage_taken", 1.0)) * (1.0 - float(mods.get("guard", 0.0))), Items.GUARD_FLOOR)
		entry["echo"] = int(entry.get("echo", 0)) + int(mods.get("echo", 0))
	for place in ["blessing", "blessing2"]:  # blessing2: the Heiligenschein's second place
		var power := float(figure.get(place + "_power", 0.0))
		match figure.get(place, ""):
			"star":  # battle start shield = share of health (at least 3)
				var star := _ability("battle_start", "self", "gain_shield_pct", int(round((power if power > 0.0 else 0.2) * 100.0)))
				star["min"] = 3
				entry["abilities"].append(star)
			"sun":
				_add_pct(entry, power if power > 0.0 else 0.25, 0.0)


## How many figures of the row a relic would help (synergy hint, owner 04.12.).
static func relic_fit(run: RunState, relic: String) -> int:
	var figures: Array = run.row.filter(func(f: Variant) -> bool: return f != null)
	var defs: Array = figures.map(func(f: Dictionary) -> Dictionary: return run.db.figures.get(f["def_id"], {}))
	var effect_of := func(d: Dictionary) -> String: return String(d.get("ability", {}).get("effect", ""))
	var trigger_of := func(d: Dictionary) -> String: return String(d.get("ability", {}).get("trigger", ""))
	match relic:
		"second_lance":
			return 1 if figures.size() >= 2 else 0
		"empty_throne":
			return mini(run.row.size() - figures.size(), 3)
		"echo_bell":
			return defs.filter(func(d: Dictionary) -> bool: return trigger_of.call(d) == "battle_start").size()
		"undying_flame":
			return defs.filter(func(d: Dictionary) -> bool: return effect_of.call(d) in ["apply_burn", "burn_mult"] or d.get("suit", "") == "wands").size()
		"dusk_clock":
			return defs.filter(func(d: Dictionary) -> bool: return effect_of.call(d) in ["heal", "lifesteal", "gain_shield"]).size()
		"twilight_seal":
			var suits: Array = figures.map(func(f: Dictionary) -> String: return run.figure_suit(f))
			return suits.filter(func(s: String) -> bool: return TWINS.has(s) and TWINS[s] in suits).size()
		"mirror_relic":
			return 1 if not run.relics.is_empty() else 0
		"reaper_scythe":
			return 1 if not figures.is_empty() else 0
	# Plain relics: the figures it would affect, measured on the team.
	var had: bool = relic in run.relics
	var meta_before: Variant = run.relic_meta.get(relic)
	if not had:
		run.relics.append(relic)
		run.relic_meta[relic] = {"rarity": 0, "since": run.act}  # no rarity roll for a mere hint
	var count := player_team(run).filter(func(e: Dictionary) -> bool: return relic in e["sources"]).size()
	if not had:
		run.relics.erase(relic)
		if meta_before == null:
			run.relic_meta.erase(relic)
		else:
			run.relic_meta[relic] = meta_before
	return count


## Zwielichtsiegel: wands and swords are one family, coins and cups too. A
## suit counts at most two figures more than really have it.
const TWINS := {"wands": "swords", "swords": "wands", "coins": "cups", "cups": "coins"}


static func _apply_twilight(team: Array) -> void:
	var real := suit_counts(team)
	for entry in team:
		var suits: Array = entry.get("suits", [entry.get("suit", "")]).duplicate()
		for suit in suits.duplicate():
			if TWINS.has(suit) and not TWINS[suit] in suits:
				suits.append(TWINS[suit])
		entry["suits"] = suits
		entry["sources"].append("twilight_seal")
	for entry in team:
		entry["twin_cap"] = real


## Shares of attack and health (tarot, relics) add up and are capped in the
## simulator (×4 attack, ×3 health - owner 30.11.).
static func _add_pct(entry: Dictionary, attack_share: float, health_share: float) -> void:
	entry["pct_attack"] = float(entry.get("pct_attack", 0.0)) + attack_share
	entry["pct_health"] = float(entry.get("pct_health", 0.0)) + health_share


## Growing relics: +3 % per growth step, at most +60 %, times the relic's power.
static func _grow_share(run: RunState, relic: String, power: float, cap := 0.6) -> float:
	return minf(0.03 * run.growth_steps(relic), cap) * power


## Geizhals-Beutel (owner 06.12.): at most +40 % health and +10 flat health.
const MISERS_PURSE_CAP := 0.4
const MISERS_PURSE_FLAT := 10


## Kronjuwel: damage factor per owned relic.
const CROWN_JEWEL_STEP := 0.15


static func _apply_relics(run: RunState, team: Array) -> void:
	var royals := team.filter(func(e: Dictionary) -> bool: return e["def"]["rank"] in ["queen", "king", "legend"]).size()
	var pages := team.filter(func(e: Dictionary) -> bool: return e["def"]["rank"] == "page").size()
	var empty_places := mini(run.row.filter(func(f: Variant) -> bool: return f == null).size(), 3)
	var relics: Array = run.effective_relics()
	for relic_index in relics.size():
		var relic: String = relics[relic_index]
		for i in team.size():
			var entry: Dictionary = team[i]
			var affected := true
			var p := run.relic_power(relic)  # rarity × growth while held
			var endless_antes := maxi(run.act - RunState.ACTS, 0)
			match relic:
				"abyss_crown":  # endless: +6 % attack and health per endless ante
					var crown := minf(0.06 * endless_antes * p, 0.6)  # owner 07.12.: capped at +60 %
					_add_pct(entry, crown, crown)
				"eternal_engine":  # endless: attack ×1.08 per endless ante
					if endless_antes > 0:
						_add_pct(entry, minf((pow(1.08, endless_antes) - 1.0) * p, 1.5), 0.0)  # at most ×2.5
				"void_ward":  # endless: battle start shield 5 % of health per endless ante (at most 50 %)
					var share := minf(0.05 * endless_antes * p, 0.5)
					if share > 0.0:
						var ward := _ability("battle_start", "self", "gain_shield_pct", int(round(share * 100.0)))
						ward["no_echo"] = true  # the cap is the promise: echoes do not add more
						entry["abilities"].append(ward)
				# Abyss relics (owner 06.12.: at least 10, 3 to choose): grow per endless ante, capped.
				"abyss_maw":  # battle start: every enemy loses 3 % health per endless ante (at most 30 %)
					affected = i == 0 and endless_antes > 0
					if affected:
						var maw := _ability("battle_start", "all_enemies", "damage_pct", int(round(minf(3.0 * endless_antes * p, 30.0))))
						maw["no_echo"] = true
						entry["abilities"].append(maw)
				"abyss_veil":  # every figure takes 3 % less damage per endless ante (at most 30 %)
					affected = endless_antes > 0
					entry["damage_taken"] = maxf(float(entry.get("damage_taken", 1.0)) * (1.0 - minf(0.03 * endless_antes * p, 0.3)), Items.GUARD_FLOOR)
				"abyss_choir":  # abilities ×1.05 per endless ante (at most ×1.5)
					affected = endless_antes > 0
					entry["ability_mult"] = float(entry.get("ability_mult", 1.0)) * (1.0 + minf(0.05 * endless_antes * p, 0.5))
				"abyss_pyre":
					affected = "wands" in entry["suits"] and endless_antes > 0 and _applies(entry, "apply_burn")
				"abyss_moon":
					affected = "swords" in entry["suits"] and endless_antes > 0 and _applies(entry, "apply_bleed")
				"abyss_spring":  # cup figures heal 1 % per endless ante every turn (at most 8 %)
					affected = "cups" in entry["suits"] and endless_antes > 0
					if affected:
						entry["abilities"].append(_ability("turn_start", "self", "heal_pct", int(round(minf(endless_antes * p, 8.0)))))
				"abyss_hoard":
					affected = false
				"abyss_reaper":  # after an attack: an enemy below 2 % per endless ante (at most 20 %) dies
					affected = endless_antes > 0
					if affected:
						entry["abilities"].append(_ability("on_attack", "attack_target", "execute_below", minf(0.02 * endless_antes * p, 0.2)))
				"war_chest":
					affected = "coins" in entry["suits"]
					if affected:
						entry["bonus_attack"] += 1
						entry["bonus_health"] += 1
						_add_pct(entry, 0.15 * p, 0.15 * p)  # owner 06.12.: was 20 %
				"blood_chalice":  # cup figures heal 4 % of their health every turn
					affected = "cups" in entry["suits"]
					if affected:
						entry["abilities"].append(_ability("turn_start", "self", "heal_pct", int(round(4.0 * p))))
				"vanguard_banner":
					affected = i == 0
					if affected:
						_add_pct(entry, 0.5 * p, 0.0)
				"death_bell":  # only the rearmost figure grows: +20 % attack per ally death
					affected = i == team.size() - 1
					if affected:
						entry["abilities"].append(_ability("on_ally_death", "self", "gain_attack_pct", int(round(20.0 * p))))
				"royal_court":
					affected = royals > 0
					entry["bonus_health"] += royals
					_add_pct(entry, 0.0, 0.05 * royals * p)
				"eternal_ember":
					affected = "wands" in entry["suits"] and _applies(entry, "apply_burn")
				"whetstone":
					affected = "swords" in entry["suits"] and _applies(entry, "apply_bleed")
				# Growing relics: +3 % per growth step (at most +60 %), flat +1 per step besides.
				"ember_collector":
					affected = "wands" in entry["suits"] and run.growth_steps(relic) > 0
					if affected:
						entry["bonus_attack"] += mini(run.growth_steps(relic), GROW_FLAT_CAP)
						_add_pct(entry, _grow_share(run, relic, p), 0.0)
				"bone_counter":
					affected = i == 0 and run.growth_steps(relic) > 0
					if affected:
						entry["bonus_attack"] += mini(run.growth_steps(relic), GROW_FLAT_CAP)
						entry["bonus_health"] += mini(run.growth_steps(relic), GROW_FLAT_CAP)
						_add_pct(entry, _grow_share(run, relic, p), _grow_share(run, relic, p))
				"book_of_dead":
					affected = run.growth_steps(relic) > 0
					entry["bonus_attack"] += mini(run.growth_steps(relic), GROW_FLAT_CAP)
					_add_pct(entry, _grow_share(run, relic, p), 0.0)
				"wellspring":
					affected = "cups" in entry["suits"] and run.growth_steps(relic) > 0
					if affected:
						entry["bonus_health"] += mini(run.growth_steps(relic), GROW_FLAT_CAP)
						_add_pct(entry, 0.0, _grow_share(run, relic, p))
				"misers_purse":
					affected = run.growth_steps(relic) > 0
					entry["bonus_health"] += mini(run.growth_steps(relic), MISERS_PURSE_FLAT)
					_add_pct(entry, 0.0, _grow_share(run, relic, p, MISERS_PURSE_CAP))
				"soul_lantern":  # fusions grow with every 2 souls spent: +4 % per step (at most +40 %)
					var steps := run.growth_steps(relic)
					affected = steps > 0 and Fusion.stage_of(entry.get("figure", {})) > 0
					if affected:
						entry["bonus_attack"] += mini(steps, RunState.SOUL_LANTERN_CAP)
						entry["bonus_health"] += mini(steps, RunState.SOUL_LANTERN_CAP)
						var share := minf(0.04 * steps, 0.4) * p
						_add_pct(entry, share, share)
				"pages_banner":  # pages +15 % attack per page in the team
					affected = entry["def"]["rank"] == "page"
					if affected:
						_add_pct(entry, 0.15 * pages * p, 0.0)
				"halo":
					affected = entry.get("figure", {}).has("blessing2")
				"blood_seal":
					affected = "swords" in entry["suits"] and _applies(entry, "apply_bleed")
				# Chain relics: abilities that answer other abilities.
				"fuse_cord":  # an ally applies burn: this figure +5 % attack
					entry["abilities"].append(_ability("on_ally_burn", "self", "gain_attack_pct", int(round(5.0 * p))))
				"blood_rite":  # an ally applies bleed: the front enemy loses 3 % of its health
					var rite := _ability("on_ally_bleed", "front_enemy", "damage_pct", int(round(3.0 * p)))
					rite["once_per_event"] = "blood_rite_%d" % relic_index  # owner 07.12.: once per bleed and per rite (the mirror copy counts again)
					entry["abilities"].append(rite)
				"spring_choir":  # an ally is healed: this figure shield 3 % of its health
					entry["abilities"].append(_ability("on_ally_heal", "self", "gain_shield_pct", int(round(3.0 * p))))
				# Big factors: added up (not multiplied) and capped with everything else.
				"fools_mask":  # the front figure hits twice as hard, with half its health
					affected = i == 0
					if affected:
						_add_pct(entry, 1.0 * p, 0.0)
						entry["bonus_health"] -= (int(entry["def"]["health"]) + int(entry["bonus_health"])) / 2
				"empty_throne":  # rule breaker: +30 % attack and health per empty team place (at most 3)
					affected = empty_places > 0
					_add_pct(entry, 0.3 * empty_places * p, 0.3 * empty_places * p)
				"crown_jewel":  # +15 % damage per relic owned (itself included)
					_add_pct(entry, CROWN_JEWEL_STEP * run.relics.size() * p, 0.0)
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
	# Flat stacks plus a share (+30 % × relic power) so they keep mattering late.
	if "eternal_ember" in run.effective_relics():
		bonus["burn"] = {"wands": 1, "wands_pct": 0.3 * run.relic_power("eternal_ember")}
	if "whetstone" in run.effective_relics():
		bonus["bleed"] = {"swords": 2, "swords_pct": 0.3 * run.relic_power("whetstone")}
	var endless_antes := maxi(run.act - RunState.ACTS, 0)
	if endless_antes > 0:  # Schwarzes Feuer / Blutmond: +1 per endless ante (at most 8)
		for pair in [["abyss_pyre", "burn", "wands"], ["abyss_moon", "bleed", "swords"]]:
			if pair[0] in run.effective_relics():
				var extra: Dictionary = bonus.get(pair[1], {})
				extra[pair[2]] = int(extra.get(pair[2], 0)) + mini(roundi(endless_antes * run.relic_power(pair[0])), 8)
				bonus[pair[1]] = extra
	if "blood_seal" in run.effective_relics() and run.growth_steps("blood_seal") > 0:
		var rule: Dictionary = bonus.get("bleed", {})
		rule["swords"] = int(rule.get("swords", 0)) + run.growth_steps("blood_seal")
		bonus["bleed"] = rule
	return bonus


## Extra gold after a won battle: relics, pacts and equipment drawbacks.
static func gold_after_win(run: RunState) -> int:
	var extra := 2 if "beggars_bowl" in run.effective_relics() else 0
	if run.salvo and int(salvo_classes(run).get("merchant", 0)) >= 2:  # Händler 2
		extra += 2
	if "abyss_hoard" in run.effective_relics():  # +1 gold per endless ante (at most 8)
		extra += mini(roundi(maxi(run.act - RunState.ACTS, 0) * run.relic_power("abyss_hoard")), 8)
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
	# Object abilities keep their value on every level and ignore "ability ×".
	return {"trigger": trigger, "target": target, "effect": effect, "values": [value, value, value], "gear": true}


## Salven-Prototyp: distinct row figures per class.
static func salvo_classes(run: RunState) -> Dictionary:
	var defs: Array = []
	for figure in run.row:
		if figure != null and run.db.figures.has(figure["def_id"]):
			defs.append(run.db.figures[figure["def_id"]])
	return BattleSimulator.count_classes(defs)



## Salven-Prototyp: team-wide salvo modifiers (relics, pacts; SalvoItems) and
## what figures read from the run (figures sold for the Ertrunkene Braut).
static func salvo_mods(run: RunState) -> Dictionary:
	return SalvoItems.mods(run)
