extends Control
# Main gameplay loop, input, wave spawning, and HUD.

@onready var playfield: Control = $Playfield
@onready var game_map: GameMap = $Playfield/GameMap
@onready var towers_container: Node2D = $Playfield/Towers
@onready var projectiles_container: Node2D = $Playfield/Projectiles

# Sidebar HUD
@onready var map_title_label: Label = $Sidebar/Margin/VBox/MapTitleLabel
@onready var gold_label: Label = $Sidebar/Margin/VBox/StatsRow/GoldLabel
@onready var lives_label: Label = $Sidebar/Margin/VBox/StatsRow/LivesLabel
@onready var wave_label: Label = $Sidebar/Margin/VBox/WaveLabel
@onready var countdown_bar: ProgressBar = $Sidebar/Margin/VBox/CountdownBar
@onready var ai_status_label: Label = $Sidebar/Margin/VBox/AIPanel/AIStatusLabel
@onready var start_wave_btn: Button = $Sidebar/Margin/VBox/ControlsRow/StartWaveButton
@onready var speed_btn: Button = $Sidebar/Margin/VBox/ControlsRow/SpeedButton
@onready var sidebar: PanelContainer = $Sidebar
@onready var pause_btn: Button = $Sidebar/Margin/VBox/ControlsRow/PauseButton
@onready var hide_sidebar_btn: Button = $Sidebar/Margin/VBox/ControlsRow/HideSidebarButton
@onready var show_sidebar_btn: Button = $ShowSidebarButton
@onready var tower_buttons_box: VBoxContainer = $Sidebar/Margin/VBox/TowerButtonsBox

# Tower inspector
@onready var inspector_panel: PanelContainer = $Sidebar/Margin/VBox/InspectorPanel
@onready var insp_title: Label = $Sidebar/Margin/VBox/InspectorPanel/VBox/InspTitle
@onready var insp_stats: Label = $Sidebar/Margin/VBox/InspectorPanel/VBox/InspStats
@onready var insp_upgrade_btn: Button = $Sidebar/Margin/VBox/InspectorPanel/VBox/InspButtons/UpgradeButton
@onready var insp_target_btn: Button = $Sidebar/Margin/VBox/InspectorPanel/VBox/InspButtons/TargetButton
@onready var insp_sell_btn: Button = $Sidebar/Margin/VBox/InspectorPanel/VBox/InspButtons/SellButton
@onready var insp_aim_btn: Button = $Sidebar/Margin/VBox/InspectorPanel/VBox/ManualAimButton

# Pause / endgame modal
@onready var modal_overlay: ColorRect = $ModalOverlay
@onready var modal_title: Label = $ModalOverlay/Center/Panel/VBox/ModalTitle
@onready var modal_body: Label = $ModalOverlay/Center/Panel/VBox/ModalBody
@onready var modal_resume_btn: Button = $ModalOverlay/Center/Panel/VBox/ModalButtons/ResumeButton
@onready var modal_save_exit_btn: Button = $ModalOverlay/Center/Panel/VBox/ModalButtons/SaveExitButton
@onready var modal_menu_btn: Button = $ModalOverlay/Center/Panel/VBox/ModalButtons/MenuButton

var map_id: String = "snowy"
var gold: int = GameData.STARTING_GOLD
var lives: int = GameData.STARTING_LIVES
var current_wave: int = 0
var kills_count: int = 0
var game_over: bool = false
var is_paused: bool = false
var speed_mult: float = 1.0

var ai: AttackerAI = AttackerAI.new()
var build_tower_id: String = ""
var selected_tower: Tower = null
var aiming_tower: Tower = null
var _tower_btn_map: Dictionary = {}

# Wave state
var wave_in_progress: bool = false
var intermission_timer: float = 10.0
const INTERMISSION_DURATION := 12.0
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var wave_flat_speed_bonus: float = 0.0
var wave_second_wind: bool = false

