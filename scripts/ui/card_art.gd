class_name CardArt
extends RefCounted
## Pixel-art card faces (frame + background), drawn at half the card's size
## and scaled up crisply. Rarity is shown by clear colours, and the higher
## tiers add effects through card_shine.gdshader:
##   page bronze (plain) · knight blue steel (gloss) · queen violet (gloss)
##   king gold (gloss + sparkles) · ace/legend polychrome · recipes black gold
##   with strong polychrome · fusions braided frames (more gloss per stage)
##   legendary skins in their theme colour · enemies cursed (rust, thorns, bone,
##   skulls for bosses) · objects by equipment rarity or category colour.

const TIERS := {
	"page": {"frame": ["2e2216", "5e4630", "947454", "c8a880"], "bg": ["ece2cc", "cdbd9c"], "fx": {}},
	"knight": {"frame": ["101c34", "264a80", "4f84d0", "b8d8ff"], "bg": ["dde8f6", "a9c0e0"], "fx": {"gloss": 0.55}},
	"queen": {"frame": ["220e36", "552682", "9654d6", "e2c4ff"], "bg": ["ece0f6", "c6a8e2"], "fx": {"gloss": 0.8}},
	"king": {"frame": ["4a3208", "9a6a14", "e0aa30", "fff0a0"], "bg": ["f8ecc8", "e2c88a"], "fx": {"gloss": 1.0, "sparkle": 1.0}},
	"legend": {"frame": ["4a3c22", "b09858", "f0e0a0", "ffffff"], "bg": ["1a1430", "0c0a1a"], "dark": true,
		"fx": {"gloss": 1.0, "sparkle": 1.0, "poly": 0.75}},
	"recipe": {"frame": ["0a0806", "4a3208", "d9a530", "ffe08a"], "bg": ["3a0c14", "12040a"], "dark": true,
		"fx": {"gloss": 1.0, "sparkle": 1.0, "poly": 1.0}},
}
## Equipment rarity -> tier look (common, magic, rare, epic, unique).
const ITEM_TIERS := ["page", "knight", "king", "queen", "unique"]
const UNIQUE := {"frame": ["0a3a36", "1e8a80", "45f2e0", "d8fff8"], "bg": ["123432", "08201e"], "dark": true,
	"fx": {"gloss": 1.0, "sparkle": 1.0, "poly": 0.6}}
