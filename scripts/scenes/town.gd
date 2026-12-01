extends Control
## Kasaba ekranı (plan §4.3): binalar meydanda durur; dokunulan binanın kartı altta açılır,
## altın ve ticaret malıyla kurulur / geliştirilir.

const NAME_KEYS := TownScene.NAME_KEYS

var scene: TownScene
var selected := ""
var upgrade_button: Button
var market_button: Button
var collect_button: Button
var _prod: Label
var _trade_row: HBoxContainer
var _trade_buttons: Dictionary = {}
var _gold_pill: PanelContainer
var _goods_pill: PanelContainer
var _town_label: Label
var _card_icon: BuildingIcon
var _name: Label
var _level: Label
var _effect: Label
var _next: Label
var _cost: Label
var _reason: Label


func _ready() -> void:
	AnalyticsService.track("town_opened", {"town_level": TownModel.town_level(GameState.data)})
	AudioManager.play_music("town")
	var box := UiKit.build_screen(self, 14, "town")
	box.add_child(UiKit.header(tr("TOWN"), tr("MENU"), SceneRouter.goto_menu))

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	_town_label = UiKit.label("", 34, Color("#fff1cf"), HORIZONTAL_ALIGNMENT_LEFT)
	_town_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_town_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	_town_label.add_theme_constant_override("outline_size", 10)
	bar.add_child(_town_label)
	_gold_pill = UiKit.pill("ui/gold.png", "", 34)
	bar.add_child(_gold_pill)
	_goods_pill = UiKit.pill("ui/goods.png", "", 34)
	bar.add_child(_goods_pill)
	box.add_child(bar)

	scene = TownScene.new()
	scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene.custom_minimum_size.y = 760
	box.add_child(scene)
	var ids: Array = []
	for b in TownModel.defs():
		ids.append(b["id"])
	scene.setup(ids)
	scene.building_pressed.connect(select)
	GameState.tick_production()

	box.add_child(_make_card())
	# İlk seçim: geliştirilebilir bir bina varsa o, yoksa kervansaray
	var first := "kervansaray"
	for id in ids:
		if TownModel.block_reason(GameState.data, id) == "":
			first = id
			break
	select(first)
	if GameState.tip_once("town"):
		await UiKit.tip(self, tr("TIP_TOWN_TITLE"), tr("TIP_TOWN_BODY"), "ui/ic_town.png")


