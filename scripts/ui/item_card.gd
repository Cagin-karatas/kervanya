class_name ItemCard
extends Control
## Koleksiyon parçası kartı: bulunduysa renkli simge, ad ve adet; bulunmadıysa koyu siluet ve "?".

var item := ""
var count := 0
var color := Color.WHITE


func _init(p_item: String = "", p_count: int = 0, p_color: Color = Color.WHITE) -> void:
	item = p_item
	count = p_count
	color = p_color
	custom_minimum_size = Vector2(300, 330)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Bulunan parça: parşömen kart + set renginde çerçeve; bulunmayan: koyu kart
	draw_style_box(UiKit.card_style("paper" if count > 0 else "dark", 0), r)
	if count > 0:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = color
		ring.set_border_width_all(5)
		ring.set_corner_radius_all(30)
		draw_style_box(ring, r.grow(-10))
	var icon_box := Rect2(r.position + Vector2(size.x * 0.15, 24), Vector2(size.x * 0.7, size.y * 0.55))
	var t := Art.tex("collection/%s.png" % item)
	if t == null:
		t = Art.tex("journey/rare.png")
	if t != null:
		var mod := color.lightened(0.35) if count > 0 else Color(0.12, 0.1, 0.08)
		if Art.tex("collection/%s.png" % item) != null and count > 0:
			mod = Color.WHITE
		Art.draw_fit(self, t, icon_box, 1.0, mod)
	var font := get_theme_default_font()
	var label_text := tr("ITEM_" + item.to_upper()) if count > 0 else "?"
	var fs := 34
	var w := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) / 2.0, size.y - 60), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			UiKit.INK if count > 0 else UiKit.MUTED)
	if count > 0:
		var c := "x%d" % count
		var cw := font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(font, Vector2((size.x - cw) / 2.0, size.y - 22), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UiKit.INK_MUTED)