const CATEGORY := {
	"relic": {"frame": ["0a2a28", "1e6a64", "4ac8bc", "b8fff4"], "bg": ["16302e", "0a1a1a"], "dark": true, "fx": {"gloss": 0.5}},
	"tarot": {"frame": ["1e1036", "4a2a80", "a070e0", "e8d0ff"], "bg": ["221838", "100a20"], "dark": true, "fx": {"gloss": 0.5}},
	"pact": {"frame": ["2a0408", "6a0c16", "c02436", "ff8a90"], "bg": ["2a0a10", "140408"], "dark": true, "fx": {"gloss": 0.4}},
}
const ENEMY_BG := ["3a2228", "1c0c10"]
## Figure cards show their family (suit) by colour: frame ramp and parchment.
## The rank shows through gloss / sparkle / polychrome and the frame's jewellery.
const SUIT_LOOKS := {
	"coins": {"frame": ["0e2a12", "25602c", "4ea04a", "b8f0a0"], "bg": ["e4f0d8", "b4d09c"], "dark_bg": ["12301a", "06140a"]},
	"wands": {"frame": ["3a0e06", "8a2a10", "e0602a", "ffc890"], "bg": ["f6e2d2", "e0b294"], "dark_bg": ["3a1408", "180604"]},
	"cups": {"frame": ["0a1a3a", "1e4a8a", "3e8ad8", "b0e0ff"], "bg": ["dceaf8", "a6c2e2"], "dark_bg": ["0e2240", "060c1c"]},
	"swords": {"frame": ["220e36", "552682", "9654d6", "e2c4ff"], "bg": ["ece0f6", "c6a8e2"], "dark_bg": ["24123a", "0e0618"]},
}
## Family symbols, 15×15: o outline, f fill, h highlight, y glow (the wand's flame).
const SUIT_SYMBOLS := {
	"coins": [".....ooooo.....", "...oohhhhhoo...", "..ohhfffffhho..", ".ohhfffofffffo.", ".ohffffofffffo.", "ohffffooofffffo", "ohfoooooooooffo", "ohffooofooofffo", "ohfffoofooffffo", "ohfffoooooffffo", ".ohffoofoofffo.", ".ohffofffofffo.", "..offfffffffo..", "...oofffffoo...", ".....ooooo....."],
	"wands": ["...........oho.", "..........ohyho", ".........ohyyhh", "..........ohyho", "..........offfo", ".........offfo.", "........offfo..", ".......ofhfo...", "......ofhfo....", ".....offfo.....", "....ofhfo......", "...ofhfo.......", "..offfo........", ".offfo.........", ".offo.........."],
	"cups": ["...ooooooooo...", "..ohhhhhhhhho..", ".ohfffffffffho.", ".ohffffffffffo.", ".ohffffffffffo.", ".ohffffffffffo.", "..ohffffffffo..", "...ohffffffo...", "....ooohooo....", ".....ohfho.....", "....ooohooo....", "...ohhhfhhho...", "..ohfffffffho..", "...ooooooooo...", "..............."],
	"swords": ["......oho......", ".....ohfho.....", ".....ohffo.....", ".....ohffo.....", ".....ohffo.....", ".....ohffo.....", ".....ohffo.....", "..o..ohffo..o..", ".ohooohffoooho.", ".ohhhhfffhhhfo.", "..ooooohooooo..", "......oho......", "......oho......", ".....ohfho.....", "......oho......"],
}
const SUIT_MARKS := {
	"coins": [".ooooo.", "o.....o", "o.ooo.o", "o.o.o.o", "o.ooo.o", "o.....o", ".ooooo."],
	"wands": ["...o...", "..ooo..", "..o.o..", "...o...", "...o...", "...o...", "..ooo.."],
	"cups": ["ooooooo", "o.....o", ".o...o.", "..ooo..", "...o...", "...o...", ".ooooo."],
	"swords": ["...o...", "...o...", "...o...", "...o...", "ooooooo", "...o...", "...o..."],
}
const OUTLINE := Color("120a0e")
## The big family symbol behind every figure card, equally strong everywhere.
const WATERMARK_ALPHA := 0.35

static var _cache: Dictionary = {}


## {"tex", "fx" {gloss, sparkle, poly}, "accent" (frame colour), "dark" (light text needed)}.
static func for_unit(definition: Dictionary, enemy: bool, suit: String, size_px: Vector2) -> Dictionary:
	var face := _old_face(definition, enemy, suit, size_px)
	# New tarot fronts (front_<family|enemy|boss|hero>): an ornate frame with
	# an arched window for the figure; the old face keeps its rarity effects.
	var kind := suit if suit != "" else String(definition.get("suit", "coins"))
	if definition.has("fusion"):
		kind = String(definition["fusion"].get("suits", [kind])[0])
	if enemy:
		kind = "boss" if definition.get("boss", false) else "enemy"
	elif definition.get("hero", false):
		kind = "hero"
	var front := FigureActor._trial_sprite("front_" + kind)
	if front == null:
		return face
	var w := int(size_px.x / 2.0)
	var h := int(size_px.y / 2.0)
	var key := "front:%s:%d:%d" % [kind, w, h]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_nine_patch(front.get_image(), w, h, 12))
	face = face.duplicate()
	face["tex"] = _cache[key]
	face["fx"] = {} if enemy else face.get("fx", {})
	return face


## A PixelLab front ("front_<kind>") scaled to a card of size_px (2x art pixels).
static func front_texture(kind: String, size_px: Vector2) -> Texture2D:
	var front := FigureActor._trial_sprite("front_" + kind)
	if front == null:
		return null
	var w := int(size_px.x / 2.0)
	var h := int(size_px.y / 2.0)
	var key := "front_tex:%s:%d:%d" % [kind, w, h]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_nine_patch(front.get_image(), w, h, 12))
	return _cache[key]


