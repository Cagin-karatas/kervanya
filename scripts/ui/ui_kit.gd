class_name UiKit
extends RefCounted
## Ortak arayüz yardımcıları: renkler, güvenli alan, butonlar, kartlar, başlık çubuğu.
## Buton ve kartlar tools/gen_art.py'nin ürettiği 9 parçalı dokularla çizilir (ui/btn_*.png, ui/panel_*.png).

const BG := Color("#2b2622")
const PANEL := Color("#3a332d")
const TEXT := Color("#f3ead9")
const MUTED := Color("#a79a88")
const ACCENT := Color("#e0a93b")
const INK := Color("#3a2318")        # parşömen kart üstündeki yazı
const INK_MUTED := Color("#7a5a40")


## Arka plan + güvenli alan kenar boşlukları + dikey kutu kurar, kutuyu döndürür.
static func build_screen(root: Control, separation: int = 24, backdrop: String = "") -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(Backdrop.new(backdrop))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := safe_margins(root)
	margin.add_theme_constant_override("margin_left", 32 + int(safe.x))
	margin.add_theme_constant_override("margin_top", 32 + int(safe.y))
	margin.add_theme_constant_override("margin_right", 32 + int(safe.z))
	margin.add_theme_constant_override("margin_bottom", 32 + int(safe.w))
	root.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	margin.add_child(box)
	return box


## Başlık çubuğu: solda geri düğmesi, ortada kurdeleli başlık. Ekranın en üstüne konur.
static func header(title: String, back_text: String, on_back: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var back := button(back_text, on_back, 96, "secondary")
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 200
	back.add_theme_font_size_override("font_size", int(36 * text_scale()))
	row.add_child(back)
	var t := label(title, 60, Color("#fff1cf"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.add_theme_color_override("font_outline_color", Color(0.23, 0.12, 0.06))
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	t.add_theme_constant_override("shadow_offset_y", 5)
	row.add_child(t)
	# Başlığı ortalamak için geri düğmesi kadar boşluk
	var pad := Control.new()
	pad.custom_minimum_size.x = 200
	row.add_child(pad)
	return row


## Kart arka planı. kind: "dark" (koyu deri, altın çizgi) ya da "paper" (parşömen).
static func card_style(kind: String = "dark", pad: int = 24) -> StyleBox:
	var t := Art.tex("ui/panel_%s.png" % ("paper" if kind == "paper" else "card"))
	if t != null:
		var sb := StyleBoxTexture.new()
		sb.texture = t
		sb.set_texture_margin_all(44)
		sb.set_content_margin_all(pad)
		sb.content_margin_left = pad + 6
		sb.content_margin_right = pad + 6
		return sb
	var f := StyleBoxFlat.new()
	f.bg_color = Color("#f3e2bf") if kind == "paper" else PANEL
	f.set_corner_radius_all(28)
	f.set_content_margin_all(pad)
	return f


## Kurdele başlık (sonuç ekranı): kırmızı kurdele üstünde büyük yazı. good=false ise gri-kahve.
static func ribbon(text: String, good: bool = true) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 150)
	var t := TextureRect.new()
	t.texture = Art.tex("ui/ribbon.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_left = -30
	t.offset_right = 30
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not good:
		t.modulate = Color(0.55, 0.5, 0.48)
	holder.add_child(t)
	var l := label(text, 64, Color("#fff4dc"))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -12
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0.35, 0.1, 0.05))
	l.add_theme_constant_override("outline_size", 12)
	holder.add_child(l)
	return holder


## Kare kısayol düğmesi: üstte ikon, altta yazı (ana menü). Yazı testlerde düğmeyi bulmak için aynen kalır.
static func tile(text: String, icon_rel: String, on_pressed: Callable, kind: String = "secondary") -> Button:
	var b := button(text, on_pressed, 168, kind)
	b.icon = Art.tex(icon_rel)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 92)
	b.add_theme_constant_override("h_separation", 2)
	b.add_theme_font_size_override("font_size", int(30 * text_scale()))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st).duplicate() as StyleBox
		sb.content_margin_top = 14 if not st.begins_with("pressed") and st != "hover_pressed" else 22
		b.add_theme_stylebox_override(st, sb)
	return b


