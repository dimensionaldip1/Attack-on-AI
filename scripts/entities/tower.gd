extends Node2D
class_name Tower
# Tower unit with 5 tiers, targeting modes, debuffs, and custom draw.

signal selected(tower: Tower)

var tower_id: String = "arrow"
var tier: int = 1
var target_mode: int = GameData.TargetMode.FIRST
var is_selected: bool = false
var pad_index: int = -1
var total_damage_dealt: float = 0.0
var manual_target_enabled: bool = false
var manual_target_pos: Vector2 = Vector2.ZERO

var _cooldown: float = 0.0
var _aim_angle: float = 0.0
var _projectile_container: Node = null
var damage_debuff_flat: float = 0.0
var damage_debuff_timer: float = 0.0
var fire_rate_debuff_mult: float = 1.0
var fire_rate_debuff_timer: float = 0.0

func setup(p_tower_id: String, p_proj_container: Node, p_pad_index: int = -1, p_tier: int = 1) -> void:
	tower_id = p_tower_id
	_projectile_container = p_proj_container
	pad_index = p_pad_index
	tier = clampi(p_tier, 1, 5)
	add_to_group("towers")
	queue_redraw()

func get_current_stats() -> Dictionary:
	return GameData.get_tower_tier_data(tower_id, tier)

func can_upgrade() -> bool:
	return tier < 5

func get_upgrade_cost() -> int:
	if not can_upgrade():
		return 0
	var next_data := GameData.get_tower_tier_data(tower_id, tier + 1)
	return int(next_data["cost"])

func get_sell_value() -> int:
	return int(float(GameData.get_tower_total_invested(tower_id, tier)) * 0.70)

func is_aoe_tower() -> bool:
	return float(GameData.TOWERS[tower_id]["aoe_radius"]) > 0.0

func can_manual_aim() -> bool:
	return tier >= 5 and is_aoe_tower()

func set_manual_target(world_pos: Vector2) -> void:
	var rng := float(get_current_stats()["range"])
	var offset := world_pos - global_position
	if offset.length() > rng:
		offset = offset.normalized() * rng
	manual_target_pos = global_position + offset
	manual_target_enabled = true
	queue_redraw()

func clear_manual_target() -> void:
	manual_target_enabled = false
	queue_redraw()

func apply_damage_debuff(flat_amount: float, duration: float) -> void:
	damage_debuff_flat = maxf(damage_debuff_flat, flat_amount)
	damage_debuff_timer = maxf(damage_debuff_timer, duration)
	queue_redraw()

func apply_fire_rate_debuff(mult: float, duration: float) -> void:
	fire_rate_debuff_mult = minf(fire_rate_debuff_mult, clampf(mult, 0.25, 1.0))
	fire_rate_debuff_timer = maxf(fire_rate_debuff_timer, duration)
	queue_redraw()

func get_effective_damage(base_dmg: float) -> float:
	return maxf(2.0, base_dmg - (damage_debuff_flat if damage_debuff_timer > 0.0 else 0.0))

func get_effective_fire_rate(base_rate: float) -> float:
	return maxf(0.1, base_rate * (fire_rate_debuff_mult if fire_rate_debuff_timer > 0.0 else 1.0))

func upgrade() -> bool:
	if not can_upgrade():
		return false
	tier += 1
	queue_redraw()
	return true

func cycle_target_mode() -> String:
	target_mode = (target_mode + 1) % 4
	match target_mode:
		GameData.TargetMode.FIRST: return "First"
		GameData.TargetMode.STRONGEST: return "Strongest"
		GameData.TargetMode.WEAKEST: return "Weakest"
		GameData.TargetMode.CLOSEST: return "Closest"
	return "First"

func get_target_mode_name() -> String:
	match target_mode:
		GameData.TargetMode.FIRST: return "First"
		GameData.TargetMode.STRONGEST: return "Strongest"
		GameData.TargetMode.WEAKEST: return "Weakest"
		GameData.TargetMode.CLOSEST: return "Closest"
	return "First"

