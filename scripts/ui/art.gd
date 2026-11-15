class_name Art
extends RefCounted
## Oyun görselleri (assets/art). tools/import_art.py ile AI çizimlerinden üretilir.
## Doku bulunamazsa null döner; çizen kod o durumda eski vektör çizime düşer.

const ROOT := "res://assets/art/"

static var _cache: Dictionary = {}


static func tex(rel: String) -> Texture2D:
	if _cache.has(rel):
		return _cache[rel]
	var path := ROOT + rel
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[rel] = t
	return t


## Dokuyu merkez etrafında döndürüp verilen boyutta çizer (canvas: CanvasItem).
## inset_y: dokunun üst/alt kenarından atlanacak piksel (kenar yumuşatması dikiş çizgisi yapmasın).
static func draw_rotated(canvas: CanvasItem, t: Texture2D, center: Vector2, size: Vector2,
		angle: float, modulate := Color.WHITE, inset_y := 0.0) -> void:
	if t == null:
		return
	canvas.draw_set_transform(center, angle, Vector2.ONE)
	var ts := t.get_size()
	canvas.draw_texture_rect_region(t, Rect2(-size / 2.0, size), Rect2(0, inset_y, ts.x, ts.y - inset_y * 2.0), modulate)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Dokuyu kutuya oranını bozmadan sığdırıp ortalar (scale < 1 kenar boşluğu bırakır).
static func draw_fit(canvas: CanvasItem, t: Texture2D, box: Rect2, scale := 1.0,
		modulate := Color.WHITE, offset := Vector2.ZERO) -> void:
	if t == null:
		return
	var ts := t.get_size()
	var s := minf(box.size.x / ts.x, box.size.y / ts.y) * scale
	var sz := ts * s
	canvas.draw_texture_rect(t, Rect2(box.get_center() - sz / 2.0 + offset, sz), false, modulate)


## Yön bitinden (TileDefs.N/E/S/W) "yukarı bakan yarım şerit" dokusunun dönüş açısı.
static func dir_angle(d: int) -> float:
	match d:
		TileDefs.E:
			return PI / 2.0
		TileDefs.S:
			return PI
		TileDefs.W:
			return -PI / 2.0
	return 0.0


## Yarım şerit + orta disk tekniğiyle bir hücrede yol/nehir çizer.
## mask: açık yönler. prefix: "road" veya "water".
static func draw_strip(canvas: CanvasItem, prefix: String, rect: Rect2, mask: int,
		modulate := Color.WHITE) -> bool:
	var half := tex("tiles/%s_half.png" % prefix)
	var center_tex := tex("tiles/%s_center.png" % prefix)
	if half == null or center_tex == null:
		return false
	var c := rect.get_center()
	var cell := rect.size.x
	var count := 0
	for d in TileDefs.DIRS:
		if mask & d:
			count += 1
			# Yarım dokunun merkezi, kare merkezinden ilgili kenara doğru çeyrek kare uzakta.
			var off := Vector2(TileDefs.dir_offset(d)) * cell * 0.25
			draw_rotated(canvas, half, c + off, Vector2(cell, cell * 0.5), dir_angle(d), modulate, 1.5)
	# Düz geçişte (iki zıt yön) disk gerekmez; köşe, kavşak ve uçlarda dikişi kapatır.
	var straight := mask == (TileDefs.N | TileDefs.S) or mask == (TileDefs.E | TileDefs.W)
	if not straight or count == 0:
		var ds := center_tex.get_size() * (cell / 256.0)
		canvas.draw_texture_rect(center_tex, Rect2(c - ds / 2.0, ds), false, modulate)
	return true
