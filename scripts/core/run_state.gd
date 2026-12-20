class_name RunState
extends RefCounted
## The complete state of one run plus every player action on it.
## Pure logic: no UI, fully serializable (save games in M7, undo in M3).
##
## Cycle: ENEMY_CHOICE → PLANNING (shop) → battle → REWARD → ENEMY_CHOICE ...
## A lost battle ends the run (LOST); beating the last boss wins it (WON).

enum Stage { ENEMY_CHOICE, PLANNING, REWARD, WON, LOST, EVENT }

const ACTS := 8  # antes (Balatro-like): small → big → boss each
## Antes in a row per region (A A B B A A B B ...).
const ANTES_PER_REGION := 2
const FIGHTS_PER_ACT := 3
const START_GOLD := 6
const START_SLOTS := 3
const MAX_SLOTS := 6
## Team places reachable through a crown choice.
const CROWN_MAX_SLOTS := 7
const CROWN_MAX_RELICS := 4
## Antes whose boss offers the crown choice.
const CROWN_ANTES := [4, 6]
## Shop price by rank (page, knight, queen, king).
const RANK_PRICES := {"page": 3, "knight": 4, "queen": 6, "king": 8, "legend": 10}
const SHOP_FIGURE_SLOTS := 3
const REROLL_BASE := 5
## Each further reroll in the same shop costs this much more (owner 06.12.: was 1).
const REROLL_STEP := 2
const BASE_INCOME := 3  # owner 06.12.: about a quarter less gold (was 4)
const GOLD_PER_INTEREST := 6  # owner 06.12.: was 5
const MAX_INTEREST := 5
const SHOP_PACK_SLOTS := 2
const MAX_RELICS := 3
## Equipment from packs waits in the stash until it is dragged onto a figure.
const MAX_STASH := 3
const MAX_TAROTS := 3
## What a tarot card is worth when sold (half of it) or counted on a figure.
const TAROT_VALUE := 4
const MAX_PACTS := 3
const BOSS_SOULS := 2
## Gold for a won boss fight (paid with the income, no extra screen).
const BOSS_GOLD := 5  # owner 06.12.: was 6
## Boss treasury: gold treasure and the soul fallback when the relic bar is full.
const TREASURE_GOLD := 12
const TREASURE_SOULS := 3
## Hard (difficulty 2) normal fights: a free loot pack, opened right after the win.
const LOOT_PACK_TYPES := ["equipment", "arcana"]
const DEATH_SOUL_CHANCE := 0.05
## Objects per figure (equipment, blessing, each Strength card).
## Object slots (equipment, blessing, Strength cards - any mix): 1 at the
## start, 2 from level 3, +1 per fusion stage, at most 3 (plus event bonuses).
## The hero's own object place (equipment, blessing, Strength): index for the object functions.
const HERO_SLOT := -2
const MAX_EXTRA_OBJECTS := 2
const KILL_SOUL_CHANCE := 0.125  # Soul Hunger pact (owner 06.12.: halved, at most 1 per fight)
## Negative events: what they take and give.
const NEGATIVE_EVENTS := ["tax_raid", "plague", "ambush", "curse_fog"]
const TAX_SHARE := 0.3
const PLAGUE_GOLD := 5
const PLAGUE_HEALTH := 2
const FOG_GOLD := 6
const FOG_CURSE := 2
const RAID_WIN_GOLD := 3
## Soul value of a sacrificed figure: rank value + level.
const RANK_SOUL_VALUE := {"page": 1, "knight": 2, "queen": 3, "king": 4, "legend": 5}
const REWARD_CHOICES := 3
const REWARD_SKIP_GOLD := 2
## Experience is counted in thirds: a duplicate gives 3 (= 1 XP), a win 1 (= 1/3 XP).
const XP_PER_DUPLICATE := 3
const XP_PER_WIN := 1
## Levels I-III; IV and V only in the endless antes (owner 29.11.).
## Owner 06.12.: slower levelling (was 0 / 9 / 18 / 30 / 45): II after 4 copies, III after 8.
const XP_FOR_LEVEL := [0, 12, 24, 39, 57]  # owner 06.12.: slower (4 / 8 / 13 / 19 copies; was 3 / 6 / 10 / 15)
const RANKS := ["page", "knight", "queen", "king"]
## Shop rank odds in percent (page, knight, queen, king) from the given act on.
## Rarer strong figures (owner 30.11.: rarer than the supervisor's proposal).
const RANK_ODDS := [
	[1, [92, 7, 1, 0]],
	[2, [80, 17, 3, 0]],
	[3, [70, 24, 5, 1]],
	[5, [60, 30, 8, 2]],
	[7, [54, 33, 10, 3]],
]

var db: ContentDb
var rng: RngStreams
var stage: Stage = Stage.ENEMY_CHOICE
## Region (tarot suit) of the current act; region_order holds one per act
## (shuffled per run; the guided first run always starts in the coins).
var region := "coins"
var region_order: Array = ["coins"]
var act := 1
var fight := 0  # 0 = small, 1 = big, 2 = boss
var gold := START_GOLD
## Battle row, front first. Each entry is null or {"uid", "def_id", "xp"} plus
## optional "equipment", "blessing", "bonus_attack", "bonus_health", "suit".
var row: Array = []
## Shop offers: figure ids, "" for a bought slot.
var shop: Array = []
## Shop packs: {"type", "size"} or {} once bought.
var packs: Array = []
## The pack being opened: {"pack", "items", "picks_left"} or {}.
var open_pack: Dictionary = {}
var relics: Array = []  # relic ids, max 3
## Growing relics: what each has counted so far this run (relic id -> amount).
## The bonus grows by one step per GROWTH[id]["per"] counted.
var relic_growth: Dictionary = {}
## Growing relics: which battle statistic (or run event) feeds each, and how
## much of it makes one step of growth.
const OVERKILL_PER := 6
const OVERKILL_MAX := 3
const GROWTH := {
	"ember_collector": {"stat": "burn", "per": 12},
	"bone_counter": {"stat": "kills", "per": 4},
	"book_of_dead": {"stat": "sold", "per": 1},
	"blood_seal": {"stat": "bleed", "per": 15},
	"wellspring": {"stat": "heal", "per": 10},
	"misers_purse": {"stat": "interest", "per": 4},
	"soul_lantern": {"stat": "souls_spent", "per": 2},
}
## Seelenlaterne: fusions grow at most this far.
const SOUL_LANTERN_CAP := 5
var stash: Array = []
## Rarity of each tarot card in hand (parallel to tarots): 0 common, 1 magic,
## 2 rare, 3 mythic (owner 30.11.: rare cards are worth more).
var tarot_ranks: Array = []
## Relics: {"id": {"rarity": 0-3, "since": ante}} - rolled when first counted;
## a relic grows +5 % for every ante it is held.
var relic_meta: Dictionary = {}
## Relic places (3; a crown choice can raise it to 4).
var relic_slots := MAX_RELICS
## Stake (Einsatz) of the run, 0-8 (owner 04.12.): every tier adds a rule, all
## lower tiers stay in force.
var stake := 0
const MAX_STAKE := 8
## Tier II: enemies get this much more health.
const STAKE_ENEMY_HEALTH := 1.1
## Crown choice after the bosses of antes 4 and 6: +1 team place (up to 7)
## or +1 relic place (up to 4). Open while true.
var crown_offer := false
## Endless: after each boss 1 of 3 lasting team blessings (owner 29.11.).
var blessing_offer: Array = []
var ante_blessings: Array = []
## After every boss: the wheel of fortune (bet gold or a figure, or pass).
var wheel_offer := false
## The last spin, for the view: {"kind", "segment", "gold", "row_index"}.
var wheel_result: Dictionary = {}
## Gold wheel: [segment, chance, payout factor]. Expected value just below 1,
## so it is a real gamble with a jackpot to hope for.
const WHEEL_GOLD := [["lose", 0.40, 0], ["back", 0.22, 1], ["double", 0.25, 2], ["triple", 0.10, 3], ["jackpot", 0.03, 6]]
## Figure wheel: lose it, it levels up, or it turns into its suit's ace.
const WHEEL_FIGURE := [["lose", 0.42], ["level", 0.53], ["legend", 0.05]]
const WHEEL_BETS := [3, 6, 10]
## Chance that a rolled event is the wheel of fortune instead.
const WHEEL_EVENT_CHANCE := 0.25
## Endless mode (after the final boss): antes beyond 8, each with an omen.
var endless := false
## The core "Summe × Mult" (owner 20.12.): trials, only the core figures in the shop.
var salvo := false
## Core shop: relics and Arkana on offer ({"kind": "relic"/"tarot", "id", "price"}).
var offers: Array = []
const OFFER_SLOTS := 2
const CORE_RELIC_SLOTS := 5
const CORE_RELIC_PRICE := 6
const CORE_ARKANA_PRICE := 3
var omen := ""
## Omens of the endless antes: known boss rules that hold for a whole ante.
const OMENS := ["gold_zero", "burning_floor", "melting_shields"]  # equipment items waiting for a figure, max MAX_STASH
var tarots: Array = []  # tarot ids, max 2
var pacts: Array = []  # pact ids, max 3
var souls := 0
## One-shot effects for the next shop (from skip marks): "mega_pack", "royal_shop".
var next_shop: Array = []
## Run-wide flags, e.g. "no_boss_rule" (fortune teller).
var flags: Dictionary = {}
## A fusion the player may do now: {"source": "altar|boss|candle|blood_moon",
## "left": fusions still allowed} or {} (see fuse()).
var fusion_offer: Dictionary = {}
## Boss treasury: three treasures to choose one from ({"kind": "relic|legend_pack|gold|souls", ...}) or [].
var treasure: Array = []
## Current event: {"id", "used": [options], "resolved", "result", ...offers} or {}.
var event: Dictionary = {}
var fights_since_event := 0
var reroll_count := 0
## Free rerolls left in this shop (skip mark "free_rerolls").
var free_rerolls := 0
var enemy_options: Array = []
## Bands are offered one after another (easy, then medium, then hard): the
## player takes the shown one or risks the next, never back.
var choice_step := 0
var chosen_enemy: Dictionary = {}
var rewards: Array = []
var next_uid := 1
var battles_won := 0
## Breakdown of the last payout, for the UI.
var last_income: Dictionary = {}
## Meta setup of this run: {"occultist", "locked", "upgrades"} (empty = all
## content open, novice rules - used by tests and the arena).
var meta_options: Dictionary = {}
var occultist: Dictionary = {}
## The hero of this run (an occultist with "hero" data): {"id", "xp", "talents"}.
## It fights in its own place in front of the row and is not a row figure.
var hero: Dictionary = {}
## Talents offered after a boss (ids); empty when there is no choice open.
var talent_offer: Array = []
## Run totals for hero quests: burn/heal applied, own figures lost, wheel jackpots, F3 fusions.
var run_stats: Dictionary = {}
## Hero experience needed for levels 1..5.
const HERO_XP := [0, 2, 5, 9, 14]
const TALENT_CHOICES := 3


static func new_run(content: ContentDb, seed_value: int, options: Dictionary = {}) -> RunState:
	var run := RunState.new()
	run._apply_meta(content, options)
	run.rng = RngStreams.new(seed_value)
	run.salvo = bool(options.get("salvo", false))
	var upgrades: Dictionary = options.get("upgrades", {})
	run.gold = int(run.occultist.get("start_gold", START_GOLD)) + int(upgrades.get("start_gold", 0))
	run.souls = int(upgrades.get("start_soul", 0))
	run.row.resize(int(run.occultist.get("slots", START_SLOTS)))
	run.stake = clampi(int(options.get("stake", 0)), 0, MAX_STAKE)
	if run.stake >= 8:  # VIII: only two relic places
		run.relic_slots = MAX_RELICS - 1
	var start_id := String(run.occultist.get("start", ""))
	var pages := run._figure_ids_of_rank("page")
	var random_id: String = pages[run.rng.stream("start").randi_range(0, pages.size() - 1)]
	run.row[0] = run._new_figure(random_id if start_id == "" or run.salvo else start_id)
	if int(upgrades.get("start_level", 0)) > 0:  # crypt upgrade: the first figure starts on level II
		run.row[0]["xp"] = mini(XP_FOR_LEVEL[1], run.xp_cap())
	var tarot_ids: Array = run.db.items.get("tarot", [])
	for i in mini(int(upgrades.get("start_tarot", 0)), MAX_TAROTS):  # crypt upgrade: tarot cards at the start
		if not tarot_ids.is_empty():
			run.add_tarot(String(tarot_ids[run.rng.stream("start_tarot").randi_range(0, tarot_ids.size() - 1)]))
	if run.occultist.has("hero"):
		run.hero = {"id": run.occultist["id"], "xp": 0, "talents": []}
	run.region_order = run._roll_region_order(options.get("coins_first", false))
	run.region = run.region_order[0]
	if run.salvo:
		run._core_start()
	run._roll_enemy_options()
	return run


