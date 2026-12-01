class_name RouteMap
extends Control
## İpek Yolu haritası: bölümler kıvrılan bir kervan yolu üzerinde yuvarlak düğmeler.
## Bölge başına bir başlık kartı ve bölgeye özgü süsler (kaya, nehir, kum, vaha, pazar).
## Düğmeler gerçek Button düğümleridir (dokunma, erişilebilirlik ve testler için).

signal level_pressed(index: int)

const STEP := 200.0          # iki bölüm arası dikey mesafe
const BANNER_H := 230.0      # bölge başlığı yüksekliği
const TOP_PAD := 40.0
const NODE := 150.0
const SWAY := 0.30           # yolun yatay salınımı (genişlik oranı)

var _nodes: Array = []        # [{index, y, region, control}]
var _banners: Array = []      # [{region, y, control}]
var _next_index := 0
var _region_bands: Array = [] # [{region, y0, y1}]


func build(level_count: int, next_index: int) -> void:
	_next_index = next_index
	var y := TOP_PAD
	for region in Regions.visible(level_count):
		var y0 := y
		var card := _region_card(region)
		add_child(card)
		_banners.append({"region": region, "y": y, "control": card})
		y += BANNER_H
		for i in range(int(region["from"]) - 1, int(region["to"])):
			var node := _level_node(i)
			add_child(node)
			_nodes.append({"index": i, "y": y + STEP * 0.5, "region": region, "control": node})
			y += STEP
		_region_bands.append({"region": region, "y0": y0, "y1": y})
	custom_minimum_size.y = y + TOP_PAD
	resized.connect(_place)
	_place()


func node_control(i: int) -> Control:
	for n in _nodes:
		if n["index"] == i:
			return n["control"]
	return null


func _node_x(i: int) -> float:
	return size.x * 0.5 + sin(i * 0.9) * size.x * SWAY


func _node_center(n: Dictionary) -> Vector2:
	return Vector2(_node_x(n["index"]), n["y"])


func _place() -> void:
	for b in _banners:
		var c: Control = b["control"]
		c.position = Vector2(20.0, b["y"] + 20.0)
		c.size = Vector2(size.x - 40.0, BANNER_H - 50.0)
	for n in _nodes:
		var c: Control = n["control"]
		var p := _node_center(n)
		c.position = p - Vector2(NODE * 0.8, NODE * 0.5)
		c.size = Vector2(NODE * 1.6, NODE + 84.0)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()   # kervan işareti hafifçe sallanır


func _draw() -> void:
	if _nodes.is_empty():
		return
	_draw_bands()
	# Yol: düğüm merkezlerinden geçen yumuşak eğri
	var pts := PackedVector2Array()
	for k in range(_nodes.size() - 1):
		var a := _node_center(_nodes[k])
		var b := _node_center(_nodes[k + 1])
		var pa := _node_center(_nodes[maxi(k - 1, 0)])
		var pb := _node_center(_nodes[mini(k + 2, _nodes.size() - 1)])
		for s in range(12):
			pts.append(_catmull(pa, a, b, pb, s / 12.0))
	pts.append(_node_center(_nodes[_nodes.size() - 1]))
	draw_polyline(pts, Color(0.36, 0.22, 0.12, 0.55), 62.0, true)
	draw_polyline(pts, Color("#e3bd72"), 48.0, true)
	# Kesik orta çizgi (yolun açılmış kısmı altın, kalanı soluk)
	var done_y := _node_center(_nodes[mini(_next_index, _nodes.size() - 1)]).y
	for k in range(0, pts.size() - 1, 3):
		var col := Color("#fff1c9") if pts[k].y <= done_y else Color(1, 1, 1, 0.25)
		draw_line(pts[k], pts[k + 1], col, 7.0)
	_draw_current_ring()
	_draw_caravan()


## Sıradaki bölümün etrafında nabız gibi atan altın halka.
func _draw_current_ring() -> void:
	var n: Dictionary = _nodes[mini(_next_index, _nodes.size() - 1)]
	var c := _node_center(n)
	var t := fmod(Time.get_ticks_msec() / 1000.0, 1.6) / 1.6
	if UiKit.reduce_motion():
		t = 0.3
	var r := NODE * 0.5 + 10.0 + t * 34.0
	draw_arc(c, r, 0.0, TAU, 64, Color(1.0, 0.82, 0.4, 0.75 * (1.0 - t)), 8.0, true)
	draw_arc(c, NODE * 0.5 + 8.0, 0.0, TAU, 64, Color(1.0, 0.85, 0.45, 0.9), 5.0, true)


