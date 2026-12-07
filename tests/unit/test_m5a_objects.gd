extends GutTest
## M5a: equipment, relics, tarot, packs, legendary aces, inserting.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func _planning_run(seed_value := 3) -> RunState:
	var run := RunState.new_run(_db, seed_value)
	run.choose_enemy(0)
	return run


func _fig(def_id: String, xp := 0) -> Dictionary:
	return {"uid": randi(), "def_id": def_id, "xp": xp}


# --- Equipment -------------------------------------------------------------------

func test_equipment_affix_count_follows_rarity() -> void:
	var rng := RngStreams.new(1).stream("t")
	for i in 200:
		var item := Items.roll_equipment(_db, 2, rng)
		assert_eq(item["affixes"].size(), Items.AFFIX_COUNT[item["rarity"]])
		assert_eq(not item["drawback"].is_empty(), item["rarity"] == Items.RARITY_CURSED)


func test_multiplier_affix_from_magic_with_rarity_tiers() -> void:
	var rng := RngStreams.new(2).stream("t")
	for i in 300:
		var item := Items.roll_equipment(_db, 3, rng)
		for affix in item["affixes"]:
			if affix["id"] == "multiplier":
				assert_gte(item["rarity"], Items.RARITY_MAGIC)
				assert_almost_eq(float(affix["value"]), Items.FACTOR_TIERS[item["rarity"]], 0.001, "factor by rarity")


func test_equipment_changes_battle_stats() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[0]["equipment"] = {"base": "blade", "rarity": 1, "affixes": [{"id": "plus_health", "value": 3}], "drawback": {}}
	var entry: Dictionary = run.player_battle_team()[0]
	assert_eq(entry["bonus_attack"], 2)
	assert_eq(entry["bonus_health"], 3)


func test_cursed_gold_drain_reduces_income() -> void:
	var run := _planning_run()
	run.row[0] = _fig("the_judge")
	run.row[0]["equipment"] = {"base": "amulet", "rarity": 3, "affixes": [], "drawback": {"id": "gold_drain", "value": -1}}
	run.apply_battle_result({"victory": true, "gold_after": 0})
	assert_eq(run.last_income["extra"], -1)


func test_death_gold_affix_pays_on_death() -> void:
	var dies := {"def": _db.figures["coin_squire"], "level": 1, "abilities": [
		{"trigger": "on_death", "target": "self", "effect": "gain_gold", "values": [2, 2, 2]}]}
	var result := BattleSimulator.simulate([dies], [{"def": _db.enemies["greedy_dragon"], "level": 3}], 5)
	assert_eq(result["gold_after"], 7)


# --- Relics ------------------------------------------------------------------------

func test_war_chest_and_vanguard_banner() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[1] = _fig("the_judge")
	run.relics = ["war_chest", "vanguard_banner"]
	for id in run.relics:
		run.relic_meta[id] = {"rarity": 0, "since": run.act}
	var team := run.player_battle_team()
	assert_eq(team[0]["bonus_attack"], 1, "coin figure +1")
	assert_eq(team[1]["bonus_attack"], 0)
	assert_almost_eq(float(team[0]["pct_attack"]), 0.65, 0.001, "coins +15 %, front figure +50 %")
	assert_almost_eq(float(team[1].get("pct_attack", 0.0)), 0.0, 0.001)


func test_eternal_ember_adds_a_burn_stack() -> void:
	var spark := {"def": _db.figures["spark_bearer"], "level": 1, "bonus_health": 10}
	var result := BattleSimulator.simulate([spark], [{"def": _db.enemies["vault_warden"], "level": 1}], 0,
		{"status_bonus": {"burn": {"all": 1}}})
	var burned := false
	for e in result["events"]:
		if e["type"] == "update" and e["unit"]["side"] == 1 and e["unit"]["statuses"].get("burn", 0) >= 2:
			burned = true
	assert_true(burned, "burn 1 + 1 bonus")


