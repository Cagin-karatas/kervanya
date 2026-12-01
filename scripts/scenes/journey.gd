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
	if GameState.test_level == null and _level_number >= EVENTS_FROM:
		model.add_events(1 if _level_number < 20 else 2)

	var box := UiKit.build_screen(self, 12)
	var top := HBoxContainer.new()
	var title := UiKit.label(tr("JOURNEY_TITLE"), 56, Color("#fff1cf"), HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_outline_color", Color(0.23, 0.12, 0.06))
	title.add_theme_constant_override("outline_size", 14)
	top.add_child(title)
	var skip := UiKit.button(tr("SKIP"), _on_skip, 90, "secondary")
	skip.size_flags_horizontal = Control.SIZE_FILL
	skip.custom_minimum_size.x = 180
	top.add_child(skip)
	box.add_child(top)

	progress = ProgressBar.new()
	progress.max_value = 1.0
	progress.show_percentage = false
	progress.custom_minimum_size.y = 26
	UiKit.style_bar(progress, Color("#e0a93b"))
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
	var hp := UiKit.pill("caravan/camel_side.png", "", 34)
	hits_label = hp.find_child("Text", true, false)
	stats.add_child(hp)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(gap)
	var bp := UiKit.pill("ui/gold.png", "", 34)
	bonus_label = bp.find_child("Text", true, false)
	stats.add_child(bp)
	box.add_child(stats)

	# Oyun alanı: ahşap çerçeve içinde (kenarı kesik dikdörtgen görünmesin)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color("#3a2318")
	fsb.border_color = Color("#7a4f2c")
	fsb.set_border_width_all(10)
	fsb.set_corner_radius_all(26)
	fsb.set_content_margin_all(12)
	fsb.shadow_color = Color(0, 0, 0, 0.45)
	fsb.shadow_size = 14
	fsb.shadow_offset = Vector2(0, 8)
	frame.add_theme_stylebox_override("panel", fsb)
	box.add_child(frame)
	view = JourneyView.new()
	view.model = model
	view.clip_contents = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(view)

	info_label = UiKit.label(tr("JOURNEY_HELP"), 32, Color("#e9d8b8"))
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
	if GameState.tip_once("journey"):
		_tip_open = true
		_journey_tip.call_deferred()
	AudioManager.play_music("journey")
	AnalyticsService.track("journey_start", {"level_number": _level_number, "difficulty": diff})
	_refresh()


var _tip_open := false


func _journey_tip() -> void:
	await UiKit.tip(self, tr("TIP_JOURNEY_TITLE"), tr("TIP_JOURNEY_BODY"), "caravan/camel_top.png")
	_tip_open = false


func _process(delta: float) -> void:
	if _ending or _tip_open:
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
			"event":
				_show_event(str(e["kind"]))
		if e["type"] == "hit":
			view.flash = 1.0
			AnalyticsService.track("journey_hit", {"level_number": _level_number, "hits": model.hits})
	_refresh()
	if model.finished:
		_finish()


const EVENTS_FROM := 7
var _event_open := false


## Yol olayı kartı: iki seçenek; seçim modele uygulanır, sonucu baloncukla gösterilir.
func _show_event(kind: String) -> void:
	if _event_open:
		return
	_event_open = true
	AudioManager.play_sfx("hint")
	var key := "EV_" + kind.to_upper()
	var first := await UiKit.ask(self, tr(key + "_TITLE"), tr(key + "_BODY"), tr(key + "_A"), tr(key + "_B"))
	if not is_inside_tree():
		return
	var out := model.resolve(0 if first else 1)
	_event_open = false
	if out != "":
		view.popup(tr(out), model.pos, Color("#ffd27a"))
	AnalyticsService.track("journey_event", {"level_number": _level_number, "kind": kind, "choice": 0 if first else 1})
	_refresh()


func _refresh() -> void:
	progress.value = model.progress()
	water_bar.max_value = model.water_max
	water_bar.value = model.water
	hits_label.text = tr("JOURNEY_CAMELS") % [model.camels, model.hits, model.max_hits]
	bonus_label.text = tr("JOURNEY_BONUS") % (model.bonuses + model.rare)


func _on_skip() -> void:
	if _event_open:
		return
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
