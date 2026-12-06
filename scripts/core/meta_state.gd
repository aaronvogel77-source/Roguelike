class_name MetaState
extends RefCounted
## Progress across runs: Seelenglut, unlocked content, vault upgrades,
## occultists, cosmetics, challenges and the grimoire's discoveries.
## Pure data; the UI saves it to user://meta.json.

const SAVE_PATH := "user://meta.json"
const DISCOVERY_KINDS := ["figures", "relics", "tarot", "pacts", "masters", "recipes", "enemies"]

var glut := 0
## Content found in vault chests, as "kind:id" (e.g. "relics:death_bell").
var unlocked: Array = []
## Stakes (owner 04.12.): the highest tier unlocked (one more after each win at
## the top tier), the chosen one, and the highest tier won per hero (its seal).
var stake_unlocked := 0
var stake_choice := 0
var stake_wins: Dictionary = {}
## Seelenglut per stake tier on a win, and once for the first win of a tier.
const STAKE_GLUT := 5
const STAKE_FIRST_WIN_GLUT := 20
var upgrades: Dictionary = {}  # id -> level
## Set backs won by the last pack (for the celebration), not saved.
var last_sets: Array = []
var occultists: Array = ["novice", "usurer"]  # heroes free from the start
## Hero quests: progress per quest stat (summed over runs, or the best single run).
var quest_progress: Dictionary = {}
var cosmetics: Array = ["back_tarot", "stage_vault", "aura_suits"]
## Worn cosmetics: {"back", "stage", "aura", "skins": {figure id: skin id}}.
var equipped: Dictionary = {"back": "back_tarot", "stage": "stage_vault", "aura": "aura_suits", "skins": {}}
var challenges: Array = []
var discovered: Dictionary = {}  # kind -> [ids]
var runs := 0
var wins := 0
## Local best value: the furthest ante reached (endless included).
var best_ante := 0


# --- Seelenglut ------------------------------------------------------------------

## Leftover souls -> Seelenglut: the first ones count fully, then half, then a
## quarter, with a cap per run (long runs must not pay endlessly).
## Glut cap of a run: 6 + 2 per reached ante (ante 3 = 12), at most 30.
## Seelenglut for winning a run (the way into endless mode) and per endless ante.
const WIN_GLUT := 30
const ENDLESS_GLUT_PER_ANTE := 5


static func glut_cap(reached_ante: int) -> int:
	return mini(6 + 2 * maxi(reached_ante, 1), 30)


static func glut_for_souls(db: ContentDb, souls: int, reached_ante: int = -1) -> int:
	var rules: Dictionary = db.meta["conversion"]
	var full := int(rules["full"])
	var half := int(rules["half"])
	var value := float(mini(souls, full))
	value += 0.5 * clampi(souls - full, 0, half)
	value += float(rules["rest_share"]) * maxi(souls - full - half, 0)
	var cap := int(rules["cap"]) if reached_ante < 0 else glut_cap(reached_ante)
	return mini(int(floor(value)), cap)


## Ends a run: converts souls, checks challenges, counts the run.
## Returns {"glut", "occultists": [newly unlocked]}.
func finish_run(run: RunState) -> Dictionary:
	discover_from_run(run)
	var earned := glut_for_souls(run.db, run.souls, run.act)
	var new_stake := false
	if run.stage == RunState.Stage.WON:
		earned += WIN_GLUT + STAKE_GLUT * run.stake  # reaching the end (and endless mode) pays properly
		var hero_id := String(run.occultist.get("id", "novice"))
		if run.stake > int(stake_wins.get(hero_id, -1)):
			if not stake_wins.values().any(func(v) -> bool: return int(v) >= run.stake):
				earned += STAKE_FIRST_WIN_GLUT  # first win of this tier at all
			stake_wins[hero_id] = run.stake
		if run.stake >= stake_unlocked and stake_unlocked < RunState.MAX_STAKE:
			stake_unlocked = run.stake + 1
			stake_choice = stake_unlocked  # the next tier is ready to play
			new_stake = true
	run.flags["glut_paid"] = glut_for_souls(run.db, run.souls, run.act)  # the souls part, for the endless cap
	earned = _with_glut_gain(earned)
	glut += earned
	best_ante = maxi(best_ante, mini(run.act, RunState.ACTS) if run.stage == RunState.Stage.WON else run.act)
	runs += 1
	var won := run.stage == RunState.Stage.WON
	if won:
		wins += 1
	if run.act >= 2 or won:  # the act 1 boss fell
		_complete("beat_act1_boss")
	if won:
		_complete("win_run")
	_track_quests(run, won)
	var fresh: Array = []
	for entry in run.db.meta["occultists"]:
		if entry["id"] in occultists:
			continue
		var quest: Dictionary = entry.get("quest", {})
		var done: bool = entry.has("challenge") and entry["challenge"] in challenges
		if not quest.is_empty() and quest_value(String(quest["stat"])) >= int(quest["amount"]):
			done = true
		if done:
			occultists.append(entry["id"])
			fresh.append(entry["id"])
	return {"glut": earned, "occultists": fresh, "new_stake": stake_unlocked if new_stake else -1}