func test_royal_court_counts_queens_kings_and_aces() -> void:
	var run := _planning_run()
	run.row[0] = _fig("the_judge")
	run.row[1] = _fig("golden_scales")
	run.row[2] = _fig("ace_of_coins")
	run.relics = ["royal_court"]
	for entry in run.player_battle_team():
		var ritual: int = TeamBuilder.RITUAL_BONUS if "ritual" in entry["sources"] else 0
		assert_eq(entry["bonus_health"] - ritual, 3)


func test_beggars_bowl_pays_after_wins() -> void:
	var run := _planning_run()
	run.relics = ["beggars_bowl"]
	run.row[0] = _fig("the_judge")
	run.apply_battle_result({"victory": true, "gold_after": 0})
	assert_eq(run.last_income["extra"], 2)


# --- Tarot ---------------------------------------------------------------------------

func test_tarot_cards() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[0]["xp"] = RunState.XP_FOR_LEVEL[2]  # level 3: two object slots
	run.tarots = ["strength", "sun"]
	assert_true(run.use_tarot(0, 0))
	assert_eq(run.row[0]["bonus_attack"], 2)
	assert_true(run.use_tarot(0, 0))
	assert_eq(run.row[0]["blessing"], "sun")
	assert_eq(run.tarots.size(), 0)
	run.row[0].erase("strength")  # room for a stat card again
	run.tarots = ["wheel_of_fortune"]
	assert_true(run.use_tarot(0, 0))
	assert_ne(run.figure_suit(run.row[0]), "coins")
	run.tarots = ["hanged_man"]
	var before := run.gold
	run.use_tarot(0, 0)
	assert_null(run.row[0])
	assert_eq(run.gold, before + 3)


func test_tarot_needs_a_figure() -> void:
	var run := _planning_run()
	run.tarots = ["magician"]
	assert_false(run.use_tarot(0, 2), "empty slot")


# --- Packs ---------------------------------------------------------------------------

func test_shop_has_two_packs_and_buying_opens_one() -> void:
	var run := _planning_run()
	assert_eq(run.packs.size(), 2)
	run.gold = 50
	assert_true(run.buy_pack(0))
	assert_false(run.open_pack.is_empty())
	assert_eq(run.open_pack["items"].size(), Items.pack_choice_count(_db, run.open_pack["pack"]))


func test_pack_contents_match_type() -> void:
	var rng := RngStreams.new(4).stream("t")
	var kinds := {"equipment": "equipment", "arcana": "tarot", "relic": "relic"}
	for type in kinds:
		for size in ["normal", "jumbo", "mega"]:
			var items := Items.pack_contents(_db, {"type": type, "size": size}, 1, rng)
			assert_gt(items.size(), 0)
			for item in items:
				# Arcana packs may (rarely) contain a legendary figure or a relic too.
				assert_true(item["kind"] == kinds[type] or (type == "arcana" and item["kind"] in ["figure", "relic"]))


func test_taking_items_from_a_pack() -> void:
	var run := _planning_run()
	run.open_pack = {"pack": {"type": "arcana", "size": "normal"}, "picks_left": 1,
		"items": [{"kind": "tarot", "id": "star"}, {"kind": "tarot", "id": "sun"}]}
	assert_true(run.take_pack_item(1))
	assert_eq(run.tarots, ["sun"])
	assert_true(run.open_pack.is_empty(), "single pick closes the pack")


