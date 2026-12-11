extends PathFollow2D
class_name Enemy
# Enemy unit following Path2D with armor, shields, regen, stealth, and boss skills.

signal died(enemy: Enemy, reward: int, killer_tower: Tower)
signal reached_base(enemy: Enemy, life_damage: int)
signal boss_spawn_minions(path_index: int, progress: float)

var enemy_id: String = "scout"
var path_index: int = 0
var max_hp: float = 100.0
var hp: float = 100.0
var max_shield: float = 0.0
var shield: float = 0.0
var base_speed: float = 60.0
var armor: float = 0.0
var regen_rate: float = 0.0
var healer_aura: float = 0.0
var is_stealth: bool = false
var is_boss: bool = false
var life_damage: int = 1
var reward: int = 10
var base_color: Color = Color.RED
var radius: float = 12.0

# Debuffs & buffs
var slow_factor: float = 0.0
var slow_timer: float = 0.0
var burn_dps: float = 0.0
var burn_timer: float = 0.0
var anti_heal_timer: float = 0.0
var haste_timer: float = 0.0
var flat_speed_bonus: float = 0.0
var has_second_wind: bool = false
var second_wind_triggered: bool = false
var revealed_timer: float = 0.0

var _aura_tick: float = 0.0
var _boss_ability_timer: float = 5.0
var _spawned_minions: bool = false
var _dead_flag: bool = false
var last_attacker: Tower = null

func setup(p_enemy_id: String, p_path_index: int, hp_scale: float = 1.0) -> void:
	enemy_id = p_enemy_id
	path_index = p_path_index
	var data: Dictionary = GameData.ENEMIES[enemy_id]
	max_hp = float(data["hp"]) * hp_scale
	hp = max_hp
	max_shield = float(data["shield"]) * hp_scale
	shield = max_shield
	base_speed = float(data["speed"])
	armor = float(data["armor"])
	regen_rate = float(data["regen"])
	healer_aura = float(data["healer_aura"])
	is_stealth = bool(data["stealth"])
	is_boss = bool(data["is_boss"])
	life_damage = int(data["life_damage"])
	reward = int(data["reward"])
	base_color = data["color"]
	radius = float(data["radius"])
	loop = false
	rotates = false
	add_to_group("enemies")

func _process(delta: float) -> void:
	if _dead_flag:
		return

	# Timers
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_factor = 0.0
	if anti_heal_timer > 0.0:
		anti_heal_timer -= delta
	if haste_timer > 0.0:
		haste_timer -= delta
	if revealed_timer > 0.0:
		revealed_timer -= delta

	# Burn DoT
	if burn_timer > 0.0:
		burn_timer -= delta
		take_damage(burn_dps * delta, 1.0, 1.0, last_attacker)
		if _dead_flag:
			return

	# Regen (paused by anti-heal)
	if regen_rate > 0.0 and anti_heal_timer <= 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + regen_rate * delta)

	# Auras & boss skills
	if healer_aura > 0.0:
		_aura_tick += delta
		if _aura_tick >= 0.8:
			_aura_tick = 0.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e != self and e.global_position.distance_to(global_position) <= 95.0:
					e.heal(healer_aura * 0.8)

	if is_boss:
		_process_boss_abilities(delta)

	# Movement
	var speed_mult := 1.0 - slow_factor
	if haste_timer > 0.0:
		speed_mult += 0.35
	var sw_mult := 1.3 if second_wind_triggered else 1.0
	var current_speed := (base_speed + flat_speed_bonus) * maxf(speed_mult, 0.25) * sw_mult
	progress += current_speed * delta

	if progress_ratio >= 0.995:
		_dead_flag = true
		reached_base.emit(self, life_damage)
		queue_free()
		return

	queue_redraw()

func _process_boss_abilities(delta: float) -> void:
	_boss_ability_timer -= delta
	if enemy_id == "boss_goliath" and _boss_ability_timer <= 0.0:
		_boss_ability_timer = 7.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.global_position.distance_to(global_position) <= 130.0:
				e.haste_timer = 3.0
	elif enemy_id == "boss_dreadnought" and not _spawned_minions and hp <= max_hp * 0.55:
		_spawned_minions = true
		boss_spawn_minions.emit(path_index, progress)
	elif enemy_id == "boss_sovereign" and _boss_ability_timer <= 0.0:
		_boss_ability_timer = 8.0
		shield = minf(max_shield, shield + max_shield * 0.22)
		revealed_timer = 0.0

