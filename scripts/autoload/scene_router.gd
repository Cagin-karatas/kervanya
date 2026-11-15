extends Node
## Sahne geçişlerinin tek noktası. Oyun ekranları birbirini doğrudan yüklemez.

const LEVEL_SELECT := "res://scenes/level_select.tscn"
const PUZZLE := "res://scenes/puzzle_board.tscn"
const RESULT := "res://scenes/result_screen.tscn"
const TEST_REPORT := "res://scenes/test_report.tscn"
const LEVEL_EDITOR := "res://scenes/level_editor.tscn"
const JOURNEY := "res://scenes/journey.tscn"
const TOWN := "res://scenes/town.tscn"
const SETTINGS := "res://scenes/settings.tscn"
const QUESTS := "res://scenes/quests.tscn"
const PRIVACY := "res://scenes/privacy.tscn"


func goto_menu() -> void:
	_change(LEVEL_SELECT)


func goto_level(index: int) -> void:
	GameState.current_level_index = clampi(index, 0, GameState.level_count() - 1)
	_change(PUZZLE)


func goto_result() -> void:
	_change(RESULT)


func goto_journey() -> void:
	_change(JOURNEY)


func goto_town() -> void:
	_change(TOWN)


func goto_settings() -> void:
	_change(SETTINGS)


func goto_quests() -> void:
	_change(QUESTS)


func goto_privacy() -> void:
	_change(PRIVACY)


func goto_test_report() -> void:
	_change(TEST_REPORT)


func goto_level_editor() -> void:
	_change(LEVEL_EDITOR)


## Editördeki bölümü kayıt ve analitiğe dokunmadan oynatır.
func play_test_level(level: LevelData) -> void:
	GameState.test_level = level
	_change(PUZZLE)


func _change(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
