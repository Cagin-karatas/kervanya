class_name PuzzleCanvas
extends Control
## Tahta + parça tepsisi çizimi ve tek parmak girişi.
## Model yalnız parmak kaldırıldığında değişir; sürükleme iptal olursa (uygulama arka plana
## geçer, ikinci parmak vb.) hiçbir parça kaybolmaz veya çoğalmaz.

signal board_changed
signal rejected(reason: String)
signal picked
signal route_done
signal rock_tapped(cell: Vector2i)

## Kazma güçlendirmesi seçiliyken bir sonraki dokunuş kayayı hedefler.
var pick_rock := false

const POP_MS := 260
const DUST_MS := 420
const SWEEP_MS := 500
const WALK_MS := 1100

const COL_BOARD := Color("#3a332d")
const COL_CELL := Color("#e9dfcf")
const COL_CELL_ALT := Color("#e2d6c3")
const COL_BLOCKED := Color("#5d554d")
const COL_ROAD := Color("#8a7a66")
const COL_ROAD_ON := Color("#e0a93b")
const COL_START := Color("#4caf7a")
const COL_GOAL := Color("#d9534f")
const COL_POI := Color("#4a90d9")
const COL_OK := Color(0.30, 0.75, 0.45, 0.45)
const COL_BAD := Color(0.85, 0.30, 0.30, 0.55)
const COL_HINT := Color(0.29, 0.56, 0.85, 0.35)
const COL_TRAY := Color("#4a423a")
const COL_OASIS := Color("#2fa39a")
const COL_DUNE := Color("#e0a050")
const COL_WATER := Color("#5b9bc9")
const COL_WATER_DARK := Color("#4682b0")
const COL_PLANK := Color("#a5743f")
const COL_PLANK_DARK := Color("#6e4a26")

var model: BoardModel
var hint: Array[Dictionary] = []
var show_hint := false
var input_locked := false

var _cell := 64.0
var _origin := Vector2.ZERO
var _tray_rect := Rect2()
var _slot_rects: Dictionary = {}  # type -> Rect2
var _press: Dictionary = {}
var _pops: Dictionary = {}      # hücre -> başlangıç (ms): yerleşince zıplama
var _dust: Array = []           # [{pos, t0}]
var _route: Array[Vector2i] = []
var _route_t0 := -1
var _advice: Dictionary = {}    # İpucu düğmesinin gösterdiği adım
var _advice_until := 0
var _drag: Dictionary = {}

## Öğretim ipuçları: "drag" = tahta boşken tepsiden kareye giden el animasyonu,
## "rotate" = yanlış yöne bakan parçada "dokun ve döndür" halkası (ilk döndürmeye kadar),
## "junction" / "bridge" = o tür ilk kez yerleşene kadar tepsiden doğru kareye giden el.
var tutorial_mode := ""
var _rotated_once := false
var _hint_until_ms := 0
const HINT_CYCLE_MS := 1600


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)
	_layout()


func setup(p_model: BoardModel) -> void:
	model = p_model
	model.acted.connect(func(kind: String) -> void:
		if kind == "rotate":
			_rotated_once = true)
	_layout()
	queue_redraw()


func cancel_interaction() -> void:
	_press.clear()
	_drag.clear()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_MOUSE_EXIT_SELF:
		if what != NOTIFICATION_MOUSE_EXIT_SELF or _press.is_empty():
			cancel_interaction()


# ---------------------------------------------------------------- yerleşim

func _layout() -> void:
	if model == null:
		return
	var tray_h := clampf(size.y * 0.2, 180.0, 300.0)
	var board_area := Vector2(size.x, size.y - tray_h - 24.0)
	_cell = floorf(minf(board_area.x / model.level.grid_width, board_area.y / model.level.grid_height))
	var board_size := Vector2(_cell * model.level.grid_width, _cell * model.level.grid_height)
	_origin = Vector2((size.x - board_size.x) / 2.0, (board_area.y - board_size.y) / 2.0)
	_tray_rect = Rect2(0, size.y - tray_h, size.x, tray_h)
	_slot_rects.clear()
	# Tepside yalnız bu bölümde bulunan parça türleri gösterilir.
	var types: Array = []
	for t in TileDefs.TYPE_NAMES:
		if int(model.level.tile_pool.get(t, 0)) > 0:
			types.append(t)
	if types.is_empty():
		types = [TileDefs.Type.STRAIGHT]
	var slot_w := minf(size.x / types.size() - 24.0, 360.0)
	var total := slot_w * types.size() + 24.0 * (types.size() - 1)
	var x := (size.x - total) / 2.0
	for t in types:
		_slot_rects[t] = Rect2(x, _tray_rect.position.y + 12.0, slot_w, tray_h - 24.0)
		x += slot_w + 24.0
	queue_redraw()


func cell_at(pos: Vector2) -> Vector2i:
	var local := (pos - _origin) / _cell
	var c := Vector2i(floori(local.x), floori(local.y))
	return c if model != null and model.in_bounds(c) else Vector2i(-1, -1)


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell))


func tray_type_at(pos: Vector2) -> int:
	for t in _slot_rects:
		if _slot_rects[t].has_point(pos):
			return t
	return -1


