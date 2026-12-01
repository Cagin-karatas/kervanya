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
		if not r.get("contracts", []).is_empty():
			var clist := Contracts.for_level(GameState.levels[idx], idx)
			for cid in r["contracts"]:
				for c in clist:
					if c["id"] == cid:
						var raw := tr(Contracts.text_key(c))
						lines.append(tr("RESULT_CONTRACT") % (raw % int(c["param"]) if raw.contains("%") else raw))
		if int(r.get("arrived_region", -1)) >= 0:
			lines.append(tr("RESULT_ARRIVED") % tr(Regions.LIST[int(r["arrived_region"])]["key"]))
		for g in r.get("cargo_found", []):
			lines.append(tr("RESULT_CARGO_FOUND") % tr("GOOD_" + str(g).to_upper()))
		for g in r.get("cargo_lost", []):
			lines.append(tr("RESULT_CARGO_LOST") % tr("GOOD_" + str(g).to_upper()))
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
	# Çevrim içi satırı: günlük sıralama ya da yarış sonucu (ağ yanıtı gelince güncellenir)
	var in_race: bool = won and not daily and not GameState.race.is_empty() \
			and int(GameState.race.get("level_index", -1)) == idx
	if won and OnlineService.available() and (daily or in_race):
		_online_label = UiKit.label(tr("ONLINE_LOADING"), 32, Color("#2f7a52"))
		cbox.add_child(_online_label)
		if daily:
			_submit_daily(int(r.get("moves_used", 0)))
		else:
			_submit_race(int(r.get("moves_used", 0)), int(r.get("stars", 0)))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 20
	box.add_child(spacer)
	if daily:
		if won:
			box.add_child(UiKit.label(tr("DAILY_STREAK") % int(r.get("streak", 1)), 44, UiKit.ACCENT))
			if OnlineService.available():
				box.add_child(UiKit.button(tr("LEADERBOARD_TITLE"), SceneRouter.goto_leaderboard, 116, "gold"))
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
		var town_row := HBoxContainer.new()
		town_row.add_theme_constant_override("separation", 14)
		town_row.add_child(UiKit.button(town_text, SceneRouter.goto_town, 130, "gold"))
		if TownModel.level_of(GameState.data, "pazar") > 0:
			town_row.add_child(UiKit.button(tr("MARKET_TITLE"), SceneRouter.goto_market, 130, "gold"))
		box.add_child(town_row)
		if OnlineService.available() and not in_race:
			_challenge_btn = UiKit.button(tr("RACE_CHALLENGE"), _on_challenge.bind(idx, int(r.get("moves_used", 0)),
					int(r.get("stars", 0))), 116, "secondary")
			box.add_child(_challenge_btn)
	box.add_child(UiKit.button(tr("RETRY"), SceneRouter.goto_level.bind(idx), 120, "secondary"))
	box.add_child(UiKit.button(tr("MENU"), SceneRouter.goto_menu, 120, "secondary"))


var _online_label: Label
var _challenge_btn: Button


func _submit_daily(moves: int) -> void:
	var res: Dictionary = await OnlineService.submit_daily(GameState.today(), moves)
	if not is_instance_valid(_online_label):
		return
	_online_label.text = tr("DAILY_RANK") % [int(res["rank"]), int(res["total"])] if res.get("ok", false) \
			else tr("ONLINE_OFFLINE")


func _submit_race(moves: int, stars: int) -> void:
	var code := str(GameState.race["code"])
	await OnlineService.submit_race(code, moves, stars, [])
	var race: Dictionary = await OnlineService.get_race(code)
	if not is_instance_valid(_online_label):
		return
	if not race.get("ok", false):
		_online_label.text = tr("ONLINE_OFFLINE")
		return
	GameState.race = race
	var rank := OnlineLogic.race_rank(race["entries"], OnlineService.user_id())
	var lines := PackedStringArray([tr("RACE_RESULT") % [rank, race["entries"].size()]])
	for i in range(mini(3, race["entries"].size())):
		var e: Dictionary = race["entries"][i]
		lines.append("%d. %s · %s" % [i + 1, str(e["name"]), tr("MOVES_N") % int(e["moves"])])
	_online_label.text = "\n".join(lines)


## Bu bölüm için yarış açar, kodu gösterip panoya kopyalar.
func _on_challenge(idx: int, moves: int, stars: int) -> void:
	_challenge_btn.disabled = true
	_challenge_btn.text = tr("ONLINE_LOADING")
	var code: String = await OnlineService.create_race(idx, moves, stars, [])
	if not is_inside_tree():
		return
	if code.is_empty():
		_challenge_btn.text = tr("ONLINE_OFFLINE")
		_challenge_btn.disabled = false
		return
	_challenge_btn.text = tr("RACE_CODE_SHORT") % code
	DisplayServer.clipboard_set(tr("RACE_SHARE") % [idx + 1, moves, code])
	if not await UiKit.ask(self, tr("RACE_CREATED_TITLE"), tr("RACE_CREATED_BODY") % [code, idx + 1], tr("OK"), tr("MENU")):
		SceneRouter.goto_menu()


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
