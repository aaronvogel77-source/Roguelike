class_name BattleStage
extends Control
## The side-view battle stage: a low-resolution pixel world (SubViewport)
## scaled up sharply. Holds the figures (FigureActor), lays out both rows
## (front units next to the middle), plays clashes (melee figures run in,
## ranged ones throw) and reports taps on figures.

signal unit_tapped(actor: FigureActor)

const VIEW := Vector2i(300, 130)
const FLOOR := 110
const SLOT := 24.0
const PLAYER_FRONT := 134.0
const ENEMY_FRONT := 166.0
## Space between the two front figures, and how small a crowded stage may draw them.
const MIDDLE_GAP := 8.0
## Crowded rows: neighbours stand this much closer, every second one lifted.
const STAGGER_STEP := 0.62
const BACK_LIFT := 12
## The tallest a figure may stand (stage pixels): its head stays clear of the top bar.
const MAX_FIGURE_H := 86.0

var _db: ContentDb
var _viewport: SubViewport
var _display: TextureRect
var _actors_layer: Node2D
var _shots_layer: Node2D
var _ambient: Node2D
var _actors: Dictionary = {}  # uid -> FigureActor
var _player_order: Array = []  # uids, front first
var _enemy_order: Array = []
var _time := 0.0
var _shot_textures: Dictionary = {}
var _camera: Camera2D
var _dim: Node2D
var _dim_amount := 0.0
var _particles: Node2D
var _sparks: Array = []  # {pos, vel, color, life, max}
## PixelLab ability animations (AbilityAnim): a small pool of sprites reused
## for every cast and receive, so playing one allocates no new nodes.
var _anim_back: Node2D  # behind the figures
var _anim_layer: Node2D  # in front of the figures
var _anim_pool := {"back": [], "front": []}  # idle Sprite2D per layer
var _anims: Array = []  # playing: {sprite, layer, actor, time, length, frames}

## Colors of ability effects (by emblem kind).
const FX_COLORS := {
	"burn": Color("ff8a2a"), "bleed": Color("e0263a"), "curse": Color("b06ae8"), "shield": Color("a8c4ea"),
	"heart": Color("5fd06a"), "coin": Color("ffd24a"), "skull": Color("d8d0c4"), "sword": Color("e8ecf4"),
	"star": Color("ffe08a"),
}


func _init() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.snap_2d_transforms_to_pixel = true
	_viewport.snap_2d_vertices_to_pixel = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	var background := Sprite2D.new()
	background.texture = FigureArt.background(Cosmetics.stage, VIEW.x, VIEW.y, FLOOR - 4)
	background.centered = false
	_viewport.add_child(background)
	# The PixelLab animation loop of the background (256 px wide, over its middle).
	var loop := FigureActor._trial_sprite("bg_%s_anim" % (Cosmetics.stage if Cosmetics.stage != "" else "stage_vault"))
	if loop != null:
		_bg_loop = Sprite2D.new()
		_bg_loop.texture = loop
		_bg_loop.hframes = 8
		_bg_loop.centered = false
		_bg_loop.position = Vector2((VIEW.x - loop.get_width() / 8) / 2, 0)
		_viewport.add_child(_bg_loop)
	_ambient = Node2D.new()
	_ambient.draw.connect(_draw_ambient)
	_viewport.add_child(_ambient)
	# Darkens the scene behind a figure during its special attack.
	_dim = Node2D.new()
	_dim.draw.connect(func() -> void:
		if _dim_amount > 0.0:
			_dim.draw_rect(Rect2(-40, -40, VIEW.x + 80, VIEW.y + 80), Color(0, 0, 0, _dim_amount)))
	_viewport.add_child(_dim)
	_anim_back = Node2D.new()
	_viewport.add_child(_anim_back)
	_actors_layer = Node2D.new()
	_actors_layer.y_sort_enabled = false
	_viewport.add_child(_actors_layer)
	_anim_layer = Node2D.new()
	_viewport.add_child(_anim_layer)
	_shots_layer = Node2D.new()
	_viewport.add_child(_shots_layer)
	_particles = Node2D.new()
	_particles.draw.connect(_draw_particles)
	_viewport.add_child(_particles)
	_camera = Camera2D.new()
	_camera.position = Vector2(VIEW) / 2.0
	_viewport.add_child(_camera)

	_display = TextureRect.new()
	_display.texture = _viewport.get_texture()
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_display.gui_input.connect(_on_display_input)
	add_child(_display)


