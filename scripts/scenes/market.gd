extends Control
## Pazar (İpek Yolu ticareti): kervanın bulunduğu bölgenin pazarında mal al, başka bölgede sat.
## Bölgenin ürettiği mal ucuz, aradığı mallar pahalı; fiyatlar her gün değişir.

var _rows: Dictionary = {}   # id -> {card, stock, prices, tag, buy, sell, hint, ledger}
var _gold_pill: PanelContainer
var _load_pill: PanelContainer
var _toast: Label
var list: VBoxContainer
var _locked_label: Label


func _ready() -> void:
	var box := UiKit.build_screen(self, 14, "town")
	box.add_child(UiKit.header(tr("MARKET_TITLE"), tr("TOWN"), SceneRouter.goto_town))
	var region := GameState.caravan_region()
	var reg: Dictionary = Regions.LIST[region]

	# Bölge kartı: kervan burada; ucuz ve aranan mallar
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style("paper", 24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	var art := UiKit.icon(reg["art"], 120)
	if art != null:
		row.add_child(art)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UiKit.label(tr("MARKET_HERE") % tr(reg["key"]), 42, Color("#b04a28"), HORIZONTAL_ALIGNMENT_LEFT))
	var cheap := ""
	for g in TradeModel.goods():
		if int(g["region"]) == region:
			cheap = tr("GOOD_" + str(g["id"]).to_upper())
	var wanted := PackedStringArray()
	for id in TradeModel.demands(region):
		wanted.append(tr("GOOD_" + str(id).to_upper()))
	col.add_child(UiKit.label(tr("MARKET_CHEAP") % cheap, 30, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT))
	col.add_child(UiKit.label(tr("MARKET_WANTED") % ", ".join(wanted), 30, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT))
	box.add_child(card)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	var help := UiKit.label(tr("MARKET_HELP"), 28, Color("#f6e7c8"), HORIZONTAL_ALIGNMENT_LEFT)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(help)
	_gold_pill = UiKit.pill("ui/gold.png", "", 34)
	bar.add_child(_gold_pill)
	_load_pill = UiKit.pill("ui/ic_chest.png", "", 34)
	bar.add_child(_load_pill)
	box.add_child(bar)

	if TownModel.level_of(GameState.data, "pazar") <= 0:
		var locked := PanelContainer.new()
		locked.add_theme_stylebox_override("panel", UiKit.card_style("dark", 30))
		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", 16)
		locked.add_child(lv)
		lv.add_child(UiKit.label(tr("MARKET_NEED_PAZAR"), 36, UiKit.TEXT))
		lv.add_child(UiKit.button(tr("TOWN"), SceneRouter.goto_town, 110, "gold"))
		box.add_child(locked)
		_refresh()
		return

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	for g in TradeModel.goods():
		list.add_child(_make_row(str(g["id"])))
	if GameState.tip_once("market"):
		_show_tip.call_deferred()
	# Henüz açılmamış mallar tek satırda
	_locked_label = UiKit.label("", 28, Color("#e9d8b8"))
	list.add_child(_locked_label)
	_toast = UiKit.label("", 32, Color("#ffd36e"))
	_toast.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	_toast.add_theme_constant_override("outline_size", 8)
	box.add_child(_toast)
	_refresh()


func _show_tip() -> void:
	await UiKit.tip(self, tr("TIP_MARKET_TITLE"), tr("TIP_MARKET_BODY"), "collection/silk.png")