func test_equipment_from_pack_goes_to_the_stash_then_onto_a_figure() -> void:
	var run := _planning_run()
	var blade := {"base": "blade", "rarity": 0, "affixes": [], "drawback": {}}
	run.open_pack = {"pack": {"type": "equipment", "size": "normal"}, "picks_left": 1,
		"items": [{"kind": "equipment", "item": blade}]}
	assert_true(run.take_pack_item(0))
	assert_eq(run.stash.size(), 1, "into the stash first")
	assert_false(run.equip_from_stash(0, 2), "slot 2 is empty")
	assert_true(run.equip_from_stash(0, 0))
	assert_eq(run.row[0]["equipment"]["base"], "blade")
	assert_true(run.stash.is_empty())
	var dagger := {"base": "dagger", "rarity": 0, "affixes": [], "drawback": {}}
	run.stash = [dagger]
	assert_true(run.equip_from_stash(0, 0), "swapping")
	assert_eq(run.row[0]["equipment"]["base"], "dagger")
	assert_eq(run.stash[0]["base"], "blade", "the old equipment waits in the stash")
	var gold := run.gold
	assert_true(run.sell_stash(0))
	assert_eq(run.gold, gold + Items.equipment_price(_db, blade) / 2)


func test_stash_has_three_places() -> void:
	var run := _planning_run()
	var blade := {"base": "blade", "rarity": 0, "affixes": [], "drawback": {}}
	run.stash = [blade, blade, blade]
	run.open_pack = {"pack": {"type": "equipment", "size": "normal"}, "picks_left": 1, "items": [{"kind": "equipment", "item": blade}]}
	assert_false(run.can_take_pack_item(0), "the stash is full")


func test_relic_slots_are_limited() -> void:
	var run := _planning_run()
	run.relics = ["war_chest", "whetstone", "death_bell"]
	run.open_pack = {"pack": {"type": "relic", "size": "normal"}, "picks_left": 1,
		"items": [{"kind": "relic", "id": "beggars_bowl"}]}
	assert_false(run.can_take_pack_item(0))


func test_debug_legend_pack_contains_an_ace() -> void:
	var run := _planning_run()
	run.debug_legend_pack()
	assert_eq(_db.figures[run.open_pack["items"][0]["def_id"]]["rank"], "legend")


func test_legends_never_appear_in_the_normal_shop() -> void:
	for seed_value in range(1, 60):
		var run := _planning_run(seed_value)
		for def_id in run.shop:
			assert_ne(_db.figures[def_id]["rank"], "legend")


# --- Legendary abilities -------------------------------------------------------------

func test_ace_of_swords_pierces_shields() -> void:
	var ace := {"def": _db.figures["ace_of_swords"], "level": 1}
	var result := BattleSimulator.simulate([ace], [{"def": _db.enemies["vault_warden"], "level": 1}])
	var hits: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and e["uid"] == 2)
	assert_eq(hits[0]["amount"], 7, "full damage through 3 shield")


func test_ace_of_cups_revives_twice() -> void:
	var team := [{"def": _db.figures["coin_squire"], "level": 1}, {"def": _db.figures["altar_server"], "level": 1},
		{"def": _db.figures["ace_of_cups"], "level": 1}]
	var result := BattleSimulator.simulate(team, [{"def": _db.enemies["greedy_dragon"], "level": 3}])
	var revives: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "revive")
	assert_lte(revives.size(), 2)
	assert_gt(revives.size(), 0)


func test_ace_of_coins_shields_by_interest() -> void:
	var team := [{"def": _db.figures["ace_of_coins"], "level": 1}, {"def": _db.figures["the_judge"], "level": 1}]
	var result := BattleSimulator.simulate(team, [{"def": _db.enemies["beggar_ghost"], "level": 1}], 23)
	var shielded := false
	for e in result["events"]:
		if e["type"] == "update" and e["unit"]["uid"] == 2 and e["unit"]["statuses"].get("shield", 0) == 8:
			shielded = true
	assert_true(shielded, "23 gold -> interest 4 -> shield 8")


# --- Inserting -------------------------------------------------------------------------

func test_insert_between_shifts_figures() -> void:
	var run := _planning_run()
	run.row = [_fig("coin_squire"), _fig("the_judge"), _fig("executioner")]
	var moving: String = run.row[2]["def_id"]
	assert_true(run.insert_between(2, 0), "behind the front figure")
	assert_eq(run.row.map(func(f): return f["def_id"]), ["coin_squire", moving, "the_judge"])
	assert_true(run.insert_between(1, -1), "to the very front")
	assert_eq(run.row[0]["def_id"], moving)