## The core: relic places, and the hero's start rule (§10.5).
func _core_start() -> void:
	relic_slots = CORE_RELIC_SLOTS
	hero = {}  # the hero is a rule, not a figure
	tarots.clear()
	tarot_ranks.clear()
	# The old hero values and crypt upgrades do not act in the core (supervisor 20.12.).
	gold = START_GOLD
	row.resize(START_SLOTS)
	for i in range(1, row.size()):
		row[i] = null
	row[0]["xp"] = 0
	var id := String(occultist.get("id", ""))
	match id:
		"usurer":
			gold = 10
		"ember_mother":
			flags["family_levels"] = {"wands": 1}
		"tide_priestess":
			add_tarot(SalvoItems.ARKANA[rng.stream("start_tarot").randi_range(0, SalvoItems.ARKANA.size() - 1)])
	row.resize(mini(row.size(), core_max_slots()))
	_roll_shop()


## Places in the row: 6, the Ritterin 5, the Asket 3 (§10.5).
## The heroes whose rule is a hard place limit ("höchstens 3 Figuren",
## "nur 5 Plätze"): no relic or Arkana opens a place beyond it.
func core_hard_cap() -> bool:
	return String(occultist.get("id", "")) in ["forgemaster", "gravedigger"]


func core_max_slots() -> int:
	match String(occultist.get("id", "")):
		"forgemaster":
			return 5
		"gravedigger":
			return 3
	return MAX_SLOTS


## One region per block of two antes; the regions take turns in a shuffled
## order (A A B B A A B B with two regions).
func _roll_region_order(coins_first: bool) -> Array:
	var ids: Array = db.regions.keys()
	ids.sort()
	var stream := rng.stream("regions")
	for i in range(ids.size() - 1, 0, -1):
		var j := stream.randi_range(0, i)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	if coins_first and "coins" in ids:
		ids.erase("coins")
		ids.push_front("coins")
	var order: Array = []
	var block := 0
	while order.size() < ACTS:
		for k in ANTES_PER_REGION:
			order.append(ids[block % ids.size()])
		block += 1
	order.resize(ACTS)
	return order


## Region of the current act (after an act change).
func _enter_act_region() -> void:
	if act - 1 < region_order.size():
		region = region_order[act - 1]


## Occultist rules, locked content and upgrades from the vault.
func _apply_meta(content: ContentDb, options: Dictionary) -> void:
	meta_options = options.duplicate(true)
	occultist = {}
	var wanted := String(options.get("occultist", "novice"))
	for entry in content.meta.get("occultists", []):
		if entry["id"] == wanted:
			occultist = entry
	var upgrades: Dictionary = options.get("upgrades", {})
	if options.has("locked") or int(upgrades.get("pack_luck", 0)) > 0:
		db = content.for_run(options.get("locked", {}), int(upgrades.get("pack_luck", 0)))
	else:
		db = content


func upgrade_level(id: String) -> int:
	return int(meta_options.get("upgrades", {}).get(id, 0))


# --- Queries ---------------------------------------------------------------------

func slot_count() -> int:
	return row.size()


static func level_for_xp(xp: int) -> int:
	for level in range(XP_FOR_LEVEL.size(), 0, -1):
		if xp >= XP_FOR_LEVEL[level - 1]:
			return level
	return 1


## Highest figure level: III, in the endless antes V.
func max_level() -> int:
	return 5 if endless else 3


## Experience at the highest level (merges stop there).
func xp_cap() -> int:
	return XP_FOR_LEVEL[max_level() - 1]


## Experience a copy brings: in the core a second copy is level II, a third III.
func dup_xp() -> int:
	return XP_FOR_LEVEL[1] if salvo else XP_PER_DUPLICATE


func figure_level(figure: Dictionary) -> int:
	return level_for_xp(int(figure["xp"]))


## Rerolling the shop: 5 gold, +2 per reroll this visit (free while a skip
## mark's free rerolls last).
func reroll_price() -> int:
	if free_rerolls > 0:
		return 0
	var price := REROLL_BASE + REROLL_STEP * reroll_count + (1 if "golden_oath" in pacts else 0)
	if reroll_count == 0:  # vault upgrade: the first reroll of each shop is cheaper
		price -= upgrade_level("cheap_reroll")
	return price


## Objects on a figure: equipment, blessing and every Strength card.
func figure_objects(figure: Dictionary) -> int:
	return (1 if figure.has("equipment") else 0) + (1 if figure.has("blessing") else 0) + (1 if figure.has("blessing2") else 0) + int(figure.get("strength", 0))


func object_limit(figure: Dictionary) -> int:
	return slots_for(figure)


## Every figure has a weapon place and a blessing place (like the hero);
## level III and each fusion stage add an extra place for another tarot card.
static func slots_for(figure: Dictionary) -> int:
	return 2 + extra_slots(figure)


## The extra places (Strength cards): level III, fusion stages, hero bonus.
static func extra_slots(figure: Dictionary) -> int:
	var extra := (1 if level_for_xp(int(figure["xp"])) >= 3 else 0) + Fusion.stage_of(figure)
	return mini(extra, MAX_EXTRA_OBJECTS) + int(figure.get("extra_object_slots", 0)) + int(figure.get("world", 0))


static func objects_on(figure: Dictionary) -> int:
	return (1 if figure.has("equipment") else 0) + (1 if figure.has("blessing") else 0) + (1 if figure.has("blessing2") else 0) + int(figure.get("strength", 0))


## Whether a new object fits (replacing equipment/blessing does not count).
func can_add_object(figure: Dictionary, kind: String) -> bool:
	if kind == "equipment":
		return true  # its own place (a new one replaces the old)
	# Tarot cards (Star, Sun, Strength) use the blessing place and the extra places.
	var cards := (1 if figure.has("blessing") else 0) + int(figure.get("strength", 0))
	if kind == "blessing" and figure.has("blessing"):
		return true  # replaces the old blessing (or fills the halo's second place)
	return cards < 1 + extra_slots(figure)


## Tarot suit of a figure (the Wheel of Fortune can change it).
func figure_suit(figure: Dictionary) -> String:
	if figure.has("fusion") and not figure.has("suit"):
		return figure["fusion"]["suits"][0]
	return figure.get("suit", db.figures[figure["def_id"]]["suit"])


## Every suit a figure counts as (a fusion: all contained suits).
func figure_suits(figure: Dictionary) -> Array:
	if not figure.has("fusion"):
		return [figure_suit(figure)]
	var suits: Array = figure["fusion"]["suits"].duplicate()
	suits[0] = figure_suit(figure)
	return suits


## Duplicates can merge only into plain figures below the maximum level.
## Prägung: a duplicate on a level-III figure gives +1/+1 instead, at most this often.
const MAX_IMPRINT := 3


func can_merge_into(target: Dictionary, def_id: String) -> bool:
	# A fusion form levels with copies of any figure inside it.
	var same: bool = target["def_id"] == def_id or def_id in target.get("recipe_parts", [])
	return same and figure_level(target) < max_level()  # at the highest level there is nothing left to gain


func price_of(def_id: String) -> int:
	return RANK_PRICES[db.figures[def_id]["rank"]] + (1 if stake >= 7 else 0)  # VII: figures cost +1


## Half the rank price (rounded down; fusions and recipe figures: of every
## contained figure), plus 1 per level above 1 and per fusion stage, plus half
## the value of its equipment, blessing and Strength cards.
func sell_value(figure: Dictionary) -> int:
	var parts: Array = figure["fusion"]["parts"] if figure.has("fusion") else figure.get("recipe_parts", [figure["def_id"]])
	var total := 0
	for part in parts:
		total += RANK_PRICES[db.figures[part]["rank"]] / 2  # (the stake VII surcharge is not paid back)
	total += figure_level(figure) - 1 + Fusion.stage_of(figure)
	if figure.has("equipment"):
		total += Items.equipment_price(db, figure["equipment"]) / 2
	var cards := (1 if figure.has("blessing") else 0) + (1 if figure.has("blessing2") else 0) + int(figure.get("strength", 0))
	return total + cards * TAROT_VALUE / 2


func interest_cap() -> int:
	if salvo:  # the core: 5, +5 with the Geizbeutel or the Sammlerin
		return MAX_INTEREST + (5 if "misers_purse" in relics else 0) + (5 if String(occultist.get("id", "")) == "usurer" else 0)
	var cap := int(occultist.get("interest_cap", MAX_INTEREST))
	if cap > 0:
		cap += hero_talent_sum("interest_cap", "amount")  # coin suit bonus: +1 per coin figure in the row
		cap += suit_count("coins")
		cap += upgrade_level("interest_cap")  # crypt upgrade
	if "golden_oath" in pacts and cap > 0:  # owner 07.12.: +10, as the text says
		cap += 10
	if "return_pact" in pacts:
		cap = mini(cap, 3)
	if stake >= 3 and cap > 0:  # III: interest cap -1
		cap -= 1
	return cap


## Figures in the row that count as the given suit (fusions count all their suits).
func suit_count(suit: String) -> int:
	var count := 0
	for figure in row:
		if figure != null and suit in figure_suits(figure):
			count += 1
	return count


func interest() -> int:
	return mini(gold / GOLD_PER_INTEREST, interest_cap())


func is_boss_fight() -> bool:
	return fight == 2


func can_place(def_id: String, row_index: int) -> bool:
	if row_index < 0 or row_index >= row.size():
		return false
	var target: Variant = row[row_index]
	# Merging is only possible below the maximum level.
	return target == null or can_merge_into(target, def_id)


## Battle entries for the simulator, front first, with all run modifiers.
func player_battle_team() -> Array:
	return TeamBuilder.player_team(self)


## The team that actually fights: the hero in its own place at the front,
## then the row.
func fighting_team() -> Array:
	return TeamBuilder.player_team(self, true)


func enemy_battle_team() -> Array:
	var tougher := stake >= 2  # II: enemies +10 % health
	return chosen_enemy.get("team", []).map(func(u: Dictionary) -> Dictionary:
		var entry := {"def": EnemyGenerator.unit_def(db, u), "level": u["level"]}
		if tougher:
			entry["health_multipliers"] = [STAKE_ENEMY_HEALTH]
		return entry)


# --- Actions (each returns true on success) ---------------------------------------

## Turns down the shown band for the next, stronger one (there is no way back).
func risk_next_band() -> bool:
	if stage != Stage.ENEMY_CHOICE or choice_step >= enemy_options.size() - 1:
		return false
	choice_step += 1
	return true


func choose_enemy(index: int) -> bool:
	if stage != Stage.ENEMY_CHOICE or index < 0 or index >= enemy_options.size():
		return false
	chosen_enemy = enemy_options[index].duplicate(true)
	# The fortune teller can cancel the next boss rule.
	if chosen_enemy.get("kind", "") == "boss" and flags.get("no_boss_rule", false):
		chosen_enemy["rule"] = ""
		chosen_enemy["rules"] = []  # Salven-Prototyp: the trial's boss rules too
		flags.erase("no_boss_rule")
	stage = Stage.PLANNING
	reroll_count = 0
	_roll_shop()
	return true