var _bg_loop: Sprite2D
var _bg_time := 0.0


func _process(delta: float) -> void:
	if _bg_loop != null:  # back and forth, so the loop never jumps
		_bg_time += delta
		var step := int(_bg_time * 6.0) % 14
		_bg_loop.frame = step if step < 8 else 14 - step
	_time += delta
	_ambient.queue_redraw()
	_dim.queue_redraw()
	for spark in _sparks:
		spark["pos"] += spark["vel"] * delta
		spark["vel"].y += spark.get("gravity", 0.0) * delta
		spark["life"] -= delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["life"] > 0.0)
	_particles.queue_redraw()
	if not _anims.is_empty():
		_step_anims(delta)


# --- Setup and layout -----------------------------------------------------------------

func setup(start_event: Dictionary, db: ContentDb) -> void:
	_db = db
	FigureArt.gold_hint = int(start_event.get("gold", 0))
	for child in _actors_layer.get_children():
		child.queue_free()
	for child in _shots_layer.get_children():
		child.queue_free()
	for entry in _anims:
		_release_anim(entry)
	_anims.clear()
	_actors.clear()
	_player_order.clear()
	_enemy_order.clear()
	for snapshot in start_event["player"]:
		_add_actor(snapshot, false)
	for snapshot in start_event["enemy"]:
		_add_actor(snapshot, true)
	_layout(0.0)


func _add_actor(snapshot: Dictionary, enemy: bool) -> void:
	# Fusions and the hero bring their built definition (the hero is not in the figure list).
	var definition: Dictionary = snapshot.get("display", {})
	if definition.is_empty():
		definition = _db.enemies[snapshot["def_id"]] if enemy else _db.figures[snapshot["def_id"]]
	var actor := FigureActor.new()
	actor.setup(definition, snapshot, enemy)
	_actors_layer.add_child(actor)
	_actors[actor.uid] = actor
	(_enemy_order if enemy else _player_order).append(actor.uid)


## Gezeiten: two own figures trade places (they walk there).
func swap(uid_a: int, uid_b: int, duration: float) -> void:
	var a := _player_order.find(uid_a)
	var b := _player_order.find(uid_b)
	if a < 0 or b < 0:
		return
	_player_order[a] = uid_b
	_player_order[b] = uid_a
	_layout(duration)


