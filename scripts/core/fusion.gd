class_name Fusion
extends RefCounted
## Fusion rules (pure data helpers, no UI).
##
## A fused figure in the row: {"uid", "def_id" (main figure), "xp",
##   "fusion": {"parts": [def ids], "suits": [suit per part],
##              "abilities": [def ids whose ability is kept], "attack", "health"}}
## Fusion stage = parts - 1 (F1 = 2 figures ... F3 = 4). On F3 the master
## ability of the suit combination joins. Secret recipes turn a specific pair
## into a handmade figure ({"def_id": recipe, "recipe_parts": [a, b]}), which
## cannot be fused any further.


## What a row figure brings into a fusion.
static func parts_of(run: RunState, figure: Dictionary) -> Dictionary:
	if figure.has("fusion"):
		var data: Dictionary = figure["fusion"].duplicate(true)
		data["final"] = false
		if not data.has("ability_levels"):  # fusions from older saves: their current level
			var levels := {}
			for id in data["abilities"]:
				levels[id] = run.figure_level(figure)
			data["ability_levels"] = levels
		return data
	var definition: Dictionary = run.db.figures[figure["def_id"]]
	return {
		"parts": [figure["def_id"]],
		"suits": [run.figure_suit(figure)],
		"abilities": [figure["def_id"]] if definition.has("ability") else [],
		# Each kept ability keeps the level its figure had (Funkenträger III stays III).
		"ability_levels": {figure["def_id"]: run.figure_level(figure)},
		"attack": int(definition["attack"]),
		"health": int(definition["health"]),
		"final": definition.get("final", false),
	}


static func stage_of(figure: Dictionary) -> int:
	if figure.has("fusion"):
		return figure["fusion"]["parts"].size() - 1
	return 0


## The recipe result for two plain figures, or "".
static func recipe_for(db: ContentDb, a: String, b: String) -> String:
	for recipe in db.fusion["recipes"]:
		var parts: Array = recipe["parts"]
		if (parts[0] == a and parts[1] == b) or (parts[0] == b and parts[1] == a):
			return recipe["result"]
	return ""


## Everything about a planned fusion; "reason" is "" when it is possible.
## Only fixed paths fuse (data/fusion.json "recipes"): two figures of a path
## become its intermediate form, the intermediate plus the third figure its
## final form. Keys: reason, recipe, stage (1 intermediate, 2 final), attack,
## health, cost, chain (the final form the path leads to).
static func preview(run: RunState, main_index: int, partner_index: int) -> Dictionary:
	var result := {"reason": ""}
	if main_index == partner_index or main_index < 0 or partner_index < 0 \
			or main_index >= run.row.size() or partner_index >= run.row.size() \
			or run.row[main_index] == null or run.row[partner_index] == null:
		result["reason"] = "pick"
		return result
	var main: Dictionary = run.row[main_index]
	var partner: Dictionary = run.row[partner_index]
	if main.has("fusion") or partner.has("fusion"):
		result["reason"] = "final"  # fusions from older saves stay as they are
		return result
	var recipe := recipe_for(run.db, String(main["def_id"]), String(partner["def_id"]))
	# A final form only fuses on to its ascended form (with the ace of its suit).
	for figure in [main, partner]:
		if run.db.figures[figure["def_id"]].get("ascended", false) \
				or (run.db.figures[figure["def_id"]].get("final", false) and recipe == ""):
			result["reason"] = "final"
			return result
	if recipe == "":
		result["reason"] = "no_path"
		return result
	var definition: Dictionary = run.db.figures[recipe]
	var costs: Array = run.db.fusion["altar_costs"]
	result["recipe"] = recipe
	result["stage"] = 3 if definition.get("ascended", false) else (2 if definition.get("final", false) else 1)
	result["cost"] = int(costs[mini(int(result["stage"]), costs.size() - 1)])
	result["attack"] = int(definition["attack"])
	result["health"] = int(definition["health"])
	result["chain"] = chain_of(run.db, recipe)
	result["candidates"] = []
	result["keep"] = 0
	result["master"] = ""
	result["parts"] = [main["def_id"], partner["def_id"]]
	result["suits"] = [definition["suit"]]
	return result


## The final form a recipe result belongs to (itself when it is final).
static func chain_of(db: ContentDb, result_id: String) -> String:
	for recipe in db.fusion["recipes"]:
		if recipe["result"] == result_id:
			return String(recipe.get("chain", result_id))
	return result_id


## Wegweiser: the row figure that def_id continues a fusion path with, or "".
static func path_partner(db: ContentDb, row_ids: Array, def_id: String) -> String:
	for recipe in db.fusion["recipes"]:
		var parts: Array = recipe["parts"]
		if def_id == parts[0] and parts[1] in row_ids:
			return String(parts[1])
		if def_id == parts[1] and parts[0] in row_ids:
			return String(parts[0])
	return ""