## Buys a shop figure into a row slot: an empty slot places it, a slot with
## the same figure merges it (+1 XP).
func buy(shop_index: int, row_index: int) -> bool:
	if stage != Stage.PLANNING or shop_index < 0 or shop_index >= shop.size():
		return false
	var def_id: String = shop[shop_index]
	if def_id == "" or gold < price_of(def_id) or not can_place(def_id, row_index):
		return false
	gold -= price_of(def_id)
	shop[shop_index] = ""
	_place(def_id, row_index)
	return true


## Souls leave the purse (the Seelenlaterne counts them).
func _spend_souls(amount: int) -> void:
	souls -= amount
	_grow("souls_spent", amount)


## Feeds every owned growing relic that counts this statistic.
func _grow(stat: String, amount: int) -> void:
	if amount <= 0:
		return
	for id in relics:
		if GROWTH.has(id) and GROWTH[id]["stat"] == stat:
			relic_growth[id] = int(relic_growth.get(id, 0)) + amount


## Growth steps a growing relic has reached (0 for other relics).
func growth_steps(relic_id: String) -> int:
	if not GROWTH.has(relic_id):
		return 0
	return int(relic_growth.get(relic_id, 0)) / int(GROWTH[relic_id]["per"])


func growth_steps_all() -> Dictionary:
	var result := {}
	for id in relics:
		if GROWTH.has(id):
			result[id] = growth_steps(id)
	return result


## Selling works while planning and on the reward screen (to make room).
func sell(row_index: int) -> bool:
	if stage not in [Stage.PLANNING, Stage.REWARD, Stage.EVENT] or row_index < 0 or row_index >= row.size() or row[row_index] == null:
		return false
	var figure: Dictionary = row[row_index]
	if figure.has("equipment") and stash.size() < MAX_STASH:  # owner 06.12.: equipment comes off by itself
		stash.append(figure["equipment"])
		figure.erase("equipment")
	gold += sell_value(figure)
	row[row_index] = null
	_grow("sold", 1)
	run_stats["sold"] = int(run_stats.get("sold", 0)) + 1  # Ertrunkene Braut
	return true


## What selling a row figure brings: worn equipment goes to the stash first
## (when there is room), so it is not part of the price then.
func sell_price(row_index: int) -> int:
	var figure: Dictionary = row[row_index]
	if figure.has("equipment") and stash.size() < MAX_STASH:
		var bare := figure.duplicate()
		bare.erase("equipment")
		return sell_value(bare)
	return sell_value(figure)


## Whether figures may be moved now: while planning, on rewards and during
## events - except events that take a figure by its place (the grave robber
## keeps the rearmost one), where moving would dodge the price.
func can_rearrange() -> bool:
	if stage in [Stage.PLANNING, Stage.REWARD]:
		return true
	return stage == Stage.EVENT and event.get("id", "") not in ["grave_robber"] and not event.get("resolved", false)


## Moves a figure. Onto an equal figure below max level it merges (the moved
## copy's experience plus one duplicate); onto another figure the two swap.
func move(from_index: int, to_index: int) -> bool:
	if not can_rearrange() or from_index == to_index:
		return false
	if from_index < 0 or to_index < 0 or from_index >= row.size() or to_index >= row.size():
		return false
	if row[from_index] == null:
		return false
	var target: Variant = row[to_index]
	var moving_plain: bool = not row[from_index].has("fusion") and not row[from_index].has("recipe_parts")
	if target != null and moving_plain and can_merge_into(target, row[from_index]["def_id"]):
		var combined := int(target["xp"]) + int(row[from_index]["xp"]) + dup_xp()
		target["xp"] = mini(combined, xp_cap())
		if int(row[from_index].get("grown_attack", 0)) > 0:  # Grabräuber: the growth stays
			target["grown_attack"] = int(target.get("grown_attack", 0)) + int(row[from_index]["grown_attack"])
		if float(row[from_index].get("grown_mult", 0.0)) > 0.0:
			target["grown_mult"] = float(target.get("grown_mult", 0.0)) + float(row[from_index]["grown_mult"])
		if row[from_index].has("equipment") and stash.size() < MAX_STASH:  # not lost in the merge
			stash.append(row[from_index]["equipment"])
		row[from_index] = null
		return true
	var moving: Variant = row[from_index]
	row[from_index] = row[to_index]
	row[to_index] = moving
	return true


## Inserts a figure between two others: it ends up directly behind the figure
## at after_index (-1 = at the very front); the figures in between shift.
func insert_between(from_index: int, after_index: int) -> bool:
	if not can_rearrange() or from_index < 0 or from_index >= row.size() or row[from_index] == null:
		return false
	if after_index < -1 or after_index >= row.size():
		return false
	var target := after_index + 1
	if target == from_index or target == from_index + 1:
		return false  # already there
	var moving: Variant = row[from_index]
	var order := row.duplicate()
	order.remove_at(from_index)
	if from_index < target:
		target -= 1
	order.insert(target, moving)
	row = order
	return true


## Rerolls the figure offers only; packs stay until the next shop.
func reroll() -> bool:
	if stage != Stage.PLANNING or gold < reroll_price():
		return false
	if free_rerolls > 0:
		free_rerolls -= 1
	else:
		gold -= reroll_price()
		reroll_count += 1
	shop.clear()
	for i in SHOP_FIGURE_SLOTS:
		shop.append(_random_figure_id(rng.stream("shop")))
	if salvo:  # the core rerolls the relics and Arkana too
		_roll_offers()
		return true
	_offer_path_partner()  # Wegweiser: rerolls can bring a fusion partner too
	return true


# --- Souls, pacts, skipping ---------------------------------------------------------

## Souls from a won battle: 10 % per fallen own figure, Soul Hunger 25 % per kill.
func _collect_souls(result: Dictionary) -> void:
	var stream := rng.stream("souls")
	var gained := 0
	var hunger := 0  # Soul Hunger: at most 1 soul per fight
	for event in result.get("events", []):
		if event["type"] == "harvest":  # unique "Soul Harvest": chance per kill
			if stream.randf() < float(event["chance"]):
				gained += 1
			continue
		if event["type"] != "removed":
			continue
		if event["side"] == BattleSimulator.PLAYER and stream.randf() < DEATH_SOUL_CHANCE:
			gained += 1
		elif event["side"] == BattleSimulator.ENEMY and "soul_hunger" in pacts and hunger < 1 and stream.randf() < KILL_SOUL_CHANCE:
			gained += 1
			hunger += 1
	souls += gained
	last_income["souls"] = gained


func soul_pack_price() -> int:
	return int(db.items["packs"]["soul_pack"]["price_souls"]) + (1 if "soul_hunger" in pacts else 0)


## Seelen-Pack: pacts you do not own yet, pick one.
func buy_soul_pack() -> bool:
	if stage != Stage.PLANNING or not open_pack.is_empty() or souls < soul_pack_price() or pacts.size() >= MAX_PACTS:
		return false
	_spend_souls(soul_pack_price())
	open_pacts(int(db.items["packs"]["soul_pack"]["choices"]))
	return true


func open_pacts(count: int) -> void:
	var pool: Array = db.items["pacts"].filter(func(id: String) -> bool: return not id in pacts)
	var items: Array = []
	var stream := rng.stream("pact_contents")
	for i in mini(count, pool.size()):
		var index := stream.randi_range(0, pool.size() - 1)
		items.append({"kind": "pact", "id": pool[index]})
		pool.remove_at(index)
	open_pack = {"pack": {"type": "soul", "size": "normal"}, "items": items, "picks_left": 1}


## Gives a pact back (soul trader): +2 souls.
func return_pact(index: int) -> bool:
	if index < 0 or index >= pacts.size():
		return false
	pacts.remove_at(index)
	souls += 2
	return true


## Skips a normal fight for its mark (no gold, no experience, no event).
func skip_fight() -> bool:
	if stage != Stage.ENEMY_CHOICE or is_boss_fight() or enemy_options.is_empty():
		return false
	match enemy_options[0].get("skip_mark", ""):
		"souls":
			souls += 2
		"experience":
			for figure in row:
				if figure != null:
					figure["xp"] = mini(int(figure["xp"]) + XP_PER_DUPLICATE, xp_cap())
		"mega_pack", "royal_shop", "free_rerolls":
			next_shop.append(enemy_options[0]["skip_mark"])
	_advance_fight()
	_next_enemy_choice()
	return true


## Skips an act boss by sacrificing a figure (no slot, no souls).
## The last boss of the run cannot be skipped.
func can_skip_boss() -> bool:
	if salvo:
		return false  # the core: a boss and its rule cannot be skipped
	return stage == Stage.PLANNING and is_boss_fight() and act < ACTS


func skip_boss(sacrifice_index: int) -> bool:
	if not can_skip_boss() or sacrifice_index < 0 or sacrifice_index >= row.size() or row[sacrifice_index] == null:
		return false
	row[sacrifice_index] = null
	_advance_fight()
	_next_enemy_choice()
	return true


func _advance_fight() -> void:
	fight += 1
	if fight >= FIGHTS_PER_ACT:
		fight = 0
		act += 1
		_enter_act_region()


func _next_enemy_choice() -> void:
	stage = Stage.ENEMY_CHOICE
	_roll_enemy_options()
	if is_boss_fight() and enemy_options.size() == 1:
		choose_enemy(0)


# --- Events ------------------------------------------------------------------------

## After a won battle: ~40 % chance, guaranteed after 3 battles without one.
func _roll_event() -> bool:
	var rules: Dictionary = db.items["events"]
	fights_since_event += 1
	if _roll_negative_event(rules):
		return true
	# Events stay special: at most one per act, 50 % chance after a fight.
	if int(flags.get("event_act", 0)) == act:
		return false
	var stream := rng.stream("events")
	if stream.randf() >= float(rules["chance"]):
		return false
	flags["event_act"] = act
	fights_since_event = 0
	# The wheel of fortune now and then takes an event's place (not after the last boss).
	if stream.randf() < WHEEL_EVENT_CHANCE and (act <= ACTS or endless):
		wheel_offer = true
		return false
	# The secret Blood Moon replaces an event now and then.
	if stream.randf() < float(db.fusion["blood_moon_chance"]):
		start_event("blood_moon")
		return true
	# Weighted pick; the sacrificial altar (pacts) comes half as often.
	var ids: Array = rules["ids"]
	var weights: Dictionary = rules.get("weights", {})
	var total := 0.0
	for id in ids:
		total += float(weights.get(id, 1.0))
	var roll := stream.randf() * total
	var picked: String = ids[ids.size() - 1]
	for id in ids:
		roll -= float(weights.get(id, 1.0))
		if roll < 0.0:
			picked = id
			break
	start_event(picked)
	return true


## Negative events are rare (about one run in three), at most one per run and
## never right before a boss fight; each one has a way out that costs something.
func _roll_negative_event(rules: Dictionary) -> bool:
	if flags.get("negative_event", false) or is_boss_fight():
		return false
	var ids: Array = rules.get("negative_ids", [])
	var stream := rng.stream("negative_events")
	var bad_chance := float(rules.get("negative_chance", 0.0)) * (2.0 if stake >= 4 else 1.0)  # IV: bad events twice as often
	if ids.is_empty() or stream.randf() >= bad_chance:
		return false
	flags["negative_event"] = true
	start_event(ids[stream.randi_range(0, ids.size() - 1)])
	return true


func is_negative_event() -> bool:
	return String(event.get("id", "")) in NEGATIVE_EVENTS