## Slot positions: front units stand next to the middle; boss figures take
## 2-3 slots. duration 0 places instantly, otherwise the figures walk.
func _layout(duration: float) -> void:
	# Every figure keeps its full size (pixel detail, owner 29.11.). When a row
	# is too long for its half, it stands in two staggered lines: every second
	# figure a little higher and behind, so the figures can stand closer without
	# hiding faces. The middle moves if one side needs more room; only then
	# would a row still squeeze.
	# Very tall figures (bosses) shrink until the head stays below the turn
	# plaque and the rule line at the top (never cut, never under text).
	for uid in _actors:
		var figure: FigureActor = _actors[uid]
		var fit := minf(1.0, MAX_FIGURE_H / maxf(figure.figure_height(), 1.0))
		figure.scale = Vector2(fit, fit)
	var own_widths: Array = []
	var own_total := 0.0
	for uid in _player_order:
		var w := maxf((_actors[uid] as FigureActor).footprint() * (_actors[uid] as FigureActor).scale.x, SLOT)
		own_widths.append(w)
		own_total += w
	var widths: Array = []
	var total := 0.0
	for uid in _enemy_order:
		var unit: FigureActor = _actors[uid]
		var w := maxf(unit.footprint() * unit.scale.x, float(unit.definition.get("width", 1)) * SLOT * unit.scale.x)
		widths.append(w)
		total += w
	# The outer figures keep clear of the notch (owner 09.12.): the safe insets
	# in stage pixels widen the edge margins.
	var px := pixel_scale()
	var left := 6.0 + (float(SafeArea.current[0]) / px if px > 0.01 else 0.0)
	var right := 6.0 + (float(SafeArea.current[2]) / px if px > 0.01 else 0.0)
	var usable := float(VIEW.x) - left - right - MIDDLE_GAP
	var own_room := PLAYER_FRONT + SLOT / 2.0 - left
	var enemy_room := float(VIEW.x) - ENEMY_FRONT + SLOT / 2.0 - right
	var own_stagger := own_total > own_room and _player_order.size() > 2
	var enemy_stagger := total > enemy_room and _enemy_order.size() > 2
	var own_need := _row_need(own_widths, own_stagger)
	var enemy_need := _row_need(widths, enemy_stagger)
	var own_front_x := PLAYER_FRONT + SLOT / 2.0
	if own_need > own_room or enemy_need > enemy_room:
		own_front_x = left + usable * own_need / maxf(own_need + enemy_need, 1.0)
	var enemy_front_x := own_front_x + MIDDLE_GAP  # classic: 146 / 154
	var own_squeeze := minf(1.0, (own_front_x - left) / maxf(own_need, 1.0))
	var own_cursor := own_front_x
	for i in _player_order.size():
		var w: float = own_widths[i] * (STAGGER_STEP if own_stagger and i > 0 else 1.0) * own_squeeze
		_move(_actors[_player_order[i]], own_cursor - w / 2.0, duration, own_stagger and i % 2 == 1)
		own_cursor -= w
	var squeeze := minf(1.0, (float(VIEW.x) - right - enemy_front_x) / maxf(enemy_need, 1.0))
	var cursor := enemy_front_x
	for i in _enemy_order.size():
		var w: float = widths[i] * (STAGGER_STEP if enemy_stagger and i > 0 else 1.0) * squeeze
		_move(_actors[_enemy_order[i]], cursor + w / 2.0, duration, enemy_stagger and i % 2 == 1)
		cursor += w


## Width a row needs: staggered rows let neighbours stand closer.
func _row_need(row_widths: Array, staggered: bool) -> float:
	var need := 0.0
	for i in row_widths.size():
		need += float(row_widths[i]) * (STAGGER_STEP if staggered and i > 0 else 1.0)
	# The outermost figure keeps its full width: room for the half that sticks
	# out past its narrowed step, so it is never cut at the screen edge.
	if staggered and row_widths.size() > 1:
		need += float(row_widths[-1]) * (1.0 - STAGGER_STEP) / 2.0
	return need


func _move(actor: FigureActor, x: float, duration: float, back := false) -> void:
	actor.home_x = x
	var y := FLOOR - (BACK_LIFT if back else 0)
	# The back line stands behind the front line (both above the backdrop); own
	# figures one layer above the enemies, so an attacker is never hidden
	# behind a wide boss when it strikes.
	actor.z_index = (0 if back else 1) + (0 if actor.is_enemy else 1)
	actor.set_meta("line_z", actor.z_index)
	if duration <= 0.0:
		actor.position = Vector2(x, y)
	else:
		if absf(actor.position.x - x) > 0.5:
			actor.run_to(x, duration)
		if absf(actor.position.y - y) > 0.5:
			create_tween().tween_property(actor, "position:y", float(y), duration)


func actor(uid: int) -> FigureActor:
	return _actors.get(uid)


func uids() -> Array:
	return _actors.keys()


