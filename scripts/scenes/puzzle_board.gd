extends Control
## Bulmaca ekranı: üst bilgi çubuğu, tahta/tepsi tuvali ve alt eylem çubuğu.

const END_DELAY := 0.7

var level_index: int
var level: LevelData
var model: BoardModel
var canvas: PuzzleCanvas
var moves_label: Label
var _star_meter: StarRow
var booster_buttons: Dictionary = {}
var _gift_shown := false
var _contracts: Array = []
var _contract_row: HBoxContainer
var _chips: Array = []   # [{c, text, prog}]
var _chip_tick := 0.0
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
	var back := UiKit.button(tr("BACK"), _on_back, 100, "secondary")
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 200
	top.add_child(back)
	var title_text := "Editör testi" if _is_test else (tr("DAILY_TITLE") if _is_daily else tr("LEVEL_N") % (level_index + 1))
	var title := UiKit.label(title_text, 52, Color("#fff1cf"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_outline_color", Color(0.23, 0.12, 0.06))
	title.add_theme_constant_override("outline_size", 14)
	top.add_child(title)
	# Hamle göstergesi: kum saati simgeli koyu hap
	var pill := UiKit.pill("ui/moves.png", "", 46)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	moves_label = pill.find_child("Text", true, false)
	moves_label.custom_minimum_size.x = 70
	# Gidişat yıldızları: şimdiki net hamleyle en fazla kaç yıldız alınabilir
	_star_meter = StarRow.new(3, 30.0)
	_star_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_star_meter.visible = level.star_thresholds.size() >= 2
	pill.get_child(0).add_child(_star_meter)
	top.add_child(pill)
	box.add_child(top)

	# Açıklama şeridi: açık kum zeminde okunsun diye yarı saydam koyu bant
	var info_panel := PanelContainer.new()
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.12, 0.07, 0.04, 0.62)
	isb.set_corner_radius_all(30)
	isb.set_content_margin_all(14)
	isb.content_margin_left = 26
	isb.content_margin_right = 26
	info_panel.add_theme_stylebox_override("panel", isb)
	info_label = UiKit.label("", 36, Color("#f6e7c8"))
	info_label.custom_minimum_size.y = 96
	info_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info_panel.add_child(info_label)
	box.add_child(info_panel)

	# Sözleşmeler: iki küçük hedef şeridi (bölüm 4'ten itibaren, günlük/yarış/editör hariç)
	if not _is_daily and not _is_test:
		_contracts = Contracts.for_level(level, level_index)
	if not _contracts.is_empty():
		_contract_row = HBoxContainer.new()
		_contract_row.add_theme_constant_override("separation", 12)
		var done: Array = Contracts.done_ids(GameState.data, level_index + 1)
		for c in _contracts:
			_contract_row.add_child(_contract_chip(c, c["id"] in done))
		box.add_child(_contract_row)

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

	# Güçlendirmeler: kazma, su tulumu, pusula (kasabada üretilir)
	if not _is_test and not _is_daily:
		if Production.grant_starter(GameState.data):
			SaveManager.save_data(GameState.data)
			_gift_shown = true
		if Production.unlocked(GameState.data):
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 14)
			brow.alignment = BoxContainer.ALIGNMENT_CENTER
			for k in Production.KINDS:
				var bb := UiKit.button("", _on_booster.bind(k), 104, "secondary")
				bb.icon = Art.tex(Production.ICONS[k])
				bb.expand_icon = true
				bb.add_theme_constant_override("icon_max_width", 70)
				bb.add_theme_font_size_override("font_size", 42)
				bb.custom_minimum_size.x = 230
				bb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				bb.tooltip_text = tr("BOOST_" + k.to_upper())
				brow.add_child(bb)
				booster_buttons[k] = bb
			box.add_child(brow)
		canvas.rock_tapped.connect(_on_rock_tapped)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	undo_button = UiKit.button(tr("UNDO"), _on_undo, 120, "secondary")
	bottom.add_child(undo_button)
	bottom.add_child(UiKit.button(tr("RESTART"), _on_restart, 120, "secondary"))
	if not _is_test:
		hint_button = UiKit.button("", _on_hint, 120, "gold")
		bottom.add_child(hint_button)
		_update_hint_button()
	box.add_child(bottom)

	_set_info_default()
	if _gift_shown:
		info_label.text = tr("BOOSTERS_GIFT")
	_refresh()
	model.acted.connect(_on_model_acted)
	_first_time_tips.call_deferred()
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
	if _in_race():
		var best := 0
		for e in GameState.race.get("entries", []):
			best = int(e["moves"]) if best == 0 else mini(best, int(e["moves"]))
		info_label.text = tr("RACE_INFO") % [str(GameState.race["code"]), best] if best > 0 \
				else tr("RACE_INFO_FIRST") % str(GameState.race["code"])
	elif canvas.show_hint:
		info_label.text = tr("HINT_SHOWN")
	elif not level.tutorial_key.is_empty():
		info_label.text = tr(level.tutorial_key)
	elif _is_daily:
		info_label.text = tr("DAILY_GOAL")
	else:
		info_label.text = tr("LEVEL_GOAL_POI") if not level.points_of_interest.is_empty() else tr("LEVEL_GOAL")