func _ready() -> void:
	_build_tower_buttons()
	playfield.gui_input.connect(_on_playfield_gui_input)
	start_wave_btn.pressed.connect(_on_start_wave_pressed)
	speed_btn.pressed.connect(_on_speed_pressed)
	pause_btn.pressed.connect(_on_pause_pressed)
	hide_sidebar_btn.pressed.connect(_toggle_sidebar)
	show_sidebar_btn.pressed.connect(_toggle_sidebar)

	insp_upgrade_btn.pressed.connect(_on_upgrade_pressed)
	insp_target_btn.pressed.connect(_on_target_mode_pressed)
	insp_sell_btn.pressed.connect(_on_sell_pressed)
	insp_aim_btn.pressed.connect(_on_manual_aim_pressed)

	modal_resume_btn.pressed.connect(_on_modal_resume)
	modal_save_exit_btn.pressed.connect(_on_modal_save_exit)
	modal_menu_btn.pressed.connect(_on_modal_menu)

	modal_overlay.visible = false
	inspector_panel.visible = false

	var resume := bool(get_tree().get_meta("resume_saved_game", false))
	if resume and SaveManager.has_saved_game():
		_load_from_save(SaveManager.load_game_state())
	else:
		map_id = str(get_tree().get_meta("selected_map_id", "snowy"))
		game_map.setup_map(map_id)
		ai.reset()

	var m_info: Dictionary = GameData.MAPS[map_id]
	map_title_label.text = "%s (%s)" % [m_info["name"], "1 Path | 1.0x AI" if map_id == "snowy" else "2 Paths | 1.5x AI"]
	_refresh_hud()

