class_name TownScene
extends Control
## Kasaba meydanı: binalar sabit arsalarda durur, dokununca seçilir.
## Her bina gerçek bir Button'dur (dokunma, erişilebilirlik ve testler için).
## Kilitli arsalar soluk ve kilitli; geliştirilebilir binanın üstünde "!" balonu sallanır.

signal building_pressed(id: String)

## Arsa yerleşimi: merkez (alanın oranı olarak) ve boyut çarpanı. Arkadakiler önce çizilir.
const PLOTS := {
	"kervansaray": [Vector2(0.50, 0.24), 1.25],
	"pazar": [Vector2(0.19, 0.38), 0.95],
	"kuyu": [Vector2(0.81, 0.38), 0.85],
	"han": [Vector2(0.50, 0.58), 1.0],
	"ahir": [Vector2(0.17, 0.72), 0.95],
	"cesme": [Vector2(0.83, 0.72), 0.9],
	"atolye": [Vector2(0.50, 0.84), 0.92],
}
const BASE := 0.33
const NAME_KEYS := {"kervansaray": "B_KERVANSARAY", "pazar": "B_PAZAR", "kuyu": "B_KUYU",
		"ahir": "B_AHIR", "han": "B_HAN", "cesme": "B_CESME", "atolye": "B_ATOLYE"}          # bina kutusu = alan genişliği * BASE * çarpan

var selected := ""
var _items: Dictionary = {}   # id -> {button, icon, plate, badge, lock}
var _status: Dictionary = {}  # id -> {level, locked, ready, unlock}


func _init() -> void:
	clip_contents = false
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	resized.connect(_place)


func setup(ids: Array) -> void:
	# Arkadan öne doğru (y küçükten büyüğe) eklenir ki öndeki bina üstte kalsın.
	var order := ids.duplicate()
	order.sort_custom(func(a, b) -> bool: return PLOTS.get(a, [Vector2.ONE])[0].y < PLOTS.get(b, [Vector2.ONE])[0].y)
	for id in order:
		var b := Button.new()
		b.name = "Plot_" + id
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void: building_pressed.emit(id))
		b.pressed.connect(UiKit._tap_sound)
		add_child(b)
		var icon := BuildingIcon.new(id, 0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		var plate := UiKit.label(tr(NAME_KEYS.get(id, id)), 28, Color("#fff1cf"))
		plate.autowrap_mode = TextServer.AUTOWRAP_OFF
		plate.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
		plate.add_theme_constant_override("outline_size", 10)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(plate)
		var lock := UiKit.label("", 26, Color("#ffe0c0"))
		lock.autowrap_mode = TextServer.AUTOWRAP_OFF
		lock.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
		lock.add_theme_constant_override("outline_size", 8)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lock)
		_items[id] = {"button": b, "icon": icon, "plate": plate, "lock": lock}
	_place()


func button_for(id: String) -> Button:
	return _items[id]["button"] if _items.has(id) else null


func icon_for(id: String) -> BuildingIcon:
	return _items[id]["icon"] if _items.has(id) else null


## status: id -> {level, locked, ready, unlock}
func refresh(status: Dictionary) -> void:
	_status = status
	for id in _items:
		var it: Dictionary = _items[id]
		var st: Dictionary = status.get(id, {})
		var icon: BuildingIcon = it["icon"]
		icon.level = int(st.get("level", 0))
		var locked: bool = st.get("locked", false)
		icon.modulate = Color(0.55, 0.52, 0.5, 0.85) if locked else Color.WHITE
		it["lock"].text = tr("R_LOCKED_SHORT") % int(st.get("unlock", 0)) if locked else ""
	queue_redraw()


func _place() -> void:
	for id in _items:
		var plot: Array = PLOTS.get(id, [Vector2(0.5, 0.5), 1.0])
		var s: float = size.x * BASE * float(plot[1])
		var c: Vector2 = Vector2(plot[0].x * size.x, plot[0].y * size.y)
		var b: Button = _items[id]["button"]
		b.position = c - Vector2(s, s) / 2.0
		b.size = Vector2(s, s + 34.0)
		var icon: BuildingIcon = _items[id]["icon"]
		icon.position = Vector2.ZERO
		icon.size = Vector2(s, s)
		var plate: Label = _items[id]["plate"]
		plate.position = Vector2(-40, s - 6)
		plate.size = Vector2(s + 80, 40)
		var lock: Label = _items[id]["lock"]
		lock.position = Vector2(-40, s * 0.38)
		lock.size = Vector2(s + 80, 40)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()   # "!" balonu ve seçim halkası hafifçe hareket eder