func _make_card() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.card_style("paper", 26))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	_card_icon = BuildingIcon.new("kervansaray", 0)
	_card_icon.custom_minimum_size = Vector2(200, 200)
	row.add_child(_card_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	_name = UiKit.label("", 48, Color("#b04a28"), HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_name)
	_level = UiKit.label("", 32, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_level)
	_effect = UiKit.label("", 30, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_effect)
	_next = UiKit.label("", 28, Color("#2f7a52"), HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_next)
	_cost = UiKit.label("", 30, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_cost)
	_reason = UiKit.label("", 28, Color("#c0392b"), HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_reason)
	upgrade_button = UiKit.button("", func() -> void: _on_upgrade(selected), 104)
	col.add_child(upgrade_button)
	market_button = UiKit.button(tr("MARKET_GO"), SceneRouter.goto_market, 96, "gold")
	col.add_child(market_button)
	# Üretim: ne üretiyor, kaç hazır, sonraki ne zaman; topla düğmesi
	_prod = UiKit.label("", 28, Color("#2f7a52"), HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_prod)
	collect_button = UiKit.button("", func() -> void: _on_collect(selected), 96, "gold")
	col.add_child(collect_button)
	# Han: 3 mühür → 1 güçlendirme takası
	_trade_row = HBoxContainer.new()
	_trade_row.add_theme_constant_override("separation", 8)
	for k in Production.KINDS:
		var tb := UiKit.button("", _on_trade_seals.bind(k), 92, "secondary")
		tb.icon = Art.tex(Production.ICONS[k])
		tb.expand_icon = true
		tb.add_theme_constant_override("icon_max_width", 52)
		tb.add_theme_font_size_override("font_size", 28)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_trade_row.add_child(tb)
		_trade_buttons[k] = tb
	col.add_child(_trade_row)
	return panel


## Bir binayı seçer: meydanda halka, altta kartı.
func select(id: String) -> void:
	selected = id
	scene.selected = id
	_refresh()


func _value_text(id: String, lv: int) -> String:
	var b := TownModel.def(id)
	var vals: Array = b.get("values", [])
	var shown := lv if lv > 0 else 1
	match id:
		"pazar":
			return tr("B_PAZAR_FX") % int(vals[mini(shown, vals.size() - 1)])
		"kuyu", "ahir", "han", "cesme", "atolye":
			return tr("B_%s_FX" % id.to_upper()) % int(vals[mini(shown, vals.size() - 1)])
	return tr("B_KERVANSARAY_FX")


func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	if cost.has("gold"):
		parts.append(tr("GOLD_SHORT") % int(cost["gold"]))
	if cost.has("trade_goods"):
		parts.append(tr("GOODS_SHORT") % int(cost["trade_goods"]))
	return " + ".join(parts)


func _reason_text(id: String, reason: String) -> String:
	match reason:
		"locked":
			return tr("R_LOCKED") % int(TownModel.def(id)["unlock_level"])
		"max":
			return tr("R_MAX")
		"town_level":
			return tr("R_TOWN_LEVEL")
		"gold":
			return tr("R_GOLD")
		"trade_goods":
			return tr("R_GOODS")
	return ""


func _refresh() -> void:
	var d := GameState.data
	var cur: Dictionary = d["currencies"]
	(_gold_pill.find_child("Text", true, false) as Label).text = str(int(cur.get("gold", 0)))
	(_goods_pill.find_child("Text", true, false) as Label).text = str(int(cur.get("trade_goods", 0)))
	_town_label.text = tr("TOWN_LEVEL") % TownModel.town_level(d)
	var status := {}
	for b in TownModel.defs():
		var id: String = b["id"]
		var reason := TownModel.block_reason(d, id)
		status[id] = {"level": TownModel.level_of(d, id), "locked": reason == "locked",
				"ready": reason == "", "unlock": int(b["unlock_level"]),
				"produced": Production.ready(d, id, GameState.now_unix()) if Production.PRODUCERS.has(id) else 0,
				"produce_icon": Production.ICONS.get(Production.PRODUCERS.get(id, ""), "")}
	scene.refresh(status)
	if selected.is_empty():
		return
	var id := selected
	var b := TownModel.def(id)
	var lv := TownModel.level_of(d, id)
	var max_lv := int(b["max_level"])
	_card_icon.building_id = id
	_card_icon.level = lv
	_card_icon.queue_redraw()
	_name.text = tr(NAME_KEYS[id])
	_level.text = tr("NOT_BUILT") if lv == 0 else tr("LEVEL_X") % [lv, max_lv]
	_effect.text = _value_text(id, lv) if lv > 0 else ""
	_effect.visible = lv > 0
	_next.text = (tr("NEXT_EFFECT") % _value_text(id, lv + 1)) if lv < max_lv and id != "kervansaray" else ""
	_next.visible = _next.text != ""
	var cost := TownModel.next_cost(d, id)
	_cost.text = "" if cost.is_empty() else tr("COST") % _cost_text(cost)
	_cost.visible = _cost.text != ""
	var reason := TownModel.block_reason(d, id)
	_reason.text = _reason_text(id, reason)
	_reason.visible = _reason.text != ""
	upgrade_button.text = tr("BUILD") if lv == 0 else tr("UPGRADE")
	upgrade_button.disabled = reason != ""
	upgrade_button.visible = reason != "max"
	market_button.visible = id == "pazar" and lv > 0
	# Üretim satırı
	var now := GameState.now_unix()
	if Production.PRODUCERS.has(id) and lv > 0:
		var kind: String = Production.PRODUCERS[id]
		var rd := Production.ready(d, id, now)
		var nxt := Production.seconds_to_next(d, id, now)
		_prod.text = tr("PROD_LINE") % [tr("BOOST_" + kind.to_upper()), rd, Production.storage(d, id)] \
				+ ("" if nxt <= 0 else "  ·  " + tr("PROD_NEXT") % Production.format_time(nxt))
		_prod.visible = true
		collect_button.visible = true
		collect_button.disabled = rd <= 0
		collect_button.text = tr("PROD_COLLECT") % rd
	else:
		_prod.text = tr("PROD_WILL") % tr("BOOST_" + str(Production.PRODUCERS[id]).to_upper()) if Production.PRODUCERS.has(id) else ""
		_prod.visible = _prod.text != ""
		collect_button.visible = false
	_trade_row.visible = id == "han" and lv > 0
	for k in _trade_buttons:
		var tb: Button = _trade_buttons[k]
		tb.text = tr("SEAL_TRADE") % Production.SEAL_PRICE
		tb.disabled = GameState.seals() < Production.SEAL_PRICE


func _on_collect(id: String) -> void:
	var n := GameState.collect_production(id)
	if n > 0:
		AudioManager.play_sfx("journey_rare")
		var icon := scene.icon_for(id)
		if icon != null:
			icon.pulse = 1.0
			create_tween().tween_property(icon, "pulse", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_refresh()


func _on_trade_seals(kind: String) -> void:
	if GameState.trade_seals_for(kind):
		AudioManager.play_sfx("journey_rare")
	_refresh()


func _on_upgrade(id: String) -> void:
	var was := TownModel.level_of(GameState.data, id)
	if not GameState.upgrade_building(id):
		return
	AudioManager.play_sfx("building_build" if was == 0 else "building_upgrade")
	for icon in [scene.icon_for(id), _card_icon]:
		if icon == null:
			continue
		icon.pulse = 1.0
		var tw := create_tween()
		tw.tween_property(icon, "pulse", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