## Scales a frame picture to w x h art pixels: corners stay, the edges and the
## middle are stretched (nearest), so wide cards keep their ornaments.
static func _nine_patch(src: Image, w: int, h: int, m: int) -> Image:
	src.convert(Image.FORMAT_RGBA8)
	var sw := src.get_width()
	var sh := src.get_height()
	if sw == w and sh == h:
		return src
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var xs := [[0, m, 0, m], [m, sw - m, m, w - m], [sw - m, sw, w - m, w]]
	var ys := [[0, m, 0, m], [m, sh - m, m, h - m], [sh - m, sh, h - m, h]]
	for xr in xs:
		for yr in ys:
			var part := src.get_region(Rect2i(xr[0], yr[0], xr[1] - xr[0], yr[1] - yr[0]))
			var tw: int = xr[3] - xr[2]
			var th: int = yr[3] - yr[2]
			if tw <= 0 or th <= 0:
				continue
			if part.get_width() != tw or part.get_height() != th:
				part.resize(tw, th, Image.INTERPOLATE_NEAREST)
			out.blit_rect(part, Rect2i(0, 0, tw, th), Vector2i(xr[2], yr[2]))
	return out


static func _old_face(definition: Dictionary, enemy: bool, suit: String, size_px: Vector2) -> Dictionary:
	var w := int(size_px.x / 2.0)
	var h := int(size_px.y / 2.0)
	if enemy:
		var boss := bool(definition.get("boss", false))
		var tier := clampi(int(definition.get("cost", 1)), 1, 4)  # 4 = act-2 elites
		return _cached("e:%d:%d:%s:%d" % [w, h, boss, tier], func() -> Dictionary: return _enemy(w, h, tier, boss))
	suit = suit if suit != "" else String(definition.get("suit", "coins"))
	var id := String(definition.get("id", ""))
	var skin := String(Cosmetics.skins.get(id, ""))
	if FigureArt.SKINS.has(skin) and not definition.has("fusion"):
		var theme: Array = FigureArt.FX_COLORS[FigureArt.SKINS[skin]["fx"]]
		return _cached("s:%d:%d:%s" % [w, h, skin], func() -> Dictionary: return _skin(w, h, suit, theme))
	var rank := String(definition.get("rank", "page"))
	if definition.get("recipe", false):
		return _cached("r:%d:%d:%s" % [w, h, suit], func() -> Dictionary: return _figure(w, h, TIERS["recipe"], suit, "recipe"))
	if rank == "legend":
		return _cached("a:%d:%d:%s" % [w, h, suit], func() -> Dictionary: return _suit_figure(w, h, "legend", suit))
	var fusion: Dictionary = definition.get("fusion", {})
	if not fusion.is_empty():
		var suits: Array = fusion.get("suits", [suit])
		var stage := int(fusion.get("stage", 1))
		return _cached("f:%d:%d:%s:%s:%d" % [w, h, suit, ",".join(suits), stage],
			func() -> Dictionary: return _fusion(w, h, suits, suit, stage))
	return _cached("p:%d:%d:%s:%s" % [w, h, rank, suit],
		func() -> Dictionary: return _suit_figure(w, h, rank, suit))


## Object cards: equipment by rarity, relics / tarot / pacts by category.
static func for_object(kind: String, rarity: int, size_px: Vector2) -> Dictionary:
	var w := int(size_px.x / 2.0)
	var h := int(size_px.y / 2.0)
	if kind == "tarot":
		return _cached("t:%d:%d" % [w, h], func() -> Dictionary: return _tarot(w, h))
	# PixelLab fronts: relic (turquoise/gold), pact (crimson iron), forge (ember iron).
	var front_kind: String = {"relic": "relic", "pact": "pact", "equipment": "forge"}.get(kind, "")
	if kind == "equipment" and rarity == Items.RARITY_MYTHIC and FigureActor._trial_sprite("front_mythic") != null:
		front_kind = "mythic"
	var front := FigureActor._trial_sprite("front_" + front_kind) if front_kind != "" else null
	if front != null:
		var key := "objfront:%s:%d:%d" % [front_kind, w, h]
		if not _cache.has(key):
			_cache[key] = {"tex": ImageTexture.create_from_image(_nine_patch(front.get_image(), w, h, 12)),
				"fx": {}, "dark": true}
		return _cache[key]
	var look: Dictionary
	if kind == "equipment":
		var tier: String = ITEM_TIERS[clampi(rarity, 0, ITEM_TIERS.size() - 1)]
		look = UNIQUE if tier == "unique" else TIERS[tier]
	else:
		look = CATEGORY.get(kind, TIERS["page"])
	return _cached("o:%d:%d:%s:%d" % [w, h, kind, rarity], func() -> Dictionary: return _figure(w, h, look, "", ""))


