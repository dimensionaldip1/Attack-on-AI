extends RefCounted
class_name AttackerAI
# adaptive wave planner: picks counters, 1 wave action, and occasional mutations

const MUTATION_RATE := 0.22
const FLAT_SPEED_BOOST_VALUE := 22.0

var banked_budget: float = 0.0
var skips_used_in_cycle: int = 0
var last_skipped_wave: int = -1
var last_analysis_summary: String = "AI scanning perimeter..."

func reset() -> void:
	banked_budget = 0.0
	skips_used_in_cycle = 0
	last_skipped_wave = -1
	last_analysis_summary = "AI scanning perimeter..."

func to_dict() -> Dictionary:
	return {
		"banked_budget": banked_budget,
		"skips_used_in_cycle": skips_used_in_cycle,
		"last_skipped_wave": last_skipped_wave,
		"last_analysis_summary": last_analysis_summary
	}

func from_dict(data: Dictionary) -> void:
	banked_budget = float(data.get("banked_budget", 0.0))
	skips_used_in_cycle = int(data.get("skips_used_in_cycle", 0))
	last_skipped_wave = int(data.get("last_skipped_wave", -1))
	last_analysis_summary = str(data.get("last_analysis_summary", "AI resumed analysis."))

func get_base_wave_budget(wave: int, map_id: String) -> float:
	var map_mult: float = float(GameData.MAPS[map_id]["ai_budget_mult"])
	var diff_str: String = SaveManager.settings.get("ai_difficulty", "Adaptive")
	var diff_mult := 1.0
	if diff_str == "Aggressive":
		diff_mult = 1.18
	elif diff_str == "Standard":
		diff_mult = 0.90
	var raw_budget := 55.0 + float(wave) * 28.0 + pow(float(wave), 1.55) * 4.5
	return raw_budget * map_mult * diff_mult

func analyze_defense(towers: Array, paths: Array) -> Dictionary:
	var path_count := paths.size()
	var profile := {
		"total_towers": 0,
		"total_dps": 0.0,
		"total_dpm": 0.0,
		"single_dps": 0.0,
		"aoe_dps": 0.0,
		"slow_power": 0.0,
		"armor_pierce": 0.0,
		"anti_heal": 0.0,
		"true_sight": 0.0,
		"shield_break": 0.0,
		"path_powers": [],
		"valid_towers": [],
		"highest_dps_tower": null
	}

	for _i in range(path_count):
		profile["path_powers"].append(0.0)

	var best_dps := -1.0
	for tower in towers:
		if not is_instance_valid(tower):
			continue
		profile["total_towers"] += 1
		profile["valid_towers"].append(tower)

		var t_id: String = tower.tower_id
		var t_def: Dictionary = GameData.TOWERS[t_id]
		var tier_data: Dictionary = GameData.get_tower_tier_data(t_id, tower.tier)
		var base_dps: float = float(tier_data["damage"]) * float(tier_data["fire_rate"])
		var burn_dps: float = float(tier_data.get("burn_dps", 0.0))
		var effective_dps: float = base_dps + burn_dps
		var rng: float = float(tier_data["range"])

		profile["total_dps"] += effective_dps
		profile["total_dpm"] += effective_dps * 60.0

		if effective_dps > best_dps:
			best_dps = effective_dps
			profile["highest_dps_tower"] = tower

		if float(t_def["aoe_radius"]) > 0.0 or int(t_def["chain_count"]) > 0:
			profile["aoe_dps"] += effective_dps * 1.4
		else:
			profile["single_dps"] += effective_dps

		if float(t_def["slow_factor"]) > 0.0:
			profile["slow_power"] += float(tier_data.get("slow_factor", 0.35)) * 100.0
		if float(t_def["armor_pierce"]) >= 0.65:
			profile["armor_pierce"] += effective_dps * float(t_def["armor_pierce"])
		if bool(t_def["anti_heal"]):
			profile["anti_heal"] += effective_dps
		if bool(t_def["true_sight"]):
			profile["true_sight"] += 1.0 + float(tower.tier) * 0.4
		if float(t_def["shield_mult"]) > 1.2:
			profile["shield_break"] += effective_dps * float(t_def["shield_mult"])

		for p_idx in range(path_count):
			var path_node: Path2D = paths[p_idx]
			var curve: Curve2D = path_node.curve
			var length := curve.get_baked_length()
			var samples := 12
			var covered := 0
			for s in range(samples):
				var pt: Vector2 = path_node.to_global(curve.sample_baked(length * float(s) / float(samples - 1)))
				if tower.global_position.distance_to(pt) <= rng:
					covered += 1
			profile["path_powers"][p_idx] += effective_dps * (float(covered) / float(samples))

	return profile