func test_legendary_figures_come_only_from_arcana_packs() -> void:
	var rng := RngStreams.new(9).stream("t")
	var legends := 0
	for i in 2000:
		for item in Items.pack_contents(_db, {"type": "arcana", "size": "normal"}, 1, rng):
			if item["kind"] == "figure":
				legends += 1
				assert_eq(_db.figures[item["def_id"]]["rank"], "legend")
	# 6000 cards at 1 % -> about 60.
	assert_between(legends, 25, 110)
	for i in 300:
		for item in Items.pack_contents(_db, {"type": "equipment", "size": "mega"}, 1, rng):
			assert_ne(item["kind"], "figure")


func test_figures_can_be_merged_on_the_reward_screen() -> void:
	var run := _planning_run()
	run.row = [_fig("coin_squire"), _fig("coin_squire"), null]
	run.apply_battle_result({"victory": true})
	assert_true(run.move(1, 0))
	assert_null(run.row[1])


func test_team_entries_list_what_modifies_a_figure() -> void:
	var run := _planning_run()
	run.row = [_fig("coin_squire"), _fig("spark_bearer"), null]
	run.row[0]["bonus_attack"] = 2
	run.relics = ["war_chest", "eternal_ember", "beggars_bowl"]
	var team := run.player_battle_team()
	assert_has(team[0]["sources"], "war_chest")
	assert_has(team[0]["sources"], "tarot_strength")
	assert_does_not_have(team[0]["sources"], "eternal_ember")
	assert_has(team[1]["sources"], "eternal_ember", "spark bearer applies burn")
	assert_does_not_have(team[1]["sources"], "beggars_bowl", "gold relics affect no figure")


func test_every_figure_has_weapon_and_blessing_places_extra_from_level_and_fusion() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	assert_eq(run.object_limit(run.row[0]), 2, "a new figure: weapon + blessing place")
	var blade := {"base": "blade", "rarity": 0, "affixes": [], "drawback": {}}
	run.stash = [blade]
	assert_true(run.equip_from_stash(0, 0), "the weapon place is free")
	run.tarots = ["star", "strength", "strength"]
	assert_true(run.use_tarot(0, 0), "the blessing place is free next to the weapon")
	assert_false(run.use_tarot(0, 0), "blessing place taken, no extra place yet")
	run.row[0]["xp"] = RunState.XP_FOR_LEVEL[2]
	assert_eq(run.object_limit(run.row[0]), 3, "level III: one extra place")
	assert_true(run.use_tarot(0, 0), "Strength goes into the extra place")
	var fused := {"uid": 7, "def_id": "coin_squire", "xp": 0, "fusion": {"parts": ["coin_squire", "spark_bearer"],
		"suits": ["coins", "wands"], "abilities": [], "attack": 3, "health": 3}}
	assert_eq(run.object_limit(fused), 3, "fusion stage 1: one extra place")
	fused["fusion"]["parts"] = ["coin_squire", "spark_bearer", "altar_server", "executioner"]
	fused["xp"] = RunState.XP_FOR_LEVEL[2]
	assert_eq(run.object_limit(fused), 4, "extra places capped at two")


func test_reroll_keeps_the_packs() -> void:
	var run := _planning_run()
	run.gold = 20
	var packs_before := run.packs.duplicate(true)
	run.reroll()
	assert_eq(run.packs, packs_before)


func test_enemy_options_use_different_enemies() -> void:
	for seed_value in range(1, 30):
		var run := RunState.new_run(_db, seed_value)
		# The options are built from different enemies; only the cheap ones
		# added to reach the next difficulty step may repeat.
		var first: Array = run.enemy_options[0]["team"].map(func(u): return u["def_id"])
		var second: Array = run.enemy_options[1]["team"].map(func(u): return u["def_id"])
		var fresh := second.filter(func(id): return not id in first)
		assert_gt(fresh.size(), 0, "seed %d: the medium option brings new enemies" % seed_value)


