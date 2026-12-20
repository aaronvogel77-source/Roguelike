class_name SalvoItems
extends RefCounted
## The new core "Summe × Mult" (owner 20.12., §10): what the run hands to a
## trial. Relics act in the TrialSimulator in their order (left to right);
## here only the run's numbers are gathered.

## Heroes as start rules (§10.5), by the existing hero ids.
const HERO_RULES := ["novice", "usurer", "ember_mother", "forgemaster", "fortune_knight", "tide_priestess",
	"gravedigger", "fencer"]


static func mods(run: RunState) -> Dictionary:
	var figures := run.row.filter(func(f: Variant) -> bool: return f != null)
	var hero := String(run.occultist.get("id", "")) if not run.occultist.is_empty() else ""
	var m := {
		"relics": run.relics.duplicate(),
		"family_levels": run.flags.get("family_levels", {}).duplicate(),
		"wins": run.battles_won,
		"bosses": int(run.flags.get("bosses", 0)),
		"empty": run.row.size() - figures.size(),
		"sold": int(run.run_stats.get("sold", 0)),
		"hero": hero,
	}
	if hero == "fencer":  # Henkerin: 3 salvos, ×2
		m["hero_salvos"] = -1
	if hero == "ember_mother":  # Feuerprophet: enemies +10 % life
		m["enemy_life"] = 0.1
	return m


## Arkana (§10.4): the four family cards and their family.
const FAMILY_CARDS := {"star": "cups", "sun": "wands", "moon": "swords", "wheel_of_fortune": "coins"}
const ARKANA := ["star", "sun", "moon", "wheel_of_fortune", "magician", "hanged_man", "world", "tower"]
