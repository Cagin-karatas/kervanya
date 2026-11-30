extends Control
## Günlük görevler ekranı: bugünün 3 görevi, ilerleme çubuğu ve ödül alma.

var _rows: Array = []
var _wallet: Label


func _ready() -> void:
	var box := UiKit.build_screen(self, 24)
	box.add_child(UiKit.header(tr("QUESTS_TITLE"), tr("MENU"), SceneRouter.goto_menu))
	box.add_child(UiKit.label(tr("QUESTS_HELP"), 32, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	_wallet = UiKit.label("", 40, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(_wallet)
	var st := GameState.quests()
	SaveManager.save_data(GameState.data)
	for i in range(st["quests"].size()):
		box.add_child(_row(i))
	_refresh()


func _row(i: int) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.card_style("dark", 22))
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 18)
	panel.add_child(outer)
	var ic := UiKit.icon("ui/ic_quests.png", 96)
	if ic != null:
		outer.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	outer.add_child(v)
	var text := UiKit.label("", 40, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(text)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 30
	bar.show_percentage = false
	UiKit.style_bar(bar)
	v.add_child(bar)
	var h := HBoxContainer.new()
	var count := UiKit.label("", 34, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(count)
	var btn := UiKit.button("", _on_claim.bind(i), 100, "gold")
	btn.size_flags_horizontal = Control.SIZE_FILL
	btn.custom_minimum_size.x = 340
	h.add_child(btn)
	v.add_child(h)
	_rows.append({"text": text, "bar": bar, "count": count, "button": btn})
	return panel


func _refresh() -> void:
	var st := GameState.quests()
	for i in range(_rows.size()):
		var q: Dictionary = st["quests"][i]
		var r: Dictionary = _rows[i]
		r["text"].text = tr("Q_" + str(q["type"]).to_upper()) % int(q["target"])
		r["bar"].max_value = int(q["target"])
		r["bar"].value = int(q["progress"])
		r["count"].text = "%d / %d" % [int(q["progress"]), int(q["target"])]
		var btn: Button = r["button"]
		if bool(q["claimed"]):
			btn.text = tr("QUEST_CLAIMED")
			btn.disabled = true
		else:
			btn.text = tr("QUEST_CLAIM") % int(q["reward"])
			btn.disabled = not DailyQuests.is_complete(q)
	var cur: Dictionary = GameState.data.get("currencies", {})
	_wallet.text = tr("GOLD_SHORT") % int(cur.get("gold", 0))


func _on_claim(i: int) -> void:
	if GameState.claim_quest(i) > 0:
		AudioManager.play_sfx("journey_coin")
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
