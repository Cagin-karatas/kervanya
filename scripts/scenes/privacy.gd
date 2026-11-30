extends Control
## Gizlilik ve izin (plan §11). İlk açılışta seçim ister; ayarlardan tekrar açılınca
## yalnız bilgi gösterir ve seçimi değiştirmeye izin verir.
## Seçim kayıtta: privacy_choices = {"analytics": bool, "version": int, "time": unix}

const POLICY_VERSION := 1


func _ready() -> void:
	var first_time := not GameState.privacy_decided()
	var box := UiKit.build_screen(self, 26, "menu")
	var logo := UiKit.icon("ui/logo.png", 170)
	if logo != null and first_time:
		box.add_child(logo)
	box.add_child(UiKit.label(tr("PRIVACY_TITLE"), 60, UiKit.ACCENT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