## Quest stats: "runs_won", "own_deaths", "fusion_f3", "wheel_jackpot" add up
## over all runs; "burn_in_run" and "heal_in_run" keep the best single run.
func _track_quests(run: RunState, won: bool) -> void:
	var stats := run.run_stats
	_add_quest("runs_won", 1 if won else 0)
	_add_quest("own_deaths", int(stats.get("deaths", 0)))
	_add_quest("fusion_f3", int(stats.get("fusion_f3", 0)))
	_add_quest("wheel_jackpot", int(stats.get("wheel_jackpot", 0)))
	quest_progress["burn_in_run"] = maxi(quest_value("burn_in_run"), int(stats.get("burn", 0)))
	quest_progress["heal_in_run"] = maxi(quest_value("heal_in_run"), int(stats.get("heal", 0)))


func _add_quest(stat: String, amount: int) -> void:
	quest_progress[stat] = quest_value(stat) + amount


func quest_value(stat: String) -> int:
	return int(quest_progress.get(stat, 0))


## The end of an endless run (the win was counted before): the souls left
## pay what the higher cap still allows; the furthest ante is kept.
func finish_endless(run: RunState) -> Dictionary:
	var paid := int(run.flags.get("glut_paid", 0))
	var souls_part := maxi(mini(glut_for_souls(run.db, run.souls, run.act), glut_cap(run.act)) - paid, 0)
	var earned := souls_part + ENDLESS_GLUT_PER_ANTE * maxi(run.act - RunState.ACTS, 0)  # every endless ante pays
	run.flags["glut_paid"] = paid + souls_part
	earned = _with_glut_gain(earned)
	glut += earned
	best_ante = maxi(best_ante, run.act)
	if run.act >= 10:
		_complete("reach_ante_10")
	return {"glut": earned, "occultists": [], "endless": true}


func _complete(challenge: String) -> void:
	if not challenge in challenges:
		challenges.append(challenge)


## Upgrade "glut_gain": +10 % Seelenglut per level.
const GLUT_GAIN_STEP := 0.1


func _with_glut_gain(earned: int) -> int:
	var level := int(upgrades.get("glut_gain", 0))
	return earned + (ceili(earned * GLUT_GAIN_STEP * level) if earned > 0 else 0)


# --- Locked content ----------------------------------------------------------------

func is_unlocked(kind: String, id: String) -> bool:
	return ("%s:%s" % [kind, id]) in unlocked


## Locked content for a new run (everything in the lock lists not yet found).
func locked_content(db: ContentDb) -> Dictionary:
	var result := {}
	var lists: Dictionary = db.meta["locked"]
	for kind in lists:
		result[kind] = lists[kind].filter(func(id: String) -> bool: return not is_unlocked(kind, id))
	return result


## Options for RunState.new_run.
func run_options(db: ContentDb, occultist: String) -> Dictionary:
	return {"occultist": occultist if occultist in occultists else "novice",
		"locked": locked_content(db), "upgrades": upgrades.duplicate(), "stake": clampi(stake_choice, 0, stake_unlocked)}


# --- Vault: chests, upgrades, occultists, cosmetics ---------------------------------

static func chest(db: ContentDb, id: String) -> Dictionary:
	for entry in db.meta["chests"]:
		if entry["id"] == id:
			return entry
	return {}


## Skin packs (owner 04.12.): every cosmetic that is not a default, by rarity.
const PACK_RARITIES := ["rare", "epic", "legendary"]


## Everything a pack can contain, as ["skins", cosmetic id] pairs.
static func chest_pool(db: ContentDb, _id: String = "") -> Array:
	var pool: Array = []
	for cosmetic in db.meta["cosmetics"]:
		if String(cosmetic.get("rarity", "")) in PACK_RARITIES:
			pool.append(["skins", cosmetic["id"]])
	return pool


## Collection sets: every pack skin of one suit wins that suit's set card back
## (rarity "set", never in a pack) and "set_glut" once.
static func set_skins(db: ContentDb, suit: String) -> Array:
	var ids: Array = []
	for c in db.meta["cosmetics"]:
		var figure: Dictionary = db.figures.get(String(c.get("figure", "")), {})
		if c["kind"] == "skin" and String(c.get("rarity", "")) in PACK_RARITIES and String(figure.get("suit", "")) == suit:
			ids.append(String(c["id"]))
	return ids