func should_skip_wave(wave: int, profile: Dictionary) -> bool:
	if wave <= 2 or (wave % GameData.BOSS_INTERVAL == 0):
		return false
	if skips_used_in_cycle >= 1:
		return false

	var diff_str: String = SaveManager.settings.get("ai_difficulty", "Adaptive")
	if diff_str == "Standard":
		return wave in [6, 15, 25] and int(profile["total_towers"]) >= 4 and randf() < 0.45

	var cycle_pos := wave % GameData.BOSS_INTERVAL
	if cycle_pos >= 4 and cycle_pos <= 8:
		var total_dps: float = float(profile["total_dps"])
		if total_dps > float(wave) * 16.0 or (cycle_pos == 7 and randf() < 0.65):
			return true
	return false

func _choose_wave_action(wave: int, base_budget: float, total_budget: float, profile: Dictionary, mutated: bool) -> Dictionary:
	var result := {"action": "none", "cost": 0.0, "target_tower": null, "debuff_amount": 0.0}
	if wave < 2:
		return result

	var valid_towers: Array = profile["valid_towers"]
	var cost_dmg_debuff := maxf(55.0, base_budget * 0.26)
	var cost_rate_debuff := maxf(55.0, base_budget * 0.26)
	var cost_second_wind := maxf(70.0, base_budget * 0.32)
	var cost_speed := maxf(45.0, base_budget * 0.22)

	var candidates: Array[String] = []
	if valid_towers.size() >= 1 and total_budget >= cost_dmg_debuff + 40.0:
		candidates.append("debuff_damage")
		candidates.append("debuff_fire_rate")
	if total_budget >= cost_second_wind + 45.0 and wave >= 4:
		candidates.append("second_wind")
	if total_budget >= cost_speed + 40.0:
		candidates.append("speed_boost")

	if candidates.is_empty():
		return result

	var top_tower: Tower = profile["highest_dps_tower"]

	if mutated:
		if randf() < 0.25:
			return result
		var pick: String = candidates[randi() % candidates.size()]
		result["action"] = pick
		if pick == "debuff_damage":
			var rnd_t: Tower = valid_towers[randi() % valid_towers.size()]
			result["cost"] = cost_dmg_debuff
			result["target_tower"] = rnd_t
			result["debuff_amount"] = 12.0 * float(rnd_t.tier)
		elif pick == "debuff_fire_rate":
			var rnd_t2: Tower = valid_towers[randi() % valid_towers.size()]
			result["cost"] = cost_rate_debuff
			result["target_tower"] = rnd_t2
			result["debuff_amount"] = 0.65
		elif pick == "second_wind":
			result["cost"] = cost_second_wind
		elif pick == "speed_boost":
			result["cost"] = cost_speed
		return result

	var total_dps: float = float(profile["total_dps"])
	if "debuff_damage" in candidates and top_tower != null and total_dps > 45.0 and randf() < 0.38:
		result["action"] = "debuff_damage"
		result["cost"] = cost_dmg_debuff
		result["target_tower"] = top_tower
		result["debuff_amount"] = 12.0 * float(top_tower.tier)
	elif "debuff_fire_rate" in candidates and top_tower != null and total_dps > 45.0 and randf() < 0.38:
		result["action"] = "debuff_fire_rate"
		result["cost"] = cost_rate_debuff
		result["target_tower"] = top_tower
		result["debuff_amount"] = 0.65
	elif "second_wind" in candidates and (wave % GameData.BOSS_INTERVAL == 0 or randf() < 0.48):
		result["action"] = "second_wind"
		result["cost"] = cost_second_wind
	elif "speed_boost" in candidates and (float(profile["slow_power"]) > 20.0 or randf() < 0.45):
		result["action"] = "speed_boost"
		result["cost"] = cost_speed

	return result

