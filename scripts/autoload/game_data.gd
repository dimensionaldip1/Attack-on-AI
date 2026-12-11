extends Node
# Static balance data for towers, enemies, bosses, and maps.

const TOTAL_WAVES := 30
const BOSS_INTERVAL := 10
const STARTING_GOLD := 280
const STARTING_LIVES := 20

enum TargetMode { FIRST, STRONGEST, WEAKEST, CLOSEST }

const MAPS := {
	"snowy": {
		"id": "snowy",
		"name": "Snowy Pass",
		"subtitle": "Classic Single-Path Defense",
		"description": "A frozen mountain pass with 1 enemy entry path. Standard AI budget (1.0x).",
		"path_count": 1,
		"ai_budget_mult": 1.0,
		"bg_color": Color(0.84, 0.90, 0.96),
		"path_color": Color(0.58, 0.68, 0.78),
		"path_border": Color(0.42, 0.52, 0.64),
		"accent_color": Color(0.28, 0.60, 0.92),
	},
	"woods": {
		"id": "woods",
		"name": "Whispering Woods",
		"subtitle": "Dual-Path Tactical Ambush",
		"description": "Two converging forest trails. Enemy AI receives 1.5x budget and chooses which path(s) to attack!",
		"path_count": 2,
		"ai_budget_mult": 1.5,
		"bg_color": Color(0.18, 0.31, 0.20),
		"path_color": Color(0.55, 0.43, 0.30),
		"path_border": Color(0.38, 0.28, 0.18),
		"accent_color": Color(0.32, 0.78, 0.42),
	}
}