## Starts an event (also used by tests and the debug menu).
func start_event(id: String) -> void:
	var stream := rng.stream("events")
	event = {"id": id, "used": [], "resolved": false, "result": ""}
	match id:
		"black_market":
			var relic_pool: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
				func(r: String) -> bool: return not r in relics)
			event["relic"] = relic_pool[stream.randi_range(0, relic_pool.size() - 1)] if not relic_pool.is_empty() else ""
			var types := ["equipment", "arcana"]
			event["pack_type"] = types[stream.randi_range(0, types.size() - 1)]
			# Mostly a queen, a king only now and then (owner 30.11.: rarer royals).
			var royals := _figure_ids_of_rank("king" if stream.randf() < 0.2 else "queen")
			event["figure"] = royals[stream.randi_range(0, royals.size() - 1)]
			# Sometimes the trader also carries a ritual candle.
			event["candle"] = stream.randf() < float(db.fusion["market_candle_chance"]) or flags.get("force_candle", false)
		"duel":
			var budget := int(round(EnemyGenerator.budget(act, 1, 2) * 1.2))
			event["team"] = EnemyGenerator.generate(db, budget, rng.stream("enemy_gen"), "", EnemyGenerator.MAX_TEAM, [], false, act)
		"tax_raid":  # the tax squad: a medium big band of the greedy kind
			event["team"] = EnemyGenerator.generate(db, EnemyGenerator.budget(act, 1, 1), rng.stream("enemy_gen"), "greed",
				EnemyGenerator.MAX_TEAM, [], false, act)
			event["tax"] = int(ceil(gold * TAX_SHARE))
		"ambush":  # a medium band of the coming fight, no shop before it
			event["team"] = EnemyGenerator.generate(db, EnemyGenerator.budget(act, fight, 1), rng.stream("enemy_gen"), "",
				EnemyGenerator.MAX_TEAM, [], false, act)
	stage = Stage.EVENT


## Price/requirement check for an event option ("" = available, else a reason key).
func event_option_block(option: String, targets: Array = []) -> String:
	if event.is_empty() or (event["resolved"] and option != "leave"):
		return "done"
	if option == "leave" and not event["resolved"] and is_negative_event():
		return "cost"  # a danger cannot simply be ignored
	if option in event["used"]:
		return "done"
	var figures := targets.filter(func(i: int) -> bool: return i >= 0 and i < row.size() and row[i] != null)
	match option:
		"sacrifice_one", "drink", "train":
			return "" if figures.size() == 1 else "target"
		"sacrifice_two":
			return "" if figures.size() == 2 and figures[0] != figures[1] and pacts.size() < MAX_PACTS else "target"
		"buy_relic":
			return "" if gold >= 4 and relics.size() < relic_slots and event.get("relic", "") != "" else "cost"
		"buy_pack":
			return "" if gold >= 6 else "cost"
		"buy_candle":
			if not event.get("candle", false):
				return "done"
			return "" if gold >= int(db.fusion["market_candle_price"]) and tarots.size() < MAX_TAROTS else "cost"
		"fuse", "blood_fuse":
			var figures_in_row := row.filter(func(f: Variant) -> bool: return f != null).size()
			if figures_in_row < 2:
				return "cost"
			if option == "fuse" and souls < int(db.fusion["altar_costs"][1]):
				return "cost"
			return ""
		"buy_figure":
			if gold < price_of(event["figure"]) / 2:
				return "cost"
			return "" if targets.size() == 1 and can_place(event["figure"], targets[0]) else "target"
		"throw_3", "throw_6", "throw_10":
			return "" if gold >= int(option.split("_")[1]) else "cost"
		"mega_arcana":
			return "" if souls >= 1 else "cost"
		"duplicate":
			if souls < 2 or not row.has(null):
				return "cost"
			if figures.size() == 1 and (row[figures[0]].has("fusion") or row[figures[0]].has("recipe_parts")):
				return "target"  # fusions cannot be mirrored
			return "" if figures.size() == 1 else "target"
		"soul_to_gold":
			return "" if souls >= 1 else "cost"
		"gold_to_soul":
			return "" if gold >= 5 else "cost"
		"return_pact":
			return "" if targets.size() == 1 and targets[0] < pacts.size() else "target"
		"plague_gold":
			return "" if gold >= PLAGUE_GOLD else "cost"
		"plague_soul":
			return "" if souls >= 1 else "cost"
		"plague_accept", "flee":
			return "" if row.any(func(f: Variant) -> bool: return f != null) else "cost"
		"fog_tarot":
			return "" if not tarots.is_empty() else "cost"
		"fog_gold":
			return "" if gold >= FOG_GOLD else "cost"
	return ""


## Resolves an event option. Most options end the event; shops and the soul
## trader allow several actions until "leave".
func resolve_event(option: String, targets: Array = []) -> bool:
	if event_option_block(option, targets) != "":
		return false
	var final := true
	match option:
		"leave":
			event = {}
			_next_enemy_choice()
			return true
		"sacrifice_one":
			var figure: Dictionary = row[targets[0]]
			souls += RANK_SOUL_VALUE[db.figures[figure["def_id"]]["rank"]] + figure_level(figure)
			row[targets[0]] = null
		"sacrifice_two":
			row[targets[0]] = null
			row[targets[1]] = null
			open_pacts(3)
		"buy_relic":
			gold -= 4
			relics.append(event["relic"])
			final = false
		"buy_pack":
			gold -= 6
			_open({"type": event["pack_type"], "size": "mega"}, false)
			final = false
		"buy_candle":
			gold -= int(db.fusion["market_candle_price"])
			add_tarot("ritual_candle")
			final = false
		"fuse":
			# The altar's fusion screen; the event ends once a fusion is done.
			fusion_offer = {"source": "altar", "left": 1, "total": 1}
			return true
		"blood_fuse":
			fusion_offer = {"source": "blood_moon", "left": 2, "total": 2}
			return true
		"buy_figure":
			gold -= price_of(event["figure"]) / 2
			_place(event["figure"], targets[0])
			final = false
		"throw_3", "throw_6", "throw_10":
			# 3 gold: magic item, 6: rare item, 10: pick one of three rare items.
			var amount := int(option.split("_")[1])
			gold -= amount
			var rarity: int = Items.RARITY_MAGIC if amount == 3 else Items.RARITY_RARE
			var items: Array = []
			var stream := rng.stream("events")
			# 10 gold: small chance that one of the three is a unique item.
			var unique_at := -1
			if amount == 10 and (stream.randf() < float(db.items["unique_chance"]) or flags.get("force_unique", false)):
				unique_at = stream.randi_range(0, 2)
			for i in (3 if amount == 10 else 1):
				items.append({"kind": "equipment", "item": Items.roll_equipment(db, act, stream, 0,
					Items.RARITY_UNIQUE if i == unique_at else rarity)})
			open_pack = {"pack": {"type": "equipment", "size": "normal"}, "items": items, "picks_left": 1}
		"drink":
			var figure: Dictionary = row[targets[0]]
			figure["bonus_attack"] = int(figure.get("bonus_attack", 0)) + 3
			figure["bonus_health"] = int(figure.get("bonus_health", 0)) + 3
			figure["cursed"] = true
		"tarot":
			_open({"type": "arcana", "size": "normal"}, false)
		"no_boss_rule":
			flags["no_boss_rule"] = true
		"mega_arcana":
			_spend_souls(1)
			_open({"type": "arcana", "size": "mega"}, false)
		"rob":
			gold += 8
			var pool: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
				func(r: String) -> bool: return not r in relics)
			if relics.size() < relic_slots and not pool.is_empty():
				relics.append(pool[rng.stream("events").randi_range(0, pool.size() - 1)])
			else:
				gold += 4
			for i in range(row.size() - 1, -1, -1):
				if row[i] != null:
					row[i] = null
					break
		"small":
			gold += 3
		"duplicate":
			_spend_souls(2)
			# The reflection has the original's level and experience.
			var copy_at := row.find(null)
			_place(row[targets[0]]["def_id"], copy_at)
			row[copy_at]["xp"] = int(row[targets[0]]["xp"])
		"train":
			row[targets[0]]["xp"] = mini(int(row[targets[0]]["xp"]) + XP_PER_DUPLICATE, xp_cap())
		"soul_to_gold":
			_spend_souls(1)
			gold += 5
			final = false
		"gold_to_soul":
			gold -= 5
			souls += 1
			final = false
		"return_pact":
			return_pact(targets[0])
			final = false
		"fight", "fight_tax", "fight_ambush":
			return true  # the UI plays the fight, then calls apply_duel_result()
		"pay_tax":
			gold -= int(event.get("tax", 0))
			gold = maxi(gold, 0)
			event["result"] = "tax_paid"
		"plague_gold":
			gold -= PLAGUE_GOLD
			event["result"] = "plague_cured"
		"plague_soul":
			_spend_souls(1)
			event["result"] = "plague_cured"
		"plague_accept":
			var sick: Array = []
			for i in row.size():
				if row[i] != null:
					sick.append(i)
			var victim: int = sick[rng.stream("negative_events").randi_range(0, sick.size() - 1)]
			row[victim]["sick_act"] = act
			event["result"] = "plague_sick"
		"fog_tarot":
			remove_tarot(tarots.size() - 1)
			event["result"] = "fog_cleared"
		"fog_gold":
			gold -= FOG_GOLD
			event["result"] = "fog_cleared"
		"fog_accept":
			flags["curse_fog"] = true
			event["result"] = "fog_cursed"
		"flee":
			for i in range(row.size() - 1, -1, -1):
				if row[i] != null:
					row[i] = null
					break
			event["result"] = "ambush_fled"
		"decline":
			pass
		_:
			return false
	if final:
		event["resolved"] = true
	elif option in ["buy_relic", "buy_pack", "buy_figure", "buy_candle"]:
		event["used"].append(option)  # each offer can be bought once
	return true


## Duel opponent team as battle entries.
func duel_team() -> Array:
	return event.get("team", []).map(func(u: Dictionary) -> Dictionary:
		return {"def": EnemyGenerator.unit_def(db, u), "level": u["level"]})


## Win: a relic (or gold) and 2 souls. Loss: the front figure is lost, not the run.
func apply_duel_result(result: Dictionary) -> void:
	gold = int(result.get("gold_after", gold))
	if event.get("id", "") in ["tax_raid", "ambush"]:
		# Danger fights: a win keeps everything and pays a little, a loss costs the front figure.
		if result["victory"]:
			gold += RAID_WIN_GOLD
			event["result"] = event["id"] + "_won"
		else:
			for i in row.size():
				if row[i] != null:
					row[i] = null
					break
			event["result"] = event["id"] + "_lost"
		event["resolved"] = true
		return
	if result["victory"]:
		souls += 2
		var pool: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
			func(r: String) -> bool: return not r in relics)
		if relics.size() < relic_slots and not pool.is_empty():
			relics.append(pool[rng.stream("events").randi_range(0, pool.size() - 1)])
			event["result"] = "duel_won_relic"
		else:
			gold += 3
			event["result"] = "duel_won_gold"
	else:
		for i in row.size():
			if row[i] != null:
				row[i] = null
				break
		event["result"] = "duel_lost"
	event["resolved"] = true


# --- Packs, relics, tarot ----------------------------------------------------------

## Buys and opens a pack. Its contents wait in open_pack until picked.
## force_legend: debug tool for testing legendary figures.
func buy_pack(index: int, force_legend: bool = false) -> bool:
	if stage != Stage.PLANNING or not open_pack.is_empty() or index < 0 or index >= packs.size():
		return false
	var pack: Dictionary = packs[index]
	if pack.is_empty() or gold < pack_cost(pack):
		return false
	gold -= pack_cost(pack)
	packs[index] = {}
	_open(pack, force_legend)
	return true


func pack_cost(pack: Dictionary) -> int:
	return 0 if pack.get("free", false) else Items.pack_price(db, pack)


## Debug: opens a free mega arcana pack whose first card is legendary.
func debug_legend_pack() -> void:
	_open({"type": "arcana", "size": "mega"}, true)


func _open(pack: Dictionary, force_legend: bool) -> void:
	open_pack = {
		"pack": pack,
		"items": Items.pack_contents(db, pack, act, rng.stream("pack_contents"), relics, force_legend),
		"picks_left": Items.pack_picks(db, pack),
	}