static func _cached(key: String, make: Callable) -> Dictionary:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


static func _colors(hexes: Array) -> Array:
	return hexes.map(func(hex: String) -> Color: return Color(hex))


# --- Faces ---------------------------------------------------------------------------------

static func _figure(w: int, h: int, look: Dictionary, suit: String, special: String) -> Dictionary:
	var c := PixelCanvas.new(w, h)
	var frame := _colors(look["frame"])
	_gradient(c, w, h, Color(look["bg"][0]), Color(look["bg"][1]))
	if look.get("dark", false):
		_stars(c, w, h, frame[3])
	else:
		_fibres(c, w, h, Color(look["bg"][1]))
	if special == "ace" or special == "recipe":
		_rays(c, w, h, Color(frame[2], 0.35), 16)
	if special == "recipe":
		_circle(c, w / 2, int(h * 0.45), mini(w, h) / 3, Color(frame[2], 0.6))
	if suit != "":
		_watermark_symbol(c, w, h, suit, look.get("dark", false))
	_frame(c, w, h, [frame])
	_round(c, w, h)
	return {"tex": c.texture(), "fx": look.get("fx", {}), "accent": frame[2], "dark": look.get("dark", false)}


## A figure card in its family's colours. The rank adds jewellery to the
## frame and the shine effects of its tier (page plain ... king sparkling,
## aces dark with rays and polychrome).
static func _suit_figure(w: int, h: int, rank: String, suit: String) -> Dictionary:
	var look: Dictionary = SUIT_LOOKS.get(suit, SUIT_LOOKS["coins"])
	var frame := _colors(look["frame"])
	var c := PixelCanvas.new(w, h)
	var ace := rank == "legend"
	if ace:
		_gradient(c, w, h, Color(look["dark_bg"][0]), Color(look["dark_bg"][1]))
		_stars(c, w, h, frame[3])
		_rays(c, w, h, Color(frame[2], 0.35), 16)
	else:
		_gradient(c, w, h, Color(look["bg"][0]), Color(look["bg"][1]))
		_fibres(c, w, h, Color(look["bg"][1]))
		if rank == "king":
			_rays(c, w, h, Color(frame[2], 0.22), 12)
	_watermark_symbol(c, w, h, suit, ace)
	_frame(c, w, h, [frame])
	_rank_jewels(c, w, h, rank, frame)
	_suit_symbol(c, suit, 13, 13, 1, 1.0)  # small corner badge, top left (the level seal sits top centre)
	_round(c, w, h)
	var fx: Dictionary = (TIERS["legend"] if ace else TIERS.get(rank, TIERS["page"]))["fx"]
	return {"tex": c.texture(), "fx": fx, "accent": frame[2], "dark": ace}


## Rank jewellery on the frame: knights rivets, queens silver corner filigree,
## kings and aces gold gems in the corners and on the sides.
static func _rank_jewels(c: PixelCanvas, w: int, h: int, rank: String, frame: Array) -> void:
	var silver := Color("e8ecf4")
	var gold := _colors(TIERS["king"]["frame"])
	match rank:
		"knight":
			for p in [Vector2i(5, 5), Vector2i(w - 7, 5), Vector2i(5, h - 7), Vector2i(w - 7, h - 7)]:
				c.px(OUTLINE, p.x, p.y, 2, 2)
				c.px(silver, p.x, p.y)
		"queen":
			for corner in [Vector2i(4, 4), Vector2i(w - 5, 4), Vector2i(4, h - 5), Vector2i(w - 5, h - 5)]:
				var sx := 1 if corner.x < w / 2 else -1
				var sy := 1 if corner.y < h / 2 else -1
				for i in 6:
					c.px(silver, corner.x + i * sx, corner.y)
					c.px(silver, corner.x, corner.y + i * sy)
				c.px(silver, corner.x + 2 * sx, corner.y + 2 * sy)
		"king", "legend":
			var spots := [Vector2i(3, 3), Vector2i(w - 6, 3), Vector2i(3, h - 6), Vector2i(w - 6, h - 6),
				Vector2i(w / 2 - 1, h - 5), Vector2i(1, h / 2 - 1), Vector2i(w - 4, h / 2 - 1)]
			for p in spots:
				c.px(OUTLINE, p.x - 1, p.y - 1, 5, 5)
				c.px(gold[2], p.x, p.y, 3, 3)
				c.px(frame[3], p.x, p.y)
				c.px(gold[3], p.x + 1, p.y + 1)