# 6 towers, 5 tiers each
const TOWERS := {
	"arrow": {
		"id": "arrow",
		"requires_hill": false,
		"name": "Arrow Tower",
		"role": "Fast Single-Target DPS",
		"hotkey": "1",
		"color": Color(0.25, 0.72, 0.42),
		"cost": 70,
		"attack_type": "projectile",
		"armor_pierce": 0.0,
		"aoe_radius": 0.0,
		"slow_factor": 0.0,
		"slow_duration": 0.0,
		"chain_count": 0,
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"anti_heal": false,
		"true_sight": false,
		"shield_mult": 1.0,
		"tiers": [
			{"name": "Scout Post", "cost": 70, "damage": 14.0, "fire_rate": 1.4, "range": 145.0, "proj_speed": 460.0},
			{"name": "Ranger Tower", "cost": 85, "damage": 22.0, "fire_rate": 1.7, "range": 160.0, "proj_speed": 500.0},
			{"name": "Longbow Spire", "cost": 120, "damage": 34.0, "fire_rate": 2.0, "range": 175.0, "proj_speed": 540.0},
			{"name": "Falconry Bastion", "cost": 175, "damage": 52.0, "fire_rate": 2.4, "range": 195.0, "proj_speed": 600.0},
			{"name": "Twin-Volley Marksman", "cost": 260, "damage": 85.0, "fire_rate": 3.1, "range": 215.0, "proj_speed": 660.0}
		]
	},
	"cannon": {
		"id": "cannon",
		"requires_hill": true,
		"name": "Cannon Tower",
		"role": "Splash AoE Blast",
		"hotkey": "2",
		"color": Color(0.85, 0.42, 0.22),
		"cost": 110,
		"attack_type": "aoe_projectile",
		"armor_pierce": 0.2,
		"aoe_radius": 68.0,
		"slow_factor": 0.0,
		"slow_duration": 0.0,
		"chain_count": 0,
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"anti_heal": false,
		"true_sight": false,
		"shield_mult": 0.8,
		"tiers": [
			{"name": "Mortar Pit", "cost": 110, "damage": 26.0, "fire_rate": 0.65, "range": 135.0, "proj_speed": 310.0, "aoe_radius": 68.0},
			{"name": "Bombardier", "cost": 130, "damage": 40.0, "fire_rate": 0.72, "range": 145.0, "proj_speed": 330.0, "aoe_radius": 78.0},
			{"name": "Heavy Battery", "cost": 180, "damage": 62.0, "fire_rate": 0.80, "range": 160.0, "proj_speed": 350.0, "aoe_radius": 88.0},
			{"name": "Artillery Fort", "cost": 250, "damage": 95.0, "fire_rate": 0.90, "range": 175.0, "proj_speed": 380.0, "aoe_radius": 100.0},
			{"name": "Siege Howitzer", "cost": 360, "damage": 155.0, "fire_rate": 1.05, "range": 195.0, "proj_speed": 420.0, "aoe_radius": 118.0}
		]
	},
	"frost": {
		"id": "frost",
		"requires_hill": false,
		"name": "Frost Tower",
		"role": "AoE Slow & Stealth Reveal",
		"hotkey": "3",
		"color": Color(0.30, 0.78, 0.96),
		"cost": 95,
		"attack_type": "pulse",
		"armor_pierce": 0.5,
		"aoe_radius": 125.0,
		"slow_factor": 0.35,
		"slow_duration": 2.4,
		"chain_count": 0,
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"anti_heal": false,
		"true_sight": true,
		"shield_mult": 1.0,
		"tiers": [
			{"name": "Frost Obelisk", "cost": 95, "damage": 8.0, "fire_rate": 0.85, "range": 125.0, "slow_factor": 0.35, "slow_duration": 2.4},
			{"name": "Glacier Ward", "cost": 115, "damage": 14.0, "fire_rate": 0.95, "range": 140.0, "slow_factor": 0.42, "slow_duration": 2.8},
			{"name": "Blizzard Pillar", "cost": 155, "damage": 22.0, "fire_rate": 1.05, "range": 155.0, "slow_factor": 0.50, "slow_duration": 3.2},
			{"name": "Permafrost Sanctum", "cost": 220, "damage": 34.0, "fire_rate": 1.20, "range": 170.0, "slow_factor": 0.58, "slow_duration": 3.6},
			{"name": "Cryo Spire", "cost": 310, "damage": 55.0, "fire_rate": 1.40, "range": 190.0, "slow_factor": 0.68, "slow_duration": 4.2}
		]
	},
	"tesla": {
		"id": "tesla",
		"requires_hill": false,
		"name": "Tesla Tower",
		"role": "Chain Lightning & Shield-Break",
		"hotkey": "4",
		"color": Color(0.55, 0.45, 0.98),
		"cost": 135,
		"attack_type": "chain",
		"armor_pierce": 0.85,
		"aoe_radius": 0.0,
		"slow_factor": 0.0,
		"slow_duration": 0.0,
		"chain_count": 3,
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"anti_heal": false,
		"true_sight": false,
		"shield_mult": 2.2,
		"tiers": [
			{"name": "Spark Coil", "cost": 135, "damage": 20.0, "fire_rate": 1.05, "range": 140.0, "chain_count": 3},
			{"name": "Arc Pylon", "cost": 160, "damage": 30.0, "fire_rate": 1.15, "range": 155.0, "chain_count": 4},
			{"name": "Volt Conductor", "cost": 210, "damage": 46.0, "fire_rate": 1.30, "range": 170.0, "chain_count": 5},
			{"name": "Tempest Relay", "cost": 290, "damage": 70.0, "fire_rate": 1.45, "range": 185.0, "chain_count": 6},
			{"name": "Storm Coil", "cost": 400, "damage": 110.0, "fire_rate": 1.65, "range": 205.0, "chain_count": 8}
		]
	},
	"sniper": {
		"id": "sniper",
		"requires_hill": true,
		"name": "Sniper Tower",
		"role": "Long-Range Armor Pierce & True Sight",
		"hotkey": "5",
		"color": Color(0.92, 0.74, 0.22),
		"cost": 140,
		"attack_type": "hitscan",
		"armor_pierce": 1.0,
		"aoe_radius": 0.0,
		"slow_factor": 0.0,
		"slow_duration": 0.0,
		"chain_count": 0,
		"burn_dps": 0.0,
		"burn_duration": 0.0,
		"anti_heal": false,
		"true_sight": true,
		"shield_mult": 1.2,
		"tiers": [
			{"name": "Watchtower", "cost": 140, "damage": 55.0, "fire_rate": 0.45, "range": 240.0},
			{"name": "Sharpshooter", "cost": 170, "damage": 90.0, "fire_rate": 0.50, "range": 270.0},
			{"name": "Deadeye Perch", "cost": 230, "damage": 145.0, "fire_rate": 0.56, "range": 305.0},
			{"name": "Valkyrie Overwatch", "cost": 310, "damage": 230.0, "fire_rate": 0.62, "range": 340.0},
			{"name": "Railgun Bastion", "cost": 440, "damage": 380.0, "fire_rate": 0.75, "range": 390.0}
		]
	},
	"alchemist": {
		"id": "alchemist",
		"requires_hill": false,
		"name": "Alchemist Tower",
		"role": "Burn DoT, Armor Shred & Anti-Regen",
		"hotkey": "6",
		"color": Color(0.78, 0.28, 0.72),
		"cost": 120,
		"attack_type": "aoe_projectile",
		"armor_pierce": 0.7,
		"aoe_radius": 58.0,
		"slow_factor": 0.0,
		"slow_duration": 0.0,
		"chain_count": 0,
		"burn_dps": 10.0,
		"burn_duration": 4.0,
		"anti_heal": true,
		"true_sight": false,
		"shield_mult": 1.0,
		"tiers": [
			{"name": "Brewery Vat", "cost": 120, "damage": 14.0, "fire_rate": 0.85, "range": 135.0, "proj_speed": 340.0, "aoe_radius": 58.0, "burn_dps": 10.0, "burn_duration": 4.0},
			{"name": "Acid Sprayer", "cost": 145, "damage": 22.0, "fire_rate": 0.95, "range": 148.0, "proj_speed": 360.0, "aoe_radius": 66.0, "burn_dps": 18.0, "burn_duration": 4.5},
			{"name": "Plague Alembic", "cost": 195, "damage": 34.0, "fire_rate": 1.05, "range": 162.0, "proj_speed": 390.0, "aoe_radius": 76.0, "burn_dps": 28.0, "burn_duration": 5.0},
			{"name": "Wildfire Lab", "cost": 265, "damage": 52.0, "fire_rate": 1.18, "range": 178.0, "proj_speed": 420.0, "aoe_radius": 88.0, "burn_dps": 44.0, "burn_duration": 5.5},
			{"name": "Inferno Cauldron", "cost": 370, "damage": 85.0, "fire_rate": 1.35, "range": 195.0, "proj_speed": 460.0, "aoe_radius": 102.0, "burn_dps": 72.0, "burn_duration": 6.0}
		]
	}
}