## Whether a pack item can be taken; target_index is a row slot where needed.
func can_take_pack_item(item_index: int, target_index: int = -1) -> bool:
	if open_pack.is_empty() or item_index < 0 or item_index >= open_pack["items"].size():
		return false
	var entry: Dictionary = open_pack["items"][item_index]
	if entry.get("taken", false):
		return false
	match entry["kind"]:
		"equipment":
			return stash.size() < MAX_STASH  # goes into the stash first
		"tarot":
			return tarots.size() < MAX_TAROTS
		"relic":
			return relics.size() < relic_slots
		"pact":
			return pacts.size() < MAX_PACTS
		"figure":
			return can_place(entry["def_id"], target_index)
	return false


## Kind of target a pack item needs: "figure" (row figure), "slot" (row slot) or "".
func pack_item_target(item_index: int) -> String:
	var kind: String = open_pack["items"][item_index]["kind"]
	if kind == "figure":
		return "slot"
	return ""


func take_pack_item(item_index: int, target_index: int = -1) -> bool:
	if not can_take_pack_item(item_index, target_index):
		return false
	var entry: Dictionary = open_pack["items"][item_index]
	match entry["kind"]:
		"equipment":
			stash.append(entry["item"].duplicate(true))
		"tarot":
			add_tarot(entry["id"], int(entry.get("rarity", 0)))
		"relic":
			if salvo:
				_gain_core_relic(String(entry["id"]))
			else:
				relics.append(entry["id"])
		"pact":
			pacts.append(entry["id"])
		"figure":
			_place(entry["def_id"], target_index)
	entry["taken"] = true
	open_pack["picks_left"] = int(open_pack["picks_left"]) - 1
	if open_pack["picks_left"] <= 0:
		open_pack = {}
		_core_reward_done()
	return true


## The core's boss relic is taken (or left): on to the next trial.
func _core_reward_done() -> void:
	if salvo and stage == Stage.REWARD and rewards.is_empty() and open_pack.is_empty():
		_finish_reward()


## What carries the objects at an index: a row figure, or (HERO_SLOT) the
## hero's gear - one weapon and one blessing place, like a figure.
func object_holder(index: int) -> Variant:
	if index == HERO_SLOT:
		if hero.is_empty():
			return null
		if not hero.has("gear"):
			hero["gear"] = {"xp": 0, "hero": true}
		return hero["gear"]
	if index < 0 or index >= row.size():
		return null
	return row[index]


## Puts stashed equipment on a row figure (or the hero). Equipment it already
## wears goes back into the stash in its place.
func equip_from_stash(stash_index: int, row_index: int) -> bool:
	if stash_index < 0 or stash_index >= stash.size():
		return false
	var figure: Variant = object_holder(row_index)
	if figure == null or not can_add_object(figure, "equipment"):
		return false
	var item: Dictionary = stash[stash_index]
	if figure.has("equipment"):
		stash[stash_index] = figure["equipment"]
	else:
		stash.remove_at(stash_index)
	figure["equipment"] = item
	return true


## Takes the equipment off a row figure into the stash (if there is room).
func unequip(row_index: int) -> bool:
	var figure: Variant = object_holder(row_index)
	if figure == null or not figure.has("equipment") or stash.size() >= MAX_STASH:
		return false
	stash.append(figure["equipment"])
	figure.erase("equipment")
	return true


## Sells the equipment a row figure wears for half its price.
func sell_equipment(row_index: int) -> bool:
	var figure: Variant = object_holder(row_index)
	if figure == null or not figure.has("equipment"):
		return false
	gold += Items.equipment_price(db, figure["equipment"]) / 2
	figure.erase("equipment")
	return true


## Sells a tarot card for half its value.
func sell_tarot(index: int) -> bool:
	if index < 0 or index >= tarots.size():
		return false
	gold += TAROT_VALUE / 2
	remove_tarot(index)
	return true


## Sells stashed equipment for half its price.
func sell_stash(stash_index: int) -> bool:
	if stash_index < 0 or stash_index >= stash.size():
		return false
	gold += Items.equipment_price(db, stash[stash_index]) / 2
	stash.remove_at(stash_index)
	return true


func close_pack() -> void:
	open_pack = {}
	_core_reward_done()


func sell_relic(index: int) -> bool:
	if index < 0 or index >= relics.size():
		return false
	gold += Items.relic_price(db, relics[index]) / 2
	relic_growth.erase(relics[index])  # a sold relic starts over if found again
	relic_meta.erase(relics[index])
	relics.remove_at(index)
	return true


## Tarot values by rarity (common, magic, rare, mythic) - owner 30.11.: every
## card scales with the figure (shares instead of flat numbers), rare cards more.
const TAROT_VALUES := {
	"strength": [0.15, 0.2, 0.25, 0.35],  # +% attack and health (and +2/+2)
	"star": [0.2, 0.25, 0.3, 0.4],  # blessing: battle start shield = % of health (at least 3)
	"sun": [0.25, 0.3, 0.4, 0.5],  # blessing: +% attack
	"wheel_of_fortune": [0.1, 0.15, 0.2, 0.3],  # new family and +% attack and health
	"magician": [3, 3, 6, 6],  # experience: whole copies only (owner 07.12.)
	"hanged_man": [1, 2, 3, 5],  # souls besides the figure's price in gold
	"judgement": [0.3, 0.4, 0.5, 0.7],  # ability ×(1 + value)
	"tower": [0.5, 0.6, 0.75, 1.0],  # +% attack, -20 % health
	"empress": [0.3, 0.4, 0.5, 0.7],  # +% health
	"moon": [0.15, 0.2, 0.25, 0.35],  # takes -% damage
	"chariot": [1, 2, 2, 3],  # ability fires that often more per battle
	"world": [1, 1, 1, 1],  # +1 object place (once per figure)
}
## Cards whose value is a share (shown and grown as percent, also at 100 % and more).
const PCT_CARDS := ["strength", "star", "sun", "wheel_of_fortune", "judgement", "tower", "empress", "moon"]
## Cards that sit in an object place like Strength (the blessings use their own).
const STAT_CARDS := ["strength", "wheel_of_fortune", "judgement", "tower", "empress", "moon", "chariot"]
## The hero takes the stat cards, the blessings and the World (+1 place), not the figure cards.
const HERO_CARDS := ["strength", "star", "sun", "tower", "empress", "moon", "world"]
## Tarot rarity odds (common, magic, rare); endless adds mythic cards.
const TAROT_RARITY_ODDS := [70, 22, 8]
const TAROT_MYTHIC_CHANCE := 0.15


func add_tarot(id: String, rank: int = 0) -> void:
	tarots.append(id)
	while tarot_ranks.size() < tarots.size() - 1:
		tarot_ranks.append(0)
	tarot_ranks.append(rank)


func remove_tarot(index: int) -> void:
	if index < 0 or index >= tarots.size():
		return
	tarots.remove_at(index)
	if index < tarot_ranks.size():
		tarot_ranks.remove_at(index)


func tarot_rank(index: int) -> int:
	return int(tarot_ranks[index]) if index >= 0 and index < tarot_ranks.size() else 0


## A tarot card's value at a rarity, grown in endless (+5 % per ante beyond the final).
func tarot_value(card: String, rank: int) -> float:
	var values: Array = TAROT_VALUES.get(card, [0])
	var value := float(values[clampi(rank, 0, values.size() - 1)])
	if card in PCT_CARDS:  # shares grow in endless
		value += Items.ENDLESS_FACTOR_STEP * maxi(act - ACTS, 0)
	return value


## Relic places the crown can raise to (one less on stake VIII).
func max_crown_relics() -> int:
	return CROWN_MAX_RELICS - (1 if stake >= 8 else 0)


## Rule-breaker relics (owner 04.12.): change a rule of the battle or run.
const RULE_RELICS := ["mirror_relic", "second_lance", "reaper_scythe", "empty_throne", "echo_bell",
	"twilight_seal", "undying_flame", "dusk_clock"]


## The relics as they act: the Zerrspiegel acts as the relic to its left
## (nothing at the far left or next to another mirror).
func effective_relics() -> Array:
	var result: Array = []
	for i in relics.size():
		var id: String = relics[i]
		if id == "mirror_relic":  # (it cannot copy the Empty Throne: one hero in an empty row was too strong)
			if i > 0 and not relics[i - 1] in ["mirror_relic", "empty_throne"]:
				result.append(relics[i - 1])
			continue
		result.append(id)
	return result


## Relic strength: rarity tier × growth while held (+5 % per ante), rolled on first use.
const RELIC_TIERS := [1.0, 1.25, 1.5, 2.0]
const RELIC_RARITY_ODDS := [70, 22, 8]
const RELIC_GROWTH_STEP := 0.05


func relic_power(id: String) -> float:
	if not relic_meta.has(id):
		var stream := rng.stream("relic_rarity")
		var rarity := _weighted_index(RELIC_RARITY_ODDS, stream)
		if endless and stream.randf() < TAROT_MYTHIC_CHANCE:
			rarity = 3
		relic_meta[id] = {"rarity": rarity, "since": act}
	var meta: Dictionary = relic_meta[id]
	return RELIC_TIERS[clampi(int(meta["rarity"]), 0, 3)] * (1.0 + RELIC_GROWTH_STEP * maxi(act - int(meta["since"]), 0))


static func _weighted_index(weights: Array, stream: RandomNumberGenerator) -> int:
	var total := 0
	for w in weights:
		total += int(w)
	var roll := stream.randi_range(1, total)
	for i in weights.size():
		roll -= int(weights[i])
		if roll <= 0:
			return i
	return weights.size() - 1


## Uses a tarot card on a row figure.
func use_tarot(tarot_index: int, row_index: int) -> bool:
	if stage != Stage.PLANNING or tarot_index < 0 or tarot_index >= tarots.size():
		return false
	var holder: Variant = object_holder(row_index)
	if holder == null:
		return false
	var figure: Dictionary = holder
	var card: String = tarots[tarot_index]
	if salvo:
		return _use_arkana(tarot_index, row_index, card)
	var value := tarot_value(card, tarot_rank(tarot_index))
	if row_index == HERO_SLOT and not card in HERO_CARDS:
		return false  # the hero takes stat cards and the blessings only
	if card in STAT_CARDS and not can_add_object(figure, "strength"):
		return false
	if card in ["star", "sun"] and not can_add_object(figure, "blessing"):
		return false
	if card == "world" and figure.has("world"):
		return false
	var mods: Dictionary = figure.get("tarot_mods", {})
	match card:
		"strength":
			figure["bonus_attack"] = int(figure.get("bonus_attack", 0)) + 2
			figure["bonus_health"] = int(figure.get("bonus_health", 0)) + 2
			mods["pct_attack"] = float(mods.get("pct_attack", 0.0)) + value
			mods["pct_health"] = float(mods.get("pct_health", 0.0)) + value
		"magician":
			figure["xp"] = mini(int(figure["xp"]) + int(value), xp_cap())
		"star", "sun":
			# Heiligenschein: a second blessing place before the first is replaced.
			if figure.has("blessing") and "halo" in effective_relics() and not figure.has("blessing2"):
				figure["blessing2"] = card
				figure["blessing2_power"] = value
			else:
				figure["blessing"] = card
				figure["blessing_power"] = value
		"hanged_man":
			gold += price_of(figure["def_id"])
			souls += int(value)
			if figure.has("equipment") and stash.size() < MAX_STASH:  # like selling (audit 07.12.)
				stash.append(figure["equipment"])
			row[row_index] = null
		"wheel_of_fortune":
			var suits := ContentDb.SUITS.filter(func(s: String) -> bool: return s != figure_suit(figure))
			figure["suit"] = suits[rng.stream("tarot").randi_range(0, suits.size() - 1)]
			mods["pct_attack"] = float(mods.get("pct_attack", 0.0)) + value
			mods["pct_health"] = float(mods.get("pct_health", 0.0)) + value
		"judgement":
			mods["ability"] = float(mods.get("ability", 0.0)) + value
		"tower":
			mods["pct_attack"] = float(mods.get("pct_attack", 0.0)) + value
			mods["pct_health"] = float(mods.get("pct_health", 0.0)) - 0.2
		"empress":
			mods["pct_health"] = float(mods.get("pct_health", 0.0)) + value
		"moon":
			mods["guard"] = float(mods.get("guard", 0.0)) + value
		"chariot":
			mods["echo"] = int(mods.get("echo", 0)) + int(value)
		"world":
			figure["world"] = 1
		_:
			return false
	if card in STAT_CARDS:
		figure["strength"] = int(figure.get("strength", 0)) + 1  # takes an object place
	if not mods.is_empty():
		figure["tarot_mods"] = mods
	remove_tarot(tarot_index)
	return true