func _make_row(id: String) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.card_style("dark", 18))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	panel.add_child(h)
	var icon := UiKit.icon(str(TradeModel.good(id).get("icon", "")), 104)
	if icon != null:
		h.add_child(icon)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var top := HBoxContainer.new()
	var nm := UiKit.label(tr("GOOD_" + id.to_upper()), 38, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(nm)
	var tag := UiKit.label("", 26, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tag)
	v.add_child(top)
	var stock := UiKit.label("", 28, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(stock)
	var prices := UiKit.label("", 28, Color("#ffd36e"), HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(prices)
	var hint := UiKit.label("", 24, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(hint)
	var ledger := UiKit.label("", 24, Color("#9ad7c9"), HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(ledger)
	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	h.add_child(btns)
	var buy := UiKit.button(tr("MARKET_BUY"), _on_buy.bind(id), 84, "primary")
	buy.custom_minimum_size.x = 220
	buy.add_theme_font_size_override("font_size", 36)
	btns.add_child(buy)
	var sell := UiKit.button(tr("MARKET_SELL"), _on_sell.bind(id), 84, "gold")
	sell.custom_minimum_size.x = 220
	sell.add_theme_font_size_override("font_size", 36)
	btns.add_child(sell)
	_rows[id] = {"card": panel, "stock": stock, "prices": prices, "tag": tag, "buy": buy, "sell": sell,
			"hint": hint, "ledger": ledger, "name": nm, "icon": icon}
	return panel


func _refresh() -> void:
	var d := GameState.data
	(_gold_pill.find_child("Text", true, false) as Label).text = str(int(d["currencies"].get("gold", 0)))
	(_load_pill.find_child("Text", true, false) as Label).text = "%d/%d" % [TradeModel.load_total(d), TradeModel.capacity(d)]
	var region := GameState.caravan_region()
	var maxr := GameState.max_region()
	var day := GameState.today()
	var pazar := TownModel.level_of(d, "pazar")
	var locked_names := PackedStringArray()
	for id in _rows:
		if not TradeModel.unlocked(id, maxr):
			locked_names.append(tr(Regions.LIST[int(TradeModel.good(id)["region"])]["key"]))
	if _locked_label != null:
		_locked_label.text = tr("MARKET_MORE_GOODS") % [locked_names.size(), ", ".join(locked_names)] if not locked_names.is_empty() else ""
		_locked_label.visible = not locked_names.is_empty()
	for id in _rows:
		var r: Dictionary = _rows[id]
		var open := TradeModel.unlocked(id, maxr)
		var q := TradeModel.qty(d, id)
		r["card"].visible = open
		if not open:
			continue
		var role := TradeModel.role(id, region)
		r["tag"].text = "  " + (tr("MARKET_TAG_CHEAP") if role == "produce" else (tr("MARKET_TAG_WANTED") if role == "demand" else ""))
		r["tag"].add_theme_color_override("font_color", Color("#7fd18f") if role == "produce" else Color("#ff9a6a"))
		r["stock"].text = tr("MARKET_STOCK") % q if q == 0 else tr("MARKET_STOCK_AVG") % [q, int(round(TradeModel.avg_cost(d, id)))]
		var buyp := TradeModel.buy_price(id, region, day)
		var sellp := TradeModel.sell_price(id, region, day, pazar)
		r["prices"].text = (tr("MARKET_PRICES") % [buyp, sellp]) if TradeModel.sold_here(id, region) else tr("MARKET_ONLY_SELL") % sellp
		var best := TradeModel.best_market(id, maxr)
		r["hint"].text = tr("MARKET_BEST") % tr(Regions.LIST[best]["key"]) if best >= 0 and best != region else ""
		# Pazar 2: fiyat defteri (açık bölgelerdeki satış fiyatları)
		var lines := PackedStringArray()
		if pazar >= 2:
			for rr in range(maxr + 1):
				if rr != region:
					lines.append("%s %d" % [tr(Regions.LIST[rr]["key"]), TradeModel.sell_price(id, rr, day, pazar)])
		r["ledger"].text = (tr("MARKET_LEDGER") % " · ".join(lines)) if not lines.is_empty() else ""
		r["ledger"].visible = r["ledger"].text != ""
		r["hint"].visible = r["hint"].text != ""
		var block := TradeModel.buy_block(d, id, region, day, maxr)
		r["buy"].visible = TradeModel.sold_here(id, region)
		r["buy"].disabled = block != ""
		r["buy"].text = tr("MARKET_BUY") + " %d" % buyp
		r["sell"].visible = true
		r["sell"].disabled = q <= 0
		r["sell"].text = tr("MARKET_SELL") + " %d" % sellp


func _on_buy(id: String) -> void:
	if GameState.buy_good(id):
		AudioManager.play_sfx("ui_tap", 0.05)
		_say(tr("MARKET_BOUGHT") % tr("GOOD_" + id.to_upper()))
	_refresh()


func _on_sell(id: String) -> void:
	var r := GameState.sell_good(id)
	if r.get("ok", false):
		AudioManager.play_sfx("journey_coin", 0.05)
		var p := int(r["profit"])
		_say((tr("MARKET_SOLD_PROFIT") % [int(r["revenue"]), p]) if p > 0 else (tr("MARKET_SOLD") % int(r["revenue"])))
	_refresh()


func _say(t: String) -> void:
	if _toast == null:
		return
	_toast.text = t
	_toast.modulate = Color.WHITE
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_town()
