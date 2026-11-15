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
	var settings := UiKit.button(tr("SETTINGS"), SceneRouter.goto_settings, 110)
	settings.size_flags_horizontal = Control.SIZE_FILL
	settings.custom_minimum_size.x = 260
	bar.add_child(settings)
	box.add_child(bar)
	if GameState.quests_enabled():
		var st := GameState.quests()
		var done := 0
		for q in st["quests"]:
			if DailyQuests.is_complete(q):
				done += 1
		var qtext := tr("QUESTS_TITLE") + "  %d/%d" % [done, st["quests"].size()]
		if DailyQuests.claimable(st) > 0:
			qtext += "  !"
		var qb := UiKit.button(qtext, SceneRouter.goto_quests, 100)
		qb.add_theme_font_size_override("font_size", 38)
		box.add_child(qb)
	AudioManager.play_music("town")
	# Bölüm sayısı arttıkça liste kaydırılır; açılışta oynanacak sıradaki bölüm görünür.
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 20)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var focus: Control = null
	var next_index := mini(int(GameState.data.get("last_completed_level", 0)), GameState.level_count() - 1)
	for region in Regions.visible(GameState.level_count()):
		list.add_child(_region_card(region))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 20)
		grid.add_theme_constant_override("v_separation", 20)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(grid)
		for i in range(int(region["from"]) - 1, int(region["to"])):
			var tile := _level_tile(i)
			grid.add_child(tile)
			if i == next_index:
				focus = tile
	if focus != null:
		_scroll_to.call_deferred(focus)


## Bölge başlığı: görsel, ad, toplanan yıldız ya da kilit bilgisi.
func _region_card(region: Dictionary) -> Control:
	var first := int(region["from"]) - 1
	var unlocked := GameState.is_unlocked(first)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#3a332d") if unlocked else Color("#2f2925")
	sb.set_corner_radius_all(24)
	sb.border_color = UiKit.ACCENT.darkened(0.3) if unlocked else Color("#4a423a")
	sb.set_border_width_all(3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	var art := UiKit.icon(region["art"], 110)
	if art != null:
		art.modulate = Color.WHITE if unlocked else Color(0.4, 0.38, 0.36)
		row.add_child(art)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var name_label := UiKit.label(tr(region["key"]), 46, UiKit.ACCENT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(name_label)
	var stars := 0
	for i in range(first, int(region["to"])):
		stars += GameState.stars_for_level(i)
	var total := (int(region["to"]) - first) * 3
	var info := tr("REGION_STARS") % [stars, total, int(region["from"]), int(region["to"])] if unlocked \
			else tr("REGION_LOCKED") % first
	col.add_child(UiKit.label(info, 30, UiKit.TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	return panel


func _scroll_to(tile: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(tile):
		scroll.ensure_control_visible(tile)


func _level_tile(i: int) -> Control:
	var unlocked := GameState.is_unlocked(i)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := UiKit.button(str(i + 1), _on_level_pressed.bind(i), 170)
	b.disabled = not unlocked
	if not unlocked:
		b.modulate.a = 0.35  # kilitli bölümler açıkça soluk görünsün
	v.add_child(b)
	var stars := StarRow.new(GameState.stars_for_level(i), 36.0)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stars.visible = unlocked
	v.add_child(stars)
	return v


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