## The core's Arkana (§10.4): family cards raise a family; the others act on
## the figure they are dropped on (or the row).
func _use_arkana(tarot_index: int, row_index: int, card: String) -> bool:
	var figure: Variant = row[row_index] if row_index >= 0 and row_index < row.size() else null
	if card in SalvoItems.FAMILY_CARDS:
		var levels: Dictionary = flags.get("family_levels", {})
		var suit: String = SalvoItems.FAMILY_CARDS[card]
		levels[suit] = int(levels.get(suit, 0)) + 1
		flags["family_levels"] = levels
	else:
		match card:
			"magician":  # a figure one level up
				if figure == null or figure_level(figure) >= max_level():
					return false
				var level := figure_level(figure)
				figure["xp"] = mini(int(XP_FOR_LEVEL[mini(level, XP_FOR_LEVEL.size() - 1)]), xp_cap())
			"hanged_man":  # a figure sold for twice its price
				if figure == null:
					return false
				gold += sell_value(figure) * 2
				row[row_index] = null
				run_stats["sold"] = int(run_stats.get("sold", 0)) + 1
			"world":  # one more place, on top of the bosses' places
				if int(flags.get("extra_slots", 0)) >= 2 or (core_hard_cap() and row.size() >= core_max_slots()):
					return false
				flags["extra_slots"] = int(flags.get("extra_slots", 0)) + 1
				row.append(null)
			"tower":  # a figure gone, a random relic
				var free_relics := TrialSimulator.RELICS.filter(func(r: String) -> bool: return not r in relics)
				if figure == null or relics.size() >= relic_slots or free_relics.is_empty():
					return false
				row[row_index] = null
				_gain_core_relic(free_relics[rng.stream("tarot").randi_range(0, free_relics.size() - 1)])
			_:
				return false
	remove_tarot(tarot_index)
	return true


# --- Fusion ---------------------------------------------------------------------

## Every further fusion step at one occasion (after the free ones) costs souls.
const CHAIN_SOULS := 2


## Souls the next fusion step costs at the current occasion: the altar asks
## its stage price every time; elsewhere the offered steps are free, each
## further chained step costs CHAIN_SOULS.
func fusion_cost(preview: Dictionary) -> int:
	if fusion_offer.get("source", "") == "altar":
		return int(preview.get("cost", 0))
	return 0 if int(fusion_offer.get("left", 0)) > 0 else CHAIN_SOULS


## Why a fusion is not possible right now ("" = possible).
func fusion_block(main_index: int, partner_index: int) -> String:
	if fusion_offer.is_empty():
		return "no_offer"
	var preview := Fusion.preview(self, main_index, partner_index)
	if preview["reason"] != "":
		return preview["reason"]
	if souls < fusion_cost(preview):
		return "souls"
	return ""


## Whether any pair in the row could still be fused (ignoring the price).
func any_fusion_possible() -> bool:
	for a in row.size():
		for b in row.size():
			if a != b and row[a] != null and row[b] != null and Fusion.preview(self, a, b)["reason"] == "":
				return true
	return false


## Fuses the partner into the main figure. keep: def ids of the abilities to
## keep (exactly preview["keep"] of the candidates; ignored for recipes).
## The fusion takes the main figure's slot, objects and position; the
## partner's objects are lost. Level restarts at 1.
func fuse(main_index: int, partner_index: int, keep: Array = []) -> bool:
	if fusion_block(main_index, partner_index) != "":
		return false
	var preview := Fusion.preview(self, main_index, partner_index)
	var main: Dictionary = row[main_index]
	var result: Dictionary
	if preview["recipe"] != "":
		var partner: Dictionary = row[partner_index]
		result = _new_figure(preview["recipe"])
		# Every plain figure inside (sell value), the higher level of the two.
		result["recipe_parts"] = main.get("recipe_parts", [main["def_id"]]) + partner.get("recipe_parts", [partner["def_id"]])
		result["xp"] = maxi(int(main.get("xp", 0)), int(partner.get("xp", 0)))
	else:
		var candidates: Array = preview["candidates"].duplicate()
		var kept: Array = []
		if candidates.size() <= int(preview["keep"]):
			kept = candidates
		else:
			for id in keep:
				if id in candidates:
					candidates.erase(id)  # each candidate can be picked once
					kept.append(id)
			if kept.size() != int(preview["keep"]):
				return false
		result = _new_figure(main["def_id"])
		var kept_levels := {}
		for id in kept:
			kept_levels[id] = int(preview.get("ability_levels", {}).get(id, 1))
		result["fusion"] = {"parts": preview["parts"], "suits": preview["suits"], "abilities": kept,
			"ability_levels": kept_levels,
			"attack": preview["attack"], "health": preview["health"],
			"partner": row[partner_index]["def_id"]}
	for key in ["equipment", "blessing", "blessing_power", "blessing2", "blessing2_power", "bonus_attack",
			"bonus_health", "strength", "cursed", "tarot_mods", "world"]:  # tarot effects survive a fusion
		if main.has(key):
			result[key] = main[key]
	_spend_souls(fusion_cost(preview))
	row[main_index] = result
	row[partner_index] = null
	flags["fusions"] = int(flags.get("fusions", 0)) + 1
	if db.figures[result["def_id"]].get("final", false):  # a final form counts for the forge quest
		run_stats["fusion_f3"] = int(run_stats.get("fusion_f3", 0)) + 1
	# Fusions chain: the occasion stays open (the player ends it), unless
	# nothing more can be fused.
	fusion_offer["left"] = maxi(int(fusion_offer["left"]) - 1, 0)
	fusion_offer["done"] = int(fusion_offer.get("done", 0)) + 1
	if not any_fusion_possible():
		_finish_fusion(true)
	return true


## Ends the current fusion offer without (further) fusing.
func decline_fusion() -> void:
	_finish_fusion(int(fusion_offer.get("done", 0)) > 0)


func _finish_fusion(used: bool) -> void:
	var source: String = fusion_offer.get("source", "")
	fusion_offer = {}
	if source == "candle" and used:
		remove_tarot(tarots.find("ritual_candle"))
	if source in ["altar", "blood_moon"] and used and not event.is_empty():
		event["resolved"] = true
		event["result"] = "fused"


## The ritual candle: one free fusion, used up once a fusion is done.
func start_candle_fusion() -> bool:
	# Also on the event screen (bought at the black market, it can be used right away).
	if stage not in [Stage.PLANNING, Stage.EVENT] or not "ritual_candle" in tarots \
			or not fusion_offer.is_empty() or not open_pack.is_empty():
		return false
	fusion_offer = {"source": "candle", "left": 1, "total": 1}
	return true


## Rule of the chosen boss ("" for normal fights).
func boss_rule() -> String:
	return chosen_enemy.get("rule", "")


## Battle options: region blessing and boss rules.
func battle_options() -> Dictionary:
	var options := {}
	var blessing: Dictionary = db.regions.get(region, {}).get("blessing", {})
	if blessing.has("status"):  # ability blessings are added by the TeamBuilder
		options["blessing"] = blessing
	if boss_rule() == "gold_zero":
		options["gold_zero"] = true
	if boss_rule() in ["burning_floor", "melting_shields", "tides", "depths"]:
		options[boss_rule()] = true
	if boss_rule() == "lightning":
		pass  # the tower's lightning is one of its abilities
	if (endless or stake >= 5) and omen != "":
		options[omen] = true
	if act > ACTS:  # endless: the darkness comes earlier
		options["decay_start"] = maxi(8, BattleSimulator.DECAY_START_TURN - (act - ACTS))
	if salvo:
		options["salvo"] = true
		options["trial"] = chosen_enemy.duplicate(true)
		options["salvo_mods"] = TeamBuilder.salvo_mods(self)
	options["interest_cap"] = interest_cap()
	var status_bonus := TeamBuilder.status_bonus(self)
	if not status_bonus.is_empty():
		options["status_bonus"] = status_bonus
	if "golden_oath" in pacts:
		options["gold_factor"] = 1.5  # owner 06.12.: was ×2
	if "ash_pact" in pacts:
		options["burn_factor_vs_enemy"] = 1.75
		options["burn_spread"] = true
	if "blade_oath" in pacts:
		options["bleed_factor"] = 2
		options["player_heal_factor"] = 0.75
	if "return_pact" in pacts:
		options["team_revives"] = 1
	if stake >= 6:
		options["draw_loses"] = true  # (shown in the battle summary)
	# Rule-breaker relics act in the battle itself.
	var rules: Array = effective_relics().filter(func(id: String) -> bool: return id in RULE_RELICS)
	if not rules.is_empty():
		options["rules"] = rules
		if "second_lance" in rules:
			options["lance_share"] = minf(0.5 * relic_power("second_lance"), 0.75)
	return options


## Applies a finished battle. Returns the new stage.
func apply_battle_result(result: Dictionary) -> Stage:
	gold = int(result.get("gold_after", gold))
	# VI: a draw counts as a defeat.
	if not result["victory"] or (stake >= 6 and int(result.get("outcome", 0)) == BattleSimulator.Outcome.DRAW):
		stage = Stage.LOST
		return stage
	battles_won += 1
	flags.erase("curse_fog")  # the fog lifts after one battle
	_apply_growth(result)
	if salvo:
		return _core_after_win()
	_collect_souls(result)
	for figure in row:
		if figure != null:
			figure["xp"] = mini(int(figure["xp"]) + XP_PER_WIN, xp_cap())
	var paid_interest := interest()
	var bonus := int(chosen_enemy.get("bonus", 0))
	var extra := TeamBuilder.gold_after_win(self) + int(result.get("fortress_gold", 0))
	# Overkill pays: 1 gold per OVERKILL_PER damage beyond the last health point.
	var overkill_gold := mini(int(result.get("stats", {}).get("overkill", 0)) / OVERKILL_PER, OVERKILL_MAX)
	extra += overkill_gold
	extra += ANTE_BLESSING_GOLD * ante_blessings.count("tithe")  # endless blessing: tithe
	souls += ANTE_BLESSING_SOULS * ante_blessings.count("soulfire")
	var base := 0 if stake >= 1 and fight == 0 else BASE_INCOME  # I: small fights pay no base income
	gold = maxi(gold + base + bonus + paid_interest + extra, 0)
	last_income = {"base": base, "bonus": bonus, "interest": paid_interest, "extra": extra - overkill_gold}
	if overkill_gold > 0:
		last_income["overkill"] = overkill_gold
	if not hero.is_empty():
		var level_before := hero_level()
		hero["xp"] = int(hero["xp"]) + 1
		if hero_level() > level_before:
			_roll_talents()  # each new hero level: pick 1 of 3 talents
	for stat in ["burn", "heal", "deaths"]:
		run_stats[stat] = int(run_stats.get(stat, 0)) + int(result.get("stats", {}).get(stat, 0))
	var steps_before := growth_steps_all()
	for stat in result.get("stats", {}):
		_grow(stat, int(result["stats"][stat]))
	_grow("interest", paid_interest)
	var grown := {}
	var steps_after := growth_steps_all()
	for id in steps_after:
		if int(steps_after[id]) > int(steps_before.get(id, 0)):
			grown[id] = int(steps_after[id]) - int(steps_before.get(id, 0))
	if not grown.is_empty():
		last_income["grown"] = grown  # the reward screen shows the growth
	if is_boss_fight():
		souls += BOSS_SOULS
		last_income["souls"] = int(last_income.get("souls", 0)) + BOSS_SOULS
		if endless:
			_roll_ante_blessings()
		gold += BOSS_GOLD
		last_income["extra"] = int(last_income.get("extra", 0)) + BOSS_GOLD
		# No guaranteed ritual candle any more (owner 30.11.: candles are rare finds).
		# No extra reward screens after a boss any more: souls and one more
		# team slot only (talents come with hero levels, the wheel is an event).
		if slot_count() < MAX_SLOTS:
			row.append(null)
			last_income["slot"] = true
	# Hard bands pay in gold only (owner 29.11.: no loot pack any more).
	var loot := false
	fight += 1
	if fight >= FIGHTS_PER_ACT:
		fight = 0
		act += 1
		_enter_act_region()
	if act > ACTS and not endless:
		stage = Stage.WON
		return stage
	if (endless or (stake >= 5 and act >= 5)) and fight == 0:  # V: an omen every ante from ante 5
		_roll_omen()
	stage = Stage.REWARD
	_roll_rewards()
	if loot:
		open_loot_pack()
	return stage