func score_enemies_against_defense(wave: int, profile: Dictionary, mutated: bool) -> Dictionary:
	var scores := {}
	var single_dps: float = float(profile["single_dps"])
	var aoe_dps: float = float(profile["aoe_dps"])
	var slow_p: float = float(profile["slow_power"])
	var armor_p: float = float(profile["armor_pierce"])
	var anti_h: float = float(profile["anti_heal"])
	var true_s: float = float(profile["true_sight"])
	var shield_b: float = float(profile["shield_break"])

	var available := ["scout", "grunt", "swarm"]
	if wave >= 3:
		available.append("sprinter")
	if wave >= 4:
		available.append("armored")
	if wave >= 5:
		available.append("shielded")
	if wave >= 6:
		available.append("regenerator")
	if wave >= 7:
		available.append("stealth")
	if wave >= 8:
		available.append("healer")
	if wave >= 9:
		available.append("juggernaut")

	# Try a random off-meta comp when mutating
	if mutated:
		var strategy := randi() % 4
		for e_id in available:
			var s := randf_range(0.5, 1.5)
			if strategy == 0 and e_id in ["swarm", "scout"]:
				s += 3.5 # Swarm Rush
			elif strategy == 1 and e_id in ["armored", "juggernaut", "regenerator"]:
				s += 3.5 # Tank Wall
			elif strategy == 2 and e_id in ["sprinter", "stealth", "scout"]:
				s += 3.5 # Speed/Stealth Blitz
			elif strategy == 3 and e_id in ["shielded", "healer"]:
				s += 3.5 # Sustain/Shield Push
			scores[e_id] = s
		return scores

	var diff_str: String = SaveManager.settings.get("ai_difficulty", "Adaptive")
	var adaptive_weight := 1.0 if diff_str == "Adaptive" else (1.35 if diff_str == "Aggressive" else 0.55)

	for e_id in available:
		var s := 1.0
		match e_id:
			"swarm":
				s += (2.8 if aoe_dps < 25.0 else 0.6) * adaptive_weight
			"scout", "sprinter":
				s += (2.5 if slow_p < 25.0 else 0.7) * adaptive_weight
			"armored", "juggernaut":
				s += (2.7 if armor_p < single_dps * 0.45 else 0.8) * adaptive_weight
			"shielded":
				s += (2.6 if shield_b < 30.0 else 0.7) * adaptive_weight
			"regenerator", "healer":
				s += (2.6 if anti_h < 20.0 else 0.8) * adaptive_weight
			"stealth":
				s += (3.8 if true_s < 0.5 else 0.5) * adaptive_weight
			"grunt":
				s += 1.0
		scores[e_id] = maxf(s, 0.25)

	return scores