## The big watermark: same size and strength on every figure card.
## On light parchment it uses the darker tones of the family ramp, on dark
## grounds (aces, recipes, skins) the lighter ones, so it reads the same everywhere.
static func _watermark_symbol(c: PixelCanvas, w: int, h: int, suit: String, dark := false) -> void:
	# Dark grounds swallow more of the symbol: a little more strength there.
	_suit_symbol(c, suit, w / 2, int(h * 0.44), 3 if w >= 50 else 2, WATERMARK_ALPHA * (1.5 if dark else 1.0), 1 if dark else -1)


## A family symbol at (cx, cy) with its centre there; alpha < 1 for the watermark.
static func _suit_symbol(c: PixelCanvas, suit: String, cx: int, cy: int, scale: int, alpha: float, shift := 0) -> void:
	var rows: Array = SUIT_SYMBOLS.get(suit, SUIT_SYMBOLS["coins"])
	var ramp := _colors(SUIT_LOOKS.get(suit, SUIT_LOOKS["coins"])["frame"])
	# shift -1: darker tones (for light grounds), +1: lighter tones (dark grounds).
	var pick := func(i: int) -> Color: return ramp[clampi(i + shift, 0, 3)]
	var tones := {"o": pick.call(0), "f": pick.call(2), "h": pick.call(3), "y": Color("ffe060")}
	var ox := cx - 15 * scale / 2
	var oy := cy - 15 * scale / 2
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if not tones.has(ch):
				continue
			var tone: Color = tones[ch]
			if alpha >= 1.0:
				c.px(tone, ox + x * scale, oy + y * scale, scale, scale)
			else:
				for j in scale:
					for i in scale:
						var px := ox + x * scale + i
						var py := oy + y * scale + j
						if px >= 0 and py >= 0 and px < c.w and py < c.h:
							c.image.set_pixel(px, py, c.image.get_pixel(px, py).lerp(tone, alpha))


## A real tarot card: midnight sky, a gold arch framing the picture, a name
## plate at the bottom and a double gold frame.
## Layout of a tarot card as fractions of its height (shared with ObjectCard):
## the arch ("gate") with the picture, the name plate below it, then the text field.
const TAROT_ARCH_END := 0.47
const TAROT_NAME := [0.49, 0.585]
const TAROT_TEXT := [0.61, 0.935]


## A real tarot card: midnight sky, a gold arch framing the picture, a name
## plate and a separate text field, all inside a double gold frame.
static func _tarot(w: int, h: int) -> Dictionary:
	var c := PixelCanvas.new(w, h)
	var gold := _colors(TIERS["king"]["frame"])
	_gradient(c, w, h, Color("221a44"), Color("0e0a22"))
	_stars(c, w, h, Color("e8dcff"))
	var cx := w / 2
	var top := 8
	var r := (w - 18) / 2
	var bottom := int(h * TAROT_ARCH_END)
	for y in range(top, bottom + 1):  # the arch window (lighter sky inside)
		for x in range(9, w - 9):
			if y >= top + r or Vector2(x, y).distance_to(Vector2(cx, top + r)) <= r:
				var base: Color = c.image.get_pixel(x, y)
				c.image.set_pixel(x, y, base.lerp(Color("3a2c6a"), 0.55))
	for i in 48:  # gold arch line
		var a := PI + PI * i / 47.0
		c.px(gold[2], cx + int(cos(a) * r), top + r + int(sin(a) * r))
	c.px(gold[2], 9, top + r, 1, bottom - top - r)
	c.px(gold[2], w - 10, top + r, 1, bottom - top - r)
	c.px(gold[2], 9, bottom, w - 18, 1)
	# Name plate: a gold-edged band.
	var n0 := int(h * TAROT_NAME[0])
	var n1 := int(h * TAROT_NAME[1])
	c.px(gold[0], 7, n0, w - 14, n1 - n0)
	c.px(gold[2], 7, n0, w - 14, 1)
	c.px(gold[1], 7, n1, w - 14, 1)
	# Text field: a dark panel with a thin gold border.
	var t0 := int(h * TAROT_TEXT[0])
	var t1 := int(h * TAROT_TEXT[1])
	c.px(Color("0a0716"), 7, t0, w - 14, t1 - t0)
	c.px(gold[1], 7, t0, w - 14, 1)
	c.px(gold[1], 7, t1, w - 14, 1)
	c.px(gold[1], 7, t0, 1, t1 - t0)
	c.px(gold[1], w - 8, t0, 1, t1 - t0 + 1)
	_frame(c, w, h, [gold])
	_round(c, w, h)
	return {"tex": c.texture(), "fx": {"gloss": 0.7, "sparkle": 0.8}, "accent": gold[2], "dark": true}


