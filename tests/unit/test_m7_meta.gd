extends GutTest
## M7: Seelenglut, vault chests, upgrades, occultists, locked content, saving.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func test_soul_conversion_shrinks_and_is_capped() -> void:
	assert_eq(MetaState.glut_for_souls(_db, 0), 0)
	assert_eq(MetaState.glut_for_souls(_db, 5), 5)
	assert_eq(MetaState.glut_for_souls(_db, 10), 7, "5 + 5 × 0.5")
	assert_eq(MetaState.glut_for_souls(_db, 14), 8, "+ 4 × 0.25")
	assert_eq(MetaState.glut_for_souls(_db, 100), 12, "cap")


func test_everything_is_open_from_the_start() -> void:
	var meta := MetaState.new()
	var run := RunState.new_run(_db, 3, meta.run_options(_db, "novice"))
	assert_eq(run.db.legendary_figures().size(), 4, "aces are in every run")
	var relic_ids: Array = run.db.items["relics"].map(func(r: Dictionary) -> String: return r["id"])
	assert_true("death_bell" in relic_ids)
	assert_true("duel" in run.db.items["events"]["ids"])
	assert_true("hanged_man" in run.db.items["tarot"])


func test_skin_packs_by_rarity_and_refunds() -> void:
	var meta := MetaState.new()
	meta.glut = 100000
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pool := MetaState.chest_pool(_db)
	assert_gt(pool.size(), 5)
	for entry in pool:
		assert_false(MetaState.cosmetic(_db, entry[1]).get("default", false), "defaults are not in packs")
	var counts := {"rare": 0, "epic": 0, "legendary": 0}
	for pack in ["bronze", "silver", "gold"]:
		var size := int(MetaState.chest(_db, pack)["size"])
		for i in 40:
			var before := meta.glut
			var found := meta.open_chest(_db, pack, rng)
			assert_eq(found.size(), size, "%s: %d finds" % [pack, size])
			var ids := found.map(func(f: Dictionary) -> String: return f["id"])
			for id in ids:
				assert_eq(ids.count(id), 1, "never the same skin twice in one pack")
			var refund := 0
			for f in found:
				counts[f["rarity"]] += 1
				if pack == "gold":
					assert_ne(f["rarity"], "rare", "gold packs are at least epic")
				if not f["new"]:
					assert_eq(int(f["refund"]), MetaState.duplicate_refund(_db, f["id"]))
				refund += int(f["refund"])
				assert_true(f["id"] in meta.cosmetics)
			var sets := meta.last_sets.size() * int(_db.meta["set_glut"])  # a completed suit set pays too
			assert_eq(meta.glut, before - int(MetaState.chest(_db, pack)["price"]) + refund + sets)
	assert_gt(counts["legendary"], 0)
	assert_gt(counts["rare"], counts["legendary"])
	assert_eq(MetaState.duplicate_refund(_db, "skin_hell_executioner"), 50)
	var poor := MetaState.new()
	assert_eq(poor.open_chest(_db, "bronze", rng), [], "not enough glut")


func test_new_crypt_upgrades() -> void:
	var meta := MetaState.new()
	meta.glut = 1000
	for id in ["start_tarot", "start_tarot", "interest_cap", "start_level", "glut_gain"]:
		assert_true(meta.buy_upgrade(_db, id), id)
	var plain := RunState.new_run(_db, 3, MetaState.new().run_options(_db, "novice"))
	var run := RunState.new_run(_db, 3, meta.run_options(_db, "novice"))
	assert_eq(run.tarots.size(), 2, "two tarot cards at the start")
	assert_eq(run.figure_level(run.row[0]), 2, "the first figure starts on level II")
	assert_eq(run.interest_cap(), plain.interest_cap() + 1)
	run.stage = RunState.Stage.LOST
	run.souls = 5
	plain.stage = RunState.Stage.LOST
	plain.souls = 5
	var base := int(MetaState.new().finish_run(plain)["glut"])
	assert_eq(int(meta.finish_run(run)["glut"]), int(round(base * 1.1)), "+10 % glut")


func test_upgrades_cost_more_per_level_and_apply() -> void:
	var meta := MetaState.new()
	meta.glut = 200
	assert_eq(meta.upgrade_price(_db, "start_gold"), 25)
	assert_true(meta.buy_upgrade(_db, "start_gold"))
	assert_eq(meta.upgrade_price(_db, "start_gold"), 50)
	assert_true(meta.buy_upgrade(_db, "start_soul"))
	assert_true(meta.buy_upgrade(_db, "cheap_reroll"))
	var run := RunState.new_run(_db, 3, meta.run_options(_db, "novice"))
	assert_eq(run.gold, 7)
	assert_eq(run.souls, 1)
	run.choose_enemy(0)
	assert_eq(run.reroll_price(), 4, "first reroll 5 - 1")
	run.gold = 20
	run.reroll()
	assert_eq(run.reroll_price(), 7, "5 + 2 per reroll")


