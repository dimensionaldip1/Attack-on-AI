extends Control

@onready var continue_btn: Button = $CenterContainer/Panel/VBox/ContinueButton
@onready var play_btn: Button = $CenterContainer/Panel/VBox/PlayButton
@onready var settings_btn: Button = $CenterContainer/Panel/VBox/SettingsButton
@onready var stats_btn: Button = $CenterContainer/Panel/VBox/StatsButton
@onready var exit_btn: Button = $CenterContainer/Panel/VBox/ExitButton

func _ready() -> void:
	continue_btn.visible = SaveManager.has_saved_game()
	continue_btn.pressed.connect(_on_continue_pressed)
	play_btn.pressed.connect(_on_play_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	stats_btn.pressed.connect(_on_stats_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)

func _on_continue_pressed() -> void:
	AudioManager.play_click()
	get_tree().set_meta("resume_saved_game", true)
	get_tree().change_scene_to_file("res://scenes/GameScene.tscn")

func _on_play_pressed() -> void:
	AudioManager.play_click()
	get_tree().set_meta("resume_saved_game", false)
	get_tree().change_scene_to_file("res://scenes/MapSelect.tscn")

func _on_settings_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/SettingsMenu.tscn")

func _on_stats_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/StatsMenu.tscn")

func _on_exit_pressed() -> void:
	AudioManager.play_click()
	get_tree().quit()
