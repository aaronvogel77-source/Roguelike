class_name ItemText
extends RefCounted
## Names and description lines for objects (equipment, relics, tarot, packs).

## Common, magic, rare, cursed, unique (turquoise silver).
const RARITY_COLORS := [Color(0.75, 0.72, 0.65), Color(0.4, 0.6, 1.0), Color(0.95, 0.78, 0.3), Color(0.75, 0.25, 0.85), Color(0.45, 0.95, 0.88), Color(1.0, 0.42, 0.28)]


static func equipment_name(item: Dictionary) -> String:
	return TranslationServer.translate("EQUIP_" + String(item["base"]).to_upper())


static func rarity_name(rarity: int) -> String:
	return TranslationServer.translate("RARITY_%d" % rarity)


## One line per effect: base effect, affixes, drawback (prefixed with "–").
static func equipment_lines(db: ContentDb, item: Dictionary) -> Array:
	var lines: Array = []
	var definition := Items.base_def(db, item["base"])
	var base: Dictionary = definition["base"]
	var power := float(item.get("power", 1.0))
	var rarity := int(item.get("rarity", 0))
	var growth := float(item.get("growth", 0.0))
	var core := Items.tier_value("core", rarity, growth)
	var base_value: Variant = Items.scaled_value(base, base.get("value", base.get("ability", {}).get("values", [0])[0]), power)
	if definition.get("core", "") == "ability":
		base_value = Items._grown(base_value, core)
	if base.get("focus", false):
		base_value = Items.tier_value("focus", rarity, growth)
	elif base.get("echo", false):
		base_value = Items.ECHO_TIERS[clampi(rarity, 0, Items.RARITY_MYTHIC)]
	var t := TranslationServer
	# Plain and short: the base effect, "+" per bonus, "−" for the drawback, "◆" unique.
	lines.append(_fill("EQUIP_%s_DESC" % String(item["base"]).to_upper(), base_value))
	# Factors of the same kind (base core + bonuses) show as one line each.
	var factors := {"attack": 1.0, "health": 1.0, "guard": 1.0, "ability": 1.0}
	if core > 1.0 and factors.has(String(definition.get("core", ""))) and definition.get("core", "") != "ability":
		var kind := String(definition["core"])
		factors[kind] *= maxf(2.0 - core, Items.GUARD_FLOOR) if kind == "guard" else core
	var plain: Array = []
	for affix in item["affixes"]:
		var part: Dictionary = _find(db.items["affixes"], affix["id"])
		var kind := "attack" if part.get("mult", false) else ("health" if part.get("health_mult", false) else \
			("guard" if part.get("damage_taken", false) else ("ability" if part.get("ability_mult", false) else "")))
		if kind != "":
			factors[kind] *= float(affix["value"])
			continue
		plain.append("• " + _fill("AFFIX_" + String(affix["id"]).to_upper(), Items.scaled_value(part, affix["value"], power)))
	for kind in ["attack", "health", "ability"]:
		if factors[kind] > 1.001:
			var key: String = {"attack": "AFFIX_MULTIPLIER", "health": "AFFIX_HEALTH_MULT", "ability": "AFFIX_ABILITY_MULT"}[kind]
			lines.append("• " + _fill(key, snappedf(minf(factors[kind], Items.FACTOR_CAP), 0.01)))
	if factors["guard"] < 0.999:  # as a share less damage: "−27 % Schaden"
		lines.append("• " + _fill("AFFIX_GUARD", roundi((1.0 - maxf(factors["guard"], Items.GUARD_FLOOR)) * 100.0)))
	lines.append_array(plain)  # one bullet per bonus: wrapped lines and new bonuses stay apart
	if not item.get("drawback", {}).is_empty():
		lines.append("− " + _fill("AFFIX_" + String(item["drawback"]["id"]).to_upper(), item["drawback"]["value"]))
	if item.has("unique"):
		lines.append("◆ " + t.translate("UNIQUE_" + String(item["unique"]).to_upper()))
	return lines


## "Magisch – +1 Zusatzeffekt".
static func rarity_line(rarity: int) -> String:
	return rarity_name(rarity)  # the effects themselves are listed below