func ghost_offset() -> Vector2:
	# Parça parmağın biraz üstünde durur ki parmak altındaki kareyi kapatmasın.
	return Vector2(0, -_cell * 0.55)


# ---------------------------------------------------------------- giriş

func _gui_input(event: InputEvent) -> void:
	if model == null or input_locked:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_press(event.position)
		else:
			_on_release(event.position)
		accept_event()
	elif event is InputEventMouseMotion and not _press.is_empty():
		_on_motion(event.position)
		accept_event()


func _on_press(pos: Vector2) -> void:
	cancel_interaction()
	if model.is_finished():
		return
	if pick_rock:
		pick_rock = false
		rock_tapped.emit(cell_at(pos))
		queue_redraw()
		return
	var t := tray_type_at(pos)
	if t != -1:
		if model.tray_count(t) <= 0:
			rejected.emit("empty_tray")
			return
		_press = {"source": "tray", "type": t, "start": pos}
		_begin_drag(pos)
		return
	var c := cell_at(pos)
	if c.x >= 0 and model.is_fixed(c):
		rejected.emit("fixed")
		return
	if c.x >= 0 and model.has_tile(c):
		_press = {"source": "board", "cell": c, "start": pos}


func _on_motion(pos: Vector2) -> void:
	if _drag.is_empty() and _press.get("source") == "board":
		if pos.distance_to(_press["start"]) > _cell * 0.2:
			_begin_drag(pos)
	if not _drag.is_empty():
		_drag["pos"] = pos
		queue_redraw()


func _begin_drag(pos: Vector2) -> void:
	picked.emit()
	if _press["source"] == "tray":
		_drag = {"source": "tray", "type": _press["type"], "rot": 0, "pos": pos}
	else:
		var c: Vector2i = _press["cell"]
		_drag = {"source": "board", "cell": c, "type": model.tiles[c]["type"],
				"rot": model.tiles[c]["rot"], "pos": pos}
	queue_redraw()


func _on_release(pos: Vector2) -> void:
	var changed := false
	if not _drag.is_empty():
		var target := cell_at(pos + ghost_offset())
		if _drag["source"] == "tray":
			if target.x < 0 and pos.distance_to(_press.get("start", pos)) < _cell * 0.25:
				# Tepsiye sadece dokunuldu: sürüklemeyi göster.
				rejected.emit("tap_tray")
				play_drag_hint(2)
			elif target.x >= 0:
				changed = model.place_from_tray(_drag["type"], target)
				if not changed:
					rejected.emit(_reject_reason(_drag["type"], target))
		else:
			var from: Vector2i = _drag["cell"]
			if target == from:
				pass
			elif target.x >= 0 and model.can_place(target, _drag["type"]):
				changed = model.move_tile(from, target)
				if not changed:
					rejected.emit("no_moves")
			elif target.x < 0:
				# Tahta dışına veya tepsiye bırakıldı: parça tepsiye döner.
				changed = model.return_to_tray(from)
			else:
				rejected.emit(_reject_reason(_drag["type"], target))
	elif _press.get("source") == "board":
		changed = model.rotate_tile(_press["cell"])
		if not changed:
			rejected.emit("no_moves")
	var pop_cell := Vector2i(-1, -1)
	if changed:
		if _drag.get("source") == "tray" or _drag.get("source") == "board":
			pop_cell = cell_at(pos + ghost_offset())
		elif _press.get("source") == "board":
			pop_cell = _press["cell"]
	cancel_interaction()
	if changed:
		_hint_until_ms = 0
		if pop_cell.x >= 0 and model.has_tile(pop_cell):
			_pop(pop_cell)
		board_changed.emit()


## Bırakma neden reddedildi: hamle bitti, nehir/köprü kuralı veya dolu/kapalı kare.
func _reject_reason(type: int, target: Vector2i) -> String:
	if model.moves_left() <= 0:
		return "no_moves"
	if model.can_place(target) and not model.fits(type, target):
		return "bridge_land" if type == TileDefs.Type.BRIDGE else "river_needs_bridge"
	if model.can_place(target, type) and model.moves_left() < model.level.place_cost(target):
		return "dune_cost"
	return "invalid_cell"


# ---------------------------------------------------------------- çizim

const MOD_UNLIT := Color(0.74, 0.7, 0.66)
const MOD_HINT := Color(0.65, 0.85, 1.0, 0.55)


func _draw() -> void:
	if model == null:
		return
	var lvl := model.level
	var board := Rect2(_origin, Vector2(lvl.grid_width, lvl.grid_height) * _cell)
	_draw_frame(board)
	var connected := model.reachable()
	var drag_from: Vector2i = _drag.get("cell", Vector2i(-1, -1)) if _drag.get("source") == "board" else Vector2i(-1, -1)

	# 1) Zemin: tek parça kum. Derin kum aynı zeminin koyu, sıcak tonu; kareler arası dikiş yok.
	var terrain := Art.tex("tiles/terrain.png")
	var ground := Art.tex("tiles/ground.png")
	var deep := Art.tex("tiles/terrain_deep.png")
	for y in range(lvl.grid_height):
		for x in range(lvl.grid_width):
			var c := Vector2i(x, y)
			var r := cell_rect(c)
			if model.is_dune(c):
				if deep != null:
					_ground_region(deep, r, c)
				else:
					_ground_cell(terrain if terrain != null else ground, r, c, Color(1.0, 0.8, 0.52))
					_dune_ripples(r, c)
			elif terrain != null:
				_ground_region(terrain, r, c)
			elif ground != null:
				_ground_cell(ground, r, c, Color.WHITE)
			else:
				draw_rect(r, COL_CELL if (x + y) % 2 == 0 else COL_CELL_ALT)
	# 2) Nehir
	for y in range(lvl.grid_height):
		for x in range(lvl.grid_width):
			var c := Vector2i(x, y)
			if model.is_river(c) and not model.is_blocked(c):
				_draw_water(c, cell_rect(c))
	# 3) Çok hafif kare çizgileri (yerleştirme için yol gösterir, zemini bölmez)
	var line := Color(0.35, 0.24, 0.14, 0.10)
	for x in range(1, lvl.grid_width):
		var px := board.position.x + x * _cell
		draw_line(Vector2(px, board.position.y + 6.0), Vector2(px, board.end.y - 6.0), line, 2.0)
	for y in range(1, lvl.grid_height):
		var py := board.position.y + y * _cell
		draw_line(Vector2(board.position.x + 6.0, py), Vector2(board.end.x - 6.0, py), line, 2.0)
	# 4) Kum bedeli rozetleri ve kayalar (nesneler zeminin üstünde, gölgeli)
	for y in range(lvl.grid_height):
		for x in range(lvl.grid_width):
			var c := Vector2i(x, y)
			if model.is_dune(c) and not model.tiles.has(c):
				_draw_chip(cell_rect(c), "%d" % LevelData.DUNE_COST, Color("#b9852a"))
			if model.is_blocked(c):
				_draw_blocked(cell_rect(c))
				if pick_rock:
					# Kazma hedefi: kayaların etrafında nabız gibi atan halka
					var pr := cell_rect(c)
					var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
					draw_arc(pr.get_center(), pr.size.x * (0.42 + 0.05 * k), 0.0, TAU, 40, Color(1.0, 0.8, 0.3, 0.6 + 0.4 * k), 5.0, true)

	if show_hint:
		for h in hint:
			var hc: Vector2i = h["cell"]
			var placed_ok: bool = model.has_tile(hc) and model.cell_mask(hc) == TileDefs.mask_of(h["type"], h["rot"])
			if not placed_ok:
				_draw_tile(cell_rect(hc), h["type"], TileDefs.mask_of(h["type"], h["rot"]), MOD_HINT)

	for c in model.tiles:
		if c == drag_from:
			continue
		var t: Dictionary = model.tiles[c]
		var tr_rect := cell_rect(c)
		var ps := _pop_scale(c)
		if ps != 1.0:
			tr_rect = tr_rect.grow(tr_rect.size.x * (ps - 1.0) / 2.0)
		var fixed := model.is_fixed(c)
		var tint := Color.WHITE if connected.has(c) else MOD_UNLIT
		if fixed:
			tint *= Color(0.82, 0.78, 0.74)   # eski yol: taşlaşmış, soluk
		_draw_tile(tr_rect, t["type"], TileDefs.mask_of(t["type"], t["rot"]), tint)
		if fixed:
			_draw_fixed_marks(tr_rect)
		# Renk körü dostu: bağlı yolda renkten bağımsız beyaz noktalar
		if connected.has(c) and UiKit.setting("colorblind"):
			var m := TileDefs.mask_of(t["type"], t["rot"])
			for d in TileDefs.DIRS:
				if m & d:
					var o := Vector2(TileDefs.dir_offset(d)) * tr_rect.size.x * 0.25
					draw_circle(tr_rect.get_center() + o, tr_rect.size.x * 0.05, Color(1, 1, 1, 0.9))
			draw_circle(tr_rect.get_center(), tr_rect.size.x * 0.05, Color(1, 1, 1, 0.9))

	_draw_hub(lvl.start_cell, COL_START, "start", true)
	_draw_hub(lvl.goal_cell, COL_GOAL, "goal", connected.has(lvl.goal_cell))
	for p in lvl.points_of_interest:
		_draw_hub(p, COL_POI, "poi", connected.has(p))
	for o in lvl.oasis_cells:
		_draw_hub(o, COL_OASIS, "oasis", model.oasis_reached(o))
		if not model.oasis_reached(o):
			_draw_chip(cell_rect(o), "+%d" % LevelData.OASIS_BONUS, COL_OASIS)

	_draw_dust()
	_draw_advice()
	_draw_route_anim()
	_draw_tray()
	_draw_tutorial()

	if not _drag.is_empty():
		var gpos: Vector2 = _drag["pos"] + ghost_offset()
		var target := cell_at(gpos)
		# Gölge, parça bırakılınca alacağı yönde çizilir; görülen ile olan aynı kalır.
		var ghost_rot: int = _drag["rot"]
		if target.x >= 0 and target != drag_from:
			var ok := model.can_place(target, _drag["type"]) and model.moves_left() >= model.level.place_cost(target)
			draw_rect(cell_rect(target).grow(-3.0), COL_OK if ok else COL_BAD)
			if not ok:
				# Geçersiz kare yalnız renkle değil, çarpı işaretiyle de gösterilir.
				var k := cell_rect(target).grow(-_cell * 0.3)
				draw_line(k.position, k.end, Color(0.55, 0.1, 0.1), 7.0)
				draw_line(Vector2(k.end.x, k.position.y), Vector2(k.position.x, k.end.y), Color(0.55, 0.1, 0.1), 7.0)
			if ok:
				ghost_rot = model.best_rotation(_drag["type"], target, drag_from)
		var ghost := Rect2(gpos - Vector2(_cell, _cell) * 0.5, Vector2(_cell, _cell))
		draw_rect(ghost.grow(-6.0), Color(1, 1, 1, 0.3))
		_draw_tile(ghost, _drag["type"], TileDefs.mask_of(_drag["type"], ghost_rot), Color(1, 1, 1, 0.92))


## Derin kum: koyu turuncu kum ve köşede "2" hamle bedeli rozeti.
## Aynı dokuyu kareye, komşu karelerle ayna simetrik döşer: kenarlar birbirine dikişsiz oturur.
func _ground_cell(t: Texture2D, r: Rect2, c: Vector2i, mod: Color) -> void:
	var ts := t.get_size()
	var src := Rect2(6, 6, ts.x - 12, ts.y - 12)
	var sx := -1.0 if c.x % 2 == 1 else 1.0
	var sy := -1.0 if c.y % 2 == 1 else 1.0
	draw_set_transform(r.get_center(), 0.0, Vector2(sx, sy))
	draw_texture_rect_region(t, Rect2(-r.size / 2.0 - Vector2(0.5, 0.5), r.size + Vector2.ONE), src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Kesintisiz büyük doku (terrain): her kare dokunun kendi konumuna düşen parçasını alır.
func _ground_region(t: Texture2D, r: Rect2, c: Vector2i) -> void:
	const PER := 3   # dokunun bir kenarı kaç kareye yayılır
	var ts := t.get_size()
	var part := ts / PER
	var src := Rect2(Vector2(posmod(c.x, PER), posmod(c.y, PER)) * part, part)
	draw_texture_rect_region(t, r.grow(0.5), src)


## Derin kum dokusu yokken: rüzgar dalgası çizgileri.
func _dune_ripples(r: Rect2, c: Vector2i) -> void:
	var col := Color(0.55, 0.33, 0.12, 0.22)
	for i in range(3):
		var pts := PackedVector2Array()
		var y := r.position.y + r.size.y * (0.25 + 0.25 * i)
		for k in range(9):
			var f := float(k) / 8.0
			pts.append(Vector2(r.position.x + r.size.x * f, y + sin(f * TAU + c.x * 1.7 + i) * r.size.y * 0.05))
		draw_polyline(pts, col, maxf(2.0, r.size.x * 0.025))


## Tahta çerçevesi: görsel paketinde ui/board_frame.png varsa dokuz parçalı çizilir; yoksa ahşap çerçeve.
func _draw_frame(board: Rect2) -> void:
	var outer := board.grow(_cell * 0.16)
	var t := Art.tex("ui/board_frame.png")
	if t != null:
		var sb := StyleBoxTexture.new()
		sb.texture = t
		var m := t.get_size().x * 0.09
		sb.texture_margin_left = m
		sb.texture_margin_right = m
		sb.texture_margin_top = m
		sb.texture_margin_bottom = m
		draw_style_box(sb, outer.grow(_cell * 0.06))
		return
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color("#7a4f2c")
	wood.set_corner_radius_all(int(_cell * 0.22))
	wood.border_color = Color("#3a2318")
	wood.set_border_width_all(4)
	wood.shadow_color = Color(0, 0, 0, 0.35)
	wood.shadow_size = 14
	wood.shadow_offset = Vector2(0, 8)
	draw_style_box(wood, outer)
	# İç pervaz ve kilim taşları
	draw_rect(board.grow(_cell * 0.05), Color("#a8713f"), false, maxf(3.0, _cell * 0.03))
	var n := 0
	var step := _cell * 0.5
	var x := outer.position.x + step
	while x < outer.end.x - step * 0.5:
		var col := Color("#2fa39a") if n % 2 == 0 else Color("#e0a93b")
		_diamond(Vector2(x, (outer.position.y + board.position.y) / 2.0), _cell * 0.045, col)
		_diamond(Vector2(x, (outer.end.y + board.end.y) / 2.0), _cell * 0.045, col)
		x += step
		n += 1
	var y := outer.position.y + step
	while y < outer.end.y - step * 0.5:
		var col := Color("#c8653a") if n % 2 == 0 else Color("#e0a93b")
		_diamond(Vector2((outer.position.x + board.position.x) / 2.0, y), _cell * 0.045, col)
		_diamond(Vector2((outer.end.x + board.end.x) / 2.0, y), _cell * 0.045, col)
		y += step
		n += 1


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


## Nesnenin altına yumuşak temas gölgesi (nesneler zemine "otursun").
func _contact_shadow(r: Rect2, scale: float = 1.0) -> void:
	var c := r.get_center() + Vector2(r.size.x * 0.05, r.size.y * 0.28)
	draw_set_transform(c, 0.0, Vector2(1.0, 0.38))
	for i in range(3):
		draw_circle(Vector2.ZERO, r.size.x * 0.36 * scale * (1.0 - i * 0.18), Color(0.23, 0.13, 0.06, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Eski yol parçası: dört köşede çivi başı (oynatılamaz olduğunu gösterir).
func _draw_fixed_marks(r: Rect2) -> void:
	var rad := r.size.x * 0.055
	for k in [Vector2(0.14, 0.14), Vector2(0.86, 0.14), Vector2(0.14, 0.86), Vector2(0.86, 0.86)]:
		var p: Vector2 = r.position + r.size * k
		draw_circle(p + Vector2(1.5, 2.0), rad, Color(0, 0, 0, 0.3))
		draw_circle(p, rad, Color("#3a2318"))
		draw_circle(p, rad * 0.7, Color("#8c7b6b"))
		draw_circle(p - Vector2(rad, rad) * 0.25, rad * 0.25, Color(1, 1, 1, 0.6))


## Kare köşesinde küçük yazılı rozet (hamle bedeli, vaha bonusu).
func _draw_chip(r: Rect2, text: String, color: Color) -> void:
	var font := get_theme_default_font()
	var rad := r.size.x * 0.17
	var p := r.position + Vector2(r.size.x - rad * 1.15, r.size.y - rad * 1.15)
	draw_circle(p, rad, Color(0.17, 0.15, 0.13))
	draw_circle(p, rad * 0.82, color)
	var fs := int(rad * 1.25)
	if fs < 4:
		return   # ilk karede alan henüz boyutlanmamış olabilir
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p + Vector2(-w / 2.0, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_blocked(r: Rect2) -> void:
	# Kaidesiz kaya nesnesi tercih edilir (tiles/rock_obj.png); yoksa yolculuktaki kaya kullanılır.
	var rock := Art.tex("tiles/rock_obj.png")
	if rock == null:
		rock = Art.tex("journey/obstacle_rock.png")
	if rock != null:
		_contact_shadow(r)
		Art.draw_fit(self, rock, r, 0.92, Color.WHITE, Vector2(0, -r.size.y * 0.04))
		return
	var old := Art.tex("tiles/rock.png")
	if old != null:
		draw_texture_rect(old, r, false)
		return
	draw_rect(r.grow(-3.0), COL_BLOCKED)


## Nehir karesi: komşu nehir kareleri yönünde su şeritleri. Tahta kenarındaki uçlar
## nehir tahtanın dışına akıyormuş gibi kenara kadar uzatılır.
func river_mask(c: Vector2i) -> int:
	var m := 0
	for d in TileDefs.DIRS:
		if model.is_river(c + TileDefs.dir_offset(d)):
			m |= d
	var links := 0
	for d in TileDefs.DIRS:
		if m & d:
			links += 1
	if links < 2:
		for d in TileDefs.DIRS:
			if not model.in_bounds(c + TileDefs.dir_offset(d)) and (links == 0 or m & TileDefs.opposite(d)):
				m |= d
				links += 1
				if links >= 2:
					break
	if links < 2:
		for d in TileDefs.DIRS:
			if not model.in_bounds(c + TileDefs.dir_offset(d)):
				m |= d
				break
	return m


func _draw_water(c: Vector2i, r: Rect2) -> void:
	if Art.draw_strip(self, "water", r, river_mask(c)):
		return
	draw_rect(r.grow(-3.0), COL_WATER)


## Parça çizimi. modulate: bağlı (beyaz), bağlı değil (soluk), ipucu/gölge (yarı saydam).
func _draw_tile(rect: Rect2, type: int, mask: int, modulate: Color) -> void:
	if type == TileDefs.Type.BRIDGE:
		var bridge := Art.tex("tiles/bridge.png")
		if bridge != null:
			var angle := 0.0 if mask & TileDefs.N else PI / 2.0
			# Kalaslar suyun tamamını örtsün diye köprü enine biraz genişletilir.
			Art.draw_rotated(self, bridge, rect.get_center(), Vector2(rect.size.x * 1.45, rect.size.y), angle, modulate)
			return
	if Art.draw_strip(self, "road", rect, mask, modulate):
		return
	_draw_road(rect, mask, COL_ROAD_ON if modulate == Color.WHITE else COL_ROAD)


func _draw_road(rect: Rect2, mask: int, color: Color) -> void:
	var center := rect.get_center()
	var w := rect.size.x * 0.28
	for d in TileDefs.DIRS:
		if mask & d:
			var end := center + Vector2(TileDefs.dir_offset(d)) * rect.size.x * 0.5
			draw_line(center, end, color, w)
	draw_circle(center, w * 0.5, color)


const HUB_TEX := {"start": "hubs/village.png", "goal": "hubs/city.png", "poi": "hubs/market.png", "oasis": "hubs/oasis.png"}


func _draw_hub(c: Vector2i, color: Color, kind: String, lit: bool) -> void:
	var r := cell_rect(c)
	var center := r.get_center()
	var t := Art.tex(HUB_TEX[kind])
	if t == null and kind == "oasis":
		t = Art.tex("town/kuyu_3.png")
	if t != null:
		_contact_shadow(r, 1.15)
		if lit:
			# Bağlı hedefin arkasında yumuşak altın parıltı
			for i in range(4):
				draw_circle(center, r.size.x * (0.62 - i * 0.07), Color(1.0, 0.82, 0.35, 0.1))
		Art.draw_fit(self, t, r, 1.08, Color.WHITE if lit else Color(0.78, 0.74, 0.7))
		# Renk kodu (renk körü dostu şekille birlikte): küçük işaret rozet
		var badge := center + Vector2(r.size.x * 0.34, -r.size.y * 0.34)
		var cb := UiKit.setting("colorblind")
		var br := r.size.x * (0.15 if cb else 0.11)
		draw_circle(badge, br, Color(0.17, 0.15, 0.13))
		draw_circle(badge, br * 0.78, color)
		_badge_symbol(kind, badge, br * 0.55)
		return
	var rad := r.size.x * 0.36
	var col := color if lit else color.darkened(0.35)
	draw_circle(center, rad, col)


## Rozet içindeki şekil: renkten bağımsız ayırt etmek için (köy nokta, şehir bayrak, pazar elmas, vaha damla).
func _badge_symbol(kind: String, c: Vector2, s: float) -> void:
	var w := Color.WHITE
	match kind:
		"start":
			draw_circle(c, s * 0.5, w)
		"goal":
			draw_line(c + Vector2(-s * 0.4, s * 0.7), c + Vector2(-s * 0.4, -s * 0.7), w, maxf(2.0, s * 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, -s * 0.7), c + Vector2(s * 0.7, -s * 0.35), c + Vector2(-s * 0.4, 0)]), w)
		"poi":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.7), c + Vector2(s * 0.6, 0), c + Vector2(0, s * 0.7), c + Vector2(-s * 0.6, 0)]), w)
		"oasis":
			draw_circle(c + Vector2(0, s * 0.2), s * 0.45, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.75), c + Vector2(s * 0.42, s * 0.1), c + Vector2(-s * 0.42, s * 0.1)]), w)


func _draw_tray() -> void:
	var font := get_theme_default_font()
	var ground := Art.tex("tiles/ground.png")
	for t in _slot_rects:
		var r: Rect2 = _slot_rects[t]
		var count := model.tray_count(t)
		var dragging_this: bool = _drag.get("source") == "tray" and _drag.get("type") == t
		var shown := count - (1 if dragging_this else 0)
		# Tepsi kutusu: koyu deri kart; boşalınca soluk
		var slot := UiKit.card_style("dark", 0)
		if count <= 0:
			slot = slot.duplicate()
			(slot as StyleBox).set("modulate_color", Color(0.6, 0.58, 0.55))
		draw_style_box(slot, r)
		var icon_size := minf(r.size.y * 0.7, r.size.x * 0.5)
		var icon := Rect2(r.position + Vector2(r.size.x * 0.08, (r.size.y - icon_size) / 2.0), Vector2(icon_size, icon_size))
		var mod := Color.WHITE if shown > 0 else Color(0.45, 0.42, 0.4)
		var sand := Art.tex("tiles/terrain.png")
		if sand != null:
			# Tahtadaki kumla aynı doku; kenarı yumuşak, yuvarlak köşeli kare
			var isb := StyleBoxTexture.new()
			isb.texture = sand
			isb.region_rect = Rect2(Vector2.ZERO, sand.get_size() * 0.25)
			isb.modulate_color = mod
			draw_style_box(isb, icon)
			draw_rect(icon, Color(0.23, 0.14, 0.09, 0.9), false, 3.0)
		elif ground != null:
			draw_texture_rect(ground, icon, false, mod)
		else:
			draw_rect(icon, COL_CELL if shown > 0 else COL_CELL.darkened(0.5))
		if t == TileDefs.Type.BRIDGE:
			Art.draw_strip(self, "water", icon, TileDefs.E | TileDefs.W, mod)
		_draw_tile(icon, t, TileDefs.mask_of(t, 0), mod)
		var text_pos := Vector2(icon.end.x + 20.0, r.get_center().y + 22.0)
		draw_string(font, text_pos, "× %d" % shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 64,
				UiKit.TEXT if shown > 0 else UiKit.MUTED)


