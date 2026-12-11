extends Control

@onready var volume_slider: HSlider = $CenterContainer/Panel/VBox/VolumeRow/VolumeSlider
@onready var volume_val_label: Label = $CenterContainer/Panel/VBox/VolumeRow/VolumeValueLabel
@onready var difficulty_option: OptionButton = $CenterContainer/Panel/VBox/DifficultyRow/DifficultyOption
@onready var save_btn: Button = $CenterContainer/Panel/VBox/Buttons/SaveButton
@onready var back_btn: Button = $CenterContainer/Panel/VBox/Buttons/BackButton

const DIFFS := ["Standard", "Adaptive", "Aggressive"]

func _ready() -> void:
	var vol := float(SaveManager.settings.get("master_volume", 0.75))
	volume_slider.value = vol * 100.0
	volume_val_label.text = "%d%%" % int(round(vol * 100.0))
	volume_slider.value_changed.connect(_on_vol_changed)

	difficulty_option.clear()
	for d in DIFFS:
		difficulty_option.add_item(d)
	var curr_diff: String = SaveManager.settings.get("ai_difficulty", "Adaptive")
	var idx := DIFFS.find(curr_diff)
	difficulty_option.selected = maxi(idx, 1)

	save_btn.pressed.connect(_on_save_pressed)
	back_btn.pressed.connect(_on_back_pressed)

func _on_vol_changed(val: float) -> void:
	volume_val_label.text = "%d%%" % int(round(val))

func _on_save_pressed() -> void:
	SaveManager.settings["master_volume"] = volume_slider.value / 100.0
	SaveManager.settings["ai_difficulty"] = DIFFS[difficulty_option.selected]
	SaveManager.save_settings()
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_back_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
