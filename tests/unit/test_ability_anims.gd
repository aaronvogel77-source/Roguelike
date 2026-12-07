extends GutTest
## Owner 06.12.: every ability shows who casts it and on whom it lands, with
## PixelLab animations per effect type (cast on the caster, receive on every
## target), for player and enemy figures.

var _db: ContentDb


func before_all() -> void:
	_db = ContentDb.load_default()


## Every effect named anywhere in the content (figures, enemies, fusions,
## items, regions, meta) plus the ones the simulator fires on its own.
func _all_effects() -> Array:
	var effects := {"apply_burn": true, "gain_shield": true, "copy_ability": true, "overflow": true}
	var pattern := RegEx.create_from_string("\"effect\":\\s*\"([a-z_]+)\"")
	for file in DirAccess.get_files_at("res://data"):
		if file.ends_with(".json"):
			for found in pattern.search_all(FileAccess.get_file_as_string("res://data/" + file)):
				effects[found.get_string(1)] = true
	return effects.keys()


func test_every_effect_has_an_animation_type() -> void:
	var effects := _all_effects()
	assert_gt(effects.size(), 40, "the content's effects were found")
	for effect in effects:
		assert_true(AbilityAnim.EFFECT_FX.has(effect), "'%s' is mapped to an animation type" % effect)
		assert_has(AbilityAnim.TYPES, AbilityAnim.fx_for_effect(effect), effect)


func test_every_type_has_cast_and_receive_strips() -> void:
	for fx_type in AbilityAnim.TYPES:
		for role in AbilityAnim.ROLES:
			var key := "%s_%s" % [fx_type, role]
			assert_true(AbilityAnim.META.has(key), key + " has its frame data")
			if not AbilityAnim.META.has(key):
				continue
			var meta: Array = AbilityAnim.META[key]
			var found := 0
			for layer in ["back", "front"]:
				var strip := AbilityAnim.strip(fx_type, role, layer)
				if strip != null:
					found += 1
					assert_eq(strip.get_width(), int(meta[0]) * int(meta[4]), key + " " + layer + ": one row of frames")
			assert_gt(found, 0, key + " has a picture")
			assert_between(AbilityAnim.length(fx_type, role), 0.3, 1.2, key + " is short")


func _start_event() -> Dictionary:
	var result := BattleSimulator.simulate([{"def": _db.figures["ash_king"], "level": 1}, {"def": _db.figures[_db.figures.keys()[0]], "level": 1}],
		[{"def": _db.enemies[_db.enemies.keys()[0]], "level": 1}], 0)
	return result["events"][0]


func test_an_ability_plays_cast_on_the_caster_and_receive_on_each_target() -> void:
	var stage := BattleStage.new()
	stage.size = Vector2(1200, 520)
	add_child_autofree(stage)
	stage.setup(_start_event(), _db)
	await wait_frames(1)
	var uids := stage.uids()
	var enemy_uid: int = uids.filter(func(u: int) -> bool: return stage.actor(u).is_enemy)[0]
	var player_uid: int = uids.filter(func(u: int) -> bool: return not stage.actor(u).is_enemy)[0]
	stage.ability_fx(player_uid, "burn", [enemy_uid], 1.0, "apply_burn")
	var on_caster := stage._anims.filter(func(e: Dictionary) -> bool: return e["actor"] == stage.actor(player_uid))
	var on_target := stage._anims.filter(func(e: Dictionary) -> bool: return e["actor"] == stage.actor(enemy_uid))
	assert_gt(on_caster.size(), 0, "the caster plays the cast animation")
	assert_gt(on_target.size(), 0, "the target plays the receive animation")
	for entry in on_target:
		assert_true((entry["sprite"] as Sprite2D).flip_h, "an enemy's effect faces its way")
	# An enemy casting on itself: both parts on the same figure.
	stage.ability_fx(enemy_uid, "shield", [enemy_uid], 1.0, "gain_shield")
	await wait_seconds(1.6)
	assert_eq(stage.playing_anims(), 0, "every animation ends")
	var nodes := stage._anim_layer.get_child_count() + stage._anim_back.get_child_count()
	stage.ability_fx(player_uid, "burn", [enemy_uid], 1.0, "apply_burn")
	assert_eq(stage._anim_layer.get_child_count() + stage._anim_back.get_child_count(), nodes, "sprites are reused, not created again")
