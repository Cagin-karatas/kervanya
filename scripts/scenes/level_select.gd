extends Control
## Ana menü: İpek Yolu bölgeleri ve bölümleri, cüzdan, kasaba, günlük görevler.


const REPORT_TAPS := 5
const REPORT_TAP_WINDOW_MS := 3000

var _title_taps: Array[int] = []
var scroll: ScrollContainer
const DRAG_THRESHOLD := 24.0
var _drag_y := -1.0
var _press_scroll := 0
var _dragged := false


func _ready() -> void:
	var box := UiKit.build_screen(self, 24, "menu")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := UiKit.icon("ui/logo.png", 150)
	if logo != null:
		head.add_child(logo)
	var head_text := VBoxContainer.new()
	head_text.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(head_text)
	box.add_child(head)
	var title := UiKit.label("KERVANYA", 80, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Gizli test raporu girişi: başlığa 3 saniye içinde 5 kez dokun.
	if ProjectSettings.get_setting("kervanya/test_tools", false):
		title.mouse_filter = Control.MOUSE_FILTER_STOP
		title.gui_input.connect(_on_title_input)
	head_text.add_child(title)
	# Sürüm numarası: telefonda/web'de hangi sürümün açık olduğunu görmek için.
	var version := str(ProjectSettings.get_setting("application/config/version", "0"))
	var sub := UiKit.label("%s · v%s" % [tr("MENU_SUBTITLE"), version], 32, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	head_text.add_child(sub)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 20)
	var cur: Dictionary = GameState.data.get("currencies", {})
	var wallet := UiKit.label("%s · %s" % [tr("GOLD_SHORT") % int(cur.get("gold", 0)),
			tr("GOODS_SHORT") % int(cur.get("trade_goods", 0))], 36, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(wallet)
	var town_text := tr("TOWN") + ("  !" if TownModel.any_upgrade_available(GameState.data) else "")
	var town := UiKit.button(town_text, SceneRouter.goto_town, 110)
	town.size_flags_horizontal = Control.SIZE_FILL
	town.custom_minimum_size.x = 300
	bar.add_child(town)
	var settings := UiKit.button(tr("SETTINGS"), SceneRouter.goto_settings, 110, "secondary")
	settings.size_flags_horizontal = Control.SIZE_FILL
	settings.custom_minimum_size.x = 260
	bar.add_child(settings)
	box.add_child(bar)
	# Kısayollar: 2x2 (görevler, günün bulmacası, başarımlar, koleksiyon)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	if GameState.quests_enabled():
		var st := GameState.quests()
		var done := 0
		for q in st["quests"]:
			if DailyQuests.is_complete(q):
				done += 1
		var qtext := tr("QUESTS_TITLE") + "  %d/%d" % [done, st["quests"].size()]
		if DailyQuests.claimable(st) > 0:
			qtext += "  !"
		var qb := UiKit.button(qtext, SceneRouter.goto_quests, 96, "secondary")
		qb.add_theme_font_size_override("font_size", 34)
		grid.add_child(qb)
	grid.add_child(_daily_button())
	GameState.check_achievements()
	var atext := tr("ACHIEVEMENTS_TITLE")
	if Achievements.claimable(GameState.achievements_state()) > 0:
		atext += "  !"
	var ab := UiKit.button(atext, SceneRouter.goto_achievements, 96, "secondary")
	ab.add_theme_font_size_override("font_size", 34)
	grid.add_child(ab)
	var found := 0
	for k in GameState.inventory():
		if int(GameState.inventory()[k]) > 0:
			found += 1
	var cb := UiKit.button(tr("COLLECTION_TITLE") + "  %d/12" % found, SceneRouter.goto_collection, 96, "secondary")
	cb.add_theme_font_size_override("font_size", 34)
	grid.add_child(cb)
	AudioManager.play_music("town")
	# Bölüm sayısı arttıkça liste kaydırılır; açılışta oynanacak sıradaki bölüm görünür.
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var map := RouteMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(map)
	var next_index := mini(int(GameState.data.get("last_completed_level", 0)), GameState.level_count() - 1)
	map.build(GameState.level_count(), next_index)
	map.level_pressed.connect(_on_level_pressed)
	_scroll_to.call_deferred(map.node_control(next_index))


## Günün bulmacası düğmesi: seri ve bugün çözülüp çözülmediği.
func _daily_button() -> Button:
	var b: Button
	if not GameState.daily_unlocked():
		b = UiKit.button(tr("DAILY_LOCKED_SHORT") % DailyPuzzle.UNLOCK_AFTER, func() -> void: pass, 96)
		b.disabled = true
	else:
		var st := GameState.daily_state()
		var text := tr("DAILY_TITLE")
		if bool(st.get("done", false)):
			text += "  ✓"
		if int(st.get("streak", 0)) > 0:
			text += "  ·  " + tr("DAILY_STREAK_SHORT") % int(st["streak"])
		b = UiKit.button(text, GameState.start_daily, 96, "gold")
	b.add_theme_font_size_override("font_size", 34)
	return b


## Açılışta oynanacak bölüm ekranın ortasına gelsin.
func _scroll_to(node: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(node):
		scroll.scroll_vertical = int(node.position.y + node.size.y / 2.0 - scroll.size.y / 2.0)


func _on_level_pressed(i: int) -> void:
	# Liste kaydırılırken parmağın kalktığı buton bölüm açmaz.
	if not _dragged:
		SceneRouter.goto_level(i)


## Parmakla liste kaydırma. Butonlar basmayı yakaladığı için ScrollContainer kendi
## sürüklemesini her cihazda başlatamıyor; kaydırmayı burada kendimiz yapıyoruz.
## Dokunuşlar fare olayına çevrildiğinden (emulate_mouse_from_touch) yalnız fare olayları dinlenir.
func _input(event: InputEvent) -> void:
	if scroll == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = scroll.make_input_local(event).position
		if event.pressed:
			_dragged = false
			_drag_y = event.position.y if Rect2(Vector2.ZERO, scroll.size).has_point(local) else -1.0
			_press_scroll = scroll.scroll_vertical
		else:
			_drag_y = -1.0
	elif event is InputEventMouseMotion and _drag_y >= 0.0:
		var dy: float = event.position.y - _drag_y
		if not _dragged and absf(dy) > DRAG_THRESHOLD:
			_dragged = true
		if _dragged:
			scroll.scroll_vertical = _press_scroll - int(dy)


func _on_title_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec()
		_title_taps.append(now)
		while not _title_taps.is_empty() and now - _title_taps[0] > REPORT_TAP_WINDOW_MS:
			_title_taps.pop_front()
		if _title_taps.size() >= REPORT_TAPS:
			_title_taps.clear()
			SceneRouter.goto_test_report()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