## Bölge bantları: hafif renk tonu ve bölgeye özgü süsler (yolun boş tarafına).
func _draw_bands() -> void:
	for band in _region_bands:
		var key: String = band["region"]["key"]
		var y0: float = band["y0"]
		var y1: float = band["y1"]
		var tint: Color = {"REGION_STONE": Color(0.55, 0.45, 0.35, 0.10), "REGION_RIVER": Color(0.3, 0.5, 0.7, 0.10),
				"REGION_SAND": Color(0.85, 0.6, 0.3, 0.10), "REGION_OASIS": Color(0.25, 0.6, 0.55, 0.10),
				"REGION_BAZAAR": Color(0.8, 0.4, 0.25, 0.10), "REGION_OLDROAD": Color(0.5, 0.48, 0.45, 0.12)}.get(key, Color(1, 1, 1, 0.05))
		draw_rect(Rect2(0, y0, size.x, y1 - y0), tint)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		if key == "REGION_RIVER":
			_draw_river(y0 + BANNER_H + (y1 - y0 - BANNER_H) * 0.5)
		var deco: Array = {"REGION_STONE": ["journey/obstacle_rock.png", "journey/obstacle_cactus.png"],
				"REGION_RIVER": ["journey/obstacle_rock.png", "journey/palm.png"],
				"REGION_SAND": ["journey/obstacle_sandstorm.png", "journey/obstacle_cactus.png"],
				"REGION_OASIS": ["town/kuyu_3.png", "journey/palm.png"],
				"REGION_BAZAAR": ["hubs/market.png", "hubs/city.png"],
				"REGION_OLDROAD": ["tiles/rock_obj.png", "journey/palm.png"]}.get(key, [])
		var yy := y0 + BANNER_H + 60.0
		while yy < y1 - 60.0 and not deco.is_empty():
			# Süs, yolun o yükseklikte bulunduğu tarafın tersine konur.
			var road_x := _road_x_at(yy)
			var x := size.x * (0.12 if road_x > size.x * 0.5 else 0.88) + rng.randf_range(-30.0, 30.0)
			var t := Art.tex(deco[rng.randi_range(0, deco.size() - 1)])
			if t != null:
				var sz := rng.randf_range(110.0, 150.0)
				Art.draw_fit(self, t, Rect2(Vector2(x, yy) - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), 1.0, Color(1, 1, 1, 0.85))
			yy += rng.randf_range(260.0, 380.0)


func _road_x_at(y: float) -> float:
	var best: Dictionary = _nodes[0]
	for n in _nodes:
		if absf(n["y"] - y) < absf(best["y"] - y):
			best = n
	return _node_x(best["index"])


func _draw_river(y: float) -> void:
	var pts := PackedVector2Array()
	for k in range(21):
		var x := size.x * k / 20.0
		pts.append(Vector2(x, y + sin(k * 0.7) * 30.0))
	draw_polyline(pts, Color("#3f7fae"), 96.0, true)
	draw_polyline(pts, Color("#5b9bc9"), 80.0, true)
	for k in range(0, 20, 2):
		draw_line(pts[k] + Vector2(10, -10), pts[k] + Vector2(40, -10), Color(1, 1, 1, 0.4), 4.0)


func _draw_caravan() -> void:
	var n: Dictionary = _nodes[mini(_next_index, _nodes.size() - 1)]
	var p := _node_center(n) + Vector2(-NODE * 0.85, -NODE * 0.15)
	var t := Art.tex("caravan/camel_side.png")
	var bob := sin(Time.get_ticks_msec() / 220.0) * 6.0
	if t != null:
		Art.draw_fit(self, t, Rect2(p - Vector2(70, 70) + Vector2(0, bob), Vector2(140, 140)))


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _level_node(i: int) -> Control:
	var unlocked := GameState.is_unlocked(i)
	var done := GameState.stars_for_level(i) > 0
	var current := i == _next_index and unlocked
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Button.new()
	b.text = str(i + 1)
	b.custom_minimum_size = Vector2(NODE, NODE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 56)
	var bg := Color("#e0a93b") if done else (Color("#c8653a") if current else Color("#6b5a4b"))
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.darkened(0.15) if state.begins_with("pressed") or state == "hover_pressed" else bg
		sb.set_corner_radius_all(int(NODE / 2.0))
		sb.border_color = Color("#3a2318")
		sb.set_border_width_all(5)
		sb.border_width_bottom = 12 if state != "pressed" else 6
		if current:
			sb.shadow_color = Color(1.0, 0.8, 0.4, 0.55)
			sb.shadow_size = 18
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("#fff6e6"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.06, 0.8))
	b.add_theme_constant_override("outline_size", 8)
	b.disabled = not unlocked
	b.pressed.connect(func() -> void: level_pressed.emit(i))
	b.pressed.connect(UiKit._tap_sound)
	v.add_child(b)
	var stars := StarRow.new(GameState.stars_for_level(i), 40.0)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stars.visible = unlocked and done
	v.add_child(stars)
	# Sözleşme mühürleri: kazanılan / toplam
	var clist := Contracts.for_level(GameState.levels[i], i) if i < GameState.level_count() else []
	if unlocked and done and not clist.is_empty():
		var have: int = Contracts.done_ids(GameState.data, i + 1).size()
		var seals := HBoxContainer.new()
		seals.alignment = BoxContainer.ALIGNMENT_CENTER
		seals.add_theme_constant_override("separation", 2)
		seals.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in range(clist.size()):
			var ic := UiKit.icon("ui/seal.png", 34)
			if ic != null:
				ic.modulate = Color.WHITE if k < have else Color(0.25, 0.22, 0.2, 0.7)
				seals.add_child(ic)
		v.add_child(seals)
	return v


## Bölge başlığı: görsel, ad, toplanan yıldız ya da kilit bilgisi.
func _region_card(region: Dictionary) -> Control:
	var first := int(region["from"]) - 1
	var unlocked := GameState.is_unlocked(first)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#4a3322") if unlocked else Color("#2f2925")
	sb.set_corner_radius_all(28)
	sb.border_color = UiKit.ACCENT.darkened(0.2) if unlocked else Color("#4a423a")
	sb.set_border_width_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 10
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	var art := UiKit.icon(region["art"], 130)
	if art != null:
		art.modulate = Color.WHITE if unlocked else Color(0.4, 0.38, 0.36)
		row.add_child(art)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var title := UiKit.label(tr(region["key"]), 52, UiKit.ACCENT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(title)
	var stars := 0
	for i in range(first, int(region["to"])):
		stars += GameState.stars_for_level(i)
	var total := (int(region["to"]) - first) * 3
	var info := tr("REGION_STARS") % [stars, total, int(region["from"]), int(region["to"])] if unlocked \
			else tr("REGION_LOCKED") % first
	var info_label := UiKit.label(info, 30, UiKit.TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(info_label)
	return panel