## Screen position (canvas coordinates) of a point in the stage, as the
## camera shows it (a special scene zooms in on its figure).
func to_screen(point: Vector2) -> Vector2:
	var scale := minf(_display.size.x / VIEW.x, _display.size.y / VIEW.y)
	var offset := (_display.size - Vector2(VIEW) * scale) / 2.0
	var seen := (point - _camera.position) * _camera.zoom + Vector2(VIEW) / 2.0
	return _display.global_position + offset + seen * scale


## Whether a screen point lies on the visible stage picture.
func shows(screen_point: Vector2) -> bool:
	var scale := pixel_scale()
	var offset := (_display.size - Vector2(VIEW) * scale) / 2.0
	return Rect2(_display.global_position + offset, Vector2(VIEW) * scale).has_point(screen_point)


func screen_center(uid: int) -> Vector2:
	var a := actor(uid)
	return to_screen(a.center()) if a != null else Vector2.ZERO


func screen_top(uid: int) -> Vector2:
	var a := actor(uid)
	return to_screen(a.top()) if a != null else Vector2.ZERO


func pixel_scale() -> float:
	return minf(_display.size.x / VIEW.x, _display.size.y / VIEW.y)


# --- Battle actions ---------------------------------------------------------------------

## Both front figures attack at once. Melee figures run to the middle and
## strike, ranged ones throw from their place. Returns at the moment of impact
## (the walk back continues in the background).
func clash(player_uid: int, enemy_uid: int, speed: float) -> void:
	var p := actor(player_uid)
	var e := actor(enemy_uid)
	if p == null or e == null:
		return
	var approach := 0.22 / speed
	var strike := 0.12 / speed
	var mid := (p.home_x + e.home_x) / 2.0
	var reach := 8.0 + float(e.definition.get("width", 1)) * 4.0
	for pair in [[p, e, mid - reach], [e, p, mid + reach]]:
		var attacker: FigureActor = pair[0]
		var target: FigureActor = pair[1]
		if attacker.ranged:
			attacker.throw_motion(approach + strike)
			_fire_shot(attacker, target, approach * 0.6, approach + strike - approach * 0.6)
		else:
			attacker.run_to(pair[2], approach)
			attacker.wind_up(approach)
			_after(approach, attacker.strike.bind(strike * 2.0))
	await get_tree().create_timer(approach + strike).timeout
	for attacker: FigureActor in [p, e]:
		if not attacker.ranged and is_instance_valid(attacker):
			_after(0.08 / speed, func() -> void:
				if is_instance_valid(attacker) and not attacker.dead:
					attacker.run_to(attacker.home_x, 0.2 / speed))


## Salven-Prototyp: only the attacker strikes (the trial's enemy never hits back).
func strike(attacker_uid: int, target_uid: int, speed: float) -> void:
	var p := actor(attacker_uid)
	var e := actor(target_uid)
	if p == null or e == null:
		return
	var approach := 0.22 / speed
	var strike_time := 0.12 / speed
	if p.ranged:
		p.throw_motion(approach + strike_time)
		_fire_shot(p, e, approach * 0.6, approach + strike_time - approach * 0.6)
	else:
		var reach := 8.0 + float(e.definition.get("width", 1)) * 4.0
		p.run_to(e.home_x - reach, approach)
		p.wind_up(approach)
		_after(approach, p.strike.bind(strike_time * 2.0))
	await get_tree().create_timer(approach + strike_time).timeout
	if not p.ranged and is_instance_valid(p):
		_after(0.08 / speed, func() -> void:
			if is_instance_valid(p) and not p.dead:
				p.run_to(p.home_x, 0.2 / speed))


