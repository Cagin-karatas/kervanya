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
	var box := UiKit.build_screen(self, 18, "menu")
	# Üst şerit: logo + ad + sürüm solda, para hapları sağda
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var logo := UiKit.icon("ui/logo.png", 120)
	if logo != null:
		head.add_child(logo)
	var head_text := VBoxContainer.new()
	head_text.alignment = BoxContainer.ALIGNMENT_CENTER
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_text)
	var title := UiKit.label("KERVANYA", 66, Color("#ffd36e"), HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_outline_color", Color(0.3, 0.12, 0.05))
	title.add_theme_constant_override("outline_size", 16)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_y", 6)
	# Gizli test raporu girişi: başlığa 3 saniye içinde 5 kez dokun.
	if ProjectSettings.get_setting("kervanya/test_tools", false):
		title.mouse_filter = Control.MOUSE_FILTER_STOP
		title.gui_input.connect(_on_title_input)
	head_text.add_child(title)
	# Sürüm numarası: telefonda/web'de hangi sürümün açık olduğunu görmek için.
	var version := str(ProjectSettings.get_setting("application/config/version", "0"))
	var sub := UiKit.label("%s · v%s" % [tr("MENU_SUBTITLE"), version], 28, Color("#e9d8b8"), HORIZONTAL_ALIGNMENT_LEFT)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	head_text.add_child(sub)
	var cur: Dictionary = GameState.data.get("currencies", {})
	var pills := VBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_child(UiKit.pill("ui/gold.png", str(int(cur.get("gold", 0))), 36))
	var lc := int(GameState.data.get("last_completed_level", 0))
	if int(cur.get("trade_goods", 0)) > 0 or TownModel.level_of(GameState.data, "pazar") > 0:
		pills.add_child(UiKit.pill("ui/goods.png", str(int(cur.get("trade_goods", 0))), 36))
	if GameState.seals() > 0 or lc >= Contracts.FIRST_LEVEL:
		pills.add_child(UiKit.pill("ui/seal.png", str(GameState.seals()), 36))
	head.add_child(pills)
	# Ayarlar: başlıkta dişli düğme
	var gear := Button.new()
	gear.name = "SettingsButton"
	gear.tooltip_text = tr("SETTINGS")
	gear.icon = Art.tex("ui/ic_gear.png")
	gear.expand_icon = true
	gear.custom_minimum_size = Vector2(110, 110)
	gear.flat = true
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		gear.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	gear.pressed.connect(UiKit._tap_sound)
	gear.pressed.connect(SceneRouter.goto_settings)
	head.add_child(gear)
	box.add_child(head)
	# Kısayollar: 3x2 ikonlu kare düğmeler
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	GameState.tick_production()
	var produced := false
	for b in Production.PRODUCERS:
		produced = produced or Production.ready(GameState.data, b, GameState.now_unix()) > 0
	var town_text := tr("TOWN") + ("  !" if TownModel.any_upgrade_available(GameState.data) or produced else "")
	grid.add_child(UiKit.tile(town_text, "ui/ic_town.png", SceneRouter.goto_town, "primary"))
	if GameState.quests_enabled():
		var st := GameState.quests()
		var done := 0
		for q in st["quests"]:
			if DailyQuests.is_complete(q):
				done += 1
		var qtext := tr("QUESTS_TITLE") + "  %d/%d" % [done, st["quests"].size()]
		if DailyQuests.claimable(st) > 0:
			qtext += "  !"
		grid.add_child(UiKit.tile(qtext, "ui/ic_quests.png", SceneRouter.goto_quests))
	grid.add_child(_daily_button())
	GameState.check_achievements()
	var atext := tr("ACHIEVEMENTS_TITLE")
	if Achievements.claimable(GameState.achievements_state()) > 0:
		atext += "  !"
	# Yeni oyuncuyu boğmamak için kısayollar ilerledikçe açılır; ilk görünüşte "YENİ" rozeti.
	if lc >= 1:
		grid.add_child(_feature(UiKit.tile(atext, "ui/ic_trophy.png", SceneRouter.goto_achievements), "achievements"))
	var found := 0
	for k in GameState.inventory():
		if int(GameState.inventory()[k]) > 0:
			found += 1
	if lc >= 3 or found > 0:
		grid.add_child(_feature(UiKit.tile(tr("COLLECTION_TITLE") + "  %d/12" % found, "ui/ic_chest.png", SceneRouter.goto_collection), "collection"))
	if lc >= 5:
		grid.add_child(_feature(UiKit.tile(tr("RACE_TITLE"), "ui/ic_race.png", SceneRouter.goto_race), "race"))
	for c in grid.get_children():
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	# Büyük "Oyna" düğmesi: sıradaki bölümü açar
	var play := UiKit.button(tr("PLAY_LEVEL") % (next_index + 1), SceneRouter.goto_level.bind(next_index), 140, "primary")
	play.icon = Art.tex("ui/ic_play.png")
	play.expand_icon = true
	play.add_theme_constant_override("icon_max_width", 56)
	play.add_theme_font_size_override("font_size", int(54 * UiKit.text_scale()))
	box.add_child(play)


## Kısayol ilk kez görünüyorsa sağ üst köşesine "YENİ" rozeti koyar (bir kez).
func _feature(b: Button, key: String) -> Button:
	if typeof(GameState.data.get("features_seen")) != TYPE_DICTIONARY:
		GameState.data["features_seen"] = {}
	if not GameState.data["features_seen"].has(key):
		GameState.data["features_seen"][key] = true
		SaveManager.save_data(GameState.data)
		var badge := UiKit.label(tr("NEW_BADGE"), 24, Color.WHITE)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#c8453a")
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		badge.add_theme_stylebox_override("normal", sb)
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.position = Vector2(-10, -6)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		b.resized.connect(func() -> void: badge.position = Vector2(b.size.x - badge.size.x - 8, -8))
	return b


## Günün bulmacası düğmesi: seri ve bugün çözülüp çözülmediği.
func _daily_button() -> Button:
	var b: Button
	if not GameState.daily_unlocked():
		b = UiKit.tile(tr("DAILY_LOCKED_SHORT") % DailyPuzzle.UNLOCK_AFTER, "ui/ic_lock.png", func() -> void: pass)
		b.disabled = true
	else:
		var st := GameState.daily_state()
		var text := tr("DAILY_TITLE")
		if bool(st.get("done", false)):
			text += "  ✓"
		if int(st.get("streak", 0)) > 0:
			text += "  ·  " + tr("DAILY_STREAK_SHORT") % int(st["streak"])
		b = UiKit.tile(text, "ui/ic_daily.png", GameState.start_daily, "gold")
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
