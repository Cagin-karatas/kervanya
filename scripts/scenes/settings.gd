extends Control
## Ayarlar (plan §12): müzik, efekt ve titreşim ayrı kapatılır; dil seçimi (Türkçe / İngilizce / sistem).

const LANGS := [["", "LANG_SYSTEM"], ["tr", "LANG_TR"], ["en", "LANG_EN"]]

var _toggles: Dictionary = {}
var name_edit: LineEdit
var online_status: Label
var _lang_buttons: Dictionary = {}


func _ready() -> void:
	var box := UiKit.build_screen(self, 24)
	box.add_child(UiKit.header(tr("SETTINGS"), tr("MENU"), SceneRouter.goto_menu))
	# Büyük yazıda taşmasın diye içerik kaydırılabilir
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	scroll.add_child(body)

	# Kart grupları: Ses, Erişilebilirlik, Dil
	for group_def in [["SEC_SOUND", ["music", "sfx", "vibration"]], ["SEC_ACCESS", ["colorblind", "large_text", "reduce_motion"]]]:
		body.add_child(UiKit.section(tr(group_def[0])))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.card_style("dark", 22))
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 10)
		card.add_child(rows)
		for key in group_def[1]:
			var row := HBoxContainer.new()
			var l := UiKit.label(tr(key.to_upper()), 40, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			# Telefonda kolay dokunulsun diye büyük Açık/Kapalı düğmesi (varsayılan anahtar çok küçük).
			var cb := UiKit.button("", func() -> void: pass, 92)
			cb.toggle_mode = true
			cb.size_flags_horizontal = Control.SIZE_FILL
			cb.custom_minimum_size.x = 230
			cb.button_pressed = AudioManager.is_enabled(key) if key in ["music", "sfx", "vibration"] else UiKit.setting(key)
			_style_toggle(cb)
			cb.toggled.connect(_on_toggled.bind(key))
			row.add_child(cb)
			rows.add_child(row)
			_toggles[key] = cb
		body.add_child(card)

	# Çevrim içi: sıralamadaki ad, bulut yedeği, şimdi yedekle
	body.add_child(UiKit.section(tr("SEC_ONLINE")))
	var oc := PanelContainer.new()
	oc.add_theme_stylebox_override("panel", UiKit.card_style("dark", 22))
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 10)
	oc.add_child(ov)
	var name_row := HBoxContainer.new()
	var nl := UiKit.label(tr("PLAYER_NAME"), 36, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(nl)
	name_edit = LineEdit.new()
	name_edit.text = OnlineService.player_name()
	name_edit.max_length = OnlineLogic.NAME_MAX
	name_edit.custom_minimum_size = Vector2(380, 88)
	name_edit.add_theme_font_size_override("font_size", 36)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color("#fff8ea")
	nsb.set_corner_radius_all(18)
	nsb.set_content_margin_all(12)
	name_edit.add_theme_stylebox_override("normal", nsb)
	name_edit.add_theme_stylebox_override("focus", nsb)
	name_edit.add_theme_color_override("font_color", UiKit.INK)
	name_edit.text_submitted.connect(func(_t: String) -> void: _save_name())
	name_edit.focus_exited.connect(_save_name)
	name_row.add_child(name_edit)
	ov.add_child(name_row)
	var crow := HBoxContainer.new()
	var cl := UiKit.label(tr("CLOUD_SAVE"), 36, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(cl)
	var cloud := UiKit.button("", func() -> void: pass, 92)
	cloud.toggle_mode = true
	cloud.size_flags_horizontal = Control.SIZE_FILL
	cloud.custom_minimum_size.x = 230
	cloud.button_pressed = bool(GameState.data["settings"].get("cloud_save", true))
	_style_toggle(cloud)
	cloud.toggled.connect(_on_toggled.bind("cloud_save"))
	_toggles["cloud_save"] = cloud
	crow.add_child(cloud)
	ov.add_child(crow)
	var backup := UiKit.button(tr("CLOUD_BACKUP_NOW"), _backup_now, 96, "secondary")
	ov.add_child(backup)
	online_status = UiKit.label(OnlineService.last_status, 28, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	ov.add_child(online_status)
	if not OnlineService.available():
		backup.disabled = true
		online_status.text = tr("ONLINE_OFFLINE")
	body.add_child(oc)

	body.add_child(UiKit.section(tr("LANGUAGE")))
	var langs := HBoxContainer.new()
	langs.add_theme_constant_override("separation", 12)
	var group := ButtonGroup.new()
	var current := str(GameState.data["settings"].get("language", ""))
	for l in LANGS:
		var b := UiKit.button(tr(l[1]), _on_language.bind(l[0]), 104, "gold" if l[0] == current else "secondary")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = l[0] == current
		langs.add_child(b)
		_lang_buttons[l[0]] = b
	body.add_child(langs)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 20
	body.add_child(spacer)
	body.add_child(UiKit.button(tr("PRIVACY_TITLE"), SceneRouter.goto_privacy, 104, "secondary"))
	var tips := UiKit.button(tr("TIPS_RESET"), func() -> void: pass, 104, "secondary")
	tips.name = "TipsReset"
	tips.pressed.connect(func() -> void:
		GameState.data["tips_seen"] = {}
		SaveManager.save_data(GameState.data)
		tips.text = tr("TIPS_RESET_DONE"))
	body.add_child(tips)


## Açık: altın düğme "Açık"; kapalı: gri düğme "Kapalı". Basılı görünüm yerine tür değişir.
func _style_toggle(b: Button) -> void:
	b.text = tr("ON") if b.button_pressed else tr("OFF")
	UiKit.style_button(b, "gold" if b.button_pressed else "disabled_look")
	# Basılı (toggle) hâlde de normal görünüm kullanılsın
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("normal"))
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("normal"))


func _on_toggled(on: bool, key: String) -> void:
	_style_toggle(_toggles[key])
	GameState.set_setting(key, on)
	if key == "vibration" and on:
		AudioManager.vibrate(60)
	if key == "large_text":
		SceneRouter.goto_settings()   # yazı boyutu ekran yeniden kurulunca uygulanır


func _save_name() -> void:
	var n := OnlineLogic.clean_name(name_edit.text)
	name_edit.text = n
	GameState.set_setting("player_name", n)


func _backup_now() -> void:
	online_status.text = tr("ONLINE_LOADING")
	var ok: bool = await OnlineService.push_save(true)
	if is_instance_valid(online_status):
		online_status.text = tr("ONLINE_SAVED") if ok else tr("ONLINE_OFFLINE")


func _on_language(code: String) -> void:
	GameState.set_setting("language", code)
	# Metinler sahne kurulurken çevrildiği için ekranı yeniden aç.
	SceneRouter.goto_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