func plan_wave(wave: int, map_id: String, towers: Array, paths: Array) -> Dictionary:
	if wave > 1 and (wave - 1) % GameData.BOSS_INTERVAL == 0:
		skips_used_in_cycle = 0

	var path_count := paths.size()
	var profile := analyze_defense(towers, paths)
	var base_budget := get_base_wave_budget(wave, map_id)

	if should_skip_wave(wave, profile):
		skips_used_in_cycle += 1
		last_skipped_wave = wave
		var saved := base_budget * 1.15
		banked_budget += saved
		last_analysis_summary = "AI (%.0f DPS / %.0f DPM) skipped Wave %d -> +%d banked!" % [
			float(profile["total_dps"]), float(profile["total_dpm"]), wave, int(saved)
		]
		return {
			"skipped": true,
			"wave": wave,
			"action": "none",
			"target_tower": null,
			"flat_speed_bonus": 0.0,
			"grant_second_wind": false,
			"mutated": false,
			"budget_used": 0,
			"banked_budget": banked_budget,
			"spawns": [],
			"summary": last_analysis_summary
		}

	var total_budget := base_budget + banked_budget
	var used_banked := banked_budget > 0.0
	banked_budget = 0.0

	var mutated := wave >= 2 and randf() < MUTATION_RATE
	var action_info := _choose_wave_action(wave, base_budget, total_budget, profile, mutated)
	total_budget -= float(action_info["cost"])

	var flat_speed: float = FLAT_SPEED_BOOST_VALUE if str(action_info["action"]) == "speed_boost" else 0.0
	var grant_sw: bool = str(action_info["action"]) == "second_wind"

	var path_powers: Array = profile["path_powers"]
	var weakest_path := 0
	if path_count > 1:
		if mutated and randf() < 0.5:
			weakest_path = randi() % 2
		elif float(path_powers[1]) < float(path_powers[0]):
			weakest_path = 1
		elif is_equal_approx(float(path_powers[0]), float(path_powers[1])):
			weakest_path = randi() % 2

	var spawns: Array[Dictionary] = []
	var boss_id := GameData.get_boss_for_wave(wave)
	var hp_scale := 1.0 + float(wave - 1) * 0.065

	if boss_id != "":
		spawns.append({
			"enemy_id": boss_id,
			"path_index": weakest_path,
			"delay": 1.2,
			"hp_scale": 1.0
		})
		total_budget *= 0.65

	var scores := score_enemies_against_defense(wave, profile, mutated)
	var sorted_ids := scores.keys()
	sorted_ids.sort_custom(func(a, b): return float(scores[a]) > float(scores[b]))

	var top_pick: String = sorted_ids[0]
	var second_pick: String = sorted_ids[1] if sorted_ids.size() > 1 else top_pick
	var remaining := total_budget
	var safety := 0

	while remaining >= 5.0 and safety < 140:
		safety += 1
		var roll := randf()
		var chosen_id: String = top_pick
		if roll > 0.68 and sorted_ids.size() > 2:
			chosen_id = sorted_ids[randi() % sorted_ids.size()]
		elif roll > 0.42:
			chosen_id = second_pick

		var cost := float(GameData.ENEMIES[chosen_id]["cost"])
		if cost > remaining:
			chosen_id = "swarm"
			cost = float(GameData.ENEMIES["swarm"]["cost"])
			if cost > remaining:
				break

		remaining -= cost
		var chosen_path := 0
		if path_count > 1:
			chosen_path = weakest_path if randf() < 0.75 else (1 - weakest_path)

		var spawn_delay := 0.32 if chosen_id == "swarm" else (0.55 if chosen_id in ["scout", "sprinter"] else 0.78)
		spawns.append({
			"enemy_id": chosen_id,
			"path_index": chosen_path,
			"delay": spawn_delay,
			"hp_scale": hp_scale
		})

	var summary := _build_summary(profile, top_pick, second_pick, path_count, weakest_path, used_banked, boss_id, action_info, mutated)
	last_analysis_summary = summary

	return {
		"skipped": false,
		"wave": wave,
		"action": action_info["action"],
		"target_tower": action_info["target_tower"],
		"debuff_amount": action_info["debuff_amount"],
		"flat_speed_bonus": flat_speed,
		"grant_second_wind": grant_sw,
		"mutated": mutated,
		"budget_used": int(total_budget - remaining),
		"banked_budget": 0.0,
		"spawns": spawns,
		"summary": summary
	}

func _build_summary(profile: Dictionary, top_pick: String, second_pick: String, path_count: int, weakest_path: int, used_banked: bool, boss_id: String, action_info: Dictionary, mutated: bool) -> String:
	var n1: String = GameData.ENEMIES[top_pick]["name"]
	var n2: String = GameData.ENEMIES[second_pick]["name"]
	var tags: Array[String] = []
	if mutated:
		tags.append("MUTATION")
	if used_banked:
		tags.append("SURGE")
	if boss_id != "":
		tags.append("BOSS: %s" % GameData.ENEMIES[boss_id]["name"])
	match action_info["action"]:
		"debuff_damage":
			tags.append("ACT: -%.0f DMG on Tower (-%dg)" % [float(action_info["debuff_amount"]), int(action_info["cost"])])
		"debuff_fire_rate":
			tags.append("ACT: -35%% Fire Rate on Tower (-%dg)" % int(action_info["cost"]))
		"speed_boost":
			tags.append("ACT: +%.0f Speed (-%dg)" % [FLAT_SPEED_BOOST_VALUE, int(action_info["cost"])])
		"second_wind":
			tags.append("ACT: Second Wind (-%dg)" % int(action_info["cost"]))

	var tag_str := ("[" + " | ".join(tags) + "] ") if tags.size() > 0 else ""
	var path_txt := (" | %s" % ("North" if weakest_path == 0 else "South")) if path_count > 1 else ""
	return "%s%.0f DPS -> %s + %s%s" % [tag_str, float(profile["total_dps"]), n1, n2, path_txt]
