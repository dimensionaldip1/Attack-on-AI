extends Control

@onready var stats_label: Label = $CenterContainer/Panel/VBox/StatsLabel
@onready var back_btn: Button = $CenterContainer/Panel/VBox/BackButton

func _ready() -> void:
	var s := SaveManager.stats
	stats_label.text = (
		"Games Played: %d\n" +
		"Victories: %d\n" +
		"Defeats: %d\n" +
		"Highest Wave Reached: %d / %d\n" +
		"Total Enemies Defeated: %d"
	) % [
		int(s["games_played"]),
		int(s["victories"]),
		int(s["defeats"]),
		int(s["highest_wave"]),
		GameData.TOTAL_WAVES,
		int(s["enemies_defeated"])
	]
	back_btn.pressed.connect(_on_back_pressed)

func _on_back_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
