extends GutTest
## Wegweiser: the shop marks figures that continue a fusion path with the row,
## and sometimes offers such a partner on purpose.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


func test_path_partner_names_the_row_figure() -> void:
	assert_eq(Fusion.path_partner(_db, ["coin_squire"], "gold_armored"), "coin_squire")
	assert_eq(Fusion.path_partner(_db, ["coin_squire"], "spark_bearer"), "", "no path, no mark")


func test_shop_sometimes_offers_a_path_partner() -> void:
	var offered := 0
	for seed_value in 60:
		var run := RunState.new_run(_db, seed_value)
		run.row[0] = run._new_figure("spark_bearer")
		run._roll_shop()
		for id in run.shop:
			if id != "" and Fusion.path_partner(_db, ["spark_bearer"], String(id)) != "":
				offered += 1
				break
	assert_gt(offered, 10, "with a row figure, a partner shows up in a good share of shops")


func test_rerolls_also_offer_path_partners() -> void:
	var offered := 0
	for seed_value in 40:
		var run := RunState.new_run(_db, seed_value)
		run.row[0] = run._new_figure("spark_bearer")
		run.gold = 99
		run.stage = RunState.Stage.PLANNING
		assert_true(run.reroll())
		if run.shop.any(func(id): return id != "" and Fusion.path_partner(_db, ["spark_bearer"], String(id)) != ""):
			offered += 1
	assert_gt(offered, 6, "a share of rerolled shops shows a partner")