func _build_tower_buttons() -> void:
	for child in tower_buttons_box.get_children():
		child.queue_free()
	_tower_btn_map.clear()

	for t_id in GameData.TOWER_ORDER:
		var t_def: Dictionary = GameData.TOWERS[t_id]
		var btn := Button.new()
		var hill_tag := " [Hill]" if bool(t_def["requires_hill"]) else ""
		btn.text = "[%s] %s%s (%dg) - %s" % [t_def["hotkey"], t_def["name"], hill_tag, int(t_def["cost"]), t_def["role"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func(): _select_build_tower(t_id))
		tower_buttons_box.add_child(btn)
		_tower_btn_map[t_id] = btn

func _select_build_tower(t_id: String) -> void:
	AudioManager.play_click()
	if build_tower_id == t_id:
		build_tower_id = ""
	else:
		build_tower_id = t_id
		_deselect_tower()
	_refresh_hud()

func _deselect_tower() -> void:
	if is_instance_valid(selected_tower):
		selected_tower.is_selected = false
		selected_tower.queue_redraw()
	selected_tower = null
	inspector_panel.visible = false

func _select_existing_tower(tower: Tower) -> void:
	build_tower_id = ""
	if is_instance_valid(selected_tower) and selected_tower != tower:
		selected_tower.is_selected = false
		selected_tower.queue_redraw()
	selected_tower = tower
	selected_tower.is_selected = true
	selected_tower.queue_redraw()
	_refresh_inspector()

func _input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB and not is_paused:
			_toggle_sidebar()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE and is_paused:
			_on_modal_resume()
			get_viewport().set_input_as_handled()
			return

func _unhandled_input(event: InputEvent) -> void:
	if game_over or is_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _select_build_tower("arrow")
			KEY_2: _select_build_tower("cannon")
			KEY_3: _select_build_tower("frost")
			KEY_4: _select_build_tower("tesla")
			KEY_5: _select_build_tower("sniper")
			KEY_6: _select_build_tower("alchemist")
			KEY_SPACE: _on_start_wave_pressed()
			KEY_ESCAPE:
				if is_instance_valid(aiming_tower):
					aiming_tower = null
					_refresh_inspector()
				elif build_tower_id != "":
					build_tower_id = ""
					_refresh_hud()
				elif is_instance_valid(selected_tower):
					_deselect_tower()
				else:
					_on_pause_pressed()

func _on_playfield_gui_input(event: InputEvent) -> void:
	if game_over or is_paused:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		if build_tower_id != "":
			var rng := float(GameData.get_tower_tier_data(build_tower_id, 1)["range"])
			var req_hill := bool(GameData.TOWERS[build_tower_id]["requires_hill"])
			game_map.update_hover(mpos, rng, req_hill)
		else:
			game_map.update_hover(Vector2(-999, -999), 0.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			aiming_tower = null
			build_tower_id = ""
			game_map.update_hover(Vector2(-999, -999), 0.0)
			_deselect_tower()
			_refresh_hud()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_handle_map_click(event.position)

func _handle_map_click(pos: Vector2) -> void:
	if is_instance_valid(aiming_tower):
		aiming_tower.set_manual_target(pos)
		aiming_tower = null
		AudioManager.play_click()
		_refresh_inspector()
		return
	if build_tower_id != "":
		var pad_idx := game_map.find_nearest_free_pad(pos)
		var req_hill := bool(GameData.TOWERS[build_tower_id]["requires_hill"])
		if pad_idx == -1 or not game_map.is_pad_compatible(pad_idx, req_hill):
			return
		var cost := int(GameData.TOWERS[build_tower_id]["cost"])
		if gold < cost:
			return
		_place_tower(build_tower_id, pad_idx, 1, GameData.TargetMode.FIRST)
		gold -= cost
		AudioManager.play_build()
		build_tower_id = ""
		game_map.update_hover(Vector2(-999, -999), 0.0)
		_refresh_hud()
	else:
		# Select tower if clicked
		var clicked: Tower = null
		for t in towers_container.get_children():
			if is_instance_valid(t) and t.global_position.distance_to(pos) <= 24.0:
				clicked = t as Tower
				break
		if clicked != null:
			_select_existing_tower(clicked)
		else:
			_deselect_tower()

func _place_tower(t_id: String, pad_idx: int, p_tier: int, p_mode: int) -> Tower:
	var tower := Tower.new()
	towers_container.add_child(tower)
	tower.global_position = game_map.build_pads[pad_idx]
	tower.setup(t_id, projectiles_container, pad_idx, p_tier)
	tower.target_mode = p_mode
	game_map.set_pad_occupied(pad_idx, true)
	return tower

func _process(delta: float) -> void:
	if game_over or is_paused:
		return

	var sim_delta := delta * speed_mult
	# Scale simulation speed
	Engine.time_scale = speed_mult

	if wave_in_progress:
		if spawn_queue.size() > 0:
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				var item: Dictionary = spawn_queue.pop_front()
				_spawn_enemy(item["enemy_id"], int(item["path_index"]), float(item["hp_scale"]))
				if spawn_queue.size() > 0:
					spawn_timer = float(spawn_queue[0]["delay"])
		else:
			# Wave done when all enemies are gone
			if get_tree().get_nodes_in_group("enemies").is_empty():
				_on_wave_cleared()
	else:
		if current_wave < GameData.TOTAL_WAVES:
			intermission_timer -= delta
			countdown_bar.max_value = INTERMISSION_DURATION
			countdown_bar.value = maxf(intermission_timer, 0.0)
			if intermission_timer <= 0.0:
				_start_next_wave()
	var _unused := sim_delta

func _on_start_wave_pressed() -> void:
	if wave_in_progress or game_over or current_wave >= GameData.TOTAL_WAVES:
		return
	var bonus := int(round(intermission_timer * 2.0))
	if bonus > 0:
		gold += bonus
	_start_next_wave()

func _start_next_wave() -> void:
	current_wave += 1
	var plan := ai.plan_wave(current_wave, map_id, towers_container.get_children(), game_map.paths)

	if bool(plan["skipped"]):
		# AI banked budget and skipped this wave
		AudioManager.play_wave_start()
		wave_in_progress = false
		intermission_timer = 5.0
		_refresh_hud()
		return

	wave_flat_speed_bonus = float(plan.get("flat_speed_bonus", 0.0))
	wave_second_wind = bool(plan.get("grant_second_wind", false))
	var ai_act: String = str(plan.get("action", "none"))
	var target_t: Tower = plan.get("target_tower", null)
	if is_instance_valid(target_t):
		if ai_act == "debuff_damage":
			target_t.apply_damage_debuff(float(plan.get("debuff_amount", 12.0)), 14.0)
			AudioManager.play_boss_warning()
		elif ai_act == "debuff_fire_rate":
			target_t.apply_fire_rate_debuff(float(plan.get("debuff_amount", 0.65)), 14.0)
			AudioManager.play_boss_warning()

	spawn_queue.clear()
	for s in plan["spawns"]:
		spawn_queue.append(s)

	if spawn_queue.size() > 0:
		spawn_timer = 0.2
	wave_in_progress = true

	if GameData.get_boss_for_wave(current_wave) != "":
		AudioManager.play_boss_warning()
	else:
		AudioManager.play_wave_start()
	_refresh_hud()

func _spawn_enemy(enemy_id: String, path_idx: int, hp_scale: float, initial_progress: float = 0.0) -> void:
	var p_idx := clampi(path_idx, 0, game_map.paths.size() - 1)
	var path_node := game_map.paths[p_idx]
	var enemy := Enemy.new()
	path_node.add_child(enemy)
	enemy.setup(enemy_id, p_idx, hp_scale)
	enemy.flat_speed_bonus = wave_flat_speed_bonus
	enemy.has_second_wind = wave_second_wind
	enemy.progress = initial_progress
	enemy.died.connect(_on_enemy_died)
	enemy.reached_base.connect(_on_enemy_reached_base)
	enemy.boss_spawn_minions.connect(_on_boss_spawn_minions)

func _on_boss_spawn_minions(path_idx: int, progress_val: float) -> void:
	for _i in range(5):
		_spawn_enemy("swarm", path_idx, 1.4, maxf(0.0, progress_val - randf_range(10.0, 45.0)))

func _on_enemy_died(_enemy: Enemy, reward: int, _killer_tower: Tower = null) -> void:
	gold += reward
	kills_count += 1
	_refresh_hud()

func _on_enemy_reached_base(_enemy: Enemy, life_damage: int) -> void:
	lives = maxi(0, lives - life_damage)
	_refresh_hud()
	if lives <= 0 and not game_over:
		_trigger_endgame(false)

func _on_wave_cleared() -> void:
	wave_in_progress = false
	var wave_bonus := 25 + current_wave * 4
	gold += wave_bonus

	if current_wave >= GameData.TOTAL_WAVES:
		_trigger_endgame(true)
		return

	intermission_timer = INTERMISSION_DURATION
	_refresh_hud()

func _trigger_endgame(won: bool) -> void:
	game_over = true
	Engine.time_scale = 1.0
	SaveManager.clear_saved_game()
	SaveManager.record_game_result(won, current_wave, kills_count)

	modal_overlay.visible = true
	modal_resume_btn.visible = false
	modal_save_exit_btn.visible = false
	modal_title.text = "VICTORY!" if won else "BASE BREACHED"
	modal_body.text = (
		"You defeated all 30 waves and conquered %s!\n\nWaves Cleared: %d / 30\nEnemies Defeated: %d"
		if won else
		"The Attacker AI overwhelmed your defenses on Wave %d.\n\nEnemies Defeated: %d"
	) % ([GameData.MAPS[map_id]["name"], current_wave, kills_count] if won else [current_wave, kills_count])

func _on_upgrade_pressed() -> void:
	if not is_instance_valid(selected_tower) or not selected_tower.can_upgrade():
		return
	var cost := selected_tower.get_upgrade_cost()
	if gold < cost:
		return
	gold -= cost
	selected_tower.upgrade()
	AudioManager.play_upgrade()
	_refresh_hud()
	_refresh_inspector()

func _on_target_mode_pressed() -> void:
	if not is_instance_valid(selected_tower):
		return
	selected_tower.cycle_target_mode()
	AudioManager.play_click()
	_refresh_inspector()

func _on_manual_aim_pressed() -> void:
	if not is_instance_valid(selected_tower) or not selected_tower.can_manual_aim():
		return
	if selected_tower.manual_target_enabled:
		selected_tower.clear_manual_target()
		aiming_tower = null
	else:
		aiming_tower = selected_tower
	AudioManager.play_click()
	_refresh_inspector()

func _on_sell_pressed() -> void:
	if not is_instance_valid(selected_tower):
		return
	gold += selected_tower.get_sell_value()
	game_map.set_pad_occupied(selected_tower.pad_index, false)
	selected_tower.queue_free()
	selected_tower = null
	inspector_panel.visible = false
	AudioManager.play_click()
	_refresh_hud()

func _on_speed_pressed() -> void:
	speed_mult = 2.0 if is_equal_approx(speed_mult, 1.0) else 1.0
	speed_btn.text = "Speed: %dx" % int(speed_mult)
	Engine.time_scale = speed_mult
	AudioManager.play_click()

func _toggle_sidebar() -> void:
	sidebar.visible = not sidebar.visible
	show_sidebar_btn.visible = not sidebar.visible
	AudioManager.play_click()

func _on_pause_pressed() -> void:
	if game_over:
		return
	is_paused = true
	Engine.time_scale = 0.0
	modal_overlay.visible = true
	modal_resume_btn.visible = true
	modal_save_exit_btn.visible = true
	modal_title.text = "GAME PAUSED"
	modal_body.text = (
		"Map: %s | Wave: %d / %d | AI Banked: %d\n\n" +
		"Keybinds:\n" +
		"[1-6] Select Tower  |  [Space] Send Wave\n" +
		"[LMB] Place / Select / AoE Aim  |  [RMB / Esc] Cancel\n" +
		"[Tab] Hide/Show HUD  |  [F11] Fullscreen"
	) % [
		GameData.MAPS[map_id]["name"], current_wave, GameData.TOTAL_WAVES, int(ai.banked_budget)
	]

func _on_modal_resume() -> void:
	is_paused = false
	Engine.time_scale = speed_mult
	modal_overlay.visible = false
	AudioManager.play_click()

func _on_modal_save_exit() -> void:
	Engine.time_scale = 1.0
	var tower_list := []
	for t in towers_container.get_children():
		if is_instance_valid(t):
			tower_list.append({
				"tower_id": t.tower_id,
				"pad_index": t.pad_index,
				"tier": t.tier,
				"target_mode": t.target_mode
			})
	var state := {
		"map_id": map_id,
		"gold": gold,
		"lives": lives,
		"current_wave": current_wave if not wave_in_progress else maxi(0, current_wave - 1),
		"kills_count": kills_count,
		"ai": ai.to_dict(),
		"towers": tower_list
	}
	SaveManager.save_game_state(state)
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_modal_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _load_from_save(state: Dictionary) -> void:
	map_id = str(state.get("map_id", "snowy"))
	game_map.setup_map(map_id)
	gold = int(state.get("gold", GameData.STARTING_GOLD))
	lives = int(state.get("lives", GameData.STARTING_LIVES))
	current_wave = int(state.get("current_wave", 0))
	kills_count = int(state.get("kills_count", 0))
	ai.from_dict(state.get("ai", {}))
	for td in state.get("towers", []):
		_place_tower(
			str(td["tower_id"]),
			int(td["pad_index"]),
			int(td["tier"]),
			int(td["target_mode"])
		)

func _refresh_hud() -> void:
	gold_label.text = "Gold: %d" % gold
	lives_label.text = "Base HP: %d/%d" % [lives, GameData.STARTING_LIVES]
	game_map.set_base_hp(lives, GameData.STARTING_LIVES)
	wave_label.text = "Wave: %d / %d" % [current_wave, GameData.TOTAL_WAVES]
	ai_status_label.text = "AI: %s" % ai.last_analysis_summary
	start_wave_btn.disabled = wave_in_progress or current_wave >= GameData.TOTAL_WAVES
	countdown_bar.visible = not wave_in_progress and current_wave < GameData.TOTAL_WAVES

	for t_id in _tower_btn_map.keys():
		var btn: Button = _tower_btn_map[t_id]
		var cost := int(GameData.TOWERS[t_id]["cost"])
		btn.disabled = gold < cost
		if build_tower_id == t_id:
			btn.modulate = Color(0.75, 1.0, 0.75)
		else:
			btn.modulate = Color.WHITE

	if is_instance_valid(selected_tower):
		_refresh_inspector()

func _refresh_inspector() -> void:
	if not is_instance_valid(selected_tower):
		inspector_panel.visible = false
		return
	inspector_panel.visible = true
	var t_def: Dictionary = GameData.TOWERS[selected_tower.tower_id]
	var stats := selected_tower.get_current_stats()
	insp_title.text = "%s (Tier %d/5: %s)" % [t_def["name"], selected_tower.tier, stats["name"]]
	var eff_dmg := selected_tower.get_effective_damage(float(stats["damage"]))
	var eff_rate := selected_tower.get_effective_fire_rate(float(stats["fire_rate"]))
	var debuff_note := ""
	if selected_tower.damage_debuff_timer > 0.0:
		debuff_note += " [-%.0f DMG]" % selected_tower.damage_debuff_flat
	if selected_tower.fire_rate_debuff_timer > 0.0:
		debuff_note += " [-35%% Rate]"
	insp_stats.text = "DMG: %.0f | Rate: %.2f/s | Range: %.0f\nTotal DMG: %.0f%s" % [
		eff_dmg, eff_rate, float(stats["range"]), selected_tower.total_damage_dealt, debuff_note
	]
	if selected_tower.can_upgrade():
		var u_cost := selected_tower.get_upgrade_cost()
		insp_upgrade_btn.text = "Upgrade (%dg)" % u_cost
		insp_upgrade_btn.disabled = gold < u_cost
	else:
		insp_upgrade_btn.text = "MAX TIER"
		insp_upgrade_btn.disabled = true

	insp_target_btn.text = "Target: %s" % selected_tower.get_target_mode_name()
	insp_sell_btn.text = "Sell (+%dg)" % selected_tower.get_sell_value()
	insp_aim_btn.visible = selected_tower.can_manual_aim()
	if insp_aim_btn.visible:
		if aiming_tower == selected_tower:
			insp_aim_btn.text = "Click Map to Aim AoE..."
		elif selected_tower.manual_target_enabled:
			insp_aim_btn.text = "Clear Manual AoE Aim"
		else:
			insp_aim_btn.text = "Set AoE Target (Tier 5)"
