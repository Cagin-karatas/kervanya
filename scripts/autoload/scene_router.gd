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
	GameState.daily_level = null
	GameState.race = {}
	_change(LEVEL_SELECT)


func goto_level(index: int) -> void:
	GameState.daily_level = null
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


## Günün bulmacası (GameState.daily_level dolu olmalı).
func goto_daily() -> void:
	_change(PUZZLE)


func goto_achievements() -> void:
	_change("res://scenes/achievements.tscn")


func goto_collection() -> void:
	_change("res://scenes/collection.tscn")


func goto_leaderboard() -> void:
	_change("res://scenes/leaderboard.tscn")


func goto_market() -> void:
	_change("res://scenes/market.tscn")


func goto_race() -> void:
	_change("res://scenes/race.tscn")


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


var _fade: ColorRect
var _tween: Tween


## Ekran geçişi: kısa kararma, sahne değişimi, açılma. Girdi engellenmez.
func _change(path: String) -> void:
	if UiKit.reduce_motion():
		get_tree().change_scene_to_file.call_deferred(path)
		return
	if _fade == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_fade = ColorRect.new()
		_fade.color = Color(0.1, 0.06, 0.03, 0.0)
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_fade)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_fade, "color:a", 1.0, 0.12)
	_tween.tween_callback(func() -> void: get_tree().change_scene_to_file(path))
	_tween.tween_property(_fade, "color:a", 0.0, 0.18)