func _process(delta: float) -> void:
	if damage_debuff_timer > 0.0:
		damage_debuff_timer -= delta
		if damage_debuff_timer <= 0.0:
			damage_debuff_flat = 0.0
			queue_redraw()
	if fire_rate_debuff_timer > 0.0:
		fire_rate_debuff_timer -= delta
		if fire_rate_debuff_timer <= 0.0:
			fire_rate_debuff_mult = 1.0
			queue_redraw()
	if _cooldown > 0.0:
		_cooldown -= delta
	if _cooldown <= 0.0:
		var stats := get_current_stats()
		var t_def: Dictionary = GameData.TOWERS[tower_id]
		var rng := float(stats["range"])
		if manual_target_enabled and can_manual_aim():
			var aoe_r := float(stats.get("aoe_radius", t_def["aoe_radius"]))
			if _has_enemy_near(manual_target_pos, aoe_r + 20.0):
				if t_def["attack_type"] == "pulse":
					_fire_pulse_at(manual_target_pos, aoe_r, stats, t_def)
				else:
					_aim_angle = (manual_target_pos - global_position).angle()
					_fire_at_point(manual_target_pos, stats, t_def)
				_cooldown = 1.0 / get_effective_fire_rate(float(stats["fire_rate"]))
				queue_redraw()
			return
		var target := _acquire_target(rng, bool(t_def["true_sight"]))
		if target != null or t_def["attack_type"] == "pulse":
			if t_def["attack_type"] == "pulse":
				if _has_any_enemy_in_range(rng):
					_fire_pulse_at(global_position, rng, stats, t_def)
					_cooldown = 1.0 / get_effective_fire_rate(float(stats["fire_rate"]))
			else:
				_aim_angle = (target.global_position - global_position).angle()
				_fire_at(target, stats, t_def)
				_cooldown = 1.0 / get_effective_fire_rate(float(stats["fire_rate"]))
				queue_redraw()

func _has_enemy_near(center: Vector2, rad: float) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(center) <= rad:
			return true
	return false

func _has_any_enemy_in_range(rng: float) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(global_position) <= rng:
			return true
	return false

func _acquire_target(rng: float, has_true_sight: bool) -> Enemy:
	var best: Enemy = null
	var best_val := -INF
	if target_mode == GameData.TargetMode.FIRST or target_mode == GameData.TargetMode.WEAKEST or target_mode == GameData.TargetMode.CLOSEST:
		best_val = INF

	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var enemy := e as Enemy
		if enemy == null or not enemy.is_targetable(has_true_sight):
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist > rng:
			continue

		match target_mode:
			GameData.TargetMode.FIRST:
				var rem_dist := enemy.get_remaining_distance()
				if rem_dist < best_val:
					best_val = rem_dist
					best = enemy
			GameData.TargetMode.STRONGEST:
				var ehp := enemy.hp + enemy.shield
				if ehp > best_val:
					best_val = ehp
					best = enemy
			GameData.TargetMode.WEAKEST:
				var ehp := enemy.hp + enemy.shield
				if ehp < best_val:
					best_val = ehp
					best = enemy
			GameData.TargetMode.CLOSEST:
				if dist < best_val:
					best_val = dist
					best = enemy
	return best

func _fire_pulse_at(center: Vector2, rad: float, stats: Dictionary, t_def: Dictionary) -> void:
	var dmg := get_effective_damage(float(stats["damage"]))
	var slow_f := float(stats.get("slow_factor", t_def["slow_factor"]))
	var slow_d := float(stats.get("slow_duration", t_def["slow_duration"]))
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(center) <= rad:
			var enemy := e as Enemy
			enemy.take_damage(dmg, float(t_def["armor_pierce"]), float(t_def["shield_mult"]), self)
			enemy.apply_slow(slow_f, slow_d, true)
			total_damage_dealt += dmg

	if _projectile_container != null:
		var pulse := Projectile.new()
		_projectile_container.add_child(pulse)
		pulse.setup_pulse_fx(center, rad, t_def["color"], 0.28)
	AudioManager.play_shoot(tower_id)

func _fire_at_point(point: Vector2, stats: Dictionary, t_def: Dictionary) -> void:
	if _projectile_container == null:
		return
	var proj := Projectile.new()
	_projectile_container.add_child(proj)
	var aoe_r := float(stats.get("aoe_radius", t_def["aoe_radius"]))
	var b_dps := float(stats.get("burn_dps", t_def["burn_dps"]))
	var b_dur := float(stats.get("burn_duration", t_def["burn_duration"]))
	proj.setup_projectile(
		global_position, null, float(stats.get("proj_speed", 400.0)),
		get_effective_damage(float(stats["damage"])), float(t_def["armor_pierce"]), float(t_def["shield_mult"]),
		aoe_r, b_dps, b_dur, bool(t_def["anti_heal"]), t_def["color"], self, 0.5 if tower_id in ["cannon", "alchemist"] else 0.0
	)
	proj.target_pos = point
	total_damage_dealt += get_effective_damage(float(stats["damage"]))
	AudioManager.play_shoot(tower_id)

