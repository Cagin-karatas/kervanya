class_name Backdrop
extends Control
## Ekran arka planı. Görsel paketinde sahne görseli varsa (ui/bg_<ad>.png) onu ekranı
## kaplayacak şekilde çizer; yoksa sıcak bir gradyan ve çok hafif kilim yıldızları.

const TOP := Color("#3d2c22")
const BOTTOM := Color("#24190f")
const STAR := Color(0.88, 0.66, 0.23, 0.05)

var key := ""


func _init(p_key: String = "") -> void:
	key = p_key if not p_key.is_empty() else "plain"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var t: Texture2D = Art.tex("ui/bg_%s.png" % key) if not key.is_empty() else null
	if t != null:
		# "cover": oranı koruyarak ekranı tamamen kapla, taşanı kırp.
		var ts := t.get_size()
		var s := maxf(size.x / ts.x, size.y / ts.y)
		var sz := ts * s
		draw_texture_rect(t, Rect2((size - sz) / 2.0, sz), false)
		# Yazı okunurluğu için hafif karartma (sahneye göre)
		var dim: float = {"menu": 0.18, "town": 0.15, "puzzle": 0.22, "plain": 0.0}.get(key, 0.3)
		if dim > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.06, 0.03, dim))
		return
	var steps := 24
	for i in range(steps):
		var y0 := size.y * i / steps
		draw_rect(Rect2(0, y0, size.x, size.y / steps + 1.0), TOP.lerp(BOTTOM, float(i) / (steps - 1)))
	# Seyrek sekiz köşeli yıldız deseni
	var gap := 220.0
	var row := 0
	var y := gap * 0.5
	while y < size.y:
		var x := gap * (0.5 if row % 2 == 0 else 1.0)
		while x < size.x:
			_star(Vector2(x, y), 34.0)
			x += gap
		y += gap * 0.85
		row += 1


func _star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for k in range(16):
		var rr := r if k % 2 == 0 else r * 0.55
		var a := k * PI / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, STAR)