static func _fusion(w: int, h: int, suits: Array, suit: String, stage: int) -> Dictionary:
	var c := PixelCanvas.new(w, h)
	var main: Dictionary = SUIT_LOOKS.get(suit, SUIT_LOOKS["coins"])
	# Calm and elegant: the main family's parchment, a frame braided from the
	# families of all fused figures, one small gold stone per fusion stage.
	_gradient(c, w, h, Color(main["bg"][0]), Color(main["bg"][1]))
	_fibres(c, w, h, Color(main["bg"][1]))
	var frames: Array = suits.map(func(s: String) -> Array: return _colors(SUIT_LOOKS.get(s, SUIT_LOOKS["coins"])["frame"]))
	_vortex(c, w, h, frames.map(func(f: Array) -> Color: return f[1]), stage)
	_watermark_symbol(c, w, h, suit)
	_frame(c, w, h, frames)
	var gold := _colors(TIERS["king"]["frame"])
	for x in range(5, w - 5):  # a fine gold inner line
		c.px(Color(gold[2], 0.55), x, 4)
		c.px(Color(gold[2], 0.55), x, h - 5)
	for i in clampi(stage, 1, 3):
		var x := w / 2 + (i - (clampi(stage, 1, 3) - 1) / 2.0) * 5.0
		c.px(OUTLINE, int(x) - 1, h - 3, 3, 3)
		c.px(gold[3], int(x), h - 2)
	_round(c, w, h)
	var fx := {"gloss": [0.0, 0.15, 0.22, 0.3][clampi(stage, 0, 3)]}
	return {"tex": c.texture(), "fx": fx, "accent": frames[0][2], "dark": false}


static func _skin(w: int, h: int, suit: String, theme: Array) -> Dictionary:
	var main := Color(theme[0])
	var light := Color(theme[1])
	var frame := [main.darkened(0.7), main.darkened(0.3), main, light]
	var c := PixelCanvas.new(w, h)
	# A calm, neutral background so the skinned figure stands out; the theme
	# colour lives in the frame and a faint watermark only.
	_gradient(c, w, h, Color("4a4450").lerp(main, 0.12), Color("1e1a24"))
	_fibres(c, w, h, Color("2a2630"))
	_watermark_symbol(c, w, h, suit, true)
	_frame(c, w, h, [frame])
	_round(c, w, h)
	return {"tex": c.texture(), "fx": {"gloss": 0.35}, "accent": main, "dark": true}