func _fire_at(target: Enemy, stats: Dictionary, t_def: Dictionary) -> void:
	var dmg := get_effective_damage(float(stats["damage"]))
	var pierce := float(t_def["armor_pierce"])
	var s_mult := float(t_def["shield_mult"])
	var atk_type: String = t_def["attack_type"]

	if atk_type == "hitscan":
		target.take_damage(dmg, pierce, s_mult, self)
		total_damage_dealt += dmg
		if _projectile_container != null:
			var beam := Projectile.new()
			_projectile_container.add_child(beam)
			beam.setup_beam_fx(PackedVector2Array([global_position, target.global_position]), t_def["color"], 0.14)
	elif atk_type == "chain":
		var max_chains := int(stats.get("chain_count", t_def["chain_count"]))
		var hit_list: Array[Enemy] = []
		var points := PackedVector2Array([global_position])
		var curr: Enemy = target
		var chain_dmg := dmg
		for _c in range(max_chains):
			if curr == null or not is_instance_valid(curr):
				break
			hit_list.append(curr)
			points.append(curr.global_position)
			curr.take_damage(chain_dmg, pierce, s_mult, self)
			total_damage_dealt += chain_dmg
			chain_dmg *= 0.82
			# Next chain target
			var next_e: Enemy = null
			var min_d := 115.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and not (e in hit_list) and e.is_targetable(false):
					var d := curr.global_position.distance_to(e.global_position)
					if d < min_d:
						min_d = d
						next_e = e
			curr = next_e
		if _projectile_container != null:
			var arc := Projectile.new()
			_projectile_container.add_child(arc)
			arc.setup_beam_fx(points, t_def["color"], 0.18)
	else:
		if _projectile_container != null:
			var proj := Projectile.new()
			_projectile_container.add_child(proj)
			var aoe_r := float(stats.get("aoe_radius", t_def["aoe_radius"]))
			var b_dps := float(stats.get("burn_dps", t_def["burn_dps"]))
			var b_dur := float(stats.get("burn_duration", t_def["burn_duration"]))
			proj.setup_projectile(
				global_position, target, float(stats.get("proj_speed", 400.0)),
				dmg, pierce, s_mult, aoe_r, b_dps, b_dur, bool(t_def["anti_heal"]), t_def["color"], self, 0.5 if tower_id in ["cannon", "alchemist"] else 0.0
			)
			total_damage_dealt += dmg

	AudioManager.play_shoot(tower_id)

func _draw() -> void:
	var t_def: Dictionary = GameData.TOWERS[tower_id]
	var stats := get_current_stats()
	var col: Color = t_def["color"]

	if is_selected:
		var rng := float(stats["range"])
		draw_circle(Vector2.ZERO, rng, Color(col.r, col.g, col.b, 0.12))
		draw_arc(Vector2.ZERO, rng, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.75), 2.0)

	# Base
	draw_rect(Rect2(-16, -16, 32, 32), Color(0.16, 0.18, 0.24), true)
	draw_rect(Rect2(-16, -16, 32, 32), col.darkened(0.25), false, 2.0)

	# Core
	draw_circle(Vector2.ZERO, 12.0, col)
	draw_circle(Vector2.ZERO, 7.0, col.lightened(0.35))

	# Barrel
	var dir := Vector2.from_angle(_aim_angle)
	var barrel_len := 17.0 if tower_id != "sniper" else 22.0
	var barrel_w := 4.0 if tower_id != "cannon" else 7.0
	draw_line(Vector2.ZERO, dir * barrel_len, Color(0.92, 0.94, 0.98), barrel_w, true)

	if manual_target_enabled and can_manual_aim():
		var local_pt := to_local(manual_target_pos)
		var aoe_r := float(stats.get("aoe_radius", t_def["aoe_radius"]))
		if is_selected:
			draw_line(Vector2.ZERO, local_pt, Color(1.0, 0.55, 0.2, 0.55), 1.5, true)
			draw_arc(local_pt, aoe_r, 0.0, TAU, 32, Color(1.0, 0.55, 0.2, 0.8), 2.0)
		draw_arc(local_pt, 8.0, 0.0, TAU, 16, Color(1.0, 0.35, 0.2), 2.0)

	if damage_debuff_timer > 0.0:
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 24, Color(0.95, 0.25, 0.65, 0.90), 2.5)
	if fire_rate_debuff_timer > 0.0:
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(1.0, 0.65, 0.15, 0.90), 2.5)

	# Tier stars
	for i in range(tier):
		var px := -10.0 + float(i) * 5.0
		draw_circle(Vector2(px, 12.5), 2.0, Color(1.0, 0.85, 0.2))