## İlerleme çubuğu: koyu yuva, parlak kenarlı renkli dolgu.
static func style_bar(bar: ProgressBar, col: Color = ACCENT) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(12)
	fill.border_color = col.lightened(0.35)
	fill.border_width_top = 3
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.05, 0.03, 0.7)
	bg.border_color = Color("#3a2318")
	bg.set_border_width_all(3)
	bg.set_corner_radius_all(12)
	bar.add_theme_stylebox_override("background", bg)


## Bölüm başlığı (kart grupları üstünde küçük altın yazı).
static func section(text: String) -> Label:
	var l := label(text, 34, Color("#ffd36e"), HORIZONTAL_ALIGNMENT_LEFT)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	l.add_theme_constant_override("outline_size", 8)
	return l


## İkonlu küçük gösterge (hamle, altın): koyu hap içinde ikon + sayı.
static func pill(icon_rel: String, text: String, font_size: int = 40) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.06, 0.03, 0.72)
	sb.border_color = Color("#c9963f")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(40)
	sb.content_margin_left = 14
	sb.content_margin_right = 26
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var ic := icon(icon_rel, font_size * 1.3)
	if ic != null:
		row.add_child(ic)
	var l := label(text, font_size, Color("#fff1cf"))
	l.name = "Text"
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return p


## Mobilde çentik/gezinme çubuğu boşlukları (sol, üst, sağ, alt) görünüm biriminde.
static func safe_margins(node: Control) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var vp := node.get_viewport_rect().size
	var sx := vp.x / float(win.x)
	var sy := vp.y / float(win.y)
	return Vector4(
		maxf(0.0, safe.position.x * sx),
		maxf(0.0, safe.position.y * sy),
		maxf(0.0, (win.x - safe.end.x) * sx),
		maxf(0.0, (win.y - safe.end.y) * sy))


static func button(text: String, on_pressed: Callable, min_height: int = 120, kind: String = "primary") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", int(44 * text_scale()))
	style_button(b, kind)
	b.pressed.connect(_tap_sound)
	b.pressed.connect(on_pressed)
	return b


const BTN := Color("#c8653a")
const BTN_EDGE := Color("#4a2a1a")