func test_heroes_free_or_by_quest() -> void:
	var meta := MetaState.new()
	assert_true("usurer" in meta.occultists, "the Usurer is a starting hero")
	var usurer := RunState.new_run(_db, 3, meta.run_options(_db, "usurer"))
	assert_eq(usurer.gold, 4)
	assert_eq(usurer.row[0]["def_id"], "coin_squire")
	assert_false(usurer.hero.is_empty(), "the run has its hero")
	# The fencer through a won run (quest "win 1 run").
	var won := RunState.new_run(_db, 3)
	won.stage = RunState.Stage.WON
	won.souls = 6
	var summary := meta.finish_run(won)
	assert_true("fencer" in summary["occultists"])
	var fencer := RunState.new_run(_db, 3, meta.run_options(_db, "fencer"))
	assert_eq(fencer.slot_count(), 4)
	fencer.gold = 50
	assert_eq(fencer.interest(), 0)
	# Quest progress over runs: own deaths add up.
	var lost := RunState.new_run(_db, 4)
	lost.run_stats = {"deaths": 31}
	lost.stage = RunState.Stage.LOST
	assert_true("gravedigger" in meta.finish_run(lost)["occultists"])


func test_save_round_trip_and_run_meta_survives_serialization() -> void:
	var meta := MetaState.new()
	meta.glut = 33
	meta.unlocked.append("relics:death_bell")
	meta.discover("figures", "executioner")
	var copy := MetaState.from_dict(JSON.parse_string(JSON.stringify(meta.to_dict())))
	assert_eq(copy.glut, 33)
	assert_true(copy.is_unlocked("relics", "death_bell"))
	assert_true(copy.is_discovered("figures", "executioner"))
	var run := RunState.new_run(_db, 9, meta.run_options(_db, "novice"))
	var loaded := RunState.from_dict(_db, str_to_var(var_to_str(run.to_dict())))  # the autosave format
	assert_eq(JSON.stringify(loaded.to_dict()), JSON.stringify(run.to_dict()))


func test_cosmetics_only_from_packs_and_equip() -> void:
	var meta := MetaState.new()
	meta.glut = 300
	assert_false(meta.buy_cosmetic(_db, "back_blood"), "no direct buying any more")
	meta.cosmetics.append("back_blood")
	meta.cosmetics.append("skin_hell_executioner")
	assert_true(meta.equip(_db, "back_blood"))
	assert_eq(meta.equipped["back"], "back_blood")
	meta.equip(_db, "skin_hell_executioner")
	assert_eq(meta.equipped["skins"]["executioner"], "skin_hell_executioner")
	meta.equip(_db, "skin_hell_executioner")
	assert_false(meta.equipped["skins"].has("executioner"), "equipping again takes the skin off")


func test_packs_prefer_new_items_and_glut_gain_rounds_up() -> void:
	var meta := MetaState.new()
	meta.glut = 100000
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rare_count := MetaState._of_rarity(_db, "rare").size()
	# Bronze packs that roll "rare" never repeat a rare item before all are found.
	var seen_rare: Array = []
	for i in 200:
		for f in meta.open_chest(_db, "bronze", rng):
			if f["rarity"] == "rare" and seen_rare.size() < rare_count:
				assert_true(f["new"], "bad-luck protection: new before duplicates")
				seen_rare.append(f["id"])
	assert_eq(seen_rare.size(), rare_count)
	var gain := MetaState.new()
	gain.upgrades["glut_gain"] = 1
	assert_eq(gain._with_glut_gain(4), 5, "+10 % rounds up, so small sums gain too")
	assert_eq(gain._with_glut_gain(0), 0)


func test_completing_a_suit_wins_its_set_back_once() -> void:
	var db := ContentDb.load_default()
	var meta := MetaState.new()
	var skins := MetaState.set_skins(db, "cups")
	assert_gt(skins.size(), 1)
	for c in MetaState.chest_pool(db):
		assert_ne(String(c[1]), "back_set_cups", "set backs are never in a pack")
	for id in skins.slice(1):
		meta.cosmetics.append(id)
	assert_eq(meta.check_sets(db), [], "one cup skin still missing")
	meta.cosmetics.append(skins[0])
	var glut := meta.glut
	assert_eq(meta.check_sets(db), ["back_set_cups"])
	assert_eq(meta.glut, glut + int(db.meta["set_glut"]))
	assert_eq(meta.check_sets(db), [], "only once")
	assert_true(meta.equip(db, "back_set_cups"))


func test_every_legendary_skin_has_names_and_its_effect() -> void:
	var csv := FileAccess.get_file_as_string("res://translations/strings.csv")
	var db := ContentDb.load_default()
	for skin_id in FigureArt.PIXEL_SKIN_FX:
		assert_eq(String(MetaState.cosmetic(db, skin_id).get("rarity", "")), "legendary", skin_id)
		for prefix in ["COSMETIC_", "SPECIAL_"]:
			assert_true(csv.contains("\n" + prefix + String(skin_id).to_upper() + ","), prefix + skin_id)
		assert_true(FigureArt.FX_COLORS.has(FigureArt.skin_fx(skin_id)), skin_id)
		assert_true(ResourceLoader.exists("res://assets/sprites_test/fx_%s.png" % FigureArt.skin_fx(skin_id)), skin_id)