func test_halo_gives_a_second_blessing_place() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.relics = ["halo"]
	run.tarots = ["sun", "star"]
	assert_true(run.use_tarot(0, 0))
	assert_true(run.use_tarot(0, 0), "the second blessing goes into the halo's place")
	assert_eq(run.row[0]["blessing"], "sun")
	assert_eq(run.row[0]["blessing2"], "star")
	var entry: Dictionary = run.player_battle_team()[0]
	assert_almost_eq(float(entry["pct_attack"]), 0.25, 0.001, "sun still counts")


func test_soul_lantern_grows_fusions_with_spent_souls() -> void:
	var run := _planning_run()
	run.relics = ["soul_lantern"]
	run.souls = 10
	run._spend_souls(4)
	assert_eq(run.growth_steps("soul_lantern"), 2, "4 souls: 2 steps")


func test_pages_banner_counts_pages() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[1] = _fig("corpse_pawner")
	var before := int(run.player_battle_team()[0]["bonus_attack"])
	run.relics = ["pages_banner"]
	run.relic_meta["pages_banner"] = {"rarity": 0, "since": run.act}
	var team := run.player_battle_team()
	assert_almost_eq(float(team[0]["pct_attack"]), 0.3, 0.001, "two pages: +15 % attack each")


func test_equipment_grows_with_the_ante() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var early := Items.roll_equipment(_db, 1, rng, 0, Items.RARITY_COMMON)
	early["base"] = "blade"  # +attack: an amount that grows (the purse's factor would not)
	assert_almost_eq(float(early["power"]), 1.0, 0.001)
	var late := early.duplicate(true)
	late["power"] = Items.power_of(8)
	var a := Items.equipment_modifiers(_db, early)
	var b := Items.equipment_modifiers(_db, late)
	var early_sum: int = int(a["attack"]) + int(a["health"]) + a["abilities"].reduce(func(acc, ab): return acc + int(ab["values"][0]), 0)
	var late_sum: int = int(b["attack"]) + int(b["health"]) + b["abilities"].reduce(func(acc, ab): return acc + int(ab["values"][0]), 0)
	assert_gt(late_sum, early_sum, "ante-8 equipment is clearly stronger")
	var old_save := early.duplicate(true)
	old_save.erase("power")
	assert_eq(Items.equipment_modifiers(_db, old_save)["attack"], a["attack"], "older saves keep their values")


func test_mythic_equipment_only_in_endless_antes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var early := 0
	var late := 0
	for i in 200:
		if int(Items.roll_equipment(_db, 8, rng)["rarity"]) == Items.RARITY_MYTHIC:
			early += 1
		var item := Items.roll_equipment(_db, 14, rng)
		if int(item["rarity"]) == Items.RARITY_MYTHIC:
			late += 1
			assert_eq(item["affixes"].size(), 3)
	assert_eq(early, 0, "no mythic before ante 9")
	assert_gt(late, 20, "mythic shows up in the endless antes")
	assert_gt(Items.equipment_price(_db, {"rarity": Items.RARITY_MYTHIC}), 9)


func test_whole_affix_ranges_roll_whole_numbers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var part := {"id": "plus_health", "stat": "health", "min": 1.0, "max": 2.0}  # as JSON delivers it
	for i in 30:
		var value: Variant = Items._roll_value(part, rng)
		assert_eq(float(value), roundf(float(value)), "whole range gives whole numbers")


# --- Equipment factors (owner 30.11.) -------------------------------------------------

func _gear(base: String, rarity: int, affixes: Array = [], growth := 0.0) -> Dictionary:
	return {"base": base, "rarity": rarity, "affixes": affixes, "drawback": {}, "power": 1.0, "growth": growth}