## Grants every set that is now complete; returns the set backs won.
func check_sets(db: ContentDb) -> Array:
	var won: Array = []
	for entry in db.meta["cosmetics"]:
		if String(entry.get("rarity", "")) != "set" or entry["id"] in cosmetics:
			continue
		var skins := set_skins(db, String(entry["set"]))
		if not skins.is_empty() and skins.all(func(id: String) -> bool: return id in cosmetics):
			cosmetics.append(entry["id"])
			glut += int(db.meta.get("set_glut", 0))
			won.append(entry["id"])
	return won


## Refund for a duplicate find of this cosmetic.
static func duplicate_refund(db: ContentDb, id: String) -> int:
	var refunds = db.meta.get("duplicate_refund", {})
	if refunds is Dictionary:
		return int(refunds.get(String(cosmetic(db, id).get("rarity", "rare")), 0))
	return int(refunds)


## The rarity of one pack draw by the pack's odds (rare, epic, legendary);
## a rarity without cosmetics falls back to the nearest one that has some.
static func _roll_rarity(db: ContentDb, odds: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for weight in odds:
		total += int(weight)
	var roll := rng.randi_range(1, maxi(total, 1))
	var index := 0
	for i in odds.size():
		roll -= int(odds[i])
		if roll <= 0:
			index = i
			break
	for step in [0, 1, -1, 2, -2]:  # an empty rarity gives the next one up first
		var at: int = index + step
		if at >= 0 and at < PACK_RARITIES.size() and not _of_rarity(db, PACK_RARITIES[at]).is_empty():
			return PACK_RARITIES[at]
	return ""


static func _of_rarity(db: ContentDb, rarity: String) -> Array:
	return db.meta["cosmetics"].filter(func(c: Dictionary) -> bool: return String(c.get("rarity", "")) == rarity) \
		.map(func(c: Dictionary) -> String: return String(c["id"]))


## Opens a skin pack: "size" draws by its rarity odds (never the same cosmetic
## twice in one pack), new finds are owned, duplicates give glut back by rarity.
## Returns [{"kind": "skins", "id", "new", "rarity", "refund"}] or [] when it cannot be afforded.
func open_chest(db: ContentDb, id: String, rng: RandomNumberGenerator) -> Array:
	var pack := chest(db, id)
	var price := int(pack.get("price", 0))
	if pack.is_empty() or chest_pool(db).is_empty() or glut < price:
		return []
	glut -= price
	var results: Array = []
	var taken: Array = []
	for i in int(pack.get("size", 1)):
		var rarity := _roll_rarity(db, pack.get("odds", [1]), rng)
		# All of that rarity already in this pack: the next rarity up, then down.
		var choices: Array = []
		var at := PACK_RARITIES.find(rarity)
		for step in [0, 1, -1, 2, -2]:
			if at + step < 0 or at + step >= PACK_RARITIES.size():
				continue
			choices = _of_rarity(db, PACK_RARITIES[at + step]).filter(func(c: String) -> bool: return not c in taken)
			if not choices.is_empty():
				break
		# Bad-luck protection: something new of that rarity comes first.
		var fresh_choices := choices.filter(func(c: String) -> bool: return not c in cosmetics)
		if not fresh_choices.is_empty():
			choices = fresh_choices
		if choices.is_empty():
			break
		var content_id: String = choices[rng.randi_range(0, choices.size() - 1)]
		taken.append(content_id)
		var fresh := not content_id in cosmetics
		var refund := 0
		if fresh:
			cosmetics.append(content_id)
		else:
			refund = duplicate_refund(db, content_id)
			glut += refund
		results.append({"kind": "skins", "id": content_id, "new": fresh,
			"rarity": String(cosmetic(db, content_id).get("rarity", rarity)), "refund": refund})
	last_sets = check_sets(db)
	return results


static func upgrade(db: ContentDb, id: String) -> Dictionary:
	for entry in db.meta["upgrades"]:
		if entry["id"] == id:
			return entry
	return {}


## Price of the next level, or -1 at the maximum.
func upgrade_price(db: ContentDb, id: String) -> int:
	var prices: Array = upgrade(db, id).get("prices", [])
	var level := int(upgrades.get(id, 0))
	return int(prices[level]) if level < prices.size() else -1


func buy_upgrade(db: ContentDb, id: String) -> bool:
	var price := upgrade_price(db, id)
	if price < 0 or glut < price:
		return false
	glut -= price
	upgrades[id] = int(upgrades.get(id, 0)) + 1
	return true


static func occultist(db: ContentDb, id: String) -> Dictionary:
	for entry in db.meta["occultists"]:
		if entry["id"] == id:
			return entry
	return {}


func buy_occultist(db: ContentDb, id: String) -> bool:
	var price := int(occultist(db, id).get("price", -1))
	if id in occultists or price < 0 or glut < price:
		return false
	glut -= price
	occultists.append(id)
	return true


static func cosmetic(db: ContentDb, id: String) -> Dictionary:
	for entry in db.meta["cosmetics"]:
		if entry["id"] == id:
			return entry
	return {}


func buy_cosmetic(db: ContentDb, id: String) -> bool:
	var price := int(cosmetic(db, id).get("price", -1))  # cosmetics come from packs now
	if id in cosmetics or price < 0 or glut < price:
		return false
	glut -= price
	cosmetics.append(id)
	return true


## Wears a cosmetic (a skin toggles on its figure).
func equip(db: ContentDb, id: String) -> bool:
	if not id in cosmetics:
		return false
	var entry := cosmetic(db, id)
	if entry["kind"] == "skin":
		var skins: Dictionary = equipped["skins"]
		if skins.get(entry["figure"], "") == id:
			skins.erase(entry["figure"])
		else:
			skins[entry["figure"]] = id
	else:
		equipped[entry["kind"]] = id
	return true


# --- Grimoire ----------------------------------------------------------------------

func discover(kind: String, id: String) -> void:
	if id == "":
		return
	if not discovered.has(kind):
		discovered[kind] = []
	if not id in discovered[kind]:
		discovered[kind].append(id)


func is_discovered(kind: String, id: String) -> bool:
	return id in discovered.get(kind, [])


## Collects everything the run has shown the player so far.
func discover_from_run(run: RunState) -> void:
	for figure in run.row:
		if figure == null:
			continue
		discover("figures", figure["def_id"])
		if run.db.figures[figure["def_id"]].get("recipe", false):
			discover("recipes", figure["def_id"])
		if figure.has("fusion"):
			for part in figure["fusion"]["parts"]:
				discover("figures", part)
			var definition := Fusion.definition(run.db, figure)
			discover("masters", definition["fusion"]["master"])
	for id in run.shop:
		discover("figures", id)
	for id in run.relics:
		discover("relics", id)
	for id in run.tarots:
		discover("tarot", id)
	for id in run.pacts:
		discover("pacts", id)
	for option in run.enemy_options:
		for unit in option.get("team", []):
			discover("enemies", unit["def_id"])


# --- Saving ------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"glut": glut, "unlocked": unlocked, "upgrades": upgrades, "occultists": occultists,
		"cosmetics": cosmetics, "equipped": equipped, "challenges": challenges, "discovered": discovered,
		"runs": runs, "wins": wins, "best_ante": best_ante, "quest_progress": quest_progress,
		"stake_unlocked": stake_unlocked, "stake_choice": stake_choice, "stake_wins": stake_wins}