## Enemy cards: the same bold card as the player's, but cursed - dark
## blood-red parchment, iron/bone frames, skulls with glowing eyes and smoke
## that grow with the enemy's strength (tier 1-3, bosses strongest).
static func _enemy(w: int, h: int, tier: int, boss: bool) -> Dictionary:
	var c := PixelCanvas.new(w, h)
	var level := 4 if boss else tier
	# A dusty blood-red mid tone (not black), so dark creatures still stand out.
	var bg_top := Color("9a6a62").lerp(Color("8a4a46"), level / 4.0)
	_gradient(c, w, h, bg_top, Color("5a3434").lerp(Color("4a2226"), level / 4.0))
	for i in 4 + level * 2:  # cracks through the cursed parchment
		var x := (i * 17 + 9) % w
		var y := (i * 31 + 6) % maxi(1, h - 10)
		for s in 7 + level * 2:
			x += [-1, 0, 1, 1, 0, -1][(s + i) % 6]
			y += 1
			c.px(Color("3a1a1c"), x, y)
	var frame := _colors(["1a0a0a", "4a2a24", "8a6a5a", "c8b8a0"] if level >= 3 else ["140808", "3a1a14", "6a3424", "9a5a3a"])
	_frame(c, w, h, [frame])
	if level >= 2:  # thorns pointing inwards
		for y in range(8, h - 8, 6):
			c.px(frame[2], 4, y, 2, 1)
			c.px(frame[2], w - 6, y, 2, 1)
	if level >= 3:  # blood running down from the top
		for x in range(6, w - 6, 7):
			var length := 3 + (x * 5) % 6
			c.px(Color("8a1420"), x, 4, 1, length)
			c.px(Color("d02838"), x, 4 + length - 1)
	# Skulls with glowing eyes on the frame: 1 at the bottom, 2 more on the
	# sides from tier 2, all four corners from tier 3, big ones for bosses.
	var size := 2 if boss else 1
	var spots: Array = [Vector2i(w / 2 - 3 * size, h - 7 * size)]
	if level >= 2:
		spots.append(Vector2i(0, h / 2 - 3 * size))
		spots.append(Vector2i(w - 7 * size, h / 2 - 3 * size))
	if level >= 3:
		spots.append_array([Vector2i(0, 0), Vector2i(w - 7 * size, 0), Vector2i(0, h - 7 * size), Vector2i(w - 7 * size, h - 7 * size)])
	for p in spots:
		_skull(c, p.x, p.y, size, frame[3], Color("ff3030"))
	_round(c, w, h)
	var fx := {"curse": true, "smoke": [0.0, 0.25, 0.5, 0.75, 1.0][level], "eyes": 0.5 + 0.125 * level}
	return {"tex": c.texture(), "fx": fx, "accent": Color("c02030"), "dark": true}


## A small pixel skull (7×7 per size step) with eyes in eye_color.
static func _skull(c: PixelCanvas, x: int, y: int, size: int, bone: Color, eye_color: Color) -> void:
	var rows := [".bbbbb.", "bbbbbbb", "beebeeb", "beebeeb", "bbb.bbb", ".bbbbb.", ".b.b.b."]
	for j in 7:
		for i in 7:
			var ch: String = rows[j][i]
			if ch == ".":
				continue
			c.px(eye_color if ch == "e" else bone, x + i * size, y + j * size, size, size)


# --- Building blocks -------------------------------------------------------------------------

static func _gradient(c: PixelCanvas, w: int, h: int, top: Color, bottom: Color) -> void:
	for y in h:
		c.px(top.lerp(bottom, float(y) / maxf(1.0, h - 1)), 0, y, w, 1)


static func _fibres(c: PixelCanvas, w: int, h: int, color: Color) -> void:
	for i in w * h / 24:
		c.px(color.darkened(0.05), (i * 53 + 7) % w, (i * 29 + 11) % h)


static func _stars(c: PixelCanvas, w: int, h: int, color: Color) -> void:
	for i in w * h / 90:
		var p := Vector2i((i * 37 + 5) % w, (i * 23 + 3) % h)
		c.px(color if i % 3 else Color(color, 0.5), p.x, p.y)


static func _rays(c: PixelCanvas, w: int, h: int, color: Color, count: int) -> void:
	var center := Vector2(w / 2.0, h * 0.45)
	for y in h:
		for x in w:
			var a := atan2(y - center.y, x - center.x)
			if int(floor((a + PI) / TAU * count * 2.0)) % 2 == 0:
				var d := Vector2(x, y).distance_to(center) / (h * 0.65)
				if d < 1.0:
					var base: Color = c.image.get_pixel(x, y)
					c.image.set_pixel(x, y, base.lerp(Color(color.r, color.g, color.b), color.a * (1.0 - d)))