## Sözleşme şeridi: mühür simgesi (daha önce alındıysa parlak), hedef metni, canlı ilerleme.
func _contract_chip(c: Dictionary, done_before: bool) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.07, 0.04, 0.62)
	sb.border_color = Color("#c9963f") if done_before else Color(0.5, 0.4, 0.3, 0.6)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var ic := UiKit.icon("ui/seal.png", 54)
	if ic != null:
		ic.modulate = Color.WHITE if done_before else Color(0.6, 0.55, 0.5, 0.75)
		h.add_child(ic)
	var key := Contracts.text_key(c)
	var raw := tr(key)
	var t := UiKit.label(raw % int(c["param"]) if raw.contains("%") else raw, 26, Color("#f6e7c8"), HORIZONTAL_ALIGNMENT_LEFT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var prog := UiKit.label("", 28, Color("#ffd36e"), HORIZONTAL_ALIGNMENT_RIGHT)
	prog.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(prog)
	_chips.append({"c": c, "text": t, "prog": prog})
	return p


func _update_contracts() -> void:
	if _chips.is_empty():
		return
	var st := Contracts.stats_of(model, _elapsed_ms() / 1000.0)
	for ch in _chips:
		var ok := Contracts.met(ch["c"], st)
		ch["text"].add_theme_color_override("font_color", Color("#9be2a8") if ok else Color("#f6c0a8"))
		var pt := Contracts.progress_text(ch["c"], st)
		ch["prog"].text = (pt + (" sn" if ch["c"]["id"] == "fast" and TranslationServer.get_locale().begins_with("tr") else ("s" if ch["c"]["id"] == "fast" else ""))) if pt != "" else ("✓" if ok else "✗")


func _process(delta: float) -> void:
	_chip_tick += delta
	if _chip_tick >= 0.5 and not _ending:
		_chip_tick = 0.0
		_update_contracts()


## İlk kez görülen özellikler için kısa açıklama kartları.
func _first_time_tips() -> void:
	if _is_test:
		return
	if _is_daily and GameState.tip_once("daily"):
		await UiKit.tip(self, tr("TIP_DAILY_TITLE"), tr("TIP_DAILY_BODY"), "ui/ic_daily.png")
	elif not _contracts.is_empty() and GameState.tip_once("contracts"):
		await UiKit.tip(self, tr("TIP_CONTRACTS_TITLE"), tr("TIP_CONTRACTS_BODY"), "ui/seal.png")
	_started_ms = Time.get_ticks_msec()   # süre sözleşmesi kart kapandıktan sonra başlar


func _in_race() -> bool:
	return not _is_daily and not _is_test and not GameState.race.is_empty() \
			and int(GameState.race.get("level_index", -1)) == level_index


func _refresh() -> void:
	_last_bonus = mini(_last_bonus, model.oasis_bonus())
	moves_label.text = str(model.moves_left())
	_update_contracts()
	for k in booster_buttons:
		var bb: Button = booster_buttons[k]
		bb.text = "× %d" % Production.count(GameState.data, k)
		bb.disabled = _ending or model.is_finished()
	if _star_meter != null:
		var can := level.stars_for(model.net_moves())
		if can < _star_meter.stars and is_inside_tree() and not UiKit.reduce_motion():
			# Bir yıldız kaybedildi: gösterge kısaca sallanır
			var tw := create_tween()
			var x0 := _star_meter.position.x
			for k in range(3):
				tw.tween_property(_star_meter, "position:x", x0 + 6.0, 0.04)
				tw.tween_property(_star_meter, "position:x", x0 - 6.0, 0.04)
			tw.tween_property(_star_meter, "position:x", x0, 0.04)
		_star_meter.stars = can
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
		GameState.record_contracts(level_index, Contracts.stats_of(model, _elapsed_ms() / 1000.0))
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


## Güçlendirme kullanımı. Kazma önce hedef ister (bir sonraki dokunuş).
func _on_booster(kind: String) -> void:
	if _ending or model.is_finished():
		return
	if Production.count(GameState.data, kind) <= 0:
		info_label.text = tr("BOOST_NONE")
		_on_rejected("no_booster")
		return
	match kind:
		"pickaxe":
			canvas.cancel_interaction()
			canvas.pick_rock = not canvas.pick_rock
			info_label.text = tr("BOOST_PICKAXE_HELP") if canvas.pick_rock else ""
			if not canvas.pick_rock:
				_set_info_default()
			canvas.queue_redraw()
		"waterskin":
			if GameState.use_booster(kind):
				model.add_moves(Production.WATER_MOVES)
				AudioManager.play_sfx("route_connect")
				info_label.text = tr("BOOST_WATERSKIN_DONE") % Production.WATER_MOVES
		"compass":
			var action := HintAdvisor.next_action(model, level.solution)
			if action["kind"] != "none" and GameState.use_booster(kind):
				AudioManager.play_sfx("hint")
				canvas.show_advice(action)
				info_label.text = tr("BOOST_COMPASS_DONE")
	_refresh()


func _on_rock_tapped(c: Vector2i) -> void:
	if model.is_blocked(c) and GameState.use_booster("pickaxe") and model.remove_blocked(c):
		AudioManager.play_sfx("building_build")
		AudioManager.vibrate(40)
		info_label.text = tr("BOOST_PICKAXE_DONE")
	else:
		_set_info_default()
	_refresh()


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
