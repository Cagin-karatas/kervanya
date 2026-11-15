class_name StarRow
extends Control
## Yazı tipinden bağımsız çizilen 0-3 yıldız göstergesi.

var stars: int = 0:
	set(v):
		stars = v
		queue_redraw()
var star_size: float = 56.0
## Animasyon: 0..3 arası; i. yıldız reveal > i olunca büyüyerek belirir. -1 = animasyonsuz.
var reveal: float = -1.0:
	set(v):
		reveal = v
		queue_redraw()


func _init(p_stars: int = 0, p_size: float = 56.0) -> void:
	stars = p_stars
	star_size = p_size
	custom_minimum_size = Vector2(p_size * 3.6, p_size * 1.1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var gap := star_size * 1.2
	var start_x := (size.x - gap * 2.0) / 2.0
	for i in range(3):
		var center := Vector2(start_x + gap * i, size.y / 2.0)
		var full := i < stars
		var sc := 1.0
		if reveal >= 0.0 and full:
			var k := clampf(reveal - i, 0.0, 1.0)
			full = k > 0.0
			# Belirirken büyüyüp yerine oturur.
			sc = 0.0 if k <= 0.0 else (1.0 + 0.35 * sin(k * PI)) * minf(1.0, k * 2.5)
		var es := Art.tex("ui/star_empty.png")
		if es != null and not full or (es != null and sc < 1.0):
			Art.draw_fit(self, es, Rect2(center - Vector2(star_size, star_size) * 0.55, Vector2(star_size, star_size) * 1.1),
					1.0, Color(1, 1, 1, 0.55))
		var t := Art.tex("ui/star_full.png")
		if t != null:
			if full and sc > 0.0:
				var half := Vector2(star_size, star_size) * 0.55 * sc
				Art.draw_fit(self, t, Rect2(center - half, half * 2.0), 1.0)
			continue
		var col := UiKit.ACCENT if i < stars else Color(1, 1, 1, 0.18)
		draw_colored_polygon(_star_points(center, star_size * 0.5, star_size * 0.22), col)


static func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in range(10):
		var r := outer if k % 2 == 0 else inner
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts
