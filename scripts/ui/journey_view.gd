class_name JourneyView
extends Control
## Serbest harita yolculuğunun çizimi ve girişi. Parmağın olduğu yer kervanın hedefidir;
## parmak kalkınca kervan yavaşlayıp kapıya doğru süzülür. Kamera baş deveyi dikeyde izler.

const COL_GROUND := Color("#e2cfa6")
const COL_ROCK := Color("#8c7b6b")
const COL_COIN := Color("#e0a93b")
const COL_GOODS := Color("#c8653a")
const COL_WATER := Color("#4f9fd6")
const COL_CAMEL := Color("#b07a45")
const CAMERA_Y := 0.66   # baş deve ekranın bu oranında durur

const TEX := {
	"rock": "journey/obstacle_rock.png", "cactus": "journey/obstacle_cactus.png",
	"whirl": "journey/obstacle_sandstorm.png", "coin": "journey/coin.png", "goods": "journey/rare.png",
	"water": "journey/water.png", "oasis": "hubs/oasis.png",
}

var model: JourneyModel
var flash := 0.0
var shake := 0.0
var _pressing := false
var _popups: Array = []   # {text, pos (dünya), t0, color}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func scale_factor() -> float:
	return size.x / JourneyModel.WIDTH


func camera_y() -> float:
	var s := scale_factor()
	var view_h := size.y / s
	return clampf(model.pos.y - view_h * CAMERA_Y, 0.0, maxf(0.0, model.height - view_h))


func _shake_off() -> Vector2:
	if shake <= 0.0:
		return Vector2.ZERO
	var t := Time.get_ticks_msec() / 25.0
	return Vector2(sin(t * 1.7), cos(t * 2.3)) * 14.0 * shake


func to_screen(w: Vector2) -> Vector2:
	var s := scale_factor()
	return Vector2(w.x * s, (w.y - camera_y()) * s) + _shake_off()


func to_world(p: Vector2) -> Vector2:
	var s := scale_factor()
	p -= _shake_off()
	return Vector2(p.x / s, p.y / s + camera_y())


## Toplanan şeyin üstünde yükselip kaybolan yazı ("+1", "+1 deve", "Su!").
func popup(text: String, world: Vector2, color: Color = Color.WHITE) -> void:
	_popups.append({"text": text, "pos": world, "t0": Time.get_ticks_msec(), "color": color})


func _gui_input(event: InputEvent) -> void:
	if model == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressing = event.pressed
		if event.pressed:
			model.set_target(to_world(event.position))
		else:
			model.release()
		accept_event()
	elif event is InputEventMouseMotion and _pressing:
		model.set_target(to_world(event.position))
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and model != null:
		_pressing = false
		model.release()


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 3.0)
	shake = maxf(0.0, shake - delta * 3.5)
	queue_redraw()


func _draw() -> void:
	if model == null:
		return
	var s := scale_factor()
	var cam := camera_y()
	# Zemin: kesintisiz doku, kamerayla kayar.
	var ground := Art.tex("journey/ground.png")
	if ground == null:
		ground = Art.tex("tiles/ground.png")
	if ground != null:
		# Ayna döşeme: her ikinci kare çevrilerek çizilir, böylece doku kenarlarında dikiş görünmez.
		var tile := 340.0 * s
		var first := floori(cam / 340.0)
		var y := float(first) * tile - cam * s
		var row := first
		while y < size.y:
			var x := 0.0
			var col := 0
			while x < size.x:
				var fx := -1.0 if col % 2 == 1 else 1.0
				var fy := -1.0 if row % 2 == 1 else 1.0
				draw_set_transform(Vector2(x + tile / 2.0, y + tile / 2.0), 0.0, Vector2(fx, fy))
				# Kenardaki birkaç piksel atlanır (doku kenarı koyu çizgi yapmasın).
				var gs := ground.get_size()
				draw_texture_rect_region(ground, Rect2(-tile / 2.0 - 0.5, -tile / 2.0 - 0.5, tile + 1.0, tile + 1.0),
						Rect2(6, 6, gs.x - 12, gs.y - 12))
				x += tile
				col += 1
			y += tile
			row += 1
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), COL_GROUND)
	_draw_gate(s, cam)
	# Nesneler (vaha en altta)
	for it in model.items:
		if it["kind"] == "oasis":
			_draw_item(it, s)
	for it in model.items:
		if it["kind"] != "oasis" and not it["done"]:
			_draw_item(it, s)
	# Yol olayı işaretleri: tabela çizgisi ve "?" madalyonu
	for ev in model.events:
		if ev["done"]:
			continue
		var ey := to_screen(Vector2(0, float(ev["y"]))).y
		if ey < -80.0 or ey > size.y + 80.0:
			continue
		for x in range(0, int(size.x), 46):
			draw_line(Vector2(x, ey), Vector2(x + 24, ey), Color(0.55, 0.3, 0.15, 0.7), 6.0)
		var mc := Vector2(size.x / 2.0, ey)
		draw_circle(mc + Vector2(3, 4), 40.0 * s * 1.6, Color(0, 0, 0, 0.3))
		draw_circle(mc, 40.0 * s * 1.6, Color("#3a2318"))
		draw_circle(mc, 34.0 * s * 1.6, Color("#e0a93b"))
		var font := get_theme_default_font()
		var fs := int(64.0 * s * 1.6)
		var qw := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, mc + Vector2(-qw / 2.0, fs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#3a2318"))
	# Hedef işareti
	if model.has_target():
		var tp := to_screen(model._target)
		draw_arc(tp, 26.0, 0.0, TAU, 32, Color(1, 1, 1, 0.6), 4.0)
	# Deve dizisi: sondan başa çizilir ki baş deve üstte kalsın.
	for i in range(model.camels - 1, -1, -1):
		var c := model.camel_at(i)
		_draw_camel(to_screen(c["pos"]), c["angle"], s, i == 0)
	_draw_popups()


func _draw_popups() -> void:
	var font := get_theme_default_font()
	var now := Time.get_ticks_msec()
	var keep: Array = []
	for p in _popups:
		var t := float(now - int(p["t0"])) / 900.0
		if t >= 1.0:
			continue
		keep.append(p)
		var sp := to_screen(p["pos"]) + Vector2(0, -60.0 * t - 30.0)
		var fs := 44
		var col: Color = p["color"]
		col.a = 1.0 - t * t
		var w := font.get_string_size(p["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, sp - Vector2(w / 2.0, 0), p["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.2, 0.1, 0.05, col.a))
		draw_string(font, sp - Vector2(w / 2.0, 0), p["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	_popups = keep


func _draw_gate(s: float, cam: float) -> void:
	var gy := (JourneyModel.GATE_Y - cam) * s
	if gy < -200.0:
		return
	var wall := Rect2(0, gy - 150.0 * s, size.x, 150.0 * s)
	draw_rect(wall, Color("#cfa56a"))
	draw_rect(Rect2(wall.position.x, wall.end.y - 18.0 * s, wall.size.x, 18.0 * s), Color("#9c7444"))
	var city := Art.tex("hubs/city.png")
	if city != null:
		Art.draw_fit(self, city, Rect2(size.x / 2.0 - 190.0 * s, gy - 300.0 * s, 380.0 * s, 300.0 * s))
	else:
		draw_rect(Rect2(size.x / 2.0 - 90.0 * s, gy - 140.0 * s, 180.0 * s, 140.0 * s), Color("#d9534f"))


func _draw_item(it: Dictionary, s: float) -> void:
	var p := to_screen(it["pos"])
	if p.y < -200.0 or p.y > size.y + 200.0:
		return
	var r: float = JourneyModel.RADIUS[it["kind"]] * s
	var t := Art.tex(TEX.get(it["kind"], ""))
	if t != null:
		var box_r := r * (2.0 if it["kind"] == "oasis" else 1.45)
		# Temas gölgesi: nesneler "uçmasın".
		draw_set_transform(p + Vector2(r * 0.15, r * 0.55), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, r * 0.9, Color(0.23, 0.14, 0.09, 0.25))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Art.draw_fit(self, t, Rect2(p - Vector2(box_r, box_r), Vector2(box_r, box_r) * 2.0))
		return
	match it["kind"]:
		"rock", "cactus", "whirl":
			draw_circle(p, r, COL_ROCK)
		"coin":
			draw_circle(p, r * 0.7, COL_COIN)
		"goods":
			draw_circle(p, r * 0.7, COL_GOODS)
		"water":
			draw_circle(p, r * 0.7, COL_WATER)
		"oasis":
			draw_circle(p, r, COL_WATER)


func _draw_camel(p: Vector2, angle: float, s: float, head: bool) -> void:
	var t := Art.tex("caravan/camel_top.png")
	if t == null:
		t = Art.tex("caravan/topdown.png")
	var blink := head and model.invulnerable() and int(model.t * 10.0) % 2 == 0
	var tint := Color(1, 1, 1, 0.45) if blink else Color.WHITE
	if flash > 0.0 and head:
		tint = tint.lerp(Color(1.0, 0.4, 0.4), flash)
	var clen := 165.0 * s
	# Gölge
	draw_set_transform(p + Vector2(6, 8) * s, angle + PI / 2.0, Vector2.ONE)
	draw_rect(Rect2(Vector2(-clen * 0.22, -clen * 0.42), Vector2(clen * 0.44, clen * 0.84)), Color(0.23, 0.14, 0.09, 0.18))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if t != null:
		var ts := t.get_size()
		var sz := Vector2(clen * ts.x / ts.y, clen)
		Art.draw_rotated(self, t, p, sz, angle + PI / 2.0, tint)
	else:
		draw_circle(p, 30.0 * s, COL_CAMEL)