## Grabräuber: what a figure grew in battle stays for the run.
func _apply_growth(result: Dictionary) -> void:
	for event in result.get("events", []):
		if event.get("type", "") != "grow":
			continue
		for figure in row:
			if figure != null and int(figure["uid"]) == int(event.get("run_uid", -1)):
				figure["grown_attack"] = int(figure.get("grown_attack", 0)) + int(event.get("attack", 0))
				figure["grown_mult"] = float(figure.get("grown_mult", 0.0)) + float(event.get("mult", 0.0))


## The core after a won trial: gold (base, difficulty bonus, interest, relics),
## a boss gives a place and a relic choice; then the next trial.
func _core_after_win() -> Stage:
	var paid_interest := interest()
	var bonus := int(chosen_enemy.get("bonus", 0))
	var extra := TeamBuilder.gold_after_win(self)
	gold = maxi(gold + BASE_INCOME + bonus + paid_interest + extra, 0)
	last_income = {"base": BASE_INCOME, "bonus": bonus, "interest": paid_interest, "extra": extra}
	var boss := is_boss_fight()
	if boss:
		flags["bosses"] = int(flags.get("bosses", 0)) + 1
		if row.size() < core_max_slots() + (0 if core_hard_cap() else int(flags.get("extra_slots", 0))):
			row.append(null)
			last_income["slot"] = true
	fight += 1
	if fight >= FIGHTS_PER_ACT:
		fight = 0
		act += 1
		_enter_act_region()
	if act > ACTS and not endless:
		stage = Stage.WON
		return stage
	stage = Stage.REWARD
	rewards.clear()
	if boss:  # a boss: one of three relics
		var free_relics := TrialSimulator.RELICS.filter(func(r: String) -> bool: return not r in relics)
		var stream := rng.stream("treasure")
		var items: Array = []
		for i in mini(3, free_relics.size()):
			var pick: String = free_relics[stream.randi_range(0, free_relics.size() - 1)]
			free_relics.erase(pick)
			items.append({"kind": "relic", "id": pick})
		if not items.is_empty() and relics.size() < relic_slots:
			open_pack = {"pack": {"type": "relic", "size": "normal", "free": true}, "items": items, "picks_left": 1}
			return stage
	_finish_reward()
	return stage


## The hard band's loot: a free pack (equipment or arcana) that opens at once.
func open_loot_pack() -> void:
	var loot_type: String = LOOT_PACK_TYPES[rng.stream("packs").randi_range(0, LOOT_PACK_TYPES.size() - 1)]
	_open({"type": loot_type, "size": "normal", "free": true, "loot": true}, false)


## Boss treasury: a relic (souls when the relic bar is full), a legend pack, gold.
func _roll_treasure() -> void:
	treasure.clear()
	if act >= ACTS and fight >= FIGHTS_PER_ACT - 1:
		return  # the last boss ends the run
	var pool: Array = db.items["relics"].map(func(r: Dictionary) -> String: return r["id"]).filter(
		func(r: String) -> bool: return not r in relics)
	if relics.size() < relic_slots and not pool.is_empty():
		treasure.append({"kind": "relic", "id": pool[rng.stream("treasure").randi_range(0, pool.size() - 1)]})
	else:
		treasure.append({"kind": "souls", "amount": TREASURE_SOULS})
	# No ace pack any more (owner 30.11.): souls instead, so there are still three.
	if treasure[0]["kind"] != "souls":
		treasure.append({"kind": "souls", "amount": TREASURE_SOULS})
	treasure.append({"kind": "gold", "amount": TREASURE_GOLD})


## Takes one treasure; a legend pack opens right away (pick one legend).
func take_treasure(index: int) -> bool:
	if index < 0 or index >= treasure.size():
		return false
	var entry: Dictionary = treasure[index]
	match entry["kind"]:
		"relic":
			relics.append(entry["id"])
		"souls":
			souls += int(entry["amount"])
		"gold":
			gold += int(entry["amount"])
		"legend_pack":
			_open({"type": "legend", "size": "normal"}, false)
	treasure.clear()
	return true


## Takes a reward figure: merges into a matching figure, else the first free slot.
func take_reward(index: int) -> bool:
	if stage != Stage.REWARD or index < 0 or index >= rewards.size():
		return false
	var target := reward_target(rewards[index])
	if target < 0:
		return false
	_place(rewards[index], target)
	_finish_reward()
	return true


## Takes a reward figure onto a chosen slot (empty, or a matching figure to merge).
func take_reward_at(index: int, row_index: int) -> bool:
	if stage != Stage.REWARD or index < 0 or index >= rewards.size() or not can_place(rewards[index], row_index):
		return false
	_place(rewards[index], row_index)
	_finish_reward()
	return true


func skip_reward() -> bool:
	if stage != Stage.REWARD:
		return false
	gold += REWARD_SKIP_GOLD
	_finish_reward()
	return true


## Row slot a reward would go to, or -1 if there is no room.
## Where a free figure goes: a copy that can still level, else a free place,
## else a level-III copy (imprint).
func reward_target(def_id: String) -> int:
	for i in row.size():
		if row[i] != null and can_merge_into(row[i], def_id) and figure_level(row[i]) < max_level():
			return i
	for i in row.size():
		if row[i] == null:
			return i
	for i in row.size():
		if row[i] != null and can_merge_into(row[i], def_id):
			return i
	return -1


# --- Internals --------------------------------------------------------------------

func _finish_reward() -> void:
	rewards.clear()
	if salvo:  # the core has no events
		_next_enemy_choice()
		return
	if _roll_event():
		return
	# A boss is not chosen: the run goes straight to its shop.
	_next_enemy_choice()


func _place(def_id: String, row_index: int) -> void:
	if row[row_index] == null:
		row[row_index] = _new_figure(def_id)
	elif figure_level(row[row_index]) >= max_level():
		_imprint(row[row_index])
	else:
		row[row_index]["xp"] = mini(int(row[row_index]["xp"]) + dup_xp(), xp_cap())


## After the won final: play on into the endless antes (the win already counts).
func continue_endless() -> bool:
	if stage != Stage.WON or endless:
		return false
	endless = true
	while region_order.size() < act + ANTES_PER_REGION:
		region_order.append_array(region_order.slice(region_order.size() - 2 * ANTES_PER_REGION, region_order.size() - ANTES_PER_REGION))
	_enter_act_region()
	_roll_omen()
	stage = Stage.REWARD
	_roll_rewards()
	return true


func _roll_omen() -> void:
	omen = OMENS[rng.stream("omen").randi_range(0, OMENS.size() - 1)]
	while region_order.size() < act:
		region_order.append_array(region_order.slice(region_order.size() - 2 * ANTES_PER_REGION, region_order.size() - ANTES_PER_REGION))
	_enter_act_region()


## Takes the crown choice: "slot" (+1 team place) or "relic" (+1 relic place).
## The endless blessings (stack when taken again).
const ANTE_BLESSINGS := ["vigor", "fury", "bulwark", "tithe", "relic_place", "soulfire"]
const ANTE_BLESSING_GOLD := 6
const ANTE_BLESSING_SOULS := 3


func _roll_ante_blessings() -> void:
	var pool := ANTE_BLESSINGS.duplicate()
	if relic_slots >= CROWN_MAX_RELICS + 2:
		pool.erase("relic_place")
	var stream := rng.stream("blessings")
	blessing_offer.clear()
	while blessing_offer.size() < 3 and not pool.is_empty():
		var id: String = pool[stream.randi_range(0, pool.size() - 1)]
		pool.erase(id)
		blessing_offer.append(id)


func take_ante_blessing(id: String) -> bool:
	if not id in blessing_offer:
		return false
	ante_blessings.append(id)
	if id == "relic_place":
		relic_slots += 1  # (the endless blessing may go past the crown's limit)
	blessing_offer.clear()
	return true


func take_crown(choice: String) -> bool:
	if not crown_offer:
		return false
	if choice == "slot" and slot_count() < CROWN_MAX_SLOTS:
		row.append(null)
	elif choice == "relic" and relic_slots < max_crown_relics():
		relic_slots += 1
	else:
		return false
	crown_offer = false
	return true


## Wheel of fortune with gold: the bet is paid, the segment pays it back
## multiplied (0x lose ... 6x jackpot).
func spin_wheel_gold(bet: int) -> Dictionary:
	if not wheel_offer or not bet in WHEEL_BETS or gold < bet:
		return {}
	var roll := rng.stream("wheel").randf()
	var segment: Array = WHEEL_GOLD[-1]
	for entry in WHEEL_GOLD:
		roll -= float(entry[1])
		if roll < 0.0:
			segment = entry
			break
	var payout := bet * int(segment[2])
	gold += payout - bet
	wheel_offer = false
	wheel_result = {"kind": "gold", "segment": segment[0], "gold": payout - bet}
	if segment[0] == "jackpot":
		run_stats["wheel_jackpot"] = int(run_stats.get("wheel_jackpot", 0)) + 1
	return wheel_result


## Wheel of fortune with a figure (not a fusion or recipe figure): lost, one
## level up, or it becomes the ace of its suit.
func spin_wheel_figure(row_index: int) -> Dictionary:
	if not wheel_offer or row_index < 0 or row_index >= row.size() or row[row_index] == null:
		return {}
	var figure: Dictionary = row[row_index]
	if figure.has("fusion") or figure.has("recipe_parts") or db.figures[figure["def_id"]]["rank"] == "legend":
		return {}
	var roll := rng.stream("wheel").randf()
	var segment := "legend"
	for entry in WHEEL_FIGURE:
		roll -= float(entry[1])
		if roll < 0.0:
			segment = entry[0]
			break
	match segment:
		"lose":
			row[row_index] = null
		"level":
			var level := figure_level(figure)
			if level >= max_level():
				_imprint(figure)
			else:
				figure["xp"] = XP_FOR_LEVEL[level]
		"legend":
			var ace := "ace_of_" + String(db.figures[figure["def_id"]]["suit"])
			var replaced := _new_figure(ace)
			replaced["xp"] = figure["xp"]
			row[row_index] = replaced
	wheel_offer = false
	wheel_result = {"kind": "figure", "segment": segment, "row_index": row_index}
	return wheel_result


func skip_wheel() -> void:
	wheel_offer = false
	wheel_result = {}


# --- Hero ---------------------------------------------------------------------------

func hero_level() -> int:
	if hero.is_empty():
		return 0
	var level := 1
	for i in HERO_XP.size():
		if int(hero["xp"]) >= HERO_XP[i]:
			level = i + 1
	return level


func hero_talents() -> Array:
	var result: Array = []
	if hero.is_empty():
		return result
	for talent in occultist.get("talents", []):
		if talent["id"] in hero["talents"]:
			result.append(talent)
	return result


## Sum of a number field over the taken talents of one type.
func hero_talent_sum(type: String, field: String) -> float:
	var total := 0.0
	for talent in hero_talents():
		if talent["type"] == type:
			total += float(talent.get(field, 0))
	return total