# ---------------------------------------------------------------- öğretim ipuçları

func play_drag_hint(cycles: int = 2) -> void:
	_hint_until_ms = Time.get_ticks_msec() + cycles * HINT_CYCLE_MS
	queue_redraw()


func _process(_delta: float) -> void:
	if model != null and (_drag_hint_active() or _rotate_hint_cell().x >= 0 or not model.level.river_cells.is_empty()
			or not _pops.is_empty() or not _dust.is_empty() or _route_t0 >= 0 or _advice_active() or pick_rock):
		queue_redraw()


# ---------------------------------------------------------------- animasyonlar

## Parça yerine oturunca küçük zıplama ve toz bulutu.
func _pop(c: Vector2i) -> void:
	if UiKit.reduce_motion():
		return
	var now := Time.get_ticks_msec()
	_pops[c] = now
	_dust.append({"pos": cell_rect(c).get_center(), "t0": now})


func _pop_scale(c: Vector2i) -> float:
	if not _pops.has(c):
		return 1.0
	var t := float(Time.get_ticks_msec() - int(_pops[c])) / POP_MS
	if t >= 1.0:
		_pops.erase(c)
		return 1.0
	return 1.0 + 0.16 * sin(t * PI) * (1.0 - t * 0.4)


func _draw_dust() -> void:
	var now := Time.get_ticks_msec()
	var keep: Array = []
	for d in _dust:
		var t := float(now - int(d["t0"])) / DUST_MS
		if t >= 1.0:
			continue
		keep.append(d)
		for k in range(6):
			var a := TAU * k / 6.0 + 0.4
			var p: Vector2 = d["pos"] + Vector2(cos(a), sin(a) * 0.6) * _cell * (0.32 + 0.3 * t)
			draw_circle(p, _cell * 0.07 * (1.0 - t), Color(0.93, 0.85, 0.7, 0.7 * (1.0 - t)))
	_dust = keep


