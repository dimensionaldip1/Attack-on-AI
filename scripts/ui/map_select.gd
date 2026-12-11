extends Control

@onready var snowy_btn: Button = $CenterContainer/Panel/VBox/Cards/SnowyCard/SnowySelectButton
@onready var woods_btn: Button = $CenterContainer/Panel/VBox/Cards/WoodsCard/WoodsSelectButton
@onready var back_btn: Button = $CenterContainer/Panel/VBox/BackButton

func _ready() -> void:
	snowy_btn.pressed.connect(func(): _start_map("snowy"))
	woods_btn.pressed.connect(func(): _start_map("woods"))
	back_btn.pressed.connect(_on_back_pressed)

func _start_map(map_id: String) -> void:
	AudioManager.play_click()
	get_tree().set_meta("selected_map_id", map_id)
	get_tree().set_meta("resume_saved_game", false)
	get_tree().change_scene_to_file("res://scenes/GameScene.tscn")

func _on_back_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
