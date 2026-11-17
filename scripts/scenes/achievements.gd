extends Control
## Başarımlar ekranı: her başarım için ilerleme ve tamamlananların altın ödülü.

var _rows: Array = []


func _ready() -> void:
	GameState.check_achievements()
	var box := UiKit.build_screen(self, 18)
	var top := HBoxContainer.new()
	var title := UiKit.label(tr("ACHIEVEMENTS_TITLE"), 60, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var back := UiKit.button(tr("MENU"), SceneRouter.goto_menu, 100)
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 220
	top.add_child(back)
	box.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	for a in Achievements.LIST:
		list.add_child(_row(a))
	_refresh()


func _row(a: Dictionary) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.PANEL
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	panel.add_child(h)
	var star := UiKit.icon("ui/star_full.png", 80)
	if star != null:
		h.add_child(star)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var id := str(a["id"]).to_upper()
	v.add_child(UiKit.label(tr("ACH_" + id), 38, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(UiKit.label(tr("ACH_" + id + "_DESC") % int(a["target"]), 28, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 22
	bar.show_percentage = false
	bar.max_value = int(a["target"])
	v.add_child(bar)
	var btn := UiKit.button("", _on_claim.bind(a["id"]), 90)
	btn.size_flags_horizontal = Control.SIZE_FILL
	btn.custom_minimum_size.x = 240
	btn.add_theme_font_size_override("font_size", 32)
	h.add_child(btn)
	_rows.append({"a": a, "bar": bar, "button": btn, "star": star})
	return panel


func _refresh() -> void:
	var st := GameState.achievements_state()
	for r in _rows:
		var a: Dictionary = r["a"]
		r["bar"].value = Achievements.progress(GameState.stats(), a)
		var state: String = st.get(a["id"], "")
		var btn: Button = r["button"]
		if state == "claimed":
			btn.text = tr("QUEST_CLAIMED")
			btn.disabled = true
		elif state == "done":
			btn.text = tr("QUEST_CLAIM") % int(a["reward"])
			btn.disabled = false
		else:
			btn.text = "%d / %d" % [Achievements.progress(GameState.stats(), a), int(a["target"])]
			btn.disabled = true
		if r["star"] != null:
			r["star"].modulate = Color.WHITE if state != "" else Color(0.35, 0.33, 0.3)


func _on_claim(id: String) -> void:
	if GameState.claim_achievement(id) > 0:
		AudioManager.play_sfx("journey_coin")
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