func get_remaining_distance() -> float:
	var path_node := get_parent() as Path2D
	if path_node != null and path_node.curve != null:
		return maxf(0.0, path_node.curve.get_baked_length() - progress)
	return (1.0 - progress_ratio) * 1000.0

func is_targetable(tower_has_true_sight: bool) -> bool:
	if not is_stealth:
		return true
	return tower_has_true_sight or revealed_timer > 0.0 or slow_timer > 0.0

func apply_slow(factor: float, duration: float, reveal: bool = false) -> void:
	slow_factor = maxf(slow_factor, factor)
	slow_timer = maxf(slow_timer, duration)
	if reveal:
		revealed_timer = maxf(revealed_timer, duration + 1.0)

func apply_burn(dps: float, duration: float, anti_heal: bool, attacker: Tower = null) -> void:
	if attacker != null:
		last_attacker = attacker
	burn_dps = maxf(burn_dps, dps)
	burn_timer = maxf(burn_timer, duration)
	if anti_heal:
		anti_heal_timer = maxf(anti_heal_timer, duration)

func heal(amount: float) -> void:
	if anti_heal_timer > 0.0:
		return
	hp = minf(max_hp, hp + amount)

func take_damage(amount: float, armor_pierce: float = 0.0, shield_mult: float = 1.0, attacker: Tower = null) -> void:
	if _dead_flag:
		return
	if attacker != null and is_instance_valid(attacker):
		last_attacker = attacker
	var dmg := amount
	if shield > 0.0:
		var shield_dmg := dmg * shield_mult
		if shield_dmg >= shield:
			var leftover := (shield_dmg - shield) / maxf(shield_mult, 0.1)
			shield = 0.0
			dmg = leftover
		else:
			shield -= shield_dmg
			dmg = 0.0

	if dmg > 0.0:
		var effective_armor := armor * (1.0 - clampf(armor_pierce, 0.0, 1.0))
		var final_dmg := dmg * (1.0 - effective_armor)
		hp -= maxf(final_dmg, 0.5)

	if hp <= 0.0:
		if has_second_wind and not second_wind_triggered:
			second_wind_triggered = true
			hp = max_hp * 0.30
			queue_redraw()
			return
		_dead_flag = true
		died.emit(self, reward, last_attacker)
		queue_free()

func _draw() -> void:
	var draw_col := base_color
	if is_stealth and revealed_timer <= 0.0 and slow_timer <= 0.0:
		draw_col.a = 0.35
	if slow_timer > 0.0:
		draw_col = draw_col.lerp(Color(0.45, 0.88, 1.0), 0.45)
	elif burn_timer > 0.0:
		draw_col = draw_col.lerp(Color(1.0, 0.45, 0.15), 0.35)

	# Body shape
	if is_boss:
		var pts := PackedVector2Array()
		for i in range(8):
			var a := float(i) * TAU / 8.0
			pts.append(Vector2(cos(a), sin(a)) * radius)
		draw_colored_polygon(pts, draw_col)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 0.85, 0.25), 2.5, true)
	else:
		draw_circle(Vector2.ZERO, radius, draw_col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.08, 0.08, 0.12, draw_col.a), 1.8)

	if second_wind_triggered:
		draw_arc(Vector2.ZERO, radius + 5.5, 0.0, TAU, 24, Color(1.0, 0.55, 0.12, 0.95), 2.5)

	# Shield ring
	if shield > 0.0:
		draw_arc(Vector2.ZERO, radius + 3.5, 0.0, TAU, 24, Color(0.30, 0.78, 1.0, 0.85), 2.0)

	# HP bar
	var bar_w := radius * 2.3
	var bar_y := -radius - 10.0
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 4.5), Color(0.1, 0.1, 0.12, 0.85))
	var hp_ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var hp_col := Color(0.25, 0.88, 0.35) if not is_boss else Color(0.95, 0.28, 0.32)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * hp_ratio, 4.5), hp_col)

	if max_shield > 0.0 and shield > 0.0:
		var sh_ratio := clampf(shield / max_shield, 0.0, 1.0)
		draw_rect(Rect2(-bar_w * 0.5, bar_y - 3.5, bar_w * sh_ratio, 2.5), Color(0.35, 0.82, 1.0))