const TOWER_ORDER := ["arrow", "cannon", "frost", "tesla", "sniper", "alchemist"]

# 10 normal enemies + 3 bosses
const ENEMIES := {
	"scout": {
		"id": "scout", "name": "Scout", "is_boss": false,
		"hp": 55.0, "speed": 105.0, "armor": 0.0, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 1, "cost": 10, "reward": 8,
		"color": Color(0.32, 0.82, 0.45), "radius": 10.0, "tags": ["fast"]
	},
	"grunt": {
		"id": "grunt", "name": "Raider", "is_boss": false,
		"hp": 115.0, "speed": 68.0, "armor": 0.15, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 1, "cost": 14, "reward": 11,
		"color": Color(0.82, 0.48, 0.25), "radius": 12.0, "tags": ["balanced"]
	},
	"swarm": {
		"id": "swarm", "name": "Swarm Mite", "is_boss": false,
		"hp": 32.0, "speed": 96.0, "armor": 0.0, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 1, "cost": 5, "reward": 4,
		"color": Color(0.88, 0.80, 0.22), "radius": 7.5, "tags": ["swarm"]
	},
	"armored": {
		"id": "armored", "name": "Ironclad", "is_boss": false,
		"hp": 240.0, "speed": 46.0, "armor": 0.65, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 2, "cost": 28, "reward": 22,
		"color": Color(0.55, 0.62, 0.70), "radius": 15.0, "tags": ["armored"]
	},
	"shielded": {
		"id": "shielded", "name": "Aegis Drone", "is_boss": false,
		"hp": 120.0, "speed": 64.0, "armor": 0.10, "shield": 140.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 2, "cost": 26, "reward": 20,
		"color": Color(0.32, 0.68, 0.98), "radius": 13.0, "tags": ["shielded"]
	},
	"regenerator": {
		"id": "regenerator", "name": "Troll Brute", "is_boss": false,
		"hp": 290.0, "speed": 52.0, "armor": 0.20, "shield": 0.0, "regen": 18.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 2, "cost": 32, "reward": 25,
		"color": Color(0.24, 0.62, 0.36), "radius": 15.5, "tags": ["regen"]
	},
	"stealth": {
		"id": "stealth", "name": "Shadow Stalker", "is_boss": false,
		"hp": 110.0, "speed": 92.0, "armor": 0.05, "shield": 0.0, "regen": 0.0,
		"stealth": true, "healer_aura": 0.0, "life_damage": 2, "cost": 25, "reward": 19,
		"color": Color(0.45, 0.30, 0.65), "radius": 11.5, "tags": ["stealth", "fast"]
	},
	"sprinter": {
		"id": "sprinter", "name": "Wind Runner", "is_boss": false,
		"hp": 85.0, "speed": 142.0, "armor": 0.0, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 1, "cost": 18, "reward": 14,
		"color": Color(0.95, 0.88, 0.38), "radius": 10.5, "tags": ["fast"]
	},
	"juggernaut": {
		"id": "juggernaut", "name": "Juggernaut", "is_boss": false,
		"hp": 520.0, "speed": 36.0, "armor": 0.50, "shield": 0.0, "regen": 0.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 3, "cost": 46, "reward": 35,
		"color": Color(0.65, 0.24, 0.22), "radius": 18.0, "tags": ["armored", "tank"]
	},
	"healer": {
		"id": "healer", "name": "Field Medic", "is_boss": false,
		"hp": 150.0, "speed": 60.0, "armor": 0.10, "shield": 40.0, "regen": 6.0,
		"stealth": false, "healer_aura": 14.0, "life_damage": 2, "cost": 30, "reward": 24,
		"color": Color(0.96, 0.45, 0.68), "radius": 12.5, "tags": ["support", "regen"]
	},
	# Bosses (waves 10, 20, 30)
	"boss_goliath": {
		"id": "boss_goliath", "name": "Frostmaw Goliath", "is_boss": true,
		"hp": 2200.0, "speed": 38.0, "armor": 0.55, "shield": 250.0, "regen": 8.0,
		"stealth": false, "healer_aura": 0.0, "life_damage": 8, "cost": 0, "reward": 180,
		"color": Color(0.22, 0.58, 0.88), "radius": 25.0, "tags": ["boss", "armored"]
	},
	"boss_dreadnought": {
		"id": "boss_dreadnought", "name": "Obsidian Dreadnought", "is_boss": true,
		"hp": 5400.0, "speed": 34.0, "armor": 0.60, "shield": 900.0, "regen": 22.0,
		"stealth": false, "healer_aura": 15.0, "life_damage": 12, "cost": 0, "reward": 320,
		"color": Color(0.45, 0.20, 0.55), "radius": 28.0, "tags": ["boss", "shielded", "armored"]
	},
	"boss_sovereign": {
		"id": "boss_sovereign", "name": "Void Sovereign", "is_boss": true,
		"hp": 11500.0, "speed": 36.0, "armor": 0.50, "shield": 2200.0, "regen": 40.0,
		"stealth": false, "healer_aura": 30.0, "life_damage": 20, "cost": 0, "reward": 600,
		"color": Color(0.92, 0.18, 0.32), "radius": 32.0, "tags": ["boss", "shielded", "regen", "armored"]
	}
}

const NORMAL_ENEMY_IDS := [
	"scout", "grunt", "swarm", "armored", "shielded",
	"regenerator", "stealth", "sprinter", "juggernaut", "healer"
]

static func get_boss_for_wave(wave: int) -> String:
	if wave == 10:
		return "boss_goliath"
	elif wave == 20:
		return "boss_dreadnought"
	elif wave == 30:
		return "boss_sovereign"
	return ""

static func get_tower_tier_data(tower_id: String, tier: int) -> Dictionary:
	var t_info: Dictionary = TOWERS[tower_id]
	var idx := clampi(tier - 1, 0, t_info["tiers"].size() - 1)
	return t_info["tiers"][idx]

static func get_tower_total_invested(tower_id: String, current_tier: int) -> int:
	var total := 0
	var tiers: Array = TOWERS[tower_id]["tiers"]
	for i in range(clampi(current_tier, 1, tiers.size())):
		total += int(tiers[i]["cost"])
	return total

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
