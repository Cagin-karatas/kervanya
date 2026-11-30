extends Control
## Basit sonuç ekranı: kazanma/kaybetme, yıldız, hamle ve sonraki adım.


func _ready() -> void:
	var r := GameState.last_result
	var idx: int = r.get("level_index", 0)
	var won: bool = r.get("won", false)
	var box := UiKit.build_screen(self, 22, "menu")
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# Sonuç kartı: parşömen üstünde kurdele başlık, yıldızlar, kazanç; butonlar kartın altında.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style("paper", 36))
	box.add_child(card)
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 22)
	card.add_child(cbox)
	var daily: bool = r.get("daily", false)
	cbox.add_child(UiKit.label(tr("DAILY_TITLE") if daily else tr("LEVEL_N") % (idx + 1), 44, UiKit.INK_MUTED))
	cbox.add_child(UiKit.ribbon(tr("WIN_TITLE") if won else tr("FAIL_TITLE"), won))
	if won:
		_play_stars(int(r.get("stars", 0)))
		var stars := StarRow.new(r.get("stars", 0), 110.0)
		stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stars.reveal = 0.0
		cbox.add_child(stars)
		var n := int(r.get("stars", 0))
		var tw := create_tween()
		tw.tween_interval(0.2)
		for i in range(n):
			tw.tween_property(stars, "reveal", float(i + 1), 0.22)
			tw.tween_interval(0.0)
	cbox.add_child(UiKit.label(tr("MOVES_USED") % r.get("moves_used", 0), 40, UiKit.INK_MUTED))
	if won:
		var gold: int = int(r.get("gold_puzzle", 0))
		var lines := PackedStringArray([tr("GOLD_PUZZLE") % gold])
		if int(r.get("gold_bonus_pct", 0)) > 0:
			lines.append(tr("GOLD_BONUS") % int(r["gold_bonus_pct"]))
		var j: Dictionary = r.get("journey", {})
		if not j.is_empty():
			gold += int(j.get("gold", 0))
			lines.append(tr("GOLD_JOURNEY") % [int(j.get("gold", 0)), int(j.get("bonuses", 0)), int(j.get("hits", 0))])
			if int(j.get("trade_goods", 0)) > 0:
				lines.append(tr("TRADE_GOODS") % int(j.get("trade_goods", 0)))
		for it in r.get("items", []):
			lines.append(tr("RESULT_ITEM") % tr("ITEM_" + str(it["item"]).to_upper()))
			if not str(it["set_complete"]).is_empty():
				lines.append(tr("RESULT_SET") % [tr("SET_" + str(it["set_complete"]).to_upper()), Collection.SET_BONUS])
		for id in r.get("achievements", []):
			lines.append(tr("RESULT_ACHIEVEMENT") % tr("ACH_" + str(id).to_upper()))
		lines.append(tr("GOLD_TOTAL") % int(GameState.data["currencies"].get("gold", 0)))
		# Kazanılan altın büyük yazıyla sayarak artar.
		var gain_row := HBoxContainer.new()
		gain_row.alignment = BoxContainer.ALIGNMENT_CENTER
		gain_row.add_theme_constant_override("separation", 16)
		var gicon := UiKit.icon("ui/gold.png", 90)
		if gicon != null:
			gain_row.add_child(gicon)
		var gain := UiKit.label("+0", 84, Color("#b0701a"))
		gain.autowrap_mode = TextServer.AUTOWRAP_OFF
		gain_row.add_child(gain)
		cbox.add_child(gain_row)
		var count_tw := create_tween()
		count_tw.tween_interval(0.3 + 0.24 * int(r.get("stars", 0)))
		count_tw.tween_method(func(v: float) -> void: gain.text = "+%d" % int(round(v)), 0.0, float(gold), 0.7)
		var gold_label := UiKit.label("\n".join(lines), 32, UiKit.INK)
		cbox.add_child(gold_label)
		# Reklamla yolculuk altınını ikiye katlama (sonuç başına bir kez)
		var jg := int(j.get("gold", 0))
		if jg > 0 and not r.get("doubled", false) and AdsService.can_offer("journey_double"):
			AnalyticsService.track("ad_offer", {"placement": "journey_double", "level_number": idx + 1})
			_double_gold = jg
			_double_btn = UiKit.button(tr("AD_DOUBLE") % jg, _on_double, 120, "gold")
			_gold_label = gold_label
			_lines = lines
			var dbl := _double_btn
			if Art.tex("ui/ad.png") != null:
				dbl.icon = Art.tex("ui/ad.png")
				dbl.expand_icon = true
			cbox.add_child(dbl)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 20
	box.add_child(spacer)
	if daily:
		if won:
			box.add_child(UiKit.label(tr("DAILY_STREAK") % int(r.get("streak", 1)), 44, UiKit.ACCENT))
		else:
			box.add_child(UiKit.button(tr("RETRY"), GameState.start_daily, 140))
		box.add_child(UiKit.button(tr("MENU"), SceneRouter.goto_menu, 120, "secondary"))
		return
	if won:
		if idx + 1 < GameState.level_count():
			box.add_child(UiKit.button(tr("NEXT"), SceneRouter.goto_level.bind(idx + 1), 140))
		else:
			box.add_child(UiKit.label(tr("ALL_DONE"), 52, UiKit.ACCENT))
	if won:
		var town_text := tr("TOWN") + ("  !" if TownModel.any_upgrade_available(GameState.data) else "")
		box.add_child(UiKit.button(town_text, SceneRouter.goto_town, 130, "gold"))
	box.add_child(UiKit.button(tr("RETRY"), SceneRouter.goto_level.bind(idx), 120, "secondary"))
	box.add_child(UiKit.button(tr("MENU"), SceneRouter.goto_menu, 120, "secondary"))


var _double_btn: Button
var _double_gold := 0
var _gold_label: Label
var _lines := PackedStringArray()


func _on_double() -> void:
	_double_btn.disabled = true
	if await AdsService.show_rewarded("journey_double"):
		GameState.add_gold(_double_gold)
		GameState.last_result["doubled"] = true
		_double_btn.visible = false
		_lines[_lines.size() - 1] = tr("GOLD_TOTAL") % int(GameState.data["currencies"].get("gold", 0))
		_lines.insert(_lines.size() - 1, tr("AD_DOUBLED") % _double_gold)
		_gold_label.text = "\n".join(_lines)
	else:
		_double_btn.disabled = false


func _play_stars(n: int) -> void:
	for i in range(n):
		get_tree().create_timer(0.25 + i * 0.22).timeout.connect(AudioManager.play_sfx.bind("star_%d" % (i + 1)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