static func _box(bg: Color, bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = BTN_EDGE
	sb.set_border_width_all(4)
	sb.border_width_bottom = bottom
	sb.set_corner_radius_all(26)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func _tex_box(rel: String) -> StyleBoxTexture:
	var t := Art.tex(rel)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = 46
	sb.texture_margin_right = 46
	sb.texture_margin_top = 34
	sb.texture_margin_bottom = 40
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 8
	sb.content_margin_bottom = 18
	return sb


## Görsel paketle uyumlu buton: parlak üst yüz, koyu alt kenar, basılınca "iner".
## kind: primary (kiremit), secondary (turkuaz), gold (altın, koyu yazı).
static func style_button(b: Button, kind: String = "primary") -> void:
	var tex_kind := "disabled" if kind == "disabled_look" else kind
	var normal := _tex_box("ui/btn_%s.png" % tex_kind)
	if normal != null:
		var pressed := _tex_box("ui/btn_%s_pressed.png" % tex_kind)
		pressed.content_margin_top = 18
		pressed.content_margin_bottom = 8
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", normal)
		b.add_theme_stylebox_override("pressed", pressed)
		b.add_theme_stylebox_override("hover_pressed", pressed)
		b.add_theme_stylebox_override("disabled", _tex_box("ui/btn_disabled.png"))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var dark := kind == "gold"
		b.add_theme_color_override("font_color", INK if dark else Color("#fff6e6"))
		b.add_theme_color_override("font_hover_color", INK if dark else Color.WHITE)
		b.add_theme_color_override("font_pressed_color", INK if dark else Color("#ffe9c9"))
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
		b.add_theme_color_override("font_outline_color", Color(1, 0.95, 0.8, 0.5) if dark else Color(0.25, 0.12, 0.06, 0.85))
		b.add_theme_constant_override("outline_size", 4 if dark else 8)
		return
	b.add_theme_stylebox_override("normal", _box(BTN, 10))
	b.add_theme_stylebox_override("hover", _box(BTN.lightened(0.08), 10))
	b.add_theme_stylebox_override("pressed", _box(BTN.darkened(0.15), 4))
	b.add_theme_stylebox_override("hover_pressed", _box(BTN.darkened(0.15), 4))
	b.add_theme_stylebox_override("disabled", _box(Color("#5d554d"), 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("#fff6e6"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#ffe9c9"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.06, 0.8))
	b.add_theme_constant_override("outline_size", 6)


static func _tap_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var am := tree.root.get_node_or_null("AudioManager") if tree != null else null
	if am != null:
		am.play_sfx("ui_tap")


static func label(text: String, font_size: int = 40, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", int(font_size * text_scale()))
	l.add_theme_color_override("font_color", color)
	return l


## Erişilebilirlik ayarları (Ayarlar ekranı). Kayıt yokken (testler) varsayılan kapalı.
static func setting(key: String) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gs = tree.root.get_node_or_null("GameState") if tree != null else null
	if gs == null:
		return false
	return bool(gs.data.get("settings", {}).get(key, false))


static func text_scale() -> float:
	return 1.15 if setting("large_text") else 1.0


static func reduce_motion() -> bool:
	return setting("reduce_motion")


## Ekranın üstünde karartılmış soru penceresi. Evet'e basılırsa true döner (await ile).
static func ask(parent: Node, title: String, body: String, yes_text: String, no_text: String) -> bool:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.name = "AskDialog"
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", card_style("paper", 44))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 0)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	panel.add_child(box)
	box.add_child(label(title, 60, Color("#b04a28")))
	box.add_child(label(body, 38, INK))
	var state := {"done": false, "yes": false}
	box.add_child(button(yes_text, func() -> void:
		state["done"] = true
		state["yes"] = true, 130))
	box.add_child(button(no_text, func() -> void:
		state["done"] = true, 110, "secondary"))
	# Panel, içerik boyutu belli olunca ortalanır.
	await parent.get_tree().process_frame
	panel.position = (root.size - panel.size) / 2.0
	while not state["done"]:
		await parent.get_tree().process_frame
	root.queue_free()
	return state["yes"]


## Tek düğmeli bilgi kartı (ilk kez ipuçları). icon_rel verilirse üstte simge. await ile beklenir.
static func tip(parent: Node, title: String, body: String, icon_rel: String = "") -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.name = "TipDialog"
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", card_style("paper", 44))
	panel.custom_minimum_size = Vector2(880, 0)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	if not icon_rel.is_empty():
		var ic := icon(icon_rel, 150)
		if ic != null:
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			box.add_child(ic)
	box.add_child(label(title, 56, Color("#b04a28")))
	box.add_child(label(body, 36, INK))
	var state := {"done": false}
	box.add_child(button(tr_static("TIP_OK"), func() -> void: state["done"] = true, 120))
	await parent.get_tree().process_frame
	panel.position = (root.size - panel.size) / 2.0
	while not state["done"]:
		await parent.get_tree().process_frame
	root.queue_free()


static func tr_static(key: String) -> String:
	return TranslationServer.translate(key)


## Görsel paketten kare bir ikon (TextureRect). Doku yoksa null.
static func icon(rel: String, px: float) -> TextureRect:
	var t := Art.tex(rel)
	if t == null:
		return null
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func stars_text(stars: int) -> String:
	return "★".repeat(stars) + "☆".repeat(3 - stars)