func _after(seconds: float, callback: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(callback)


## A small projectile from the attacker's hand to the target (coin, fire,
## dagger, water or a dark orb for enemies).
func _fire_shot(attacker: FigureActor, target: FigureActor, delay: float, flight: float) -> void:
	var kind := "orb" if attacker.is_enemy else attacker.suit
	var shot := Sprite2D.new()
	shot.texture = _shot_texture(kind)
	shot.visible = false
	_shots_layer.add_child(shot)
	var from := attacker.hand_position() + Vector2(0, -4)
	var to := target.center()
	var fly := func(t: float) -> void:
		shot.visible = true
		shot.position = from.lerp(to, t) + Vector2(0, -sin(t * PI) * 16.0)
		shot.rotation = 0.0 if kind == "coins" else (to - from).angle()
		shot.scale.x = 1.0 if kind != "coins" else (1.0 if fmod(t * 6.0, 1.0) < 0.5 else 0.35)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_method(fly, 0.0, 1.0, flight)
	tween.tween_callback(shot.queue_free)


func _shot_texture(kind: String) -> Texture2D:
	if _shot_textures.has(kind):
		return _shot_textures[kind]
	var c := PixelCanvas.new(7, 7)
	match kind:
		"coins":
			c.blob(3, 3, 2, 2, FigureArt.ramp("gold"))
		"wands":
			c.px(Color("d8401a"), 1, 2, 5, 3)
			c.px(Color("ffa030"), 2, 2, 4, 3)
			c.px(Color("fff2a0"), 4, 3, 2, 1)
		"swords":
			c.px(Color("c8d6e6"), 1, 3, 5, 1)
			c.px(Color("ffffff"), 4, 3, 2, 1)
			c.px(Color("d9a530"), 0, 2, 1, 3)
		"cups":
			c.blob(3, 3, 2, 2, FigureArt.ramp("cups"))
		_:
			c.blob(3, 3, 2, 2, FigureArt.ramp("blood"))
	_shot_textures[kind] = c.outline().texture()
	return _shot_textures[kind]


## A figure dies (style by suit) and the rows close up.
func remove(uid: int, speed: float) -> void:
	var a := actor(uid)
	if a == null:
		return
	_player_order.erase(uid)
	_enemy_order.erase(uid)
	await a.die(0.5 / speed)
	_actors.erase(uid)
	a.queue_free()
	_layout(0.3 / speed)


# --- Ability effects and special attacks ----------------------------------------------

## Flight time of an ability's projectile at speed 1.
const ABILITY_FLIGHT := 0.25


## An ability fires: the caster plays the effect's cast animation, a projectile
## in the ability's color flies to every other target, and every target plays
## the receive animation (on the caster itself right after its cast flare).
## `effect` picks the animation set (AbilityAnim); without one only sparks fly.
func ability_fx(source_uid: int, kind: String, targets: Array, speed: float, effect := "") -> void:
	var source := actor(source_uid)
	if source == null:
		return
	var color: Color = FX_COLORS.get(kind, Color("ffe08a"))
	var fx_type := AbilityAnim.fx_for_effect(effect) if effect != "" else ""
	if fx_type != "":
		play_anim(source_uid, fx_type, "cast", speed)
		if source_uid in targets:
			play_anim(source_uid, fx_type, "receive", speed, 0.18 / speed)
		for uid in targets:
			if uid != source_uid:
				play_anim(uid, fx_type, "receive", speed, ABILITY_FLIGHT / speed)
	var others: Array = targets.filter(func(uid: int) -> bool: return uid != source_uid and actor(uid) != null)
	if others.is_empty():
		burst(source.center(), color, 14 if fx_type == "" else 6, 26.0, -30.0)
		return
	for uid in others:
		var target := actor(uid)
		var from := source.center()
		var to := target.center()
		var orb := Node2D.new()
		orb.draw.connect(func() -> void:
			orb.draw_rect(Rect2(-2, -2, 4, 4), color.darkened(0.4))
			orb.draw_rect(Rect2(-1, -1, 3, 3), color)
			orb.draw_rect(Rect2(0, -1, 1, 1), Color.WHITE))
		_shots_layer.add_child(orb)
		var fly := func(t: float) -> void:
			orb.position = (from.lerp(to, t) + Vector2(0, -sin(t * PI) * 14.0)).round()
			if randf() < 0.6:
				_sparks.append({"pos": orb.position, "vel": Vector2(randf_range(-6, 6), randf_range(-6, 6)), "color": color, "life": 0.25, "max": 0.25})
		var tween := create_tween()
		tween.tween_method(fly, 0.0, 1.0, ABILITY_FLIGHT / speed)
		tween.tween_callback(func() -> void:
			orb.queue_free()
			if is_instance_valid(target):
				burst(target.center(), color, 10, 22.0, 0.0))


## Plays an ability animation (AbilityAnim) on a figure: "cast" on the one
## that fires the ability, "receive" on every figure it acts on. Each has a
## part behind the figure and one in front of it (kept off the face); it
## follows the figure, faces its way and grows with big figures (bosses).
func play_anim(uid: int, fx_type: String, role: String, speed: float, delay := 0.0) -> bool:
	var target := actor(uid)
	var key := "%s_%s" % [fx_type, role]
	if target == null or not AbilityAnim.META.has(key):
		return false
	var meta: Array = AbilityAnim.META[key]
	var frames := int(meta[0])
	var length := float(frames) / float(meta[3]) / speed
	var width := float(meta[4])
	var grow := clampf(roundf(target.figure_height() / 61.0 * 2.0) / 2.0, 1.0, 2.0) * target.scale.x
	var played := false
	for layer in ["back", "front"]:
		var texture := AbilityAnim.strip(fx_type, role, layer)
		if texture == null:
			continue
		var pool: Array = _anim_pool[layer]
		var sprite: Sprite2D = pool.pop_back() if not pool.is_empty() else null
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.centered = false
			(_anim_back if layer == "back" else _anim_layer).add_child(sprite)
		sprite.texture = texture
		sprite.hframes = frames
		sprite.frame = 0
		sprite.flip_h = target.is_enemy  # enemies face left
		sprite.offset = Vector2(-float(meta[1]) - width if target.is_enemy else float(meta[1]), float(meta[2]))
		sprite.scale = Vector2(grow, grow)
		sprite.position = target.position.round()
		sprite.visible = delay <= 0.0
		_anims.append({"sprite": sprite, "layer": layer, "actor": target, "time": -delay, "length": length, "frames": frames})
		played = true
	return played


func _step_anims(delta: float) -> void:
	var i := _anims.size() - 1
	while i >= 0:
		var entry: Dictionary = _anims[i]
		entry["time"] += delta
		var t: float = entry["time"]
		var sprite: Sprite2D = entry["sprite"]
		var target: FigureActor = entry["actor"]
		if t >= entry["length"] or not is_instance_valid(target):
			_release_anim(entry)
			_anims.remove_at(i)
		elif t >= 0.0:
			sprite.visible = true
			sprite.position = target.position.round()
			sprite.frame = mini(int(t / entry["length"] * entry["frames"]), entry["frames"] - 1)
		i -= 1


func _release_anim(entry: Dictionary) -> void:
	var sprite: Sprite2D = entry["sprite"]
	sprite.visible = false
	_anim_pool[entry["layer"]].append(sprite)


## How many ability animations are playing (tests).
func playing_anims() -> int:
	return _anims.size()


## A small burst of pixel sparks.
func burst(at: Vector2, color: Color, count: int, spread: float, rise: float) -> void:
	for i in count:
		var angle := randf() * TAU
		_sparks.append({"pos": at, "vel": Vector2(cos(angle), sin(angle)) * randf_range(spread * 0.4, spread) + Vector2(0, rise),
			"color": color.lightened(randf() * 0.4), "life": randf_range(0.3, 0.6), "max": 0.6, "gravity": 40.0})


func _draw_particles() -> void:
	for spark in _sparks:
		var c: Color = spark["color"]
		c.a = clampf(spark["life"] / spark["max"], 0.0, 1.0)
		_particles.draw_rect(Rect2((spark["pos"] as Vector2).round(), Vector2.ONE), c)


## Special attack: the scene darkens, the camera closes in on the figure and a
## golden burst marks the moment (the battle view shows the ability's name).
func special(uid: int, speed: float) -> void:
	var a := actor(uid)
	if a == null:
		return
	var duration := 1.1 / speed
	for other in _actors.values():
		if other != a:
			(other as FigureActor).modulate = Color(0.35, 0.35, 0.4)
	a.z_index = 4  # the special attack stands above everyone
	var focus := a.center()
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(v: float) -> void: _dim_amount = v, 0.0, 0.55, duration * 0.25)
	tween.tween_property(_camera, "zoom", Vector2(1.45, 1.45), duration * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_camera, "position", focus, duration * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	a.raise_weapon(duration)
	await get_tree().create_timer(duration * 0.35).timeout
	burst(a.center() + Vector2(0, -6), Color("ffe08a"), 40, 40.0, -20.0)
	a.glow(Color("ffe08a"), duration * 0.5)
	await get_tree().create_timer(duration * 0.45).timeout
	var back := create_tween().set_parallel(true)
	back.tween_method(func(v: float) -> void: _dim_amount = v, 0.55, 0.0, duration * 0.2)
	back.tween_property(_camera, "zoom", Vector2.ONE, duration * 0.2)
	back.tween_property(_camera, "position", Vector2(VIEW) / 2.0, duration * 0.2)
	for other in _actors.values():
		back.tween_property(other, "modulate", Color.WHITE, duration * 0.2)
	await back.finished
	if is_instance_valid(a):
		a.z_index = int(a.get_meta("line_z", 1))  # back to its line (staggered rows)


# --- Input ---------------------------------------------------------------------------

func _on_display_input(event: InputEvent) -> void:
	var released: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed) \
		or (event is InputEventScreenTouch and not event.pressed)
	if not released:
		return
	var scale := pixel_scale()
	var offset := (_display.size - Vector2(VIEW) * scale) / 2.0
	var point: Vector2 = (event.position - offset) / scale
	for uid in _actors:
		var a: FigureActor = _actors[uid]
		if not a.dead and a.hit_rect().has_point(point):
			unit_tapped.emit(a)
			return