## After a boss: 3 talents the hero does not have yet (fewer near the end).
func _roll_talents() -> void:
	if hero.is_empty():
		return
	var open: Array = []
	for talent in occultist.get("talents", []):
		if not talent["id"] in hero["talents"]:
			open.append(talent["id"])
	var stream := rng.stream("talents")
	talent_offer = []
	while talent_offer.size() < TALENT_CHOICES and not open.is_empty():
		talent_offer.append(open.pop_at(stream.randi_range(0, open.size() - 1)))


func take_talent(talent_id: String) -> bool:
	if not talent_id in talent_offer:
		return false
	hero["talents"].append(talent_id)
	talent_offer = []
	for talent in hero_talents():
		if talent["id"] == talent_id and talent["type"] == "relic":
			if not talent["relic"] in relics and relics.size() < relic_slots:
				relics.append(talent["relic"])
			else:
				gold += 5  # no room (or owned): its worth in gold
	return true


## Prägung: +1/+1 for good (shown like the Strength bonus).
func _imprint(figure: Dictionary) -> void:
	if int(figure.get("imprint", 0)) >= MAX_IMPRINT:
		return
	figure["imprint"] = int(figure.get("imprint", 0)) + 1
	figure["bonus_attack"] = int(figure.get("bonus_attack", 0)) + 1
	figure["bonus_health"] = int(figure.get("bonus_health", 0)) + 1


func _new_figure(def_id: String) -> Dictionary:
	var figure := {"uid": next_uid, "def_id": def_id, "xp": 0}
	next_uid += 1
	return figure


func _roll_enemy_options() -> void:
	if salvo:  # Salven-Prototyp: one enemy with a life total (owner 15.12.)
		enemy_options = [TrialSimulator.option(db, region, act, fight, rng.stream("enemy_gen"))]
	else:
		enemy_options = EnemyGenerator.options(db, region, act, fight, rng.stream("enemy_gen"))
	choice_step = 0
	if not is_boss_fight():
		var marks: Array = db.items["marks"]
		var mark: String = marks[rng.stream("marks").randi_range(0, marks.size() - 1)]
		for option in enemy_options:
			option["skip_mark"] = mark
	chosen_enemy = {}


func _roll_shop() -> void:
	shop.clear()
	for i in SHOP_FIGURE_SLOTS:
		shop.append(_random_figure_id(rng.stream("shop")))
	if salvo:  # the core: relics and Arkana instead of packs
		packs.clear()
		_roll_offers()
		next_shop.clear()
		free_rerolls = 0
		return
	packs.clear()
	for i in SHOP_PACK_SLOTS:
		packs.append(Items.roll_pack(db, rng.stream("packs")))
	# Skip marks: a free mega pack / two guaranteed knights.
	if "mega_pack" in next_shop:
		packs[0] = {"type": packs[0]["type"], "size": "mega", "free": true}
	# Endless: the last pack place offers the endless relics (while some are missing).
	if endless and relics.size() < relic_slots \
			and db.items.get("endless_relics", []).any(func(r: Dictionary) -> bool: return not r["id"] in relics):
		packs[packs.size() - 1] = {"type": "endless_relic", "size": "normal"}
	if "loot_pack" in next_shop:  # older saves: the loot pack waited in the shop
		var loot_type: String = LOOT_PACK_TYPES[rng.stream("packs").randi_range(0, LOOT_PACK_TYPES.size() - 1)]
		packs[packs.size() - 1] = {"type": loot_type, "size": "normal", "free": true, "loot": true}
	if "royal_shop" in next_shop:  # at most knights (queens/kings were too strong)
		var knights := _figure_ids_of_rank("knight")
		for i in 2:
			shop[i] = knights[rng.stream("shop").randi_range(0, knights.size() - 1)]
	_offer_path_partner()
	free_rerolls = 2 if "free_rerolls" in next_shop else 0
	next_shop.clear()


func _roll_rewards() -> void:
	rewards.clear()
	for i in REWARD_CHOICES:
		rewards.append(_random_figure_id(rng.stream("rewards")))


## Wegweiser: with this chance one shop place shows a fusion partner for the row.
const PATH_PARTNER_CHANCE := 0.25


func _offer_path_partner() -> void:
	var stream := rng.stream("path_partner")  # its own stream: the shop rolls stay the same
	if stream.randf() >= PATH_PARTNER_CHANCE or shop.is_empty():
		return
	var row_ids: Array = []
	for figure in row:
		if figure != null:
			row_ids.append(String(figure["def_id"]))
	var buyable: Array = []
	for rank in RANKS:
		buyable.append_array(_figure_ids_of_rank(rank))
	var partners := Fusion.path_partners(db, row_ids).filter(func(id: String) -> bool: return id in buyable)
	if partners.is_empty():
		return
	shop[stream.randi_range(0, shop.size() - 1)] = partners[stream.randi_range(0, partners.size() - 1)]


## Core offers: each place a relic (one you do not own) or an Arkana card.
func _roll_offers() -> void:
	offers.clear()
	var stream := rng.stream("offers")
	for i in OFFER_SLOTS:
		var free_relics := TrialSimulator.RELICS.filter(func(r: String) -> bool:
			return not r in relics and not offers.any(func(o: Dictionary) -> bool: return o["id"] == r))
		if stream.randf() < 0.5 and not free_relics.is_empty():
			offers.append({"kind": "relic", "id": free_relics[stream.randi_range(0, free_relics.size() - 1)], "price": CORE_RELIC_PRICE})
		else:
			var price := CORE_ARKANA_PRICE - (1 if String(occultist.get("id", "")) == "tide_priestess" else 0)
			offers.append({"kind": "tarot", "id": SalvoItems.ARKANA[stream.randi_range(0, SalvoItems.ARKANA.size() - 1)], "price": price})


## Buys a core offer: a relic onto the relic bar, an Arkana card into the hand.
func buy_offer(index: int) -> bool:
	if stage != Stage.PLANNING or index < 0 or index >= offers.size() or offers[index].is_empty():
		return false
	var offer: Dictionary = offers[index]
	if gold < int(offer["price"]):
		return false
	if offer["kind"] == "relic":
		if relics.size() >= relic_slots:
			return false
		_gain_core_relic(String(offer["id"]))
	else:
		if tarots.size() >= MAX_TAROTS:
			return false
		add_tarot(String(offer["id"]))
	gold -= int(offer["price"])
	offers[index] = {}
	return true


## A relic of the core; the Heiligenschein (core: "+1 place") opens a place at once.
func _gain_core_relic(id: String) -> void:
	relics.append(id)
	if id == "halo" and not (core_hard_cap() and row.size() >= core_max_slots()):  # one more place, on top of the bosses' places
		flags["extra_slots"] = int(flags.get("extra_slots", 0)) + 1
		row.append(null)


func _random_figure_id(stream: RandomNumberGenerator) -> String:
	var odds: Array = RANK_ODDS[0][1]
	for entry in RANK_ODDS:
		if act >= entry[0]:
			odds = entry[1]
	var roll := stream.randi_range(1, 100)
	var rank_index := 0
	var total := 0
	for i in odds.size():
		total += odds[i]
		if roll <= total:
			rank_index = i
			break
	var candidates := _figure_ids_of_rank(RANKS[rank_index])
	return candidates[stream.randi_range(0, candidates.size() - 1)]


func _figure_ids_of_rank(rank: String) -> Array:
	var ids: Array = []
	for figure in db.salvo_figures() if salvo else db.regular_figures():
		if figure["rank"] == rank:
			ids.append(figure["id"])
	ids.sort()
	return ids


# --- Serialization (undo now, save games in M7) -------------------------------------

func to_dict() -> Dictionary:
	return {
		"rng": rng.to_dict(), "stage": stage, "region": region, "region_order": region_order.duplicate(), "act": act, "fight": fight, "gold": gold,
		"row": row.duplicate(true), "shop": shop.duplicate(), "packs": packs.duplicate(true),
		"open_pack": open_pack.duplicate(true), "relics": relics.duplicate(), "relic_growth": relic_growth.duplicate(), "hero": hero.duplicate(true), "talent_offer": talent_offer.duplicate(), "run_stats": run_stats.duplicate(), "relic_slots": relic_slots, "crown_offer": crown_offer, "blessing_offer": blessing_offer.duplicate(), "ante_blessings": ante_blessings.duplicate(), "wheel_offer": wheel_offer, "endless": endless, "salvo": salvo, "offers": offers.duplicate(true), "omen": omen, "stash": stash.duplicate(true), "tarots": tarots.duplicate(), "stake": stake, "tarot_ranks": tarot_ranks.duplicate(), "relic_meta": relic_meta.duplicate(true),
		"pacts": pacts.duplicate(), "souls": souls, "next_shop": next_shop.duplicate(), "flags": flags.duplicate(),
		"event": event.duplicate(true), "fights_since_event": fights_since_event,
		"reroll_count": reroll_count, "free_rerolls": free_rerolls, "enemy_options": enemy_options.duplicate(true), "choice_step": choice_step,
		"chosen_enemy": chosen_enemy.duplicate(true), "rewards": rewards.duplicate(),
		"next_uid": next_uid, "battles_won": battles_won, "last_income": last_income.duplicate(),
		"fusion_offer": fusion_offer.duplicate(true), "treasure": treasure.duplicate(true), "meta_options": meta_options.duplicate(true),
	}


static func from_dict(content: ContentDb, data: Dictionary) -> RunState:
	var run := RunState.new()
	run._apply_meta(content, data.get("meta_options", {}))
	run.rng = RngStreams.from_dict(data["rng"])
	run.salvo = bool(data.get("salvo", false))
	run.offers = data.get("offers", []).duplicate(true)
	run.stage = int(data["stage"]) as Stage
	run.region = data.get("region", "coins")
	run.region_order = data.get("region_order", [run.region]).duplicate()
	run.act = int(data["act"])
	run.fight = int(data["fight"])
	run.gold = int(data["gold"])
	run.packs = data.get("packs", []).duplicate(true)
	run.open_pack = data.get("open_pack", {}).duplicate(true)
	run.treasure = data.get("treasure", []).duplicate(true)
	run.relics = data.get("relics", []).duplicate()
	run.relic_growth = data.get("relic_growth", {}).duplicate()
	run.relic_meta = data.get("relic_meta", {}).duplicate(true)
	run.stake = int(data.get("stake", 0))
	run.hero = data.get("hero", {}).duplicate(true)
	run.talent_offer = data.get("talent_offer", []).duplicate()
	run.run_stats = data.get("run_stats", {}).duplicate()
	run.stash = data.get("stash", []).duplicate(true)
	run.relic_slots = int(data.get("relic_slots", MAX_RELICS))
	run.crown_offer = bool(data.get("crown_offer", false))
	run.blessing_offer = data.get("blessing_offer", []).duplicate()
	run.ante_blessings = data.get("ante_blessings", []).duplicate()
	run.wheel_offer = bool(data.get("wheel_offer", false))
	run.endless = bool(data.get("endless", false))
	run.omen = String(data.get("omen", ""))
	run.tarots = data.get("tarots", []).duplicate()
	run.tarot_ranks = data.get("tarot_ranks", []).duplicate()
	run.pacts = data.get("pacts", []).duplicate()
	run.souls = int(data.get("souls", 0))
	run.next_shop = data.get("next_shop", []).duplicate()
	run.flags = data.get("flags", {}).duplicate()
	run.event = data.get("event", {}).duplicate(true)
	run.fights_since_event = int(data.get("fights_since_event", 0))
	run.row = data["row"].duplicate(true)
	run.shop = data["shop"].duplicate()
	run.reroll_count = int(data["reroll_count"])
	run.free_rerolls = int(data.get("free_rerolls", 0))
	run.enemy_options = data["enemy_options"].duplicate(true)
	run.choice_step = int(data.get("choice_step", 0))
	run.chosen_enemy = data["chosen_enemy"].duplicate(true)
	run.rewards = data["rewards"].duplicate()
	run.next_uid = int(data["next_uid"])
	run.battles_won = int(data["battles_won"])
	run.last_income = data["last_income"].duplicate()
	run.fusion_offer = data.get("fusion_offer", {}).duplicate(true)
	return run