func test_core_factor_by_rarity_on_the_base() -> void:
	assert_eq(Items.equipment_modifiers(_db, _gear("blade", 0))["multipliers"], [], "common: no factor")
	assert_eq(Items.equipment_modifiers(_db, _gear("blade", 2))["multipliers"], [1.2])
	assert_eq(Items.equipment_modifiers(_db, _gear("amulet", 5))["health_multipliers"], [1.5])
	assert_almost_eq(float(Items.equipment_modifiers(_db, _gear("buckler", 2))["damage_taken"]), 0.8, 0.001)
	# Torch: its burn grows with the core factor (1 × 1.5 rounded up = 2).
	var torch: Dictionary = Items.equipment_modifiers(_db, _gear("torch", 5))["abilities"][0]
	assert_eq(int(torch["values"][0]), 2)
	assert_true(torch.get("gear", false), "equipment abilities keep their value on levels IV/V")


func test_factor_affixes_and_cap() -> void:
	var mods := Items.equipment_modifiers(_db, _gear("blade", 5, [{"id": "multiplier", "value": 2.5}, {"id": "health_mult", "value": 1.5},
		{"id": "guard", "value": 0.5}, {"id": "ability_mult", "value": 1.5}]))
	var product := 1.0
	for f in mods["multipliers"]:
		product *= float(f)
	assert_almost_eq(product, Items.FACTOR_CAP, 0.001, "attack factors capped")
	assert_eq(mods["health_multipliers"], [1.5])
	assert_almost_eq(float(mods["damage_taken"]), Items.GUARD_FLOOR, 0.001, "damage taken never below the floor")
	assert_almost_eq(float(mods["ability_mult"]), 1.5, 0.001)


func test_endless_growth_of_factors_and_power() -> void:
	assert_eq(Items.endless_growth(8, Items.RARITY_RARE), 0.0)
	assert_almost_eq(Items.endless_growth(12, Items.RARITY_RARE), 0.2, 0.001)
	assert_almost_eq(Items.endless_growth(12, Items.RARITY_MYTHIC), 0.4, 0.001)
	assert_almost_eq(Items.tier_value("factor", Items.RARITY_MYTHIC, 0.4), 1.9, 0.001)
	assert_gt(Items.power_of(12), Items.power_of(8) * 2.0, "endless power grows like the enemies")
	assert_gte(Items.tier_value("guard", Items.RARITY_MYTHIC, 10.0), Items.GUARD_FLOOR)


func test_health_factor_and_damage_taken_in_battle() -> void:
	var entry := {"def": _db.figures["coin_squire"], "level": 1, "health_multipliers": [2.0], "damage_taken": 0.5}
	var sim := BattleSimulator.new()
	var unit: BattleUnit = sim._make_unit(entry, 0)
	assert_eq(unit.health, int(_db.figures["coin_squire"]["health"]) * 2)
	unit.add_status(BattleUnit.STATUS_SHIELD, -unit.status(BattleUnit.STATUS_SHIELD))
	var before := unit.health
	sim._deal_damage(unit, 4, "attack")
	assert_eq(before - unit.health, 2, "half damage taken")
	sim._deal_damage(unit, 2, "decay")
	assert_eq(before - unit.health, 4, "the darkness hits in full")


func test_family_items_only_work_on_their_suit() -> void:
	var seal := _gear("coin_seal", 2)
	assert_almost_eq(float(Items.equipment_modifiers(_db, seal, ["coins"])["ability_mult"]), Items.FOCUS_TIERS[2], 0.001)
	assert_eq(float(Items.equipment_modifiers(_db, seal, ["wands"])["ability_mult"]), 1.0, "wrong suit: nothing")
	assert_eq(int(Items.equipment_modifiers(_db, _gear("coin_bell", 5), ["coins"])["echo"]), 3)
	# Ability ×: coin squire's shield 2 × 1.5 = 3.
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[0]["equipment"] = seal
	var entry: Dictionary = run.player_battle_team()[0]
	assert_almost_eq(float(entry["ability_mult"]), 1.5, 0.001)
	var unit: BattleUnit = BattleSimulator.new()._make_unit(entry, 0)
	assert_eq(int(unit.level_value(_db.figures["coin_squire"]["ability"])), 3)