## Every figure that would continue a fusion path with the row.
static func path_partners(db: ContentDb, row_ids: Array) -> Array:
	var out: Array = []
	for recipe in db.fusion["recipes"]:
		var parts: Array = recipe["parts"]
		for k in 2:
			var other := String(parts[1 - k])
			if String(parts[k]) in row_ids and not other in out and not other in row_ids:
				out.append(other)
	return out


## The fusion paths: [{"end", "steps": [[a, b, intermediate], [intermediate, c, end]]}].
static func chains(db: ContentDb) -> Array:
	var out: Array = []
	for end in db.fusion.get("chains", []):
		var steps: Array = []
		for recipe in db.fusion["recipes"]:
			if String(recipe.get("chain", "")) == end:
				steps.append([recipe["parts"][0], recipe["parts"][1], recipe["result"]])
		out.append({"end": end, "steps": steps})
	return out


## Master ability of a suit combination: a suit present 3+ times counts pure,
## otherwise the two most frequent suits (ties: the earlier fused one).
static func master_for(db: ContentDb, suits: Array) -> Dictionary:
	var counts := {}
	var order: Array = []
	for suit in suits:
		if not counts.has(suit):
			order.append(suit)
		counts[suit] = counts.get(suit, 0) + 1
	var first := order.duplicate()
	order.sort_custom(func(x: String, y: String) -> bool:
		if counts[x] != counts[y]:
			return counts[x] > counts[y]
		return first.find(x) < first.find(y))
	var pair: Array = [order[0], order[0]]
	if counts[order[0]] < 3 and order.size() > 1:
		pair = [order[0], order[1]]
	for master in db.fusion["masters"]:
		var suits_of: Array = master["suits"]
		if (suits_of[0] == pair[0] and suits_of[1] == pair[1]) or (suits_of[0] == pair[1] and suits_of[1] == pair[0]):
			return master
	return {}


static func master_by_id(db: ContentDb, id: String) -> Dictionary:
	for master in db.fusion["masters"]:
		if master["id"] == id:
			return master
	return {}


## The built definition a fused figure fights with (and is shown as).
static func definition(db: ContentDb, figure: Dictionary) -> Dictionary:
	var data: Dictionary = figure["fusion"]
	var main: Dictionary = db.figures[figure["def_id"]]
	var stage: int = data["parts"].size() - 1
	var master := master_for(db, data["suits"]) if stage >= 3 else {}
	# Name: first part from the (latest) partner, second from the main figure,
	# e.g. Henker + Bluttrinker -> "Blut-Henker".
	var partner: String = data.get("partner", data["parts"][1])
	return {
		"id": figure["def_id"], "rank": main["rank"], "suit": data["suits"][0],
		"attack": int(data["attack"]), "health": int(data["health"]),
		"fusion": {"stage": stage, "suits": data["suits"].duplicate(), "parts": data["parts"].duplicate(),
			"abilities": data["abilities"].duplicate(),
			"ability_levels": data.get("ability_levels", {}).duplicate(), "master": master.get("id", ""), "partner": partner,
			"part_ranks": data["parts"].map(func(id: String) -> String: return String(db.figures[id]["rank"]))},
		"fusion_name": TranslationServer.translate("NAME_STEM_" + partner.to_upper()) + "-"
			+ TranslationServer.translate("NAME_CORE_" + String(figure["def_id"]).to_upper()),
	}


## Abilities a fused figure fights with: the kept ones plus the master ability.
static func abilities(db: ContentDb, figure: Dictionary) -> Array:
	var result: Array = []
	var levels: Dictionary = figure["fusion"].get("ability_levels", {})
	for id in figure["fusion"]["abilities"]:
		var source: Dictionary = db.figures[id]
		var own: Array = []
		if source.has("ability"):
			own.append(source["ability"])
		own.append_array(source.get("extra_abilities", []))
		for ability in own:
			var copy: Dictionary = ability.duplicate(true)
			if levels.has(id):
				copy["level"] = int(levels[id])  # the level its figure brought along
			result.append(copy)
	var data: Dictionary = figure["fusion"]
	if data["parts"].size() - 1 >= 3:
		result.append_array(master_for(db, data["suits"]).get("abilities", []))
	return result


## Whether the fused figure's attacks pierce (master or a kept ace ability).
static func pierces(db: ContentDb, figure: Dictionary) -> bool:
	var data: Dictionary = figure["fusion"]
	for id in data["abilities"]:
		if db.figures[id].get("pierce", false):
			return true
	if data["parts"].size() - 1 >= 3:
		return master_for(db, data["suits"]).get("pierce", false)
	return false
