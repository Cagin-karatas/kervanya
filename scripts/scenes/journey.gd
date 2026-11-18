extends Control
## Yolculuk ekranı: bulmaca kazanıldıktan sonra serbest haritada kısa kervan yolculuğu, sonra sonuç ekranı.

const END_DELAY := 1.2

var model: JourneyModel
var view: JourneyView
var progress: ProgressBar
var water_bar: ProgressBar
var hits_label: Label
var bonus_label: Label
var info_label: Label
var _level_number := 1
var _started_ms := 0
var _ending := false
const COUNT_STEP := 0.55
var _countdown := COUNT_STEP * 4.0
var _count_label: Label


func _ready() -> void:
	var r := GameState.last_result
	var idx: int = r.get("level_index", 0)
	_level_number = idx + 1
	var level: LevelData = GameState.levels[idx]
	var seed := hash(level.level_id)
	var diff := JourneyModel.difficulty_for(level, _level_number)
	model = JourneyModel.new(seed, maxi(level.minimum_solution_moves, 3), diff,
			TownModel.journey_tolerance(GameState.data), TownModel.extra_camels(GameState.data),
			TownModel.water_bonus_percent(GameState.data))

	var box := UiKit.build_screen(self, 12)
	var top := HBoxContainer.new()
	var title := UiKit.label(tr("JOURNEY_TITLE"), 52, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var skip := UiKit.button(tr("SKIP"), _on_skip, 90)
	skip.size_flags_horizontal = Control.SIZE_FILL
	skip.custom_minimum_size.x = 180
	top.add_child(skip)
	box.add_child(top)

	progress = ProgressBar.new()
	progress.max_value = 1.0
	progress.show_percentage = false
	progress.custom_minimum_size.y = 24
	box.add_child(progress)

	water_bar = ProgressBar.new()
	water_bar.show_percentage = false
	water_bar.custom_minimum_size.y = 20
	var wfill := StyleBoxFlat.new()
	wfill.bg_color = Color("#4f9fd6")
	wfill.set_corner_radius_all(8)
	water_bar.add_theme_stylebox_override("fill", wfill)
	var wbg := StyleBoxFlat.new()
	wbg.bg_color = Color(0, 0, 0, 0.35)
	wbg.set_corner_radius_all(8)
	water_bar.add_theme_stylebox_override("background", wbg)
	box.add_child(water_bar)

	var stats := HBoxContainer.new()
	hits_label = UiKit.label("", 36, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	hits_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(hits_label)
	bonus_label = UiKit.label("", 36, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	bonus_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(bonus_label)
	box.add_child(stats)

	view = JourneyView.new()
	view.model = model
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(view)

	info_label = UiKit.label(tr("JOURNEY_HELP"), 32, UiKit.MUTED)
	box.add_child(info_label)

	_count_label = UiKit.label("3", 200, UiKit.ACCENT)
	_count_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	_count_label.add_theme_constant_override("outline_size", 24)
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_count_label.custom_minimum_size = Vector2(700, 300)
	_count_label.position = Vector2(-350, -150)
	_count_label.pivot_offset = Vector2(350, 150)
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count_label)
	if GameState.test_level != null or OS.has_feature("editor_test") or UiKit.reduce_motion():
		_countdown = 0.0
		_count_label.visible = false
	_started_ms = Time.get_ticks_msec()
	AudioManager.play_music("journey")
	AnalyticsService.track("journey_start", {"level_number": _level_number, "difficulty": diff})
	_refresh()


func _process(delta: float) -> void:
	if _ending:
		return
	# Başta 3-2-1 geri sayım: kervan bekler, oyuncu parmağını yerleştirebilir.
	if _countdown > 0.0:
		_countdown -= delta
		var n := ceili(_countdown / COUNT_STEP) - 1
		_count_label.text = str(n) if n >= 1 else tr("JOURNEY_GO")
		_count_label.scale = Vector2.ONE * (1.0 + 0.4 * fmod(_countdown, COUNT_STEP) / COUNT_STEP)
		if _countdown <= 0.0:
			_count_label.visible = false
		_refresh()
		return
	for e in model.step(minf(delta, 0.05)):
		var at: Vector2 = e.get("pos", model.pos)
		match e["type"]:
			"coin":
				AudioManager.play_sfx("journey_coin", 0.05)
				view.popup("+1", at, UiKit.ACCENT)
			"goods":
				AudioManager.play_sfx("journey_rare")
				view.popup(tr("JOURNEY_NEW_CAMEL"), at, Color("#ffd27a"))
			"water", "oasis":
				AudioManager.play_sfx("journey_boost")
				view.popup(tr("JOURNEY_WATER"), at, Color("#8fd3ff"))
			"hit":
				AudioManager.play_sfx("journey_hit")
				AudioManager.vibrate(60)
				view.popup(tr("JOURNEY_LOST_CAMEL"), at, Color("#ff8a7a"))
				view.shake = 0.0 if UiKit.reduce_motion() else 1.0
			"gate":
				view.popup(tr("JOURNEY_DONE"), at, UiKit.ACCENT)
		if e["type"] == "hit":
			view.flash = 1.0
			AnalyticsService.track("journey_hit", {"level_number": _level_number, "hits": model.hits})
	_refresh()
	if model.finished:
		_finish()


func _refresh() -> void:
	progress.value = model.progress()
	water_bar.max_value = model.water_max
	water_bar.value = model.water
	hits_label.text = tr("JOURNEY_CAMELS") % [model.camels, model.hits, model.max_hits]
	bonus_label.text = tr("JOURNEY_BONUS") % (model.bonuses + model.rare)


func _on_skip() -> void:
	if not _ending:
		model.skip()
		_finish()


func _finish() -> void:
	_ending = true
	var res := model.result()
	AnalyticsService.track("journey_complete", {"level_number": _level_number, "hits": res["hits"],
			"bonuses": res["bonuses"], "completed": res["completed"], "skipped": res["skipped"],
			"duration_ms": Time.get_ticks_msec() - _started_ms})
	GameState.record_journey(res)
	info_label.text = tr("JOURNEY_TIRED") if res["hits"] >= model.max_hits else tr("JOURNEY_DONE")
	if res["skipped"]:
		SceneRouter.goto_result()
		return
	await get_tree().create_timer(END_DELAY).timeout
	SceneRouter.goto_result()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_skip()