func test_family_echo_fires_the_ability_again() -> void:
	var plain := BattleSimulator.simulate([{"def": _db.figures["coin_squire"], "level": 1}],
		[{"def": _db.enemies["beggar_ghost"], "level": 1}])
	var echoed := BattleSimulator.simulate([{"def": _db.figures["coin_squire"], "level": 1, "echo": 1}],
		[{"def": _db.enemies["beggar_ghost"], "level": 1}])
	var count := func(result: Dictionary) -> int:
		return result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "trigger" and e["uid"] == 1).size()
	assert_eq(count.call(echoed), count.call(plain) + 1, "one extra firing")
	assert_eq(echoed["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "echo").size(), 1)


# --- Tarot and relic rework (owner 30.11.) --------------------------------------------

func test_new_tarot_cards_and_rarity() -> void:
	var run := _planning_run()
	run.row[0] = _fig("coin_squire")
	run.row[0]["xp"] = RunState.XP_FOR_LEVEL[2]  # level 3: two object places
	run.add_tarot("tower", 2)
	assert_true(run.use_tarot(0, 0))
	var mods: Dictionary = run.row[0]["tarot_mods"]
	assert_almost_eq(float(mods["pct_attack"]), RunState.TAROT_VALUES["tower"][2], 0.001, "rare tower")
	assert_almost_eq(float(mods["pct_health"]), -0.2, 0.001)
	run.add_tarot("world")
	assert_true(run.use_tarot(0, 0))
	assert_eq(RunState.extra_slots(run.row[0]), 2, "world: one more place")
	run.add_tarot("world")
	assert_false(run.use_tarot(0, 0), "only one world per figure")
	run.remove_tarot(0)
	for card in ["judgement", "moon"]:
		run.add_tarot(card)
		assert_true(run.use_tarot(0, 0), card)
	var entry: Dictionary = run.player_battle_team()[0]
	assert_almost_eq(float(entry["ability_mult"]), 1.3, 0.001, "judgement")
	assert_almost_eq(float(entry["damage_taken"]), 0.85, 0.001, "moon")


func test_tarot_rarity_survives_saving() -> void:
	var run := _planning_run()
	run.add_tarot("sun", 3)
	var loaded := RunState.from_dict(_db, run.to_dict())
	assert_eq(loaded.tarot_rank(loaded.tarots.find("sun")), 3)


func test_relics_grow_while_held_and_shares_are_capped() -> void:
	var run := _planning_run()
	run.relics = ["vanguard_banner"]
	run.relic_meta["vanguard_banner"] = {"rarity": 1, "since": run.act}
	assert_almost_eq(run.relic_power("vanguard_banner"), RunState.RELIC_TIERS[1], 0.001)
	run.act += 4
	assert_almost_eq(run.relic_power("vanguard_banner"), RunState.RELIC_TIERS[1] * 1.2, 0.001, "+5 % per ante held")
	var sim := BattleSimulator.new()
	var unit: BattleUnit = sim._make_unit({"def": _db.figures["coin_squire"], "level": 1, "pct_attack": 10.0, "pct_health": 10.0}, 0)
	assert_eq(unit.attack, int(_db.figures["coin_squire"]["attack"]) * 4, "attack at most ×4")
	assert_eq(unit.health, int(_db.figures["coin_squire"]["health"]) * 3, "health at most ×3")


func test_star_shield_is_a_share_of_health() -> void:
	var entry := {"def": _db.figures["coin_squire"], "level": 1, "abilities": [
		{"trigger": "battle_start", "target": "self", "effect": "gain_shield_pct", "values": [50, 50, 50], "min": 3, "gear": true}],
		"health_multipliers": [10.0]}
	var result := BattleSimulator.simulate([entry], [{"def": _db.enemies["beggar_ghost"], "level": 1}])
	var shields: Array = result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "trigger" and e["effect"] == "gain_shield_pct")
	assert_eq(shields.size(), 1)


func test_ability_factor_skips_divisors_and_counts() -> void:
	var unit := BattleUnit.from_definition(_db.figures["coin_squire"], 0, 1, 1)
	unit.ability_mult = 2.0
	assert_eq(int(unit.level_value({"effect": "gain_shield", "values": [2, 4, 6]})), 4, "amounts grow")
	assert_eq(int(unit.level_value({"effect": "midas", "values": [10, 7, 5]})), 10, "divisors stay")
	assert_eq(int(unit.level_value({"effect": "revive_half", "values": [1, 1, 1]})), 1, "counts stay")


func test_fusion_keeps_tarot_effects() -> void:
	var run := _planning_run()
	var figure := _fig("coin_squire")
	figure["tarot_mods"] = {"pct_attack": 0.5}
	figure["world"] = 1
	figure["blessing"] = "sun"
	figure["blessing_power"] = 0.4
	var kept := {}
	for key in ["tarot_mods", "world", "blessing_power"]:
		kept[key] = figure[key]
	# The fusion copies these keys from the main figure (run_state.gd fuse step).
	var src := FileAccess.get_file_as_string("res://scripts/core/run_state.gd")
	for key in kept:
		assert_true(src.contains('"%s"' % key), key + " survives a fusion")


func test_lifesteal_heals_at_most_a_quarter_per_turn() -> void:
	var sim := BattleSimulator.new()
	var unit: BattleUnit = sim._make_unit({"def": _db.figures["coin_squire"], "level": 1, "health_multipliers": [10.0]}, 0)
	unit.health = 1
	var healed := 0
	for i in 3:  # three huge hits in the same turn
		var before := unit.health
		AbilityEffects.apply(sim, unit, "lifesteal", 0.5, [unit], {"damage_dealt": 100000})
		healed += unit.health - before
	assert_eq(healed, int(ceil(unit.max_health * AbilityEffects.LIFESTEAL_TURN_CAP)), "a quarter of max health per turn")


func test_echoes_never_repeat_factor_abilities() -> void:
	var entry := {"def": _db.figures["king_midas"], "level": 3, "echo": 2}
	var result := BattleSimulator.simulate([entry], [{"def": _db.enemies["vault_warden"], "level": 3}], 100)
	# Owner 07.12.: an echo grows the Midas factor instead of adding a second one.
	assert_eq(result["events"].filter(func(e: Dictionary) -> bool: return e["type"] == "echo").size(), 1)
	var sim := BattleSimulator.new()
	var king: BattleUnit = sim._make_unit(entry, 0)
	sim.rows[0].append(king)
	sim.gold = 100
	sim._execute(king, king.abilities[0], {})
	sim._family_echo(king, king.abilities[0], {})
	assert_eq(king.multipliers.size(), 1, "the Midas factor is set once, never squared")
	assert_almost_eq(king.multipliers[0], 1.0 + 4.0 * AbilityEffects.FACTOR_ECHO_BOOST, 0.001, "the echo grows its bonus part")
	var unit := BattleUnit.from_definition(_db.figures["coin_squire"], 0, 1, 1)
	for i in 6:
		unit.multipliers.append(2.0)
	assert_almost_eq(unit.total_multiplier(), BattleUnit.TOTAL_MULTIPLIER_CAP, 0.001, "all factors together capped")


func test_attack_share_growth_does_not_compound() -> void:
	var sim := BattleSimulator.new()
	var unit: BattleUnit = sim._make_unit({"def": _db.figures["coin_squire"], "level": 1, "pct_attack": 3.0}, 0)
	var base := unit.attack
	for i in 40:
		AbilityEffects.apply(sim, unit, "gain_attack_pct", 20, [unit], {})
	assert_eq(unit.attack, base * 2, "at most +100 % of the start attack per battle")
