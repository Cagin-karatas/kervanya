extends Control
## Gizlilik ve izin (plan §11). İlk açılışta seçim ister; ayarlardan tekrar açılınca
## yalnız bilgi gösterir ve seçimi değiştirmeye izin verir.
## Seçim kayıtta: privacy_choices = {"analytics": bool, "version": int, "time": unix}

const POLICY_VERSION := 1


func _ready() -> void:
	var first_time := not GameState.privacy_decided()
	var box := UiKit.build_screen(self, 26, "menu")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if first_time:
		# İlk açılış: önce oyunun kendisi (logo, ad, tek cümle), gizlilik kısa bir kartta.
		var top := Control.new()
		top.custom_minimum_size.y = 40
		box.add_child(top)
		var logo := UiKit.icon("ui/logo.png", 300)
		if logo != null:
			logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			box.add_child(logo)
		var name_l := UiKit.label("KERVANYA", 110, Color("#ffd36e"))
		name_l.add_theme_color_override("font_outline_color", Color(0.3, 0.12, 0.05))
		name_l.add_theme_constant_override("outline_size", 22)
		box.add_child(name_l)
		box.add_child(UiKit.label(tr("WELCOME_PITCH"), 40, Color("#fff1cf")))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(spacer)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiKit.card_style("paper", 28))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 12)
		card.add_child(cv)
		cv.add_child(UiKit.label(tr("PRIVACY_TITLE"), 40, Color("#b04a28"), HORIZONTAL_ALIGNMENT_LEFT))
		cv.add_child(UiKit.label(tr("PRIVACY_SHORT"), 30, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT))
		var full := UiKit.label(tr("PRIVACY_BODY"), 28, UiKit.INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		full.visible = false
		var more := LinkButton.new()
		more.text = tr("PRIVACY_DETAILS")
		more.add_theme_font_size_override("font_size", 30)
		more.add_theme_color_override("font_color", Color("#2f7a52"))
		more.pressed.connect(func() -> void: full.visible = not full.visible)
		cv.add_child(more)
		cv.add_child(full)
		box.add_child(card)
	else:
		box.add_child(UiKit.label(tr("PRIVACY_TITLE"), 60, UiKit.ACCENT))
		box.add_child(scroll)
		var text := UiKit.label(tr("PRIVACY_BODY"), 34, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(text)
	if first_time:
		box.add_child(UiKit.button(tr("PRIVACY_ACCEPT"), _choose.bind(true), 130))
		box.add_child(UiKit.button(tr("PRIVACY_ESSENTIAL"), _choose.bind(false), 110, "secondary"))
	else:
		var on := GameState.analytics_allowed()
		box.add_child(UiKit.label(tr("PRIVACY_CURRENT") % (tr("ON") if on else tr("OFF")), 34, UiKit.MUTED))
		box.add_child(UiKit.button(tr("PRIVACY_TURN_OFF") if on else tr("PRIVACY_TURN_ON"), _choose.bind(not on), 110))
		box.add_child(UiKit.button(tr("SETTINGS"), SceneRouter.goto_settings, 110))


func _choose(analytics: bool) -> void:
	var first_time := not GameState.privacy_decided()
	GameState.set_privacy(analytics, POLICY_VERSION)
	if first_time:
		SceneRouter.goto_menu()
	else:
		SceneRouter.goto_privacy()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and GameState.privacy_decided():
		SceneRouter.goto_settings()