## Rota tamamlanınca: yol baştan sona ışıldar, sonra kervan köyden şehre yürür. Bitince route_done.
func play_route() -> void:
	_route = _route_path()
	input_locked = true
	if _route.size() < 2 or UiKit.reduce_motion():
		route_done.emit.call_deferred()
		return
	_route_t0 = Time.get_ticks_msec()


func is_playing_route() -> bool:
	return _route_t0 >= 0


## Köyden hedefe giden hücre dizisi (bağlı rota ağacında genişlik öncelikli arama).
func _route_path() -> Array[Vector2i]:
	var lvl := model.level
	var parent := {lvl.start_cell: lvl.start_cell}
	var queue: Array[Vector2i] = [lvl.start_cell]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == lvl.goal_cell:
			break
		var m := model.cell_mask(cur)
		for d in TileDefs.DIRS:
			if m & d == 0:
				continue
			var n: Vector2i = cur + TileDefs.dir_offset(d)
			if parent.has(n) or not model.in_bounds(n):
				continue
			if model.cell_mask(n) & TileDefs.opposite(d):
				parent[n] = cur
				queue.append(n)
	var out: Array[Vector2i] = []
	if not parent.has(lvl.goal_cell):
		return out
	var c := lvl.goal_cell
	while c != lvl.start_cell:
		out.push_front(c)
		c = parent[c]
	out.push_front(lvl.start_cell)
	return out


## İpucu düğmesi: adımı birkaç saniye gösterir (yerleştir: el animasyonu, döndür: ok halkası, kaldır: kırmızı çarpı).
func show_advice(action: Dictionary, seconds: float = 4.0) -> void:
	_advice = action
	_advice_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	if action.get("kind") == "place":
		_hint_until_ms = _advice_until
	queue_redraw()


func _advice_active() -> bool:
	return not _advice.is_empty() and Time.get_ticks_msec() < _advice_until and not model.is_finished()


func _draw_advice() -> void:
	if not _advice_active():
		return
	var now := Time.get_ticks_msec()
	var c: Vector2i = _advice["cell"]
	var r := cell_rect(c)
	var pulse := 0.5 + 0.5 * sin(now / 160.0)
	match _advice["kind"]:
		"remove":
			draw_rect(r.grow(-4.0), Color(0.85, 0.2, 0.2, 0.25 + 0.2 * pulse), false, 8.0)
			var k := r.grow(-_cell * 0.28)
			draw_line(k.position, k.end, Color(0.9, 0.15, 0.15, 0.9), 10.0)
			draw_line(Vector2(k.end.x, k.position.y), Vector2(k.position.x, k.end.y), Color(0.9, 0.15, 0.15, 0.9), 10.0)
			# Tepsiye doğru ok: "geri koy"
			var to := _tray_rect.get_center()
			var from := r.get_center()
			var t := float(now % 1200) / 1200.0
			draw_line(from, from.lerp(to, 0.25 + 0.5 * t), Color(1, 1, 1, 0.5 * (1.0 - t)), 6.0)
		"rotate":
			draw_arc(r.get_center(), _cell * (0.44 + 0.04 * pulse), 0, TAU, 48, Color(COL_POI, 0.55 + 0.4 * pulse), 8.0)
			draw_arc(r.get_center(), _cell * 0.26, -PI * 0.85, PI * 0.35, 24, Color.WHITE, 7.0)
		"place":
			draw_rect(r.grow(-4.0), Color(0.3, 0.75, 0.45, 0.2 + 0.2 * pulse))


