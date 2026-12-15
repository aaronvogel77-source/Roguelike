extends GutTest
## Content files load and are well-formed; RNG streams are reproducible.


func test_slice_content_counts() -> void:
	var db := ContentDb.load_default()
	assert_eq(db.regular_figures().size(), 20, "20 player figures (4 court cards per suit + 4 from v0.50)")
	assert_eq(db.legendary_figures().size(), 4, "4 legendary aces")
	assert_eq(db.regular_enemies(99, "coins").size(), 17, "17 coin-region enemies (6 elites from ante 2, 1 from ante 5)")
	assert_eq(db.regular_enemies(1, "coins").size(), 10, "10 of them in act 1")


func test_every_suit_has_every_rank() -> void:
	var db := ContentDb.load_default()
	for suit in ContentDb.SUITS:
		var ranks: Array = []
		for figure in db.regular_figures():
			if figure["suit"] == suit:
				ranks.append(figure["rank"])
		for rank in ContentDb.RANKS:
			assert_has(ranks, rank, "suit %s has a %s" % [suit, rank])
		assert_eq(ranks.size(), 5, "suit %s: 4 court cards + 1 new figure" % suit)


func test_every_name_has_a_translation() -> void:
	TranslationServer.set_locale("de")
	var db := ContentDb.load_default()
	for definition in db.figures.values() + db.enemies.values():
		var key := ContentDb.name_key(definition)
		assert_ne(tr(key), key, "missing translation for " + key)


func test_stats_are_positive() -> void:
	var db := ContentDb.load_default()
	for definition in db.figures.values() + db.enemies.values():
		assert_gte(int(definition["attack"]), 0, definition["id"])
		assert_gt(int(definition["health"]), 0, definition["id"])


func test_rng_streams_are_reproducible_and_independent() -> void:
	var a := RngStreams.new(42)
	var b := RngStreams.new(42)
	assert_eq(a.stream("shop").randi(), b.stream("shop").randi())
	# Drawing from one stream must not change another.
	var c := RngStreams.new(42)
	c.stream("enemy_gen").randi()
	c.stream("enemy_gen").randi()
	var d := RngStreams.new(42)
	assert_eq(c.stream("shop").randi(), d.stream("shop").randi())
	assert_ne(RngStreams.new(42).stream("shop").randi(), RngStreams.new(43).stream("shop").randi())


func test_every_figure_has_fusion_name_parts() -> void:
	# Fused figures are named "<stem of partner>-<core of main>": both keys must exist.
	var keys := {}
	for line in FileAccess.get_file_as_string("res://translations/strings.csv").split("\n"):
		keys[line.get_slice(",", 0).trim_prefix("\"").trim_suffix("\"")] = true
	for id in ContentDb.load_default().figures.keys():
		var def: Dictionary = ContentDb.load_default().figures[id]
		if def.has("fusion") or def.get("recipe", false) or String(def.get("rank", "")) == "legend" or def.get("salvo", false):
			continue
		assert_true(keys.has("NAME_STEM_" + String(id).to_upper()), "stem for " + id)
		assert_true(keys.has("NAME_CORE_" + String(id).to_upper()), "core for " + id)
