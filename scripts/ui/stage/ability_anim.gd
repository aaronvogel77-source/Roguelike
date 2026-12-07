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
}

## Which animation an ability effect plays.
const EFFECT_FX := {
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