func _draw_route_anim() -> void:
	if _route_t0 < 0:
		return
	var el := Time.get_ticks_msec() - _route_t0
	var n := _route.size()
	# Işık süpürmesi
	var lit := clampf(float(el) / SWEEP_MS, 0.0, 1.0) * n
	for i in range(n):
		if i > lit:
			break
		var a := clampf(lit - i, 0.0, 1.0)
		var c := cell_rect(_route[i]).get_center()
		draw_circle(c, _cell * 0.42, Color(1.0, 0.85, 0.4, 0.16 * a))
		draw_circle(c, _cell * 0.26, Color(1.0, 0.92, 0.6, 0.22 * a))
	# Kervan yürüyüşü
	var wt := clampf(float(el - SWEEP_MS) / WALK_MS, 0.0, 1.0)
	if el >= SWEEP_MS:
		var f := wt * (n - 1)
		var i0 := mini(int(f), n - 2)
		var k := f - i0
		var a := cell_rect(_route[i0]).get_center()
		var b := cell_rect(_route[i0 + 1]).get_center()
		var p := a.lerp(b, k)
		var ang := (b - a).angle()
		var t := Art.tex("caravan/camel_top.png")
		if t == null:
			t = Art.tex("caravan/topdown.png")
		var bob := sin(float(el) / 70.0) * _cell * 0.02
		if t != null:
			var ts := t.get_size()
			var h := _cell * 0.95
			Art.draw_rotated(self, t, p + Vector2(0, bob), Vector2(h * ts.x / ts.y, h), ang + PI / 2.0)
		else:
			draw_circle(p, _cell * 0.2, Color("#b07a45"))
	if el >= SWEEP_MS + WALK_MS + 150:
		_route_t0 = -1
		route_done.emit()


func _drag_hint_active() -> bool:
	if model == null or input_locked or not _drag.is_empty() or model.is_finished():
		return false
	if Time.get_ticks_msec() < _hint_until_ms:
		return true
	var focus := _tutorial_type()
	if focus >= 0:
		return model.placed_count(focus) == 0
	return tutorial_mode == "drag" and model.tiles.is_empty()


## Öğretilecek hedef: çözümde olup henüz doğru yerleşmemiş ilk kare ve türü.
func _next_hint_step() -> Dictionary:
	if _advice_active() and _advice.get("kind") == "place":
		return _advice
	for h in hint:
		var hc: Vector2i = h["cell"]
		if _tutorial_type() >= 0 and h["type"] != _tutorial_type():
			continue
		if model.cell_mask(hc) == TileDefs.mask_of(h["type"], h["rot"]):
			continue
		if model.has_tile(hc) or model.tray_count(h["type"]) <= 0:
			continue
		return h
	return {}


## Öğretilen parça türü ("junction"/"bridge" kipleri), yoksa -1.
func _tutorial_type() -> int:
	match tutorial_mode:
		"junction":
			return TileDefs.Type.JUNCTION
		"bridge":
			return TileDefs.Type.BRIDGE
	return -1


func _rotate_hint_cell() -> Vector2i:
	if tutorial_mode != "rotate" or _rotated_once or model.is_finished() or not _drag.is_empty():
		return Vector2i(-1, -1)
	for h in hint:
		var hc: Vector2i = h["cell"]
		if model.has_tile(hc) and model.tiles[hc]["type"] == h["type"] \
				and model.cell_mask(hc) != TileDefs.mask_of(h["type"], h["rot"]):
			return hc
	return Vector2i(-1, -1)


func _draw_tutorial() -> void:
	var now := Time.get_ticks_msec()
	if _drag_hint_active():
		var step := _next_hint_step()
		if not step.is_empty():
			var t := float(now % HINT_CYCLE_MS) / HINT_CYCLE_MS
			var a: Vector2 = _slot_rects[step["type"]].get_center()
			var b: Vector2 = cell_rect(step["cell"]).get_center()
			var k := smoothstep(0.15, 0.75, t)
			var pos := a.lerp(b, k)
			var alpha := clampf(minf(t / 0.1, (1.0 - t) / 0.15), 0.0, 1.0)
			var r := Rect2(pos - Vector2(_cell, _cell) * 0.45, Vector2(_cell, _cell) * 0.9)
			draw_rect(r, Color(1, 1, 1, 0.3 * alpha))
			_draw_tile(r, step["type"], TileDefs.mask_of(step["type"], step["rot"]), Color(1, 1, 1, 0.85 * alpha))
			# Parmak: parçanın biraz altında içi boş daire
			var finger := pos + Vector2(_cell * 0.25, _cell * 0.45)
			draw_circle(finger, _cell * 0.16, Color(1, 1, 1, 0.55 * alpha))
			draw_arc(finger, _cell * 0.16, 0, TAU, 32, Color(0.2, 0.18, 0.16, 0.8 * alpha), 4.0)
	var rc := _rotate_hint_cell()
	if rc.x >= 0:
		var c := cell_rect(rc).get_center()
		var pulse := 0.5 + 0.5 * sin(now / 180.0)
		draw_arc(c, _cell * (0.44 + 0.04 * pulse), 0, TAU, 48, Color(COL_POI, 0.55 + 0.4 * pulse), 8.0)
		# Saat yönünde dönen ok (gölgeli, kare içinde)
		var rad := _cell * 0.26
		var a0 := -PI * 0.85 + pulse * 0.3
		var a1 := PI * 0.35 + pulse * 0.3
		draw_arc(c, rad, a0, a1, 24, Color(0, 0, 0, 0.45), 11.0)
		draw_arc(c, rad, a0, a1, 24, Color.WHITE, 7.0)
		var tip := c + Vector2(cos(a1), sin(a1)) * rad
		var tangent := Vector2(-sin(a1), cos(a1))
		var normal := Vector2(cos(a1), sin(a1))
		var head := PackedVector2Array([tip + tangent * 16.0, tip - normal * 12.0, tip + normal * 12.0])
		draw_colored_polygon(head, Color.WHITE)
