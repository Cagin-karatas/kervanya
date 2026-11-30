extends Control
## Bulmaca ekranı: üst bilgi çubuğu, tahta/tepsi tuvali ve alt eylem çubuğu.

const END_DELAY := 0.7

var level_index: int
var level: LevelData
var model: BoardModel
var canvas: PuzzleCanvas
var moves_label: Label
var info_label: Label
var _last_bonus := 0
var _continues := 0   # bu denemede reklamla alınan ek hamle sayısı
var undo_button: Button
var hint_button: Button
const HINT_COST := 20
const FREE_HINT_LEVELS := 10   # ilk bölümlerde ipucu ücretsiz
var _ending := false
var _started_ms := 0
var _is_test := false
var _is_daily := false


func _ready() -> void:
	_is_test = GameState.test_level != null
	level_index = GameState.current_level_index
	_is_daily = not _is_test and GameState.daily_level != null
	if _is_test:
		level = GameState.test_level
	elif _is_daily:
		level = GameState.daily_level
	else:
		level = GameState.levels[level_index]
	model = BoardModel.new(level)

	var box := UiKit.build_screen(self, 20, "puzzle")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var back := UiKit.button(tr("BACK"), _on_back, 100)
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 200
	top.add_child(back)
	var title_text := "Editör testi" if _is_test else (tr("DAILY_TITLE") if _is_daily else tr("LEVEL_N") % (level_index + 1))
	var title := UiKit.label(title_text, 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	moves_label = UiKit.label("", 48, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	moves_label.custom_minimum_size.x = 260
	top.add_child(moves_label)
	box.add_child(top)

	info_label = UiKit.label("", 36, UiKit.MUTED)
	info_label.custom_minimum_size.y = 110
	box.add_child(info_label)

	canvas = PuzzleCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.hint = level.solution
	canvas.show_hint = not _is_test and not _is_daily and GameState.fail_count(level_index) >= level.assist_after_fail_count
	box.add_child(canvas)
	canvas.setup(model)
	match level.tutorial_key:
		"TUT_DRAG":
			canvas.tutorial_mode = "drag"
		"TUT_ROTATE":
			canvas.tutorial_mode = "rotate"
		"TUT_JUNCTION":
			canvas.tutorial_mode = "junction"
		"TUT_BRIDGE":
			canvas.tutorial_mode = "bridge"
		"TUT_DUNE", "TUT_OASIS", "TUT_FIXED":
			canvas.tutorial_mode = "drag"
	canvas.board_changed.connect(_on_board_changed)
	canvas.rejected.connect(_on_rejected)
	canvas.picked.connect(AudioManager.play_sfx.bind("tile_pick", 0.05))
	AudioManager.play_music("puzzle_world1")
	if canvas.show_hint:
		AudioManager.play_sfx("hint")

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	undo_button = UiKit.button(tr("UNDO"), _on_undo)
	bottom.add_child(undo_button)
	bottom.add_child(UiKit.button(tr("RESTART"), _on_restart))
	if not _is_test:
		hint_button = UiKit.button("", _on_hint)
		bottom.add_child(hint_button)
		_update_hint_button()
	box.add_child(bottom)

	_set_info_default()
	_refresh()
	model.acted.connect(_on_model_acted)
	_started_ms = Time.get_ticks_msec()
	if _is_test:
		return
	if level_index == 0 and int(GameState.data.get("last_completed_level", 0)) == 0:
		AnalyticsService.track("tutorial_start", _ev())
	AnalyticsService.track("level_start", _ev())
	if canvas.show_hint:
		AnalyticsService.track("assist_triggered", _ev())


## Bu bölüme ait olayların ortak parametreleri.
func _ev(extra: Dictionary = {}) -> Dictionary:
	var d := {"level_id": level.level_id, "level_number": 0 if _is_daily else level_index + 1}
	d.merge(extra)
	return d


func _elapsed_ms() -> int:
	return Time.get_ticks_msec() - _started_ms


const ACT_SFX := {"place": "tile_place", "rotate": "tile_rotate", "move": "tile_place",
		"remove": "tile_return", "undo": "undo"}
var _connected_hubs := 1


func _on_model_acted(kind: String) -> void:
	AudioManager.play_sfx(ACT_SFX.get(kind, "ui_tap"), 0.06)
	var hubs := _count_connected_hubs()
	if hubs > _connected_hubs and not model.is_complete():
		AudioManager.play_sfx("route_connect")
	_connected_hubs = hubs
	if _is_test:
		return
	var names := {"place": "tile_placed", "rotate": "tile_rotated", "move": "tile_moved",
			"remove": "tile_returned", "undo": "tile_undo"}
	if names.has(kind):
		AnalyticsService.track(names[kind], _ev({"moves_left": model.moves_left()}))


func _set_info_default() -> void:
	if canvas.show_hint:
		info_label.text = tr("HINT_SHOWN")
	elif not level.tutorial_key.is_empty():
		info_label.text = tr(level.tutorial_key)
	else:
		info_label.text = ""


func _refresh() -> void:
	_last_bonus = mini(_last_bonus, model.oasis_bonus())
	moves_label.text = tr("MOVES_LEFT") % model.moves_left()
	undo_button.disabled = not model.can_undo()
	canvas.queue_redraw()


func _on_board_changed() -> void:
	_refresh()
	if _ending:
		return
	# Geçerli bir hamleden sonra uyarı metni kalkar, bölüm metni geri gelir.
	_set_info_default()
	var bonus := model.oasis_bonus()
	if bonus > _last_bonus:
		info_label.text = tr("OASIS_REACHED") % LevelData.OASIS_BONUS
		AudioManager.play_sfx("route_connect")
		var tw := create_tween()
		moves_label.modulate = Color(0.5, 1.0, 0.8)
		tw.tween_property(moves_label, "modulate", Color.WHITE, 0.8)
	_last_bonus = bonus
	if model.is_complete():
		_finish(true)
	elif model.is_failed():
		if not _is_test and _continues < RemoteConfig.get_int("ad_continue_per_attempt", 1) \
				and AdsService.can_offer("continue"):
			_offer_continue()
		else:
			_finish(false)


## Hamle bitince: reklam izleyip ek hamleyle devam etme teklifi (plan §9).
func _offer_continue() -> void:
	_continues += 1
	_ending = true
	canvas.input_locked = true
	var n := AdsService.extra_moves()
	AnalyticsService.track("ad_offer", _ev({"placement": "continue"}))
	var watch := await UiKit.ask(self, tr("AD_CONTINUE_TITLE"), tr("AD_CONTINUE_BODY") % n,
			tr("AD_WATCH") % n, tr("AD_GIVE_UP"))
	if watch and await AdsService.show_rewarded("continue"):
		model.add_moves(n)
		_ending = false
		canvas.input_locked = false
		_refresh()
		info_label.text = tr("AD_CONTINUE_DONE") % n
		return
	_ending = false
	_finish(false)


func _finish(won: bool) -> void:
	_ending = true
	AudioManager.play_sfx("level_win" if won else "level_fail")
	if not won:
		AudioManager.vibrate(80)
	canvas.input_locked = true
	undo_button.disabled = true
	if _is_test:
		info_label.text = "Tamamlandı: %d hamle" % model.moves_used if won else "Hamle bitti"
		await get_tree().create_timer(END_DELAY * 2).timeout
		_leave_test()
		return
	var result := _ev({"moves_used": model.moves_used, "move_limit": model.move_limit,
			"duration_ms": _elapsed_ms()})
	if won:
		result["stars"] = level.stars_for(model.net_moves())
		AnalyticsService.track("level_complete", result)
		if level_index == 2 and not _is_daily:
			AnalyticsService.track("tutorial_complete", _ev())
	else:
		AnalyticsService.track("level_fail", result)
	if won:
		# Rota ışıldar, kervan tahtada köyden şehre yürür; sonra yolculuk.
		canvas.play_route()
		await canvas.route_done
	else:
		await get_tree().create_timer(END_DELAY).timeout
	if _is_daily:
		if won:
			GameState.record_daily_win(level.stars_for(model.net_moves()), model.net_moves())
		else:
			GameState.last_result = {"level_index": -1, "daily": true, "won": false, "stars": 0,
					"moves_used": model.moves_used, "move_limit": model.move_limit}
		SceneRouter.goto_result()
		return
	if won:
		GameState.record_win(level_index, model.net_moves(), model.undo_count, {
			"bridges": model.placed_count(TileDefs.Type.BRIDGE),
			"junctions": model.placed_count(TileDefs.Type.JUNCTION),
			"oases": model.oasis_bonus() / LevelData.OASIS_BONUS})
		if ProjectSettings.get_setting("kervanya/journey", true):
			SceneRouter.goto_journey()
			return
	else:
		GameState.record_fail(level_index, model.moves_used)
	SceneRouter.goto_result()


func _on_rejected(reason: String) -> void:
	if reason != "tap_tray":
		AudioManager.play_sfx("tile_invalid")
		AudioManager.vibrate(30)
	else:
		AudioManager.play_sfx("hint")
	if reason == "no_moves":
		info_label.text = tr("NO_MOVES")
	elif reason == "river_needs_bridge":
		info_label.text = tr("RIVER_NEEDS_BRIDGE")
	elif reason == "bridge_land":
		info_label.text = tr("BRIDGE_ON_RIVER")
	elif reason == "dune_cost":
		info_label.text = tr("DUNE_COST")
	elif reason == "fixed":
		info_label.text = tr("FIXED_TILE")
	elif reason == "tap_tray":
		info_label.text = tr("TAP_TRAY")
		return
	var tw := create_tween()
	moves_label.modulate = Color(1, 0.4, 0.4)
	tw.tween_property(moves_label, "modulate", Color.WHITE, 0.4)


func _on_undo() -> void:
	if _ending:
		return
	canvas.cancel_interaction()
	model.undo()
	_set_info_default()
	_refresh()


func _hint_cost() -> int:
	return maxi(0, HINT_COST - TownModel.hint_discount(GameState.data))


func _hint_free() -> bool:
	return not _is_daily and level_index < FREE_HINT_LEVELS


func _update_hint_button() -> void:
	if hint_button == null:
		return
	hint_button.text = tr("HINT_FREE") if _hint_free() else tr("HINT_COST") % _hint_cost()


## İpucu: ilk bölümlerde ücretsiz; sonra altınla, altın yetmezse reklamla.
func _on_hint() -> void:
	if _ending or model.is_finished():
		return
	var action := HintAdvisor.next_action(model, level.solution)
	if action["kind"] == "none":
		return
	if not _hint_free():
		if not GameState.spend_gold(_hint_cost()):
			if AdsService.can_offer("hint"):
				var watch := await UiKit.ask(self, tr("HINT_TITLE"), tr("HINT_NO_GOLD") % _hint_cost(), tr("HINT_WATCH"), tr("AD_GIVE_UP"))
				if not watch or not await AdsService.show_rewarded("hint"):
					return
			else:
				info_label.text = tr("HINT_NO_GOLD") % _hint_cost()
				_on_rejected("no_gold")
				return
	AudioManager.play_sfx("hint")
	canvas.show_advice(action)
	info_label.text = tr("HINT_" + str(action["kind"]).to_upper())
	AnalyticsService.track("hint_used", _ev({"kind": action["kind"], "free": _hint_free()}))


func _on_restart() -> void:
	if _ending:
		return
	canvas.cancel_interaction()
	if not _is_test:
		AnalyticsService.track("level_restart", _ev({"moves_used": model.moves_used, "duration_ms": _elapsed_ms()}))
	_started_ms = Time.get_ticks_msec()
	model.move_limit = level.move_limit
	_continues = 0
	model.reset()
	_set_info_default()
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back()


func _on_back() -> void:
	if _is_test:
		_leave_test()
		return
	if not _ending:
		_ending = true
		AnalyticsService.track("level_quit", _ev({"moves_used": model.moves_used, "duration_ms": _elapsed_ms()}))
	SceneRouter.goto_menu()


func _leave_test() -> void:
	GameState.test_level = null
	SceneRouter.goto_level_editor()


func _count_connected_hubs() -> int:
	var r := model.reachable()
	var n := 0
	for c in [level.start_cell, level.goal_cell] + level.points_of_interest:
		if r.has(c):
			n += 1
	return n
