class_name FreeSpot
extends RefCounted
## Layout rule: notes, hints and guide texts never cover buttons, cards or
## text. find() tries the places around a target (below, above, beside, and
## shifted versions) and takes the one that covers the least.


## Screen rects of every visible button, card and text under root
## (descendants of the nodes in `exclude` do not count).
static func obstacles(root: Node, exclude: Array) -> Array:
	var rects: Array = []
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		if not (control is Button or control is Label or control is RichTextLabel or control is UnitCard or control is ObjectCard or control is SlotView):
			continue
		var skip := false
		for other in exclude:
			if is_instance_valid(other) and (control == other or (other as Node).is_ancestor_of(control)):
				skip = true
				break
		if skip:
			continue
		var rect := control.get_global_rect()
		if rect.size.x > 2 and rect.size.y > 2:
			rects.append(rect)
	return rects


## Top-left position for a box of box_size next to target (gap apart), on
## screen (view) and over as little of `avoid` as possible.
static func find(box_size: Vector2, target: Rect2, avoid: Array, view: Vector2, gap := 18.0) -> Vector2:
	var cx := target.get_center().x - box_size.x / 2
	var cy := target.get_center().y - box_size.y / 2
	var candidates := [
		Vector2(cx, target.end.y + gap), Vector2(cx, target.position.y - gap - box_size.y),
		Vector2(target.end.x + gap, cy), Vector2(target.position.x - gap - box_size.x, cy),
		Vector2(target.position.x, target.end.y + gap), Vector2(target.end.x - box_size.x, target.end.y + gap),
		Vector2(target.position.x, target.position.y - gap - box_size.y), Vector2(target.end.x - box_size.x, target.position.y - gap - box_size.y),
		Vector2(target.end.x + gap, target.position.y), Vector2(target.position.x - gap - box_size.x, target.position.y),
	]
	var best := Vector2.ZERO
	var best_score := INF
	for c: Vector2 in candidates:
		var p := Vector2(clampf(c.x, 8, maxf(8, view.x - box_size.x - 8)), clampf(c.y, 8, maxf(8, view.y - box_size.y - 8)))
		var box := Rect2(p, box_size)
		var score := box.intersection(target).get_area() * 20.0  # never over the thing it explains
		for r: Rect2 in avoid:
			score += box.intersection(r).get_area()
		if score < best_score - 0.5:
			best_score = score
			best = p
	return best