func _draw() -> void:
	# Meydan: kum dokulu geniş elips, taş kenar, ortada çeşme göbeği ve binalara giden yollar
	var c := Vector2(size.x * 0.5, size.y * 0.55)
	var rx := size.x * 0.49
	var ry := size.y * 0.46
	_ellipse(c + Vector2(0, 16), rx, ry, Color(0.15, 0.08, 0.03, 0.4))
	_ellipse(c, rx, ry, Color("#8c7b6b"))
	var sand := Art.tex("tiles/terrain.png")
	if sand != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(64):
			var a := TAU * i / 64.0
			var p := c + Vector2(cos(a) * (rx - 12.0), sin(a) * (ry - 12.0))
			pts.append(p)
			uvs.append(p * 1.4)
		draw_polygon(pts, PackedColorArray([Color(1, 0.96, 0.9)]), uvs, sand)
	else:
		_ellipse(c, rx - 12.0, ry - 12.0, Color("#e6c48f"))
	# Kenar taşları
	for i in range(40):
		var a := TAU * i / 40.0
		var p := c + Vector2(cos(a) * (rx - 6.0), sin(a) * (ry - 6.0))
		draw_circle(p, 9.0, Color("#a8937a"))
		draw_circle(p - Vector2(2, 2), 5.0, Color("#cbb79a"))
	# Göbek: yolların buluştuğu meydan ortası
	var hub := Vector2(size.x * 0.5, size.y * 0.47)
	for id in _items:
		var pl: Vector2 = PLOTS.get(id, [Vector2(0.5, 0.5)])[0]
		var to := Vector2(pl.x * size.x, pl.y * size.y + size.x * 0.11)
		draw_line(hub, to, Color(0.75, 0.58, 0.38, 0.5), size.x * 0.06)
	_ellipse(hub, size.x * 0.07, size.x * 0.035, Color(0.75, 0.58, 0.38, 0.5))
	# Köşelerde palmiyeler
	var palm := Art.tex("journey/palm.png")
	if palm != null:
		for q in [Vector2(0.04, 0.15), Vector2(0.95, 0.17), Vector2(0.02, 0.88), Vector2(0.97, 0.9)]:
			var ps := size.x * 0.26
			Art.draw_fit(self, palm, Rect2(Vector2(q.x * size.x, q.y * size.y) - Vector2(ps, ps) / 2.0, Vector2(ps, ps)))
	var t := Time.get_ticks_msec() / 1000.0
	for id in _items:
		var b: Button = _items[id]["button"]
		var r := Rect2(b.position, Vector2(b.size.x, b.size.x))
		var foot := Vector2(r.get_center().x, r.end.y - r.size.y * 0.12)
		# Arsa: hafif koyu taban gölgesi; seçili binada altın halka
		_ellipse(foot, r.size.x * 0.38, r.size.x * 0.1, Color(0.35, 0.2, 0.1, 0.16))
		if id == selected:
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			_ring(foot, r.size.x * 0.46, r.size.x * 0.15, Color(1.0, 0.85, 0.4, 0.6 + 0.4 * pulse), 5.0)
		var st: Dictionary = _status.get(id, {})
		if int(st.get("produced", 0)) > 0:
			# Toplanmayı bekleyen üretim: sol üstte güçlendirme simgeli balon
			var bob2 := 0.0 if UiKit.reduce_motion() else sin(t * 3.0 + r.position.y) * 5.0
			var pp := Vector2(r.position.x + r.size.x * 0.16, r.position.y + r.size.y * 0.14 + bob2)
			draw_circle(pp + Vector2(2, 3), 30, Color(0, 0, 0, 0.3))
			draw_circle(pp, 30, Color("#3a2318"))
			draw_circle(pp, 25, Color("#fff6e6"))
			var it := Art.tex(str(st.get("produce_icon", "")))
			if it != null:
				Art.draw_fit(self, it, Rect2(pp - Vector2(22, 22), Vector2(44, 44)))
		if st.get("ready", false):
			# Geliştirilebilir: zıplayan "!" balonu
			var bob := 0.0 if UiKit.reduce_motion() else sin(t * 3.0 + r.position.x) * 6.0
			var bp := Vector2(r.end.x - r.size.x * 0.16, r.position.y + r.size.y * 0.12 + bob)
			draw_circle(bp + Vector2(2, 3), 26, Color(0, 0, 0, 0.3))
			draw_circle(bp, 26, Color("#3a2318"))
			draw_circle(bp, 21, Color("#e0a93b"))
			var font := get_theme_default_font()
			draw_string(font, bp + Vector2(-6, 12), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("#3a2318"))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(48):
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _ring(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in range(49):
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w, true)
