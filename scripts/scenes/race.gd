extends Control
## Arkadaşla yarış: kodu gir, aynı bölümü oyna, az hamle yapan kazanır.
## Yarışı başlatmak için sonuç ekranındaki "Arkadaşına meydan oku" düğmesi kullanılır.

var code_edit: LineEdit
var status: Label
var join_button: Button


func _ready() -> void:
	var box := UiKit.build_screen(self, 20)
	box.add_child(UiKit.header(tr("RACE_TITLE"), tr("MENU"), SceneRouter.goto_menu))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style("paper", 36))
	box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	card.add_child(v)
	v.add_child(UiKit.label(tr("RACE_HELP"), 34, UiKit.INK))
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "ABC123"
	code_edit.max_length = 8
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.custom_minimum_size.y = 120
	code_edit.add_theme_font_size_override("font_size", 64)
	code_edit.add_theme_color_override("font_color", UiKit.INK)
	code_edit.add_theme_color_override("font_placeholder_color", Color(0.48, 0.35, 0.25, 0.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fff8ea")
	sb.border_color = Color("#c8653a")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(20)
	code_edit.add_theme_stylebox_override("normal", sb)
	code_edit.add_theme_stylebox_override("focus", sb)
	code_edit.text_submitted.connect(func(_t: String) -> void: _join())
	v.add_child(code_edit)
	join_button = UiKit.button(tr("RACE_JOIN"), _join, 120, "primary")
	v.add_child(join_button)
	status = UiKit.label("", 32, UiKit.INK_MUTED)
	v.add_child(status)
	if not OnlineService.available():
		status.text = tr("ONLINE_OFFLINE")
		join_button.disabled = true


func _join() -> void:
	var code := OnlineLogic.normalize_code(code_edit.text)
	if code.is_empty():
		status.text = tr("RACE_BAD_CODE")
		return
	join_button.disabled = true
	status.text = tr("ONLINE_LOADING")
	var race: Dictionary = await OnlineService.get_race(code)
	if not is_inside_tree():
		return
	join_button.disabled = false
	if not race.get("ok", false):
		status.text = tr("RACE_NOT_FOUND")
		return
	var idx := int(race["level_index"])
	if idx >= GameState.level_count():
		status.text = tr("RACE_NOT_FOUND")
		return
	GameState.race = race
	SceneRouter.goto_level(idx)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
