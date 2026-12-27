extends Node
class_name Phase5Catalog

## Phase 5: Garage, Grimoire & Codex data catalog.
## Holds car chassis specs, paint/roughness swaps, 3-slot passive Rune Mods,
## spell deck entries, and visual spell counterplay chart definitions.

const CARS := [
	{
		"id": "interceptor",
		"name": "Arcane Interceptor",
		"class": "Balanced",
		"mastery": "Aether Surge (10s charge)",
		"top_speed": 58,
		"accel": 82,
		"handling": 84,
		"armor": 68,
	},
	{
		"id": "sandviper",
		"name": "Sandviper Buggy",
		"class": "Agile",
		"mastery": "Dune Phase (10s charge)",
		"top_speed": 54,
		"accel": 92,
		"handling": 94,
		"armor": 54,
	},
	{
		"id": "ironclad",
		"name": "Foundry Ironclad",
		"class": "Heavy",
		"mastery": "Forge Bulwark (10s charge)",
		"top_speed": 53,
		"accel": 70,
		"handling": 68,
		"armor": 96,
	},
	{
		"id": "solar_apex",
		"name": "Solar Apex GT",
		"class": "Hyper",
		"mastery": "Sunflare Overdrive (10s charge)",
		"top_speed": 63,
		"accel": 90,
		"handling": 86,
		"armor": 58,
	},
]

const PAINT_SWAPS := [
	{"id": "obsidian_cyan", "name": "Obsidian Cyan", "roughness": 0.14, "metallic": 0.90, "wear": 0.08},
	{"id": "canyon_rust", "name": "Canyon Rust", "roughness": 0.84, "metallic": 0.35, "wear": 0.42},
	{"id": "gilded_solar", "name": "Gilded Solar", "roughness": 0.11, "metallic": 0.96, "wear": 0.12},
	{"id": "void_violet", "name": "Void Violet", "roughness": 0.15, "metallic": 0.88, "wear": 0.10},
	{"id": "chrome_mirage", "name": "Chrome Mirage", "roughness": 0.06, "metallic": 1.00, "wear": 0.05},
]

const RUNE_MODS := [
	{"id": "overclock_coil", "name": "Overclock Coil", "slot": "Core", "effect": "+8% Boost Duration"},
	{"id": "obsidian_plating", "name": "Obsidian Plating", "slot": "Hull", "effect": "-18% Spell Damage Taken"},
	{"id": "slipstream_vane", "name": "Slipstream Vane", "slot": "Aero", "effect": "+15% Draft Charge Speed"},
	{"id": "sigil_magnet", "name": "Sigil Magnet", "slot": "Core", "effect": "+25% Sigil Pickup Radius"},
	{"id": "ember_treads", "name": "Ember Treads", "slot": "Aero", "effect": "+12% Off-Road Grip"},
	{"id": "aegis_capacitor", "name": "Aegis Capacitor", "slot": "Hull", "effect": "Shields reflect 1 Bolt"},
]

const SPELL_DECK := [
	{"id": "bolt", "name": "Arcane Bolt", "type": "Offense", "blocks": [], "broken_by": ["shield"], "summary": "Fast forward/back-blast projectile."},
	{"id": "shield", "name": "Runic Shield", "type": "Defense", "blocks": ["bolt"], "broken_by": ["pulse"], "summary": "Absorbs incoming Bolts for 4.5s."},
	{"id": "pulse", "name": "Foundry Pulse", "type": "Breaker", "blocks": ["mine"], "broken_by": [], "summary": "EMP shockwave that shatters Shields."},
	{"id": "mine", "name": "Slag Mine", "type": "Trap", "blocks": [], "broken_by": ["pulse"], "summary": "Drop behind to punish drafting rivals."},
	{"id": "nitro", "name": "Solar Nitro", "type": "Utility", "blocks": [], "broken_by": [], "summary": "Instant surge with brief knockback resist."},
]

static func get_counterplay_rows() -> Array[Dictionary]:
	return [
		{"attacker": "Runic Shield", "beats": "Arcane Bolt", "note": "Blocks projectile impact"},
		{"attacker": "Foundry Pulse", "beats": "Runic Shield", "note": "Shatters active shields & clears mines"},
		{"attacker": "Arcane Bolt", "beats": "Unshielded Rival", "note": "Stuns and drops top speed briefly"},
		{"attacker": "Slag Mine", "beats": "Tailgating Rival", "note": "Detonates on contact behind your car"},
	]
