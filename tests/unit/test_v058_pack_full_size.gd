extends GutTest
## Owner 09.12.: opening a pack shows the cards at full size right away,
## where the pick screen shows them (no jump afterwards); notes keep clear of the notch.


func _face() -> Control:
	var face := Control.new()
	face.custom_minimum_size = Vector2(100, 150)
	return face


func test_cards_land_on_their_pick_rects() -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	add_child_autofree(holder)
	var opening := PackOpening.create([{"face": _face(), "rarity": 0}, {"face": _face(), "rarity": 1}], "Test")
	var rects := [Rect2(200, 150, 200, 300), Rect2(600, 150, 200, 300)]
	opening.target_rect = func(i: int) -> Rect2: return rects[i]
	holder.add_child(opening)
	# The pack tears open by itself, then deals (the cards then turn one by one:
	# that squeezes the width for a moment, so centre and height are checked).
	await wait_until(func() -> bool: return opening._slots.size() == 2, 5.0)
	await wait_seconds(0.5)
	for i in 2:
		var root: Control = opening._slots[i]["root"]
		var shown: Rect2 = root.get_global_transform() * Rect2(Vector2.ZERO, root.size)
		assert_almost_eq(shown.get_center().x, rects[i].get_center().x, 1.0, "card %d centre" % i)
		assert_almost_eq(shown.position.y, rects[i].position.y, 1.0, "card %d top" % i)
		assert_almost_eq(shown.size.y, rects[i].size.y, 1.0, "card %d full height" % i)


func test_free_spot_keeps_clear_of_the_notch() -> void:
	var before: Array = SafeArea.current
	SafeArea.current = [60.0, 0.0, 60.0, 0.0]
	var at := FreeSpot.find(Vector2(200, 50), Rect2(0, 100, 40, 40), [], Vector2(852, 393), 10.0)
	assert_gte(at.x, 68.0, "not in the left notch")
	at = FreeSpot.find(Vector2(200, 50), Rect2(812, 100, 40, 40), [], Vector2(852, 393), 10.0)
	assert_lte(at.x + 200.0, 852.0 - 68.0, "not in the right notch")
	SafeArea.current = before
