class_name AbilityAnim
extends RefCounted
## PixelLab ability animations (owner 06.12.): one set per effect type. The
## figure that casts an ability plays the "cast" strip, every figure it acts on
## plays the "receive" strip, for player and enemy figures alike. Strips live
## in res://assets/sprites_test/fx_anim/<type>_<role>_<back|front>.png (one row of frames),
## made around a 61 px figure with their anchor at the figure's feet.

const TYPES := ["shield", "burn", "bleed", "curse", "heal", "damage", "buff", "execute", "revive", "gold", "soul", "magic"]
const ROLES := ["cast", "receive"]

## Strip name -> [frames, offset x, offset y (from the feet, facing right), fps, frame width,
## has a part behind the figure, has a part in front of it].
## Written by the strip builder from the PixelLab game packs.
const META := {
	"bleed_cast": [8, -26, -38, 13, 52, true, true],
	"bleed_receive": [8, -9, -37, 13, 36, false, true],
	"buff_cast": [8, -30, -73, 12, 61, true, true],
	"buff_receive": [8, -24, -42, 13, 51, true, true],
	"burn_cast": [8, -31, -56, 13, 63, true, true],
	"burn_receive": [8, -30, -35, 13, 58, true, true],
	"curse_cast": [8, -41, -72, 13, 82, true, true],
	"curse_receive": [8, -19, -46, 13, 40, true, true],
	"damage_cast": [8, 12, -57, 14, 122, true, true],
	"damage_receive": [8, -32, -63, 11, 62, false, true],
	"execute_cast": [8, -38, -75, 13, 79, true, true],
	"execute_receive": [8, -34, -34, 13, 69, false, true],
	"gold_cast": [14, -24, -23, 15, 59, false, true],
	"gold_receive": [8, 9, -75, 12, 30, false, true],
	"heal_cast": [8, -47, -104, 13, 95, true, true],
	"heal_receive": [8, -15, -37, 13, 31, true, true],
	"magic_cast": [8, -29, -79, 13, 58, true, true],
	"magic_receive": [8, -27, -44, 13, 59, true, true],
	"revive_cast": [8, -27, -82, 14, 55, true, true],
	"revive_receive": [8, -32, -153, 13, 65, true, true],
	"shield_cast": [8, -38, -59, 12, 76, true, true],
	"shield_receive": [8, 0, -62, 13, 61, false, true],
	"soul_cast": [8, -25, -38, 13, 52, true, true],
	"soul_receive": [8, 10, -55, 13, 42, false, true],
}

## Which animation an ability effect plays.
const EFFECT_FX := {
	# The core "Summe × Mult" (owner 20.12.)
	"summe_per_gold": "gold", "mult": "buff", "mult_per_gold": "gold", "grow_mult": "soul", "xmult_gold": "gold",
	"front_mult": "burn", "mult_per_suit": "burn", "ramp_mult": "burn", "phoenix": "burn", "none": "buff",
	"summe_behind": "heal", "summe_per_suit": "heal", "grow_summe_sold": "soul", "summe_double": "heal",
	"xmult": "bleed", "back_summe": "bleed", "xmult_per_suit": "bleed", "ramp_xmult": "execute", "xmult_families": "magic",
	"gain_shield": "shield", "gain_shield_pct": "shield", "warden_shield": "shield", "eat_shield": "shield",
	"shield_per_gold": "shield", "shield_per_five_gold": "shield", "shield_per_suit": "shield",
	"shield_from_interest": "shield", "shield_once_per_turn": "shield", "gather_shields": "shield",
	"break_shields": "damage",
	"apply_burn": "burn", "burn_mult": "burn", "spread_burn_and_mult": "burn", "fire_leap": "burn",
	"burn_per_ten_gold": "burn", "burn_immune": "burn", "glow_strike": "burn",
	"apply_bleed": "bleed", "shields_to_bleed": "bleed", "detonate_bleed": "bleed", "double_bleed": "bleed",
	"bloodletting": "bleed", "lose_health_pct": "bleed",
	"cleanse_bleed": "heal",
	"apply_curse": "curse", "curse_capped": "curse", "heal_block": "curse",
	"heal": "heal", "heal_pct": "heal", "lifesteal": "heal", "absorb": "heal", "ember_heal": "heal", "overflow": "heal",
	"damage": "damage", "damage_pct": "damage",
	"gain_attack": "buff", "gain_attack_pct": "buff", "mult_attack": "buff", "wind_up": "buff",
	"attack_per_ten_gold": "buff", "attack_per_five_gold": "buff", "gain_stats": "buff",
	"execute": "execute", "execute_below": "execute",
	"revive": "revive", "revive_full": "revive", "revive_half": "revive", "revive_third": "revive", "eternal_spring": "revive",
	"steal_gold": "gold", "gold_capped": "gold", "gain_gold": "gold", "midas": "gold", "midas_scales": "gold",
	"scales_gold": "gold", "pawn_gold": "gold", "fortress_gold": "gold", "health_per_gold": "gold",
	"harvest_soul": "soul",
	"copy_ability": "magic", "swap_stats": "magic",
}

## Fallback for effects added later: by their emblem.
const EMBLEM_FX := {"shield": "shield", "burn": "burn", "bleed": "bleed", "curse": "curse", "heart": "heal",
	"sword": "damage", "coin": "gold", "skull": "execute", "soul": "soul", "star": "magic", "attack": "buff", "life": "heal"}

static var _strips := {}


static func fx_for_effect(effect: String) -> String:
	if EFFECT_FX.has(effect):
		return EFFECT_FX[effect]
	return EMBLEM_FX.get(Emblem.kind_for_effect(effect), "magic")


## The strip texture of one layer ("back" or "front"), loaded once and shared
## by every figure; null if the effect has no such part.
static func strip(fx_type: String, role: String, layer: String) -> Texture2D:
	var key := "%s_%s_%s" % [fx_type, role, layer]
	if not _strips.has(key):
		var meta: Array = META.get("%s_%s" % [fx_type, role], [])
		var path := "res://assets/sprites_test/fx_anim/%s.png" % key
		var wanted: bool = not meta.is_empty() and bool(meta[5 if layer == "back" else 6])
		_strips[key] = load(path) if wanted and ResourceLoader.exists(path) else null
	return _strips[key]


## Seconds one play takes at normal speed.
static func length(fx_type: String, role: String) -> float:
	var meta: Array = META.get("%s_%s" % [fx_type, role], [])
	return float(meta[0]) / float(meta[3]) if not meta.is_empty() else 0.0
