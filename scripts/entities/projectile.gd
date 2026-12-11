extends Node2D
class_name Projectile
# Handles projectiles, AoE blasts, burn DoT, and beam FX.

var target: Enemy = null
var source_tower: Tower = null
var target_pos: Vector2 = Vector2.ZERO
var speed: float = 400.0
var flight_duration: float = 0.0
var flight_elapsed: float = 0.0
var start_pos: Vector2 = Vector2.ZERO
var damage: float = 15.0
var armor_pierce: float = 0.0
var shield_mult: float = 1.0
var aoe_radius: float = 0.0
var burn_dps: float = 0.0
var burn_duration: float = 0.0
var anti_heal: bool = false
var proj_color: Color = Color.YELLOW
var is_visual_fx: bool = false
var fx_points: PackedVector2Array = PackedVector2Array()
var fx_timer: float = 0.16
var fx_max_time: float = 0.16
var fx_radius: float = 0.0

func setup_projectile(p_pos: Vector2, p_target: Enemy, p_speed: float, p_dmg: float, p_pierce: float, p_shield_mult: float, p_aoe: float, p_burn_dps: float, p_burn_dur: float, p_anti_heal: bool, p_color: Color, p_source_tower: Tower = null, p_flight_duration: float = 0.0) -> void:
	source_tower = p_source_tower
	flight_duration = p_flight_duration
	flight_elapsed = 0.0
	start_pos = p_pos
	global_position = p_pos
	target = p_target
	if is_instance_valid(target):
		target_pos = target.global_position
	speed = p_speed
	damage = p_dmg
	armor_pierce = p_pierce
	shield_mult = p_shield_mult
	aoe_radius = p_aoe
	burn_dps = p_burn_dps
	burn_duration = p_burn_dur
	anti_heal = p_anti_heal
	proj_color = p_color

func setup_beam_fx(points: PackedVector2Array, p_color: Color, duration: float = 0.14) -> void:
	is_visual_fx = true
	fx_points = points
	proj_color = p_color
	fx_timer = duration
	fx_max_time = duration
	queue_redraw()

func setup_pulse_fx(center: Vector2, radius: float, p_color: Color, duration: float = 0.25) -> void:
	is_visual_fx = true
	global_position = center
	fx_radius = radius
	proj_color = p_color
	fx_timer = duration
	fx_max_time = duration
	queue_redraw()

func _process(delta: float) -> void:
	if is_visual_fx:
		fx_timer -= delta
		if fx_timer <= 0.0:
			queue_free()
		else:
			queue_redraw()
		return

	if is_instance_valid(target):
		target_pos = target.global_position

	if flight_duration > 0.0:
		flight_elapsed += delta
		var t := clampf(flight_elapsed / flight_duration, 0.0, 1.0)
		global_position = start_pos.lerp(target_pos, t)
		if flight_elapsed >= flight_duration:
			_impact()
			queue_free()
		else:
			queue_redraw()
		return

	var dir := target_pos - global_position
	var dist := dir.length()
	var step := speed * delta
	if dist <= step + 6.0:
		_impact()
		queue_free()
	else:
		global_position += dir.normalized() * step
		queue_redraw()

func _impact() -> void:
	if aoe_radius > 0.0:
		var enemies := get_tree().get_nodes_in_group("enemies")
		for e in enemies:
			if is_instance_valid(e) and e.global_position.distance_to(target_pos) <= aoe_radius:
				e.take_damage(damage, armor_pierce, shield_mult, source_tower)
				if burn_dps > 0.0:
					e.apply_burn(burn_dps, burn_duration, anti_heal, source_tower)
		# Blast ring FX
		var ring := Projectile.new()
		get_parent().add_child(ring)
		ring.setup_pulse_fx(target_pos, aoe_radius, proj_color, 0.20)
	elif is_instance_valid(target):
		target.take_damage(damage, armor_pierce, shield_mult, source_tower)
		if burn_dps > 0.0:
			target.apply_burn(burn_dps, burn_duration, anti_heal, source_tower)

func _draw() -> void:
	if is_visual_fx:
		var alpha := clampf(fx_timer / fx_max_time, 0.0, 1.0)
		var c := Color(proj_color.r, proj_color.g, proj_color.b, alpha)
		if fx_points.size() >= 2:
			for i in range(fx_points.size() - 1):
				draw_line(to_local(fx_points[i]), to_local(fx_points[i + 1]), c, 3.0, true)
		elif fx_radius > 0.0:
			var r := fx_radius * (1.0 - alpha * 0.35)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, c, 2.5, true)
			draw_circle(Vector2.ZERO, r, Color(proj_color.r, proj_color.g, proj_color.b, alpha * 0.16))
	else:
		var arc_offset := Vector2.ZERO
		if flight_duration > 0.0:
			var t := clampf(flight_elapsed / flight_duration, 0.0, 1.0)
			draw_circle(Vector2.ZERO, 4.0, Color(0.0, 0.0, 0.0, 0.28))
			arc_offset = Vector2(0.0, -sin(t * PI) * 26.0)
		draw_circle(arc_offset, 4.5 if aoe_radius <= 0.0 else 6.5, proj_color)
		draw_circle(arc_offset, 2.2, Color.WHITE)