# --- Ambient: flickering candles and dust ----------------------------------------------

func _draw_ambient() -> void:
	# The candles belong to the vault; other backgrounds bring their own light.
	var candles: Array = [Vector2(VIEW.x * 0.31, FLOOR - 66), Vector2(VIEW.x * 0.69, FLOOR - 66), Vector2(12, FLOOR - 26), Vector2(VIEW.x - 12, FLOOR - 26)] \
		if Cosmetics.stage in ["", "stage_vault"] else []
	for spot in candles:
		var flicker := 1.0 if sin(_time * 9.0 + spot.x) > 0.0 else 0.0
		for r in [14.0, 9.0, 5.0]:
			_ambient.draw_circle(spot + Vector2(0, -3), r, Color(1.0, 0.66, 0.24, 0.05))
		_ambient.draw_rect(Rect2(spot + Vector2(-1, 0), Vector2(3, 6)), Color("e8dcc0"))
		_ambient.draw_rect(Rect2(spot + Vector2(0, -3 - flicker), Vector2(1, 3 + flicker)), Color("ffb43a"))
		_ambient.draw_rect(Rect2(spot + Vector2(0, -2), Vector2(1, 1)), Color("fff2b0"))
	for i in 26:
		var ph := fmod(_time * 0.03 + i * 0.113, 1.0)
		var p := Vector2(fmod(i * 41.0 + _time * 4.0, VIEW.x), 14 + (i * 53) % 70 - ph * 10)
		_ambient.draw_rect(Rect2(p.round(), Vector2.ONE), Color(1.0, 0.86, 0.6, 0.15 + 0.25 * sin(_time + i)))