## The fusion vortex behind the figure: spiral arms in the colours of the
## fused figures turning into a bright core; more arms per fusion stage.
static func _vortex(c: PixelCanvas, w: int, h: int, colors: Array, stage: int) -> void:
	var center := Vector2(w / 2.0, h * 0.44)
	var reach := minf(w, h) * 0.8
	var arms := 2 + clampi(stage, 1, 3)
	for y in h:
		for x in w:
			var d := Vector2(x, y) - center
			var r := d.length() / reach
			if r > 1.0:
				continue
			var a := atan2(d.y, d.x)
			var spiral := fposmod(a * arms / TAU + log(r + 0.05) * 1.6, 1.0)
			var arm := int(floor(fposmod(a / TAU * arms + log(r + 0.05) * 1.6 / 1.0, float(arms)))) % colors.size()
			var strength := 1.0 - r * r
			var band := 1.0 - absf(spiral - 0.5) * 2.0  # brightest in the middle of each arm
			var tint: Color = colors[arm]
			var base: Color = c.image.get_pixel(x, y)
			var mixed := base.lerp(tint, clampf(band * strength * 0.85, 0.0, 0.8))
			mixed = mixed.lerp(Color("fff6e0"), clampf((0.18 - r) * 4.0, 0.0, 0.6))  # bright core
			c.image.set_pixel(x, y, mixed)


static func _circle(c: PixelCanvas, cx: int, cy: int, r: int, color: Color) -> void:
	for i in 64:
		var a := TAU * i / 64.0
		c.px(color, cx + int(cos(a) * r), cy + int(sin(a) * r))
	for i in 6:  # a hexagram inside the arcane circle
		var a := TAU * i / 6.0 - PI / 2
		var b := TAU * (i + 2) / 6.0 - PI / 2
		var from := Vector2(cx + cos(a) * r, cy + sin(a) * r)
		var to := Vector2(cx + cos(b) * r, cy + sin(b) * r)
		for s in 24:
			var p := from.lerp(to, s / 23.0)
			c.px(color, int(p.x), int(p.y))


static func _watermark(c: PixelCanvas, w: int, h: int, suit: String, color: Color, big: bool) -> void:
	var mark: Array = SUIT_MARKS.get(suit, SUIT_MARKS["coins"])
	var scale := (5 if big else 4) if w >= 50 else 3
	var ox := w / 2 - 7 * scale / 2
	var oy := int(h * 0.42) - 7 * scale / 2
	for y in 7:
		for x in 7:
			if String(mark[y])[x] == "o":
				c.px(color, ox + x * scale, oy + y * scale, scale, scale)


## A bold 4-pixel bevelled frame; several ramps braid in diagonal bands.
static func _frame(c: PixelCanvas, w: int, h: int, ramps: Array) -> void:
	for y in h:
		for x in w:
			var edge := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge > 3:
				continue
			var ramp: Array = ramps[0] if ramps.size() == 1 else ramps[int(floor((x + y) / 5.0)) % ramps.size()]
			var lit := x + y < (w + h) / 2  # top-left half catches the light
			var tone: Color
			match edge:
				0:
					tone = OUTLINE
				1:
					tone = ramp[3] if lit else ramp[1]
				2:
					tone = ramp[2]
				_:
					tone = ramp[0]
			c.image.set_pixel(x, y, tone)


static func _round(c: PixelCanvas, w: int, h: int) -> void:
	for p in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		c.image.set_pixel(p.x, p.y, Color(0, 0, 0, 0))


static var _shader: Shader
static var _curse_shader: Shader


## The face as a crisp TextureRect with the rarity effects as shader params.
static func face_rect(face: Dictionary) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = face["tex"]
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fx: Dictionary = face.get("fx", {})
	if fx.get("curse", false):  # enemies: smoke and glowing skull eyes
		if _curse_shader == null:
			_curse_shader = load("res://scripts/ui/card_curse.gdshader")
		var curse := ShaderMaterial.new()
		curse.shader = _curse_shader
		curse.set_shader_parameter("smoke", float(fx.get("smoke", 0.0)))
		curse.set_shader_parameter("eyes", float(fx.get("eyes", 0.0)))
		rect.material = curse
		return rect
	# Every card face goes through the same shader (even without effects), so
	# all ranks of a family show exactly the same colours.
	if true:
		if _shader == null:
			_shader = load("res://scripts/ui/card_shine.gdshader")
		var material := ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("gloss", float(fx.get("gloss", 0.0)))
		material.set_shader_parameter("sparkle", float(fx.get("sparkle", 0.0)))
		material.set_shader_parameter("poly", float(fx.get("poly", 0.0)))
		material.set_shader_parameter("gloss_speed", 0.25 + randf() * 0.15)
		rect.material = material
	return rect

