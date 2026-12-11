extends Node
# Saves settings, stats, and mid-run state to local JSON.

const SETTINGS_PATH := "user://settings.json"
const STATS_PATH := "user://stats.json"
const SAVEGAME_PATH := "user://savegame.json"

var settings := {
	"master_volume": 0.75,
	"ai_difficulty": "Adaptive" # "Standard", "Adaptive", "Aggressive"
}

var stats := {
	"games_played": 0,
	"victories": 0,
	"defeats": 0,
	"highest_wave": 0,
	"enemies_defeated": 0
}

func _ready() -> void:
	load_settings()
	load_stats()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		settings["master_volume"] = clampf(float(parsed.get("master_volume", 0.75)), 0.0, 1.0)
		var diff: String = str(parsed.get("ai_difficulty", "Adaptive"))
		if diff in ["Standard", "Adaptive", "Aggressive"]:
			settings["ai_difficulty"] = diff

func save_settings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(settings, "\t"))

func load_stats() -> void:
	if not FileAccess.file_exists(STATS_PATH):
		return
	var file := FileAccess.open(STATS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		for key in stats.keys():
			if parsed.has(key):
				stats[key] = int(parsed[key])

func save_stats() -> void:
	var file := FileAccess.open(STATS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(stats, "\t"))

func record_game_result(won: bool, wave_reached: int, kills: int) -> void:
	stats["games_played"] += 1
	if won:
		stats["victories"] += 1
	else:
		stats["defeats"] += 1
	stats["highest_wave"] = maxi(stats["highest_wave"], wave_reached)
	stats["enemies_defeated"] += kills
	save_stats()

func has_saved_game() -> bool:
	return FileAccess.file_exists(SAVEGAME_PATH)

func save_game_state(state: Dictionary) -> void:
	var file := FileAccess.open(SAVEGAME_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(state, "\t"))

func load_game_state() -> Dictionary:
	if not FileAccess.file_exists(SAVEGAME_PATH):
		return {}
	var file := FileAccess.open(SAVEGAME_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func clear_saved_game() -> void:
	if FileAccess.file_exists(SAVEGAME_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVEGAME_PATH))