static func from_dict(data: Dictionary) -> MetaState:
	var meta := MetaState.new()
	meta.glut = int(data.get("glut", 0))
	meta.unlocked = data.get("unlocked", []).duplicate()
	meta.upgrades = data.get("upgrades", {}).duplicate()
	for key in meta.upgrades:
		meta.upgrades[key] = int(meta.upgrades[key])
	meta.occultists = data.get("occultists", ["novice"]).duplicate()
	if not "usurer" in meta.occultists:
		meta.occultists.append("usurer")  # the Usurer is a starting hero now
	meta.quest_progress = data.get("quest_progress", {}).duplicate()
	meta.cosmetics = data.get("cosmetics", meta.cosmetics).duplicate()
	meta.equipped = data.get("equipped", meta.equipped).duplicate(true)
	meta.challenges = data.get("challenges", []).duplicate()
	meta.discovered = data.get("discovered", {}).duplicate(true)
	meta.runs = int(data.get("runs", 0))
	meta.wins = int(data.get("wins", 0))
	meta.best_ante = int(data.get("best_ante", 0))
	meta.stake_unlocked = int(data.get("stake_unlocked", 0))
	meta.stake_choice = int(data.get("stake_choice", 0))
	meta.stake_wins = data.get("stake_wins", {}).duplicate()
	return meta


static func load_saved(path: String = SAVE_PATH) -> MetaState:
	if not FileAccess.file_exists(path):
		return MetaState.new()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return from_dict(data) if data is Dictionary else MetaState.new()


func save(path: String = SAVE_PATH) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(to_dict()))
