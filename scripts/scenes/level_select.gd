extends Control
## Prototip bölüm seçimi (ileride RegionMap sahnesiyle değişecek).


const REPORT_TAPS := 5
const REPORT_TAP_WINDOW_MS := 3000

var _title_taps: Array[int] = []
var scroll: ScrollContainer
const DRAG_THRESHOLD := 24.0
var _drag_y := -1.0
var _press_scroll := 0
var _dragged := false


func _ready() -> void:
	var box := UiKit.build_screen(self, 32)
	var logo_tex := Art.tex("ui/logo.png")
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(0, 220)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(logo)
	var title := UiKit.label("KERVANYA", 88, UiKit.ACCENT)
	# Gizli test raporu girişi: başlığa 3 saniye içinde 5 kez dokun.
	if ProjectSettings.get_setting("kervanya/test_tools", false):
		title.mouse_filter = Control.MOUSE_FILTER_STOP
		title.gui_input.connect(_on_title_input)
	box.add_child(title)
	# Sürüm numarası: telefonda/web'de hangi sürümün açık olduğunu görmek için.
	var version := str(ProjectSettings.get_setting("application/config/version", "0"))
	box.add_child(UiKit.label("%s · v%s" % [tr("MENU_SUBTITLE"), version], 36, UiKit.MUTED))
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
	AudioManager.play_music("town")
	# Bölüm sayısı arttıkça liste kaydırılır; açılışta oynanacak sıradaki bölüm görünür.
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var focus: Control = null
	var next_index := mini(int(GameState.data.get("last_completed_level", 0)), GameState.level_count() - 1)
	for i in range(GameState.level_count()):
		var tile := _level_tile(i)
		grid.add_child(tile)
		if i == next_index:
			focus = tile
	if focus != null:
		_scroll_to.call_deferred(focus)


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