## What a growing relic gives right now, spelled out (owner 06.12.: never a bare "+1"),
## e.g. "Angriff +3 · +9 %". Mirrors TeamBuilder._apply_relics / status_bonus.
static func relic_growth_text(relic_id: String, steps: int, power: float) -> String:
	if steps <= 0:
		return TranslationServer.translate("UI_GROW_NONE")
	var flat := mini(steps, TeamBuilder.GROW_FLAT_CAP)
	var pct := minf(0.03 * steps, 0.6) * power
	match relic_id:
		"soul_lantern":
			flat = mini(steps, RunState.SOUL_LANTERN_CAP)
			pct = minf(0.04 * steps, 0.4) * power
		"misers_purse":
			flat = mini(steps, TeamBuilder.MISERS_PURSE_FLAT)
			pct = minf(0.03 * steps, TeamBuilder.MISERS_PURSE_CAP) * power
		"blood_seal":
			return TranslationServer.translate("UI_GROW_BLEED") % steps
	var key: String = {"ember_collector": "UI_GROW_ATTACK", "book_of_dead": "UI_GROW_ATTACK",
		"wellspring": "UI_GROW_HEALTH", "misers_purse": "UI_GROW_HEALTH"}.get(relic_id, "UI_GROW_BOTH")
	return TranslationServer.translate(key) % [flat, int(round(pct * 100.0))]


static func relic_name(relic_id: String) -> String:
	return TranslationServer.translate("RELIC_" + relic_id.to_upper())


## Salven-Prototyp: relics, pacts and tarot read their salvo texts (set by the run view).
static var salvo := false


## The description key: the salvo text in a salvo run where one exists.
static func desc_key(base: String) -> String:
	if salvo and TranslationServer.translate(base + "_SALVO_DESC") != base + "_SALVO_DESC":
		return base + "_SALVO_DESC"
	return base + "_DESC"


static func relic_text(relic_id: String) -> String:
	return TranslationServer.translate(desc_key("RELIC_" + relic_id.to_upper()))


static func tarot_name(tarot_id: String) -> String:
	return TranslationServer.translate("TAROT_" + tarot_id.to_upper())


## rank: the card's rarity (values grow with it); shares show as whole percent.
static func tarot_text(tarot_id: String, rank: int = 0) -> String:
	var text := TranslationServer.translate(desc_key("TAROT_" + tarot_id.to_upper()))
	var values: Array = RunState.TAROT_VALUES.get(tarot_id, [0])
	var value := float(values[clampi(rank, 0, values.size() - 1)])
	return text.replace("{v}", _tarot_shown(tarot_id, value))


## A tarot text with the exact value a figure got (blessing power).
static func tarot_text_value(tarot_id: String, value: float) -> String:
	var text := TranslationServer.translate(desc_key("TAROT_" + tarot_id.to_upper()))
	return text.replace("{v}", _tarot_shown(tarot_id, value))


## A tarot value as the text shows it: percent, copies (the Magician) or plain.
static func _tarot_shown(tarot_id: String, value: float) -> String:
	if tarot_id in RunState.PCT_CARDS:
		return str(roundi(value * 100.0))
	if tarot_id == "magician":  # experience in copies, like the level badge
		return str(int(value) / RunState.XP_PER_DUPLICATE)
	return str(int(value))


## Short summary of a figure's tarot shares: "+25 % Angriff · +15 % Leben · ...".
static func tarot_mods_line(mods: Dictionary) -> String:
	var parts: Array = []
	var t := TranslationServer
	if absf(float(mods.get("pct_attack", 0.0))) > 0.001:
		parts.append(t.translate("UI_PCT_ATTACK") % _signed_pct(float(mods["pct_attack"])))
	if absf(float(mods.get("pct_health", 0.0))) > 0.001:
		parts.append(t.translate("UI_PCT_HEALTH") % _signed_pct(float(mods["pct_health"])))
	if float(mods.get("ability", 0.0)) > 0.001:
		parts.append(t.translate("UI_PCT_ABILITY") % _signed_pct(float(mods["ability"])))
	if float(mods.get("guard", 0.0)) > 0.001:
		parts.append(_fill("AFFIX_GUARD", roundi(float(mods["guard"]) * 100.0)))
	if int(mods.get("echo", 0)) > 0:
		parts.append(t.translate("UI_TAROT_ECHO") % int(mods["echo"]))
	return " · ".join(parts)


static func _signed_pct(value: float) -> String:
	return ("+" if value >= 0.0 else "−") + str(roundi(absf(value) * 100.0))


## Tarot rarity (0-3) on the equipment scale (common, magic, rare, mythic).
const TAROT_RARITY := [0, 1, 2, 5]


static func pack_name(pack: Dictionary) -> String:
	var name := TranslationServer.translate("PACK_" + String(pack["type"]).to_upper())
	var size := TranslationServer.translate("PACK_SIZE_" + String(pack["size"]).to_upper())
	var full: String = name if size == "" or size == "PACK_SIZE_NORMAL" else "%s (%s)" % [name, size]
	if pack.get("loot", false):
		return TranslationServer.translate("PACK_LOOT") % full
	return full


static func _fill(key: String, value: Variant) -> String:
	var text := TranslationServer.translate(key)
	var shown := NumberFormat.decimal(float(value)) if value is float else str(value)
	return text.replace("{v}", shown)


static func _find(list: Array, id: String) -> Dictionary:
	for entry in list:
		if entry["id"] == id:
			return entry
	return {}
